import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// A 3D Y-axis flip between the shared card back and a given face widget.
class FlipCard extends StatefulWidget {
  const FlipCard({
    super.key,
    required this.faceAsset,
    required this.showFront,
    required this.isMatched,
    required this.onTap,
  });

  final String faceAsset;
  final bool showFront;
  final bool isMatched;
  final VoidCallback onTap;

  @override
  State<FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<FlipCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 330),
      value: widget.showFront ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant FlipCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.showFront != oldWidget.showFront) {
      if (widget.showFront) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final double t = _controller.value; // 0 = back, 1 = front
          final double angle = t * math.pi;
          final bool showingFront = t > 0.5;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0015)
              ..rotateY(angle),
            child: showingFront
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..rotateY(math.pi),
                    child: _CardFace(
                      faceAsset: widget.faceAsset,
                      isMatched: widget.isMatched,
                    ),
                  )
                : const _CardBack(),
          );
        },
      ),
    );
  }
}

class _CardBack extends StatelessWidget {
  const _CardBack();

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      borderColor: JBColors.gold,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.asset(JBAssets.cardBack, fit: BoxFit.cover),
      ),
    );
  }
}

class _CardFace extends StatelessWidget {
  const _CardFace({required this.faceAsset, required this.isMatched});

  final String faceAsset;
  final bool isMatched;

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      borderColor: isMatched ? JBColors.goldLight : JBColors.wine,
      glow: isMatched,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [JBColors.parchment, Color(0xFFE3D0A0)],
          ),
        ),
        padding: const EdgeInsets.all(5),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(7),
          child: Image.asset(faceAsset, fit: BoxFit.cover),
        ),
      ),
    );
  }
}

class _CardShell extends StatelessWidget {
  const _CardShell({
    required this.child,
    required this.borderColor,
    this.glow = false,
  });

  final Widget child;
  final Color borderColor;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 2.5),
        boxShadow: [
          BoxShadow(
            color: glow
                ? JBColors.gold.withValues(alpha: 0.6)
                : Colors.black.withValues(alpha: 0.45),
            blurRadius: glow ? 14 : 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }
}
