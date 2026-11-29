import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Fades + slides a child in the first time it appears. Give list items an
/// [index] for a gentle stagger (capped so long lists never feel slow).
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final int index;
  final double dy;
  const FadeSlideIn({super.key, required this.child, this.index = 0, this.dy = 14});

  @override
  Widget build(BuildContext context) {
    final ms = 280 + math.min(index, 8) * 45;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: ms),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, dy * (1 - t)), child: child),
      ),
    );
  }
}

/// Progress bar that animates to its new value.
class AnimatedProgressBar extends StatelessWidget {
  final double value; // 0..1
  final double height;
  final Color? color;
  final Color? background;
  const AnimatedProgressBar({
    super.key,
    required this.value,
    this.height = 8,
    this.color,
    this.background,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0.0, 1.0).toDouble()),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: LinearProgressIndicator(
          value: v,
          minHeight: height,
          color: color,
          backgroundColor:
              background ?? Theme.of(context).colorScheme.surfaceContainerHighest,
        ),
      ),
    );
  }
}

/// Number that counts up/down to its value, e.g. "72%".
class AnimatedNumberText extends StatelessWidget {
  final double value;
  final String suffix;
  final int decimals;
  final TextStyle? style;
  const AnimatedNumberText({
    super.key,
    required this.value,
    this.suffix = '',
    this.decimals = 0,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) =>
          Text('${v.toStringAsFixed(decimals)}$suffix', style: style),
    );
  }
}
