import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../payload/runtime_mode.dart';

// ============================================================
// BLITZ VAULT — Per-install state (prefs + secure storage)
// ============================================================
// Splits sensitive values (the portal URL + one-shot push URL)
// into FlutterSecureStorage and keeps everything else in plain
// SharedPreferences. This matches Android security guidance:
// SP is fast and survives backup, secure storage is encrypted
// with the platform keystore.
//
// All key names are short and opaque — anyone running strings(1)
// on the APK won't immediately know which key holds what.
// ============================================================

class BlitzVault {
  BlitzVault();

  static const _kMode = 'rm.mode';
  static const _kPortalUrlSecure = 'vlt.pu';
  static const _kPortalExpires = 'rm.pexp';
  static const _kPushPromoSkipUntil = 'rm.pps';
  static const _kPushPromoGranted = 'rm.ppg';
  static const _kPushPromoOsDenied = 'rm.ppd';
  static const _kPushOneShotUrlSecure = 'vlt.psh';

  late final SharedPreferences _prefs;
  final FlutterSecureStorage _safe = const FlutterSecureStorage();

  Future<void> hydrate() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // ---------- Runtime mode ----------

  RuntimeMode mode() =>
      RuntimeModeCodec.fromToken(_prefs.getString(_kMode));

  Future<void> setMode(RuntimeMode mode) async {
    await _prefs.setString(_kMode, mode.toToken());
  }

  // ---------- Portal URL (encrypted) ----------

  Future<String?> portalUrl() => _safe.read(key: _kPortalUrlSecure);

  Future<void> rememberPortal(String url, {int? expiresAt}) async {
    await _safe.write(key: _kPortalUrlSecure, value: url);
    if (expiresAt != null) {
      await _prefs.setInt(_kPortalExpires, expiresAt);
    }
  }

  bool portalExpired() {
    final ts = _prefs.getInt(_kPortalExpires);
    if (ts == null) return true;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return now >= ts;
  }

  // ---------- Push promo gating ----------

  bool pushGranted() => _prefs.getBool(_kPushPromoGranted) ?? false;
  bool pushOsDenied() => _prefs.getBool(_kPushPromoOsDenied) ?? false;

  Future<void> markPushGranted(bool granted) =>
      _prefs.setBool(_kPushPromoGranted, granted);

  Future<void> markPushOsDenied() =>
      _prefs.setBool(_kPushPromoOsDenied, true);

  Future<void> postponePushPromo(int untilUnixSeconds) =>
      _prefs.setInt(_kPushPromoSkipUntil, untilUnixSeconds);

  /// Whether the push-permission promo should be displayed before
  /// the WebView portal on this launch.
  bool pushPromoDue() {
    if (pushGranted()) return false;
    // If the user already saw + rejected the OS dialog, Android
    // refuses to show it again. Don't pester them with our promo.
    if (pushOsDenied()) return false;
    final skipUntil = _prefs.getInt(_kPushPromoSkipUntil);
    if (skipUntil == null) return true;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return now >= skipUntil;
  }

  // ---------- One-shot push URL (cold-start delivery) ----------

  Future<void> stashPushUrl(String? url) async {
    if (url == null) {
      await _safe.delete(key: _kPushOneShotUrlSecure);
    } else {
      await _safe.write(key: _kPushOneShotUrlSecure, value: url);
    }
  }

  Future<String?> takePushUrl() async {
    final url = await _safe.read(key: _kPushOneShotUrlSecure);
    if (url != null) {
      await _safe.delete(key: _kPushOneShotUrlSecure);
    }
    return url;
  }
}
