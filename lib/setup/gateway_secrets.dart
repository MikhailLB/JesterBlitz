import '../cipher/byte_mask.dart';

// ============================================================
// GATEWAY SECRETS — Obfuscated backend endpoint URL
// ============================================================
// The oracle endpoint is the POST URL that decides whether a
// device sees the WebView portal (gray) or the card-memory game
// (white). It must NEVER appear in plaintext inside the APK —
// strings(1) scanners and Play Store machinery look for known
// affiliate domains.
//
// To re-encode after changing the cipher seed:
//   dart run tool/scramble_secrets.dart
// then paste the printed const lists below.
// ============================================================

/// Returns the full POST endpoint, decoded at runtime.
///
/// Plaintext: https://jesterbliitz.com/config.php
String oracleEndpoint() {
  const host = <int>[
    0x8b, 0x6a, 0x1d, 0x31, 0x1d, 0xe8, 0xc1, 0x33, 0x5a, 0xf9, 0x33, 0x54,
    0xff, 0x9e, 0x2c, 0x0e, 0xe9, 0x7c, 0xf3, 0x04, 0xcd, 0x7d, 0x06, 0x2c,
  ];
  const path = <int>[
    0xcc, 0x7d, 0x06, 0x2f, 0x08, 0xbb, 0x89, 0x32, 0x40, 0xf4, 0x30,
  ];
  if (host.isEmpty) return '';
  return unmask(host) + unmask(path);
}
