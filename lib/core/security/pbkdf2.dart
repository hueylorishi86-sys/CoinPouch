import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Cryptographically secure random byte generator.
Uint8List generateSecureRandomBytes(int length) {
  if (length < 0) {
    throw ArgumentError.value(length, 'length', 'Must be non-negative.');
  }
  final random = Random.secure();
  final bytes = Uint8List(length);
  for (var i = 0; i < length; i++) {
    bytes[i] = random.nextInt(256);
  }
  return bytes;
}

/// Lowercase hexadecimal encoder for byte sequences.
String bytesToHex(List<int> bytes) {
  final buffer = StringBuffer();
  for (final byte in bytes) {
    buffer.write((byte & 0xFF).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

/// Decodes a hexadecimal string into bytes, returning `null` if malformed.
Uint8List? tryHexToBytes(String hex) {
  if (hex.isEmpty || hex.length.isOdd) {
    return null;
  }
  final out = Uint8List(hex.length ~/ 2);
  for (var i = 0; i < out.length; i++) {
    final byte = int.tryParse(hex.substring(i * 2, i * 2 + 2), radix: 16);
    if (byte == null) {
      return null;
    }
    out[i] = byte;
  }
  return out;
}

/// Constant-time byte slice equality check resistant to timing side-channels.
bool constantTimeEquals(List<int> a, List<int> b) {
  final maxLen = a.length > b.length ? a.length : b.length;
  var diff = a.length ^ b.length;
  for (var i = 0; i < maxLen; i++) {
    final av = i < a.length ? a[i] : 0;
    final bv = i < b.length ? b[i] : 0;
    diff |= av ^ bv;
  }
  return diff == 0;
}

/// Pure-Dart RFC 2898 PBKDF2-HMAC-SHA256 key derivation function.
Uint8List pbkdf2HmacSha256({
  required List<int> password,
  required List<int> salt,
  required int iterations,
  required int keyLength,
}) {
  if (iterations < 1) {
    throw ArgumentError.value(iterations, 'iterations', 'Must be >= 1.');
  }
  if (keyLength < 1) {
    throw ArgumentError.value(keyLength, 'keyLength', 'Must be >= 1.');
  }

  const hashLen = 32; // SHA-256 digest length in bytes
  final blockCount = (keyLength + hashLen - 1) ~/ hashLen;
  final hmac = Hmac(sha256, password);
  final derived = Uint8List(keyLength);
  final saltWithIndex = Uint8List(salt.length + 4)..setRange(0, salt.length, salt);

  var offset = 0;
  for (var blockIndex = 1; blockIndex <= blockCount; blockIndex++) {
    saltWithIndex[salt.length] = (blockIndex >> 24) & 0xFF;
    saltWithIndex[salt.length + 1] = (blockIndex >> 16) & 0xFF;
    saltWithIndex[salt.length + 2] = (blockIndex >> 8) & 0xFF;
    saltWithIndex[salt.length + 3] = blockIndex & 0xFF;

    var u = hmac.convert(saltWithIndex).bytes;
    final t = Uint8List.fromList(u);

    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < hashLen; j++) {
        t[j] ^= u[j];
      }
    }

    final remaining = keyLength - offset;
    final toCopy = remaining < hashLen ? remaining : hashLen;
    derived.setRange(offset, offset + toCopy, t);
    offset += toCopy;
  }

  return derived;
}

/// Symmetric CTR-mode stream cipher built on HMAC-SHA256 as a PRF.
///
/// Encrypting and decrypting are identical XOR transforms parameterized by
/// `(encKey, nonce)` and an 8-byte big-endian block counter.
Uint8List ctrHmacSha256Transform({
  required List<int> encKey,
  required List<int> nonce,
  required Uint8List input,
}) {
  if (encKey.length != 32) {
    throw ArgumentError.value(encKey.length, 'encKey', 'Must be 32 bytes.');
  }
  if (nonce.isEmpty) {
    throw ArgumentError.value(nonce.length, 'nonce', 'Must not be empty.');
  }

  const blockLen = 32;
  final hmac = Hmac(sha256, encKey);
  final output = Uint8List(input.length);
  final counterInput = Uint8List(nonce.length + 8)..setRange(0, nonce.length, nonce);
  final counterByteData = ByteData.sublistView(counterInput, nonce.length);

  var blockIndex = 0;
  var offset = 0;
  while (offset < input.length) {
    // Write 64-bit big-endian block counter using two 32-bit halves for web/VM portability.
    final high = blockIndex ~/ 0x100000000;
    final low = blockIndex & 0xFFFFFFFF;
    counterByteData.setUint32(0, high, Endian.big);
    counterByteData.setUint32(4, low, Endian.big);

    final keystream = hmac.convert(counterInput).bytes;
    final remaining = input.length - offset;
    final chunkLen = remaining < blockLen ? remaining : blockLen;
    for (var i = 0; i < chunkLen; i++) {
      output[offset + i] = input[offset + i] ^ keystream[i];
    }

    offset += chunkLen;
    blockIndex++;
  }

  return output;
}
