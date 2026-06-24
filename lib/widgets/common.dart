import 'package:flutter/material.dart';

import '../theme.dart';

/// Full-screen game background using the painted arena art with a dark
/// gradient overlay so foreground UI stays readable.
class JBBackground extends StatelessWidget {
  const JBBackground({super.key, required this.child, this.dim = 0.35});

  final Widget child;
  final double dim;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: JBColors.bgDeep,
        image: DecorationImage(
          image: AssetImage(JBAssets.background),
          fit: BoxFit.cover,
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              JBColors.bgDeep.withValues(alpha: dim + 0.1),
              JBColors.bgDeep.withValues(alpha: dim),
              JBColors.bgDeep.withValues(alpha: dim + 0.25),
            ],
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Ornate gold-bordered button used throughout the menus.
class JBButton extends StatefulWidget {
  const JBButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.primary = true,
    this.expand = true,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool primary;
  final bool expand;

  @override
  State<JBButton> createState() => _JBButtonState();
}

class _JBButtonState extends State<JBButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final Gradient gradient = widget.primary
        ? const LinearGradient(
            colors: [JBColors.goldLight, JBColors.gold],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          )
        : const LinearGradient(
            colors: [JBColors.purpleLight, JBColors.purple],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          );
    final Color fg = widget.primary ? JBColors.ink : JBColors.goldLight;

    final content = AnimatedScale(
      scale: _pressed ? 0.96 : 1.0,
      duration: const Duration(milliseconds: 90),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: widget.primary ? JBColors.purpleDark : JBColors.gold,
            width: 2.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (widget.icon != null) ...[
              Icon(widget.icon, color: fg, size: 22),
              const SizedBox(width: 10),
            ],
            Flexible(
              child: Text(
                widget.label,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: JBText.heading(18, color: fg),
              ),
            ),
          ],
        ),
      ),
    );

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: widget.expand ? SizedBox(width: double.infinity, child: content) : content,
    );
  }
}
