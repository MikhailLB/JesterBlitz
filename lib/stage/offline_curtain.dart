import 'package:flutter/material.dart';

import '../theme.dart';

// ============================================================
// OFFLINE CURTAIN — Shown whenever connectivity is missing
// ============================================================
// Uses the project's custom Nowifi artwork (orientation-aware
// webp) as a full-screen backdrop. A single Retry button
// (Jester-themed gold/wine pill) is overlaid at the bottom and,
// when tapped, swaps the route to whatever screen the caller
// passes in via `onRetryBuild`.
// ============================================================

class OfflineCurtain extends StatefulWidget {
  const OfflineCurtain({super.key, required this.onRetryBuild});

  /// Builder for the screen to navigate back to once the user
  /// taps Retry. Kept as a closure so this widget never has to
  /// know about gateway services.
  final WidgetBuilder onRetryBuild;

  @override
  State<OfflineCurtain> createState() => _OfflineCurtainState();
}

class _OfflineCurtainState extends State<OfflineCurtain>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pressCtrl;
  late final Animation<double> _pressScale;
  bool _retrying = false;

  @override
  void initState() {
    super.initState();
    _pressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 130),
      lowerBound: 0.94,
      upperBound: 1.0,
      value: 1.0,
    );
    _pressScale = _pressCtrl;
  }

  @override
  void dispose() {
    _pressCtrl.dispose();
    super.dispose();
  }

  Future<void> _onTap() async {
    if (_retrying) return;
    await _pressCtrl.reverse();
    await _pressCtrl.forward();
    setState(() => _retrying = true);
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: widget.onRetryBuild),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final bg = isLandscape
        ? JBAssets.nowifiHorizontal
        : JBAssets.nowifiVertical;

    return Scaffold(
      backgroundColor: JBColors.bgDeep,
      body: SizedBox(
        width: size.width,
        height: size.height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(bg, fit: BoxFit.cover),
            // Bottom-third scrim keeps the button readable on art
            // variations.
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      JBColors.bgDeep.withValues(alpha: 0.7),
                    ],
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.only(
                  left: isLandscape ? size.width * 0.30 : 36,
                  right: isLandscape ? size.width * 0.30 : 36,
                  bottom: isLandscape
                      ? size.height * 0.08
                      : size.height * 0.10,
                ),
                child: ScaleTransition(
                  scale: _pressScale,
                  child: _ShuffleRetryButton(
                    busy: _retrying,
                    onTap: _onTap,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShuffleRetryButton extends StatelessWidget {
  const _ShuffleRetryButton({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: busy ? null : onTap,
      child: Container(
        height: 60,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: busy
              ? const LinearGradient(
                  colors: [JBColors.purple, JBColors.purpleLight],
                )
              : const LinearGradient(
                  colors: [JBColors.wine, JBColors.gold, JBColors.goldLight],
                  stops: [0.0, 0.65, 1.0],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: busy ? JBColors.gold : JBColors.purpleDark,
            width: 2.5,
          ),
          boxShadow: [
            BoxShadow(
              color: JBColors.gold.withValues(alpha: busy ? 0.0 : 0.45),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.5),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Center(
          child: busy
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.6,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          JBColors.goldLight,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      'Reconnecting',
                      style: JBText.heading(
                        17,
                        color: JBColors.goldLight,
                      ),
                    ),
                  ],
                )
              : Text(
                  'Retry',
                  style: JBText.title(20, color: JBColors.ink),
                ),
        ),
      ),
    );
  }
}
