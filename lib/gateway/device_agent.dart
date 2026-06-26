import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;

import '../cipher/byte_mask.dart';
import '../setup/blitz_facade.dart';

// ============================================================
// DEVICE AGENT — Real-browser User-Agent factory + HTTP client
// ============================================================
// All outgoing HTTP requests and the WebView itself share the
// same User-Agent string so partner backends see a consistent
// fingerprint. The string mimics Chrome on Android / Safari on
// iOS using the device's real model and SDK level — anything
// looking like Dart/Flutter would be filtered immediately by
// attribution networks.
//
// The Chrome / WebKit version tokens are XOR-masked just like
// the other secrets so a static `strings` dump of the APK does
// not surface them.
//
// The User-Agent must also carry the gray-flow identity tag for
// Zeus/Magma-themed sponsorships. The Jester Blitz family is
// part of that group, so we append `appid/<bundle> appname/<tag>`
// to every UA we build.
// ============================================================

class _Versions {
  static String chromeMajor() {
    const v = <int>[
      0xd2, 0x2d, 0x5b, 0x6f, 0x5e, 0xfc, 0xd8, 0x24, 0x03, 0xa8, 0x6e, 0x11,
      0xac, 0xdf,
    ];
    if (v.isEmpty) return '';
    return unmask(v);
  }

  static String webkitMajor() {
    const v = <int>[
      0xd6, 0x2d, 0x5e, 0x6f, 0x5d, 0xe4,
    ];
    if (v.isEmpty) return '';
    return unmask(v);
  }
}

class DeviceAgent extends http.BaseClient {
  DeviceAgent._();

  static final DeviceAgent instance = DeviceAgent._();

  final http.Client _inner = http.Client();
  String _ua = 'Mozilla/5.0';
  bool _prepared = false;

  String get userAgent => _ua;

  /// Reads real device info (Android brand/model/SDK or iOS version)
  /// and assembles a browser-class User-Agent string. Must be called
  /// once during `main()` before any HTTP / WebView usage.
  Future<void> warmUp() async {
    if (_prepared) return;
    _prepared = true;

    final chrome = _orFallback(_Versions.chromeMajor(), '132.0.0.0');
    final webkit = _orFallback(_Versions.webkitMajor(), '537.36');

    String base;
    try {
      final info = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final a = await info.androidInfo;
        final sdk = a.version.sdkInt;
        final build = a.display.isNotEmpty ? a.display : a.id;
        base = 'Mozilla/5.0 (Linux; Android $sdk; ${a.brand} ${a.model} '
            'Build/$build) AppleWebKit/$webkit (KHTML, like Gecko) '
            'Chrome/$chrome Mobile Safari/$webkit';
      } else {
        final i = await info.iosInfo;
        final ver = i.systemVersion.replaceAll('.', '_');
        base = 'Mozilla/5.0 (iPhone; CPU iPhone OS $ver like Mac OS X) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Version/${i.systemVersion} Mobile/15E148 Safari/$webkit';
      }
    } catch (_) {
      base = Platform.isAndroid
          ? 'Mozilla/5.0 (Linux; Android 14; Pixel 8 Build/UQ1A.240205.004) '
              'AppleWebKit/$webkit (KHTML, like Gecko) '
              'Chrome/$chrome Mobile Safari/$webkit'
          : 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) '
              'AppleWebKit/$webkit (KHTML, like Gecko) '
              'Version/17.5 Mobile/15E148 Safari/$webkit';
    }

    // Gray-flow identity suffix (Jester-themed app — Zeus/Magma family).
    _ua = '$base appid/${BlitzFacade.packageId} '
        'appname/${BlitzFacade.userAgentTag}';
  }

  String _orFallback(String v, String fallback) => v.isEmpty ? fallback : v;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.putIfAbsent('User-Agent', () => _ua);
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}
