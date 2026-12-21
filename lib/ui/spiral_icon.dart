import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Compact spiral glyph matching the Spiral tool (Lucide has no spiral icon).
class SpiralIcon extends StatelessWidget {
  const SpiralIcon({
    super.key,
    this.size = 20,
    this.color = const Color(0xFFCBD5E1),
    this.strokeWidth,
  });

  final double size;
  final Color color;
  final double? strokeWidth;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SpiralIconPainter(
          color: color,
          strokeWidth: strokeWidth ?? math.max(1.5, size * 0.085),
        ),
      ),
    );
  }
}

class _SpiralIconPainter extends CustomPainter {
  const _SpiralIconPainter({required this.color, required this.strokeWidth});

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final maxRadius = math.min(size.width, size.height) * 0.41;
    const turns = 2.35;
    const steps = 96;
    const startAngle = -math.pi / 2;
    final path = Path();
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final radius = maxRadius * t;
      final angle = startAngle + t * turns * math.pi * 2;
      final point = Offset(
        center.dx + math.cos(angle) * radius,
        center.dy + math.sin(angle) * radius,
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _SpiralIconPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}
