// ignore_for_file: avoid_print
// ============================================================
// SCRAMBLE SECRETS — Offline byte-mask generator for JB project
// ============================================================
// Run on the developer's machine to produce the byte arrays that
// live inside setup/*_secrets.dart and gateway/device_agent.dart.
//
// Usage:
//   dart run tool/scramble_secrets.dart
//
// The PowerShell/Windows pitfall (integer overflow when looping
// with foreach %{ ... }) does NOT apply here — Dart uses 64-bit
// ints everywhere and the mask itself is computed in the Dart VM.
// ============================================================

import 'dart:typed_data';

// Mirror of lib/cipher/byte_mask.dart — must stay in sync.
const List<int> _jbSeed = <int>[
  0x6A, 0x65, 0x73, 0x74, 0x65, 0x72, 0x42, 0x6C, 0x69, 0x74, 0x7A,
  0x2D, 0x66, 0x6C, 0x32, 0x36, 0x21, 0x4D, 0x33, 0x6F, 0x77, 0x21,
];

Uint8List _buildMask() {
  if (_jbSeed.isEmpty) return Uint8List(20);
  var state = 0x811C9DC5;
  for (final byte in _jbSeed) {
    state = (state ^ byte) & 0xFFFFFFFF;
    state = (state * 0x01000193) & 0xFFFFFFFF;
  }
  if (state == 0) state = 0x9E3779B9;

  final mask = Uint8List(20);
  for (var i = 0; i < mask.length; i++) {
    state ^= (state << 13) & 0xFFFFFFFF;
    state ^= (state >> 17);
    state ^= (state << 5) & 0xFFFFFFFF;
    state &= 0xFFFFFFFF;
    if (state == 0) state = 0x9E3779B9 ^ (i + 1);
    mask[i] = (state >> 11) & 0xFF;
  }
  return mask;
}

List<int> _scramble(String value) {
  final mask = _buildMask();
  final bytes = value.codeUnits;
  return List<int>.generate(
    bytes.length,
    (i) => bytes[i] ^ mask[i % mask.length],
  );
}

String _formatList(String label, List<int> data) {
  final hex = data.map((b) => '0x${b.toRadixString(16).padLeft(2, '0')}').toList();
  final lines = StringBuffer('// $label\nconst v = <int>[\n  ');
  for (var i = 0; i < hex.length; i++) {
    lines.write(hex[i]);
    lines.write(',');
    if ((i + 1) % 12 == 0) {
      lines.write('\n  ');
    } else {
      lines.write(' ');
    }
  }
  lines.write('\n];');
  return lines.toString();
}

void main() {
  final entries = <String, String>{
    // setup/gateway_secrets.dart
    'oracleHost  → https://jesterbliitz.com': 'https://jesterbliitz.com',
    'oraclePath  → /config.php': '/config.php',

    // setup/attribution_secrets.dart
    'attributionKey → AppsFlyer dev key': 'RazfkoLdE5RzaNqqV4NF2T',
    'messagingSender → Firebase project number': '961768931300',
    'gcdHost  → https://gcdsdk.appsflyer.com': 'https://gcdsdk.appsflyer.com',
    'gcdPath  → /install_data/v4.0/': '/install_data/v4.0/',

    // gateway/device_agent.dart
    'chromeMajor → 132.0.6834.163': '132.0.6834.163',
    'webkitMajor → 537.36': '537.36',
  };

  for (final entry in entries.entries) {
    print('// =====================================================');
    print('// ${entry.key}');
    print('//   plaintext: ${entry.value}');
    print(_formatList(entry.key, _scramble(entry.value)));
    print('');
  }
}
