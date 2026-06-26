import '../cipher/byte_mask.dart';

// ============================================================
// ATTRIBUTION SECRETS — Obfuscated AppsFlyer + Firebase keys
// ============================================================
// Three values are hidden here, all stored as XOR-masked bytes:
//   • the AppsFlyer Dev Key (used to initialize the SDK and as
//     the Bearer token for the GCD fallback fetch)
//   • the Firebase project number (sender id) — required so the
//     backend can correlate FCM tokens with the right project
//   • the GCD host + path pair, used when AppsFlyer first
//     reports af_status="Organic" for a paid install
//
// Re-run `dart run tool/scramble_secrets.dart` after any cipher
// seed change and paste the new arrays here.
// ============================================================

/// AppsFlyer developer key (Dashboard → App Settings → Dev Key).
String attributionKey() {
  const v = <int>[
    0xb1, 0x7f, 0x13, 0x27, 0x05, 0xbd, 0xa2, 0x78, 0x75, 0xa9, 0x12, 0x5a,
    0xfb, 0xa2, 0x3f, 0x13, 0xd6, 0x21, 0xc9, 0x38, 0xd1, 0x4a,
  ];
  if (v.isEmpty) return '';
  return unmask(v);
}

/// Firebase project number (Console → Project settings → General).
String messagingSender() {
  const v = <int>[
    0xda, 0x28, 0x58, 0x76, 0x58, 0xea, 0xd7, 0x2f, 0x01, 0xaf, 0x70, 0x10,
  ];
  if (v.isEmpty) return '';
  return unmask(v);
}

/// Builds the GCD (Get Conversion Data) endpoint for an
/// {appId, deviceId} pair. Used by `AttributionPipeline` when
/// the first-callback `af_status` is wrongly reported as
/// "Organic". See https://dev.appsflyer.com/hc/reference/gcd-get-data
String gcdEndpoint(String appId, String deviceId) {
  const host = <int>[
    0x8b, 0x6a, 0x1d, 0x31, 0x1d, 0xe8, 0xc1, 0x33, 0x57, 0xff, 0x24, 0x53,
    0xfe, 0x87, 0x60, 0x03, 0xf0, 0x65, 0xf4, 0x18, 0x8f, 0x67, 0x0c, 0x33,
    0x40, 0xb1, 0x81, 0x71,
  ];
  const path = <int>[
    0xcc, 0x77, 0x07, 0x32, 0x1a, 0xb3, 0x82, 0x70, 0x6f, 0xf8, 0x21, 0x54,
    0xfb, 0xc3, 0x38, 0x56, 0xae, 0x25, 0xa8,
  ];
  if (host.isEmpty) return '';
  return '${unmask(host)}${unmask(path)}$appId?device_id=$deviceId';
}
