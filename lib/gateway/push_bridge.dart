import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'blitz_vault.dart';
import 'device_agent.dart';

// ============================================================
// PUSH BRIDGE — Firebase Messaging + local notification glue
// ============================================================
// Three tap scenarios, three behaviours (per TZ):
//
//   • App killed, tap on push  → `getInitialMessage()` at boot.
//     Save the URL in the vault — boot stage will consume it
//     on the next launch and load it into the portal.
//   • App backgrounded, tap    → `onMessageOpenedApp` stream.
//     Fire `onLiveUrl` callback so the open WebView replaces
//     its current URL with the push one. DO NOT persist —
//     these URLs are one-shot.
//   • App foregrounded         → `onMessage` stream. Render
//     ourselves via flutter_local_notifications using the
//     custom drawable icon and (optional) big-picture style.
//
// Push icon: `@drawable/ic_jest_spark` — a small flame, white
// on transparent. Set up in res/drawable/ic_jest_spark.xml.
// ============================================================

@pragma('vm:entry-point')
Future<void> _silentBackgroundEntry(RemoteMessage _) async {
  // Background isolate — no UI work, the OS draws the system
  // notification on our behalf.
}

class PushBridge {
  PushBridge(this._vault);

  final BlitzVault _vault;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  static const String _channelId = 'jest_blitz_high_v1';
  static const String _channelName = 'Jester Blitz Live Drops';
  static const String _iconName = '@drawable/ic_jest_spark';

  FirebaseMessaging? _fcm;
  String? _token;
  bool _ready = false;

  /// Called by the portal stage when the user taps a notification
  /// while the WebView is already open — should NOT save to disk.
  void Function(String url)? onLiveUrl;

  /// Called when FCM rotates our registration token — the boot
  /// stage re-POSTs the oracle so the backend learns the new
  /// token.
  void Function(String token)? onTokenRotation;

  String? get token => _token;

  Future<void> warmUp() async {
    if (_ready) return;
    try {
      await Firebase.initializeApp();
      _fcm = FirebaseMessaging.instance;

      FirebaseMessaging.onBackgroundMessage(_silentBackgroundEntry);
      await _wireLocalPlugin();

      _token = await _fcm!.getToken();

      _fcm!.onTokenRefresh.listen((t) {
        _token = t;
        onTokenRotation?.call(t);
      });

      FirebaseMessaging.onMessage.listen(_renderForeground);
      FirebaseMessaging.onMessageOpenedApp.listen(_handleWarmTap);

      final initial = await _fcm!.getInitialMessage();
      if (initial != null) {
        await _handleColdTap(initial);
      }

      _ready = true;
    } catch (e) {
      if (kDebugMode) debugPrint('[PushBridge] init failure: $e');
    }
  }

  Future<void> _wireLocalPlugin() async {
    const android = AndroidInitializationSettings(_iconName);
    const ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _local.initialize(
      const InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: (response) {
        final raw = response.payload;
        if (raw == null) return;
        try {
          final data = jsonDecode(raw) as Map<String, dynamic>;
          final url = data['url'] as String?;
          if (url != null && url.isNotEmpty) {
            onLiveUrl?.call(url);
          }
        } catch (_) {}
      },
    );

    if (Platform.isAndroid) {
      final plugin = _local.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await plugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: 'Live offers and reminders from Jester Blitz',
          importance: Importance.high,
        ),
      );
    }
  }

  Future<bool> requestPermission() async {
    if (_fcm == null) return false;
    final settings = await _fcm!.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    final granted =
        settings.authorizationStatus == AuthorizationStatus.authorized ||
            settings.authorizationStatus == AuthorizationStatus.provisional;

    await _vault.markPushGranted(granted);

    // Android 13+: once the OS dialog returns `denied`, the system
    // refuses to show it again — track that to avoid reshowing our
    // promo screen after the user's cool-off period elapses.
    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      await _vault.markPushOsDenied();
    }
    return granted;
  }

  Future<void> _renderForeground(RemoteMessage message) async {
    final n = message.notification;
    if (n == null) return;
    if (!Platform.isAndroid) return; // iOS draws its own banners

    AndroidNotificationDetails? android;

    final imageUrl = n.android?.imageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      final picture = await _downloadBytes(imageUrl);
      if (picture != null) {
        android = AndroidNotificationDetails(
          _channelId,
          _channelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: _iconName,
          styleInformation: BigPictureStyleInformation(
            ByteArrayAndroidBitmap(picture),
            largeIcon:
                const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          ),
        );
      }
    }

    android ??= const AndroidNotificationDetails(
      _channelId,
      _channelName,
      importance: Importance.high,
      priority: Priority.high,
      icon: _iconName,
    );

    final payload =
        message.data.isNotEmpty ? jsonEncode(message.data) : null;

    await _local.show(
      n.hashCode,
      n.title,
      n.body,
      NotificationDetails(android: android),
      payload: payload,
    );
  }

  Future<void> _handleColdTap(RemoteMessage message) async {
    final url = message.data['url'] as String?;
    if (url != null && url.isNotEmpty) {
      await _vault.stashPushUrl(url);
    }
  }

  void _handleWarmTap(RemoteMessage message) {
    final url = message.data['url'] as String?;
    if (url != null && url.isNotEmpty) {
      onLiveUrl?.call(url);
    }
  }

  Future<Uint8List?> _downloadBytes(String url) async {
    try {
      final response = await DeviceAgent.instance
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) return response.bodyBytes;
    } catch (_) {}
    return null;
  }
}
