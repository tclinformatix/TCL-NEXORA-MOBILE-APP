import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A ring filled to [fraction] (0–1) with whatever [child] says about it in the
/// middle. It sweeps to its value, and from one value to the next.
///
/// A null [fraction] is "nothing to measure": the empty track, not zero.
class AppRingGauge extends StatelessWidget {
  final double? fraction;
  final Color color;
  final Color? trackColor;
  final double size;
  final double strokeWidth;
  final Widget? child;
  final Duration duration;

  const AppRingGauge({
    super.key,
    required this.fraction,
    required this.color,
    this.trackColor,
    this.size = 112,
    this.strokeWidth = 10,
    this.child,
    this.duration = const Duration(milliseconds: 900),
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: (fraction ?? 0).clamp(0.0, 1.0).toDouble()),
      duration: duration,
      curve: Curves.easeInOutCubic,
      builder: (context, value, child) => CustomPaint(
        painter: _RingPainter(
          fraction: value,
          color: color,
          trackColor: trackColor ?? color.withAlpha(38),
          strokeWidth: strokeWidth,
        ),
        child: SizedBox.square(
          dimension: size,
          child: Padding(
            padding: EdgeInsets.all(strokeWidth + 4),
            child: Center(
              child: FittedBox(fit: BoxFit.scaleDown, child: child),
            ),
          ),
        ),
      ),
      child: child,
    );
  }
}

class _RingPainter extends CustomPainter {
  final double fraction;
  final Color color;
  final Color trackColor;
  final double strokeWidth;

  const _RingPainter({
    required this.fraction,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(strokeWidth / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = trackColor);
    if (fraction <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * fraction,
      false,
      paint..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction ||
      old.color != color ||
      old.trackColor != trackColor ||
      old.strokeWidth != strokeWidth;
}
