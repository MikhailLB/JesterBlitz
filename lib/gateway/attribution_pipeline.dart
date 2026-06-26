import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:appsflyer_sdk/appsflyer_sdk.dart';
import 'package:flutter/foundation.dart';

import '../setup/attribution_secrets.dart';
import '../setup/blitz_facade.dart';
import 'device_agent.dart';

// ============================================================
// ATTRIBUTION PIPELINE — AppsFlyer install + deep link gathering
// ============================================================
// Three streams of data must converge into a single Map before
// we can POST to the oracle:
//
//   1. `onInstallConversionData`  — primary attribution (paid /
//      organic, network, campaign, sub fields).
//   2. `onAppOpenAttribution`     — fired on warm app launches
//      from a OneLink (deep link click after initial install).
//   3. `onDeepLinking`            — UDL callback for the new
//      AppsFlyer SDK 6.13+ deep link reporting.
//
// The merge order matters: install conversion data is the source
// of truth, everything else is added with `putIfAbsent` so it
// never overwrites authoritative attribution fields.
//
// AppsFlyer's well-known "organic false positive" bug is handled
// via a GCD callback re-fetch (`_recoverViaGcd`). If the first
// payload says `af_status=Organic`, we wait
// `BlitzFacade.gcdRetryDelaySeconds`, then ask the GCD endpoint
// directly. Whatever it returns wins (typically the real
// non-organic payload).
// ============================================================

class AttributionPipeline {
  AppsflyerSdk? _sdk;

  Map<String, dynamic>? _conversion;
  Map<String, dynamic>? _deepLink;
  Map<String, dynamic>? _appOpen;

  final Completer<Map<String, dynamic>> _conversionReady = Completer();
  final Completer<void> _deepLinkReady = Completer();

  bool _bootstrapped = false;

  Future<void> ignite() async {
    if (_bootstrapped) return;
    _bootstrapped = true;

    final options = AppsFlyerOptions(
      afDevKey: BlitzFacade.appsFlyerDevKey,
      appId: BlitzFacade.iosNumericId,
      showDebug: kDebugMode,
      timeToWaitForATTUserAuthorization: 10,
      manualStart: false,
    );

    try {
      _sdk = AppsflyerSdk(options);

      _sdk!.onInstallConversionData(_handleConversion);
      _sdk!.onAppOpenAttribution(_handleAppOpen);
      _sdk!.onDeepLinking(_handleDeepLink);

      await _sdk!.initSdk(
        registerConversionDataCallback: true,
        registerOnAppOpenAttributionCallback: true,
        registerOnDeepLinkingCallback: true,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('[AttributionPipeline] init error: $e');
    }
  }

  Future<void> _handleConversion(dynamic event) async {
    Map<String, dynamic> payload;
    if (event is Map && event['payload'] is Map) {
      payload = Map<String, dynamic>.from(event['payload'] as Map);
    } else if (event is Map) {
      payload = Map<String, dynamic>.from(event);
    } else {
      payload = const <String, dynamic>{};
    }

    if (kDebugMode) {
      debugPrint('[AttributionPipeline] onInstallConversionData: '
          '${jsonEncode(payload)}');
    }

    if (payload['af_status'] == 'Organic') {
      await Future.delayed(
        Duration(seconds: BlitzFacade.gcdRetryDelaySeconds),
      );
      final recovered = await _recoverViaGcd();
      _conversion = recovered ?? payload;
    } else {
      _conversion = payload;
    }
    if (!_conversionReady.isCompleted) {
      _conversionReady.complete(_conversion!);
    }
  }

  void _handleAppOpen(dynamic event) {
    if (event is Map && event['payload'] is Map) {
      _appOpen = Map<String, dynamic>.from(event['payload'] as Map);
    } else if (event is Map) {
      _appOpen = Map<String, dynamic>.from(event);
    }
  }

  void _handleDeepLink(DeepLinkResult result) {
    final raw = result.deepLink?.clickEvent;
    if (raw != null) {
      _deepLink = Map<String, dynamic>.from(raw);
    }
    if (!_deepLinkReady.isCompleted) _deepLinkReady.complete();
  }

  Future<Map<String, dynamic>?> _recoverViaGcd() async {
    final uid = await deviceUid();
    if (uid == null || uid.isEmpty) return null;

    final appId = Platform.isIOS
        ? BlitzFacade.iosNumericId
        : BlitzFacade.packageId;
    final url = gcdEndpoint(appId, uid);
    if (url.isEmpty) return null;

    try {
      final response = await DeviceAgent.instance
          .get(
            Uri.parse(url),
            headers: {
              'authorization': 'Bearer ${BlitzFacade.appsFlyerDevKey}',
            },
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        if (kDebugMode) {
          debugPrint('[AttributionPipeline] GCD recovery: ${response.body}');
        }
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) return decoded;
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[AttributionPipeline] GCD error: $e');
    }
    return null;
  }

  /// Returns the AppsFlyer device-unique id. May be null if the
  /// SDK never initialized.
  Future<String?> deviceUid() async {
    if (_sdk == null) return null;
    try {
      return await _sdk!.getAppsFlyerUID();
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> awaitConversion({
    required Duration timeout,
  }) async {
    return _conversionReady.future.timeout(
      timeout,
      onTimeout: () => <String, dynamic>{},
    );
  }

  Future<void> awaitDeepLink({Duration timeout = const Duration(seconds: 5)}) {
    return _deepLinkReady.future.timeout(timeout, onTimeout: () {});
  }

  /// Assembles the JSON body expected by the oracle endpoint.
  /// Order of merge matters — see the file header.
  Future<Map<String, dynamic>> assembleOraclePayload({
    required String locale,
    String? pushToken,
  }) async {
    final body = <String, dynamic>{};

    if (_conversion != null) body.addAll(_conversion!);
    _deepLink?.forEach((k, v) => body.putIfAbsent(k, () => v));
    _appOpen?.forEach((k, v) => body.putIfAbsent(k, () => v));

    body['af_id'] = await deviceUid() ?? '';
    body['bundle_id'] = BlitzFacade.packageId;
    body['os'] = Platform.isAndroid ? 'Android' : 'iOS';
    body['store_id'] = BlitzFacade.storeListingId;
    body['locale'] = locale;

    if (pushToken != null && pushToken.isNotEmpty) {
      body['push_token'] = pushToken;
    }

    final sender = BlitzFacade.firebaseSenderId;
    if (sender.isNotEmpty) body['firebase_project_id'] = sender;

    if (kDebugMode) {
      debugPrint('[AttributionPipeline] payload: ${jsonEncode(body)}');
    }
    return body;
  }
}
