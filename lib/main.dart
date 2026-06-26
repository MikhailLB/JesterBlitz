import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'gateway/attribution_pipeline.dart';
import 'gateway/blitz_vault.dart';
import 'gateway/device_agent.dart';
import 'gateway/net_sensor.dart';
import 'gateway/oracle_client.dart';
import 'gateway/push_bridge.dart';
import 'stage/boot_stage.dart';
import 'theme.dart';

// ============================================================
// MAIN — wires the gray-flow stack and hands off to BootStage
// ============================================================
// Bootstrap order MUST be:
//   1. WidgetsFlutterBinding   — required before SystemChrome.
//   2. Firebase.initializeApp + AppCheck — guard with try/catch
//      because Firebase may not be configured during local dev,
//      and we don't want a startup crash if so.
//   3. SystemChrome orientation + overlay style.
//   4. DeviceAgent.warmUp — reads real device info to build the
//      User-Agent string used by HTTP and the WebView.
//   5. Construct singletons + hydrate the vault from disk.
//   6. runApp(JesterBlitzApp(...)) → MaterialApp → BootStage.
// ============================================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Prevent google_fonts from fetching fonts over the network at runtime.
  // Fonts are bundled locally in assets/fonts/ so the game works offline.
  GoogleFonts.config.allowRuntimeFetching = false;

  try {
    await Firebase.initializeApp();
    await FirebaseAppCheck.instance.activate(
      androidProvider: kDebugMode
          ? AndroidProvider.debug
          : AndroidProvider.playIntegrity,
    );
  } catch (_) {
    // Firebase not yet configured (local dev / first checkout).
    // The push and oracle layers tolerate this — they degrade
    // gracefully and the white game still plays fine.
  }

  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: JBColors.bgDeep,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  await DeviceAgent.instance.warmUp();

  final vault = BlitzVault();
  await vault.hydrate();

  final netSensor = NetSensor();
  final attribution = AttributionPipeline();
  final oracle = OracleClient(vault);
  final pushBridge = PushBridge(vault);

  runApp(
    JesterBlitzApp(
      vault: vault,
      netSensor: netSensor,
      attribution: attribution,
      oracle: oracle,
      pushBridge: pushBridge,
    ),
  );
}

class JesterBlitzApp extends StatelessWidget {
  const JesterBlitzApp({
    super.key,
    required this.vault,
    required this.netSensor,
    required this.attribution,
    required this.oracle,
    required this.pushBridge,
  });

  final BlitzVault vault;
  final NetSensor netSensor;
  final AttributionPipeline attribution;
  final OracleClient oracle;
  final PushBridge pushBridge;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Jester Blitz',
      debugShowCheckedModeBanner: false,
      theme: buildJesterTheme(),
      home: BootStage(
        vault: vault,
        netSensor: netSensor,
        attribution: attribution,
        oracle: oracle,
        pushBridge: pushBridge,
      ),
    );
  }
}

/// Helper used across the white game to lock gameplay to portrait
/// while the boot/portal flow allows any orientation.
class OrientationLock {
  static Future<void> portraitOnly() {
    return SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
    ]);
  }

  static Future<void> allowAll() {
    return SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }
}
