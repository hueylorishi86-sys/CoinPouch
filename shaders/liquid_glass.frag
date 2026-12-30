#version 460 core
precision highp float;

#include <flutter/runtime_effect.glsl>

// Uniform 0..1: auto-populated by Impeller ImageFilter.shader with the
// backdrop texture dimensions in physical pixels.
uniform vec2 uSize;

// Uniform 2..5: glass card bounds in physical pixels (left, top, width, height).
uniform vec4 uBounds;

// Uniform 6..14: optical glass parameters.
uniform float uCornerRadius;
uniform float uBezelWidth;
uniform float uRefractionStrength;
uniform float uChromaticDispersion;
uniform float uTintAlpha;
uniform float uLightPhase;
uniform float uIsDark;
uniform float uFrostRadius;
uniform float uFrostGrain;

// Sampler 0: auto-bound by Impeller ImageFilter.shader to the backdrop texture.
uniform sampler2D uTexture;

out vec4 fragColor;

// Exact signed distance to a rounded rectangle centered at the origin.
// Negative inside, zero on the boundary, positive outside.
float sdRoundedBox(vec2 p, vec2 b, float r) {
  vec2 q = abs(p) - b + vec2(r);
  return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

// Analytic outward unit normal of the rounded rectangle SDF.
vec2 sdRoundedBoxNormal(vec2 p, vec2 b, float r) {
  vec2 s = vec2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0);
  vec2 q = abs(p) - b + vec2(r);
  vec2 g;
  if (q.x > 0.0 && q.y > 0.0) {
    float qLen = max(length(q), 0.0001);
    g = q / qLen;
  } else if (q.x > q.y) {
    g = vec2(1.0, 0.0);
  } else {
    g = vec2(0.0, 1.0);
  }
  return g * s;
}

// Converts top-left logical pixel coordinates to clamped backdrop UVs,
// flipping Y on OpenGL ES backends where Impeller's texture origin is inverted.
vec2 toSampleUv(vec2 px) {
  vec2 uv = px / max(uSize, vec2(1.0));
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  return clamp(uv, vec2(0.002), vec2(0.998));
}

// Trigonometric-free hash for per-pixel angle jitter and frosted micro-grain.
float hash12(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

// Premultiplied-alpha-preserving 13-tap 2-ring concentric frosted blur kernel.
vec4 sampleFrostedBackdrop(vec2 centerPx, float radiusPx, float jitterAngle) {
  vec4 c0 = texture(uTexture, toSampleUv(centerPx));
  if (radiusPx <= 0.05) {
    return c0;
  }
  vec4 sum = c0 * 0.20;
  float innerR = radiusPx * 0.44;
  for (int i = 0; i < 4; i++) {
    float a = jitterAngle + 0.78539816 + float(i) * 1.57079633;
    vec2 offset = vec2(cos(a), sin(a)) * innerR;
    sum += texture(uTexture, toSampleUv(centerPx + offset)) * 0.08;
  }
  for (int i = 0; i < 8; i++) {
    float a = jitterAngle + 0.39269908 + float(i) * 0.78539816;
    vec2 offset = vec2(cos(a), sin(a)) * radiusPx;
    sum += texture(uTexture, toSampleUv(centerPx + offset)) * 0.06;
  }
  return sum;
}

void main() {
  vec2 fragPx = FlutterFragCoord().xy;
  vec2 boundsPos = uBounds.xy;
  vec2 boundsSize = max(uBounds.zw, vec2(1.0));

  // Support both full-screen backdrop snapshots and cropped local subpasses.
  vec2 sizeDelta = abs(uSize - boundsSize);
  bool isLocalSubpass = (sizeDelta.x < 4.0 && sizeDelta.y < 4.0 &&
                         (abs(boundsPos.x) > 4.0 || abs(boundsPos.y) > 4.0));
  vec2 localOrigin = isLocalSubpass ? vec2(0.0) : boundsPos;

  vec2 halfSize = boundsSize * 0.5;
  vec2 center = localOrigin + halfSize;
  vec2 localP = fragPx - center;

  float radius = clamp(uCornerRadius, 0.0, min(halfSize.x, halfSize.y));
  float bezel = max(uBezelWidth, 1.0);

  float sd = sdRoundedBox(localP, halfSize, radius);
  float edgeDist = -sd;

  vec4 baseSample = texture(uTexture, toSampleUv(fragPx));
  float bgCoverage = smoothstep(0.06, 0.92, baseSample.a);
  vec3 baseRgb = baseSample.rgb / max(baseSample.a, 0.001);
  vec3 finalRgb = baseRgb;
  float outAlpha = bgCoverage;

  // Compute optical refraction & Fresnel lighting only inside the glass bounds.
  // Single-exit main() avoids Windows HLSL/SPIR-V compiler bugs with samplers.
  if (edgeDist >= -1.0) {
    float innerMask = smoothstep(-0.75, 0.75, edgeDist);
    vec2 n = sdRoundedBoxNormal(localP, halfSize, radius);

    // Curved convex-glass bezel factor: 1.0 at outer rim, smoothly 0.0 past bezel.
    float bezelT = clamp(edgeDist / bezel, 0.0, 1.0);
    float rimCurve = 1.0 - bezelT;
    float lensFactor = pow(rimCurve, 1.75) * smoothstep(-0.25, 1.25, edgeDist);

    // Convex lens optical displacement along the analytic SDF normal.
    // Subtle dome bulge near center enhances depth without warping text legibility.
    vec2 domeUv = localP / max(halfSize, vec2(1.0));
    float domeStrength = (1.0 - clamp(dot(domeUv, domeUv), 0.0, 1.0)) * 0.14;
    vec2 refractionOffset = -n * (lensFactor * uRefractionStrength)
                            - domeUv * (domeStrength * uRefractionStrength * 0.18);

    vec2 samplePx = fragPx + refractionOffset;

    // Tactile frosted diffusion + delicate RGB chromatic dispersion at the curved bezel.
    float effectiveFrostRadius = max(uFrostRadius, 0.0) + lensFactor * 1.2;
    float jitterAngle = hash12(floor(fragPx)) * 0.78539816;
    vec4 frostedSample = sampleFrostedBackdrop(samplePx, effectiveFrostRadius, jitterAngle);
    vec3 refracted = frostedSample.rgb / max(frostedSample.a, 0.001);
    float sampleAlpha = frostedSample.a;

    float dispPx = lensFactor * uChromaticDispersion;
    if (dispPx > 0.05) {
      vec2 dispDir = n * dispPx;
      float dispWeight = 0.42 * lensFactor;
      vec4 sR = texture(uTexture, toSampleUv(samplePx + dispDir));
      vec4 sB = texture(uTexture, toSampleUv(samplePx - dispDir));
      if (sR.a > 0.06) {
        refracted.r = mix(refracted.r, sR.r / max(sR.a, 0.001), dispWeight);
      }
      if (sB.a > 0.06) {
        refracted.b = mix(refracted.b, sB.b / max(sB.a, 0.001), dispWeight);
      }
    }

    float sampleCoverage = smoothstep(0.06, 0.92, sampleAlpha);
    float effectiveCoverage = min(bgCoverage, sampleCoverage);

    // Slight optical saturation & clarity boost, then soften harsh contrast into milky frost.
    float frostNorm = clamp(uFrostGrain, 0.0, 1.0);
    float luma = dot(refracted, vec3(0.2126, 0.7152, 0.0722));
    vec3 vivid = mix(vec3(luma), refracted, mix(1.08, 1.14, uIsDark));
    vivid = mix(vivid, vec3(mix(luma, 0.96, 0.14)), frostNorm * mix(0.14, 0.08, uIsDark));
    vivid = clamp(vivid, vec3(0.0), vec3(1.0));

    // Tactile frosted glass tint.
    vec3 glassTint = mix(
      vec3(0.95, 0.98, 1.00),
      vec3(0.11, 0.19, 0.34),
      uIsDark
    );
    vec3 color = mix(vivid, glassTint, clamp(uTintAlpha, 0.0, 0.60));

    // Soft breathing directional key light (top-left) + ambient bounce (bottom-right).
    float phaseAngle = uLightPhase * 6.2831853;
    vec2 keyDir = normalize(vec2(-0.74 + 0.08 * sin(phaseAngle), -0.67 + 0.06 * cos(phaseAngle)));
    vec2 bounceDir = -keyDir;

    float keyAlign = pow(max(dot(n, keyDir), 0.0), 1.65);
    float bounceAlign = pow(max(dot(n, bounceDir), 0.0), 2.1);

    // Dual-side Fresnel specular rim highlight along the outermost curved glass edge.
    float outerRim = exp(-pow(max(edgeDist, 0.0) / max(bezel * 0.14, 1.2), 2.0));
    float softRim = exp(-pow(max(edgeDist, 0.0) / max(bezel * 0.36, 2.2), 2.0));

    vec3 keySpecColor = mix(vec3(1.0, 1.0, 1.0), vec3(0.84, 0.94, 1.0), uIsDark);
    vec3 bounceSpecColor = mix(vec3(0.62, 0.80, 1.0), vec3(0.36, 0.65, 0.98), uIsDark);

    float fresnelKey = outerRim * (0.28 + 0.72 * keyAlign);
    float fresnelBounce = outerRim * (0.14 + 0.44 * bounceAlign);
    color += keySpecColor * fresnelKey * mix(0.42, 0.34, uIsDark);
    color += bounceSpecColor * fresnelBounce * mix(0.24, 0.28, uIsDark);

    // Subtle caustic inner glow band just inside the glass thickness.
    float causticPos = (edgeDist - bezel * 0.28) / max(bezel * 0.28, 1.0);
    float causticBand = exp(-causticPos * causticPos);
    float causticWeight = causticBand * (0.25 + 0.75 * keyAlign + 0.4 * bounceAlign);
    color += mix(vec3(0.92, 0.97, 1.0), vec3(0.50, 0.78, 1.0), uIsDark)
             * causticWeight * mix(0.11, 0.10, uIsDark);

    // Very soft internal top-left diagonal surface sheen + satin frost veil.
    float sheenCoord = dot(domeUv, keyDir);
    float sheen = smoothstep(0.15, 1.1, sheenCoord) * softRim;
    color += keySpecColor * sheen * mix(0.12, 0.09, uIsDark);
    color += keySpecColor * smoothstep(-0.35, 1.05, sheenCoord) * frostNorm * mix(0.07, 0.05, uIsDark);

    // Ultra-fine acid-etched frosted micro-grain.
    float grain = (hash12(floor(fragPx * 0.68)) - 0.5) * 2.0;
    color += vec3(grain) * frostNorm * mix(0.028, 0.020, uIsDark);

    finalRgb = mix(baseRgb, clamp(color, vec3(0.0), vec3(1.0)), innerMask);
    outAlpha = effectiveCoverage * innerMask;
  }

  fragColor = vec4(clamp(finalRgb, vec3(0.0), vec3(1.0)) * outAlpha, outAlpha);
}
