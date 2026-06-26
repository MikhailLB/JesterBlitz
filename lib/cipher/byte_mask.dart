import 'dart:typed_data';

// ============================================================
// BYTE MASK — FNV-1a / xorshift32 string deobfuscator
// ============================================================
// PURPOSE: Hide sensitive plaintext strings (config endpoint,
// AppsFlyer Dev Key, Firebase sender id, browser UA fragments)
// behind XOR-encoded byte arrays. This prevents trivial grep
// of the APK binary for those values.
//
// HOW IT DIFFERS FROM A STRAIGHT LCG XOR:
//   1. Seed bytes are hashed with the FNV-1a 32-bit hash
//      (different constants than chicktrip's LCG fold).
//   2. The 20-byte mask is generated with a xorshift32 PRNG
//      (instead of an LCG with mul/add).
//   3. Mask length is 20, not 16.
//
// HOW TO REGENERATE ENCODED ARRAYS:
//   1. Edit jb_seed[] below with a fresh ASCII phrase.
//   2. Run: dart run tool/scramble_secrets.dart
//   3. Paste the printed const lists into setup/*_secrets.dart.
//
// IMPORTANT: every JB-series project must use a different
// seed phrase. Reusing the seed defeats the obfuscation.
// ============================================================

const List<int> _jbSeed = <int>[
  0x6A, 0x65, 0x73, 0x74, 0x65, 0x72, 0x42, 0x6C, 0x69, 0x74, 0x7A,
  0x2D, 0x66, 0x6C, 0x32, 0x36, 0x21, 0x4D, 0x33, 0x6F, 0x77, 0x21,
];

Uint8List _buildMask() {
  if (_jbSeed.isEmpty) return Uint8List(20);

  // FNV-1a 32-bit hash of the seed bytes.
  var state = 0x811C9DC5;
  for (final byte in _jbSeed) {
    state = (state ^ byte) & 0xFFFFFFFF;
    state = (state * 0x01000193) & 0xFFFFFFFF;
  }
  if (state == 0) state = 0x9E3779B9;

  final mask = Uint8List(20);
  for (var i = 0; i < mask.length; i++) {
    // xorshift32 stream — distinct from any LCG.
    state ^= (state << 13) & 0xFFFFFFFF;
    state ^= (state >> 17);
    state ^= (state << 5) & 0xFFFFFFFF;
    state &= 0xFFFFFFFF;
    if (state == 0) state = 0x9E3779B9 ^ (i + 1);
    mask[i] = (state >> 11) & 0xFF;
  }
  return mask;
}

final Uint8List _maskBytes = _buildMask();

/// Decodes an XOR-masked byte array back into a UTF-8 string.
String unmask(List<int> bytes) {
  if (bytes.isEmpty) return '';
  final out = Uint8List(bytes.length);
  for (var i = 0; i < bytes.length; i++) {
    out[i] = bytes[i] ^ _maskBytes[i % _maskBytes.length];
  }
  return String.fromCharCodes(out);
}

/// Returns the raw mask. Exposed so the offline encoding tool
/// can reuse the exact same key.
Uint8List get debugMaskBytes => _maskBytes;
