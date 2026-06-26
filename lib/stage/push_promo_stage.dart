import 'package:flutter/material.dart';

import '../gateway/blitz_vault.dart';
import '../gateway/net_sensor.dart';
import '../gateway/push_bridge.dart';
import '../setup/blitz_facade.dart';
import '../theme.dart';
import 'portal_stage.dart' deferred as portal;

// ============================================================
// PUSH PROMO STAGE — Pre-WebView notification opt-in screen
// ============================================================
// Shown once per cool-off window before the user reaches the
// WebView. Background art is orientation-aware:
//   • portrait : assets/Vertical_Notifications_Screen.webp
//   • landscape: assets/Horizontal_Notifications_Screen.webp
//
// Two action surfaces are stacked over the artwork at the
// bottom centre — `Accept` (jester-card pill, gold + wine gradient,
// shimmer animation) and `Skip` (text-style with a soft pulse).
//
// The Skip flow always postpones the promo, regardless of how
// the OS dialog ultimately resolved — the promo cool-off and
// the OS-level grant flag are two independent checks.
// ============================================================

class PushPromoStage extends StatefulWidget {
  const PushPromoStage({
    super.key,
    required this.vault,
    required this.pushBridge,
    required this.netSensor,
    required this.portalUrl,
  });

  final BlitzVault vault;
  final PushBridge pushBridge;
  final NetSensor netSensor;
  final String portalUrl;

  @override
  State<PushPromoStage> createState() => _PushPromoStageState();
}

class _PushPromoStageState extends State<PushPromoStage>
    with TickerProviderStateMixin {
  late final AnimationController _shimmer;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _shimmer = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    )..repeat();
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  Future<void> _accept() async {
    if (_busy) return;
    setState(() => _busy = true);
    final granted = await widget.pushBridge.requestPermission();
    if (!mounted) return;
    if (!granted) {
      // System refused (or user denied) — still postpone our
      // promo so we don't pop up again right away.
      final until = DateTime.now().millisecondsSinceEpoch ~/ 1000 +
          BlitzFacade.pushPromoCooldownSeconds;
      await widget.vault.postponePushPromo(until);
    }
    await _enterPortal();
  }

  Future<void> _skip() async {
    if (_busy) return;
    setState(() => _busy = true);
    final until = DateTime.now().millisecondsSinceEpoch ~/ 1000 +
        BlitzFacade.pushPromoCooldownSeconds;
    await widget.vault.postponePushPromo(until);
    await _enterPortal();
  }

  Future<void> _enterPortal() async {
    await portal.loadLibrary();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => portal.PortalStage(
          entryUrl: widget.portalUrl,
          vault: widget.vault,
          pushBridge: widget.pushBridge,
          netSensor: widget.netSensor,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final bg = isLandscape
        ? JBAssets.pushPromoHorizontal
        : JBAssets.pushPromoVertical;

    return Scaffold(
      backgroundColor: JBColors.bgDeep,
      body: SizedBox(
        width: size.width,
        height: size.height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(bg, fit: BoxFit.cover),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      JBColors.bgDeep.withValues(alpha: 0.65),
                    ],
                  ),
                ),
              ),
            ),
            isLandscape
                ? _landscapeButtons(size)
                : _portraitButtons(size),
          ],
        ),
      ),
    );
  }

  Widget _portraitButtons(Size size) {
    return Positioned(
      left: size.width * 0.10,
      right: size.width * 0.10,
      bottom: size.height * 0.085,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _AcceptPill(busy: _busy, shimmer: _shimmer, onTap: _accept),
          const SizedBox(height: 14),
          _SkipText(busy: _busy, onTap: _skip),
        ],
      ),
    );
  }

  Widget _landscapeButtons(Size size) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: size.height * 0.07,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: size.width * 0.36,
            child: _AcceptPill(
              busy: _busy,
              shimmer: _shimmer,
              compact: true,
              onTap: _accept,
            ),
          ),
          const SizedBox(height: 8),
          _SkipText(busy: _busy, compact: true, onTap: _skip),
        ],
      ),
    );
  }
}

class _AcceptPill extends StatelessWidget {
  const _AcceptPill({
    required this.busy,
    required this.shimmer,
    required this.onTap,
    this.compact = false,
  });

  final bool busy;
  final AnimationController shimmer;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: shimmer,
      builder: (context, _) {
        final t = shimmer.value;
        final colors = [
          JBColors.wine,
          JBColors.gold,
          JBColors.goldLight,
          JBColors.gold,
          JBColors.wine,
        ];
        return GestureDetector(
          onTap: busy ? null : onTap,
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(vertical: compact ? 11 : 17),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: colors,
                begin: Alignment(-1.0 + t * 2, 0),
                end: Alignment(1.0 + t * 2, 0),
                tileMode: TileMode.mirror,
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: JBColors.purpleDark, width: 2.5),
              boxShadow: [
                BoxShadow(
                  color: JBColors.gold.withValues(alpha: 0.55),
                  blurRadius: 16,
                  spreadRadius: 1,
                  offset: const Offset(0, 5),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.4),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Center(
              child: Text(
                'Accept',
                style: JBText.title(
                  compact ? 18 : 22,
                  color: JBColors.ink,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SkipText extends StatefulWidget {
  const _SkipText({
    required this.busy,
    required this.onTap,
    this.compact = false,
  });

  final bool busy;
  final VoidCallback onTap;
  final bool compact;

  @override
  State<_SkipText> createState() => _SkipTextState();
}

class _SkipTextState extends State<_SkipText> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) {
        setState(() => _pressed = false);
        if (!widget.busy) widget.onTap();
      },
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 110),
        opacity: _pressed ? 0.4 : 0.9,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: widget.compact ? 4 : 8),
          child: Text(
            'Skip',
            style: JBText.heading(
              widget.compact ? 17 : 22,
              color: JBColors.goldLight,
            ),
          ),
        ),
      ),
    );
  }
}
