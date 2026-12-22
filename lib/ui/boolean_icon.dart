import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'app_palette.dart';

import '../models/vector.dart';

class BooleanIcon extends StatelessWidget {
  const BooleanIcon({
    super.key,
    required this.op,
    this.size = 16,
    this.color,
  });

  final BooleanOpType op;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _BooleanIconPainter(
        op: op,
        color: color ?? ArsiranPalette.accentSoft,
      ),
    );
  }
}

class _BooleanIconPainter extends CustomPainter {
  _BooleanIconPainter({required this.op, required this.color});

  final BooleanOpType op;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 20;
    canvas.save();
    canvas.scale(scale);

    final r1 = RRect.fromRectAndRadius(
      const Rect.fromLTWH(3, 3, 10, 10),
      const Radius.circular(2),
    );
    final r2 = RRect.fromRectAndRadius(
      const Rect.fromLTWH(7, 7, 10, 10),
      const Radius.circular(2),
    );
    final p1 = Path()..addRRect(r1);
    final p2 = Path()..addRRect(r2);

    if (op == BooleanOpType.union) {
      final union = Path.combine(PathOperation.union, p1, p2);
      canvas.drawPath(
        union,
        Paint()..color = color.withValues(alpha: 0.28),
      );
      canvas.drawPath(
        union,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
    } else if (op == BooleanOpType.subtract) {
      final diff = Path.combine(PathOperation.difference, p1, p2);
      canvas.drawPath(
        diff,
        Paint()..color = color.withValues(alpha: 0.32),
      );
      canvas.drawPath(
        diff,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
      _drawDashedRRect(
        canvas,
        r2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = color,
      );
    } else if (op == BooleanOpType.intersect) {
      final outline = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = color.withValues(alpha: 0.55);
      canvas.drawRRect(r1, outline);
      canvas.drawRRect(r2, outline);
      final overlap = RRect.fromRectAndRadius(
        const Rect.fromLTWH(7, 7, 6, 6),
        const Radius.circular(1),
      );
      canvas.drawRRect(
        overlap,
        Paint()..color = color.withValues(alpha: 0.5),
      );
      canvas.drawRRect(
        overlap,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = color,
      );
    } else {
      final xor = Path.combine(PathOperation.xor, p1, p2);
      canvas.drawPath(
        xor,
        Paint()..color = color.withValues(alpha: 0.32),
      );
      canvas.drawPath(
        xor,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
    }
    canvas.restore();
  }

  void _drawDashedRRect(Canvas canvas, RRect rrect, Paint paint) {
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      const dash = 2.2;
      const gap = 1.8;
      while (distance < metric.length) {
        final next = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BooleanIconPainter oldDelegate) =>
      oldDelegate.op != op || oldDelegate.color != color;
}
