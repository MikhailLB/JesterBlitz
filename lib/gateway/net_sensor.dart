import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

// ============================================================
// NET SENSOR — Effective connectivity probe
// ============================================================
// `connectivity_plus` alone is misleading: it can flicker `none`
// for a fraction of a second while a VPN interface is brought up,
// and it stays `wifi` even after a captive portal cuts you off.
//
// To make the no-internet routing reliable we combine three
// signals:
//   1. `checkConnectivity()` — at least one active interface
//      (wifi/mobile/ethernet/VPN/bluetooth/other counts as up).
//   2. A short DNS lookup with a generous 7-second timeout —
//      enough for slow VPN tunnels but instantly returns on
//      genuine no-route situations (SocketException is fast).
//   3. The change stream is exposed for ContentScreen so it can
//      debounce + decide whether to drop into the offline curtain.
// ============================================================

class NetSensor {
  NetSensor({Connectivity? plugin}) : _plugin = plugin ?? Connectivity();

  final Connectivity _plugin;

  // Treat VPN and bluetooth as "online" — common AdventureRoad pitfall
  // was that VPN-on flashed the no-internet screen until we whitelisted
  // these results.
  static const _liveResults = <ConnectivityResult>{
    ConnectivityResult.wifi,
    ConnectivityResult.mobile,
    ConnectivityResult.ethernet,
    ConnectivityResult.vpn,
    ConnectivityResult.bluetooth,
    ConnectivityResult.other,
  };

  /// True when the device has both an active interface AND a
  /// working DNS resolver.
  Future<bool> isReachable() async {
    final results = await _plugin.checkConnectivity();
    if (!results.any(_liveResults.contains)) return false;

    try {
      final lookup = await InternetAddress.lookup('cloudflare.com')
          .timeout(const Duration(seconds: 7));
      return lookup.isNotEmpty && lookup.first.rawAddress.isNotEmpty;
    } on SocketException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Stream<List<ConnectivityResult>> get pulse =>
      _plugin.onConnectivityChanged;
}
