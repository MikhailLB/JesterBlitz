import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../gateway/attribution_pipeline.dart';
import '../gateway/blitz_vault.dart';
import '../gateway/net_sensor.dart';
import '../gateway/oracle_client.dart';
import '../gateway/push_bridge.dart';
import '../main.dart';
import '../payload/runtime_mode.dart';
import '../screens/menu_screen.dart';
import '../setup/blitz_facade.dart';
import '../theme.dart';
import 'offline_curtain.dart';
import 'portal_stage.dart' deferred as portal;
import 'push_promo_stage.dart';

// ============================================================
// BOOT STAGE — Gray/white routing orchestrator + loading UI
// ============================================================
// This is the app's first screen. While the user watches the
// animated progress bar over the project's loading artwork, we:
//
//   1. Initialize PushBridge and the AppsFlyer SDK.
//   2. Wait for both the install conversion data and the deep
//      link result (different timeouts for first-launch vs
//      returning users).
//   3. POST the merged payload to the oracle.
//   4. Based on the verdict + persisted RuntimeMode, navigate
//      to one of:
//
//        ┌──────────────────────────────────────────┐
//        │ unsettled (FIRST LAUNCH)                 │
//        │   no internet  → OfflineCurtain          │
//        │   verdict.ok   → PushPromo → PortalStage │
//        │   else         → MenuScreen (white game) │
//        ├──────────────────────────────────────────┤
//        │ portal (RETURNING, GRAY)                 │
//        │   no internet         → OfflineCurtain   │
//        │   push URL pending    → PortalStage      │
//        │   verdict.ok          → PortalStage      │
//        │   verdict failed +    → PortalStage      │
//        │     saved URL                            │
//        │   else                → OfflineCurtain   │
//        ├──────────────────────────────────────────┤
//        │ arena (RETURNING, WHITE)                 │
//        │   no oracle call      → MenuScreen       │
//        └──────────────────────────────────────────┘
// ============================================================

class BootStage extends StatefulWidget {
  const BootStage({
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
  State<BootStage> createState() => _BootStageState();
}

class _BootStageState extends State<BootStage>
    with TickerProviderStateMixin {
  // Two-phase bar:
  //   Phase 1 (_warmCtrl): slow crawl 0 → 85% while work is in progress.
  //   Phase 2 (_finishCtrl): quick snap 85% → 100% just before navigation.
  late final AnimationController _warmCtrl;
  late final AnimationController _finishCtrl;
  late Animation<double> _progress;
  Timer? _dots;
  int _dotCount = 0;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    OrientationLock.allowAll();

    // Phase 1: crawls to 0.85 over ~8 s (covers typical attribution wait).
    _warmCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 8000),
    );
    // Phase 2: snaps from current value to 1.0 in 500 ms.
    _finishCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    // Start with the slow-crawl animation immediately.
    // easeOut → moves noticeably right from the start and decelerates near 85%.
    _progress = Tween<double>(begin: 0.0, end: 0.85).animate(
      CurvedAnimation(parent: _warmCtrl, curve: Curves.easeOut),
    );
    _warmCtrl.forward();

    _dots = Timer.periodic(const Duration(milliseconds: 380), (_) {
      if (!mounted) return;
      setState(() => _dotCount = (_dotCount + 1) % 4);
    });

    _runFlow();
  }

  @override
  void dispose() {
    _dots?.cancel();
    _warmCtrl.dispose();
    _finishCtrl.dispose();
    widget.pushBridge.onTokenRotation = null;
    super.dispose();
  }

  Future<void> _completeBar() async {
    if (!mounted) return;
    _warmCtrl.stop();
    final from = _progress.value;
    setState(() {
      _progress = Tween<double>(begin: from, end: 1.0).animate(
        CurvedAnimation(parent: _finishCtrl, curve: Curves.easeOut),
      );
    });
    _finishCtrl
      ..reset()
      ..forward();
    await Future<void>.delayed(const Duration(milliseconds: 520));
  }

  Future<void> _runFlow() async {
    widget.pushBridge.onTokenRotation = _onPushTokenRotated;
    await widget.pushBridge.warmUp();

    final mode = widget.vault.mode();
    switch (mode) {
      case RuntimeMode.unsettled:
        await _firstLaunchFlow();
        break;
      case RuntimeMode.portal:
        await _returningPortalFlow();
        break;
      case RuntimeMode.arena:
        // Arena mode has no network work, so the warm animation barely
        // advances before _completeBar() is called. Add a minimum display
        // window so the user sees the bar fill visibly before navigation.
        await Future<void>.delayed(const Duration(milliseconds: 2200));
        await _completeBar();
        await _goToMenu();
        break;
    }
  }

  Future<void> _firstLaunchFlow() async {
    final reachable = await widget.netSensor.isReachable();
    if (!reachable) {
      // No network on the VERY FIRST launch — we cannot yet run attribution,
      // so we don't know whether this user belongs in the portal (gray) or
      // the game (white). Routing to the game now would wrongly strand an
      // onelink user in white; the moment they get internet the next launch
      // would flip them to gray, which looks broken. Instead we hold on the
      // No-Wifi screen and re-run this exact flow on Retry. The mode stays
      // `unsettled`, so once the network is back the full attribution check
      // decides the destination.
      await _completeBar();
      if (!mounted) return;
      await _showOffline();
      return;
    }

    await widget.attribution.ignite();
    await Future.wait([
      widget.attribution.awaitConversion(
        timeout: Duration(
          seconds: BlitzFacade.firstLaunchAttributionTimeoutSeconds,
        ),
      ),
      widget.attribution.awaitDeepLink(),
    ]);

    final locale = Platform.localeName.replaceAll('-', '_');
    final payload = await widget.attribution.assembleOraclePayload(
      locale: locale,
      pushToken: widget.pushBridge.token,
    );
    final verdict = await widget.oracle.consult(payload);

    if (verdict.hasPortal) {
      await widget.vault.setMode(RuntimeMode.portal);
      await _completeBar();
      if (!mounted) return;
      await _goToPortal(verdict.portalUrl!);
    } else {
      await widget.vault.setMode(RuntimeMode.arena);
      await _completeBar();
      if (!mounted) return;
      await _goToMenu();
    }
  }

  Future<void> _returningPortalFlow() async {
    final reachable = await widget.netSensor.isReachable();

    if (!reachable) {
      // Portal mode requires network — WebView has nothing to show offline.
      await _completeBar();
      if (!mounted) return;
      await _showOffline();
      return;
    }

    // Highest priority — a tap on a cold-start push delivered a URL.
    final pushedUrl = await widget.vault.takePushUrl();
    if (pushedUrl != null) {
      await _completeBar();
      if (!mounted) return;
      await _goToPortal(pushedUrl);
      return;
    }

    final savedUrl = await widget.vault.portalUrl();

    await widget.attribution.ignite();
    await Future.wait([
      widget.attribution.awaitConversion(
        timeout: Duration(
          seconds: BlitzFacade.returningAttributionTimeoutSeconds,
        ),
      ),
      widget.attribution.awaitDeepLink(),
    ]);

    final locale = Platform.localeName.replaceAll('-', '_');
    final payload = await widget.attribution.assembleOraclePayload(
      locale: locale,
      pushToken: widget.pushBridge.token,
    );
    final verdict = await widget.oracle.consult(payload);

    await _completeBar();
    if (!mounted) return;

    if (verdict.hasPortal) {
      await _goToPortal(verdict.portalUrl!);
      return;
    }
    if (savedUrl != null) {
      await _goToPortal(savedUrl);
      return;
    }
    await _showOffline();
  }

  Future<void> _goToPortal(String url) async {
    if (_navigated) return;
    _navigated = true;

    await portal.loadLibrary();
    await portal.primePortalEngine();
    if (!mounted) return;

    final dueForPromo = widget.vault.pushPromoDue();
    if (dueForPromo) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => PushPromoStage(
            vault: widget.vault,
            pushBridge: widget.pushBridge,
            netSensor: widget.netSensor,
            portalUrl: url,
          ),
        ),
      );
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => portal.PortalStage(
            entryUrl: url,
            vault: widget.vault,
            pushBridge: widget.pushBridge,
            netSensor: widget.netSensor,
          ),
        ),
      );
    }
  }

  Future<void> _goToMenu() async {
    if (_navigated) return;
    _navigated = true;
    // The white game is portrait-only.
    await OrientationLock.portraitOnly();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, _, _) => const MenuScreen(),
        transitionsBuilder: (_, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  Future<void> _showOffline() async {
    if (_navigated) return;
    _navigated = true;
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => OfflineCurtain(
          onRetryBuild: (_) => BootStage(
            vault: widget.vault,
            netSensor: widget.netSensor,
            attribution: widget.attribution,
            oracle: widget.oracle,
            pushBridge: widget.pushBridge,
          ),
        ),
      ),
    );
  }

  void _onPushTokenRotated(String fresh) async {
    final locale = Platform.localeName.replaceAll('-', '_');
    final payload = await widget.attribution.assembleOraclePayload(
      locale: locale,
      pushToken: fresh,
    );
    widget.oracle.consult(payload);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: JBColors.bgDeep,
      body: OrientationBuilder(
        builder: (context, orientation) {
          final isPortrait = orientation == Orientation.portrait;
          final bg = isPortrait
              ? JBAssets.loadingVertical
              : JBAssets.loadingHorizontal;
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(bg, fit: BoxFit.cover),
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      JBColors.bgDeep.withValues(alpha: 0.85),
                    ],
                  ),
                ),
              ),
              SafeArea(
                // In landscape the loading elements must sit at the
                // physical horizontal centre of the screen, not shifted
                // inward by the notch safe-area. Vertical safe-area is
                // kept so the bar doesn't hide under the status bar in
                // portrait.
                left: false,
                right: false,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isPortrait ? 32 : 80,
                    vertical: 24,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      _LoadingLabel(dotCount: _dotCount),
                      const SizedBox(height: 14),
                      _JesterBar(animation: _progress),
                      const SizedBox(height: 8),
                      AnimatedBuilder(
                        animation: _progress,
                        builder: (_, _) => Text(
                          '${(_progress.value * 100).round()}%',
                          style: JBText.body(13, color: JBColors.goldLight),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LoadingLabel extends StatelessWidget {
  const _LoadingLabel({required this.dotCount});
  final int dotCount;

  @override
  Widget build(BuildContext context) {
    final dots = '.' * dotCount;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text('Loading', style: JBText.heading(22)),
        SizedBox(width: 28, child: Text(dots, style: JBText.heading(22))),
      ],
    );
  }
}

class _JesterBar extends StatelessWidget {
  const _JesterBar({required this.animation});
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 22,
      decoration: BoxDecoration(
        color: JBColors.purpleDark.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: JBColors.gold, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.55),
            blurRadius: 9,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: AnimatedBuilder(
          animation: animation,
          builder: (_, _) {
            return Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: animation.value.clamp(0.0, 1.0),
                heightFactor: 1.0,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        JBColors.wine,
                        JBColors.gold,
                        JBColors.goldLight,
                      ],
                      stops: [0.0, 0.7, 1.0],
                    ),
                  ),
                  child: SizedBox.expand(),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
