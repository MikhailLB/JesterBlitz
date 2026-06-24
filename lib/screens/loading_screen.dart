import 'dart:async';

import 'package:flutter/material.dart';

import '../main.dart';
import '../theme.dart';
import 'menu_screen.dart';

class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen>
    with TickerProviderStateMixin {
  late final AnimationController _barController;
  late Animation<double> _progress;
  Timer? _dotsTimer;
  int _dotCount = 0;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    // The loading screen is allowed in any orientation.
    OrientationLock.allowAll();

    _barController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    // Fill gradually only up to 88% during the "work" phase.
    _progress = Tween<double>(begin: 0.0, end: 0.88).animate(
      CurvedAnimation(parent: _barController, curve: Curves.easeInOut),
    );

    _dotsTimer = Timer.periodic(const Duration(milliseconds: 400), (_) {
      if (!mounted) return;
      setState(() => _dotCount = (_dotCount + 1) % 4);
    });

    _startSequence();
  }

  Future<void> _startSequence() async {
    // Simulate asset warm-up / initialization work.
    await _barController.forward();
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;

    // Complete the bar to 100% ONLY in the moment right before launch.
    setState(() {
      _progress = Tween<double>(begin: 0.88, end: 1.0).animate(
        CurvedAnimation(parent: _barController, curve: Curves.easeOut),
      );
    });
    _barController
      ..reset()
      ..duration = const Duration(milliseconds: 450);
    await _barController.forward();
    await Future<void>.delayed(const Duration(milliseconds: 250));

    if (!mounted || _navigated) return;
    _navigated = true;
    // Gameplay is strictly portrait.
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

  @override
  void dispose() {
    _dotsTimer?.cancel();
    _barController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: JBColors.bgDeep,
      body: OrientationBuilder(
        builder: (context, orientation) {
          final bool isPortrait = orientation == Orientation.portrait;
          final String bg = isPortrait
              ? JBAssets.loadingVertical
              : JBAssets.loadingHorizontal;
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(bg, fit: BoxFit.cover),
              // Bottom scrim so the progress UI is readable over the art.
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
                      _ProgressBar(animation: _progress),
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
        // Fixed-width slot so the text does not jump as dots change.
        SizedBox(
          width: 28,
          child: Text(dots, style: JBText.heading(22)),
        ),
      ],
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.animation});
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 22,
      decoration: BoxDecoration(
        color: JBColors.purpleDark.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: JBColors.gold, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            return Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: animation.value.clamp(0.0, 1.0),
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [JBColors.wine, JBColors.gold, JBColors.goldLight],
                      stops: [0.0, 0.7, 1.0],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
