plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.leakguard.leakguard"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.leakguard.app"
        minSdk = 24
        targetSdk = 35
        multiDexEnabled = true
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    androidResources {
        noCompress += listOf("onnx", "txt")
    }

    buildTypes {
        release {
            // Signing with the debug keys for Phase 1 local testing; replace with release keystore before store distribution.
            signingConfig = signingConfigs.getByName("debug")
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    implementation("androidx.appcompat:appcompat:1.7.0")
    // Bundle on-device Chinese text recognition alongside default Latin script for offline VAT/e-invoice OCR.
    implementation("com.google.mlkit:text-recognition-chinese:16.0.1")
    // Offline streaming Mandarin ASR (Apache-2.0 k2-fsa/sherpa-onnx, static-linked ONNX Runtime).
    implementation(files("libs/sherpa-onnx-static-link-onnxruntime-2.0.4.aar"))
}

flutter {
    source = "../.."
}
