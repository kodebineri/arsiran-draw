import 'package:material_ui/material_ui.dart';

import '../core/brush_presets.dart';

/// Free-build fallback brush preview: a simple sample stroke in the brush
/// color. Pro preset previews are rendered by the private overlay.
void paintProBrushPreview(
  Canvas canvas,
  Rect rect,
  ProBrushPreset preset,
  Color color, {
  double baseStrokeWidth = 4.4,
}) {
  if (rect.width <= 0 || rect.height <= 0) return;
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = (baseStrokeWidth * 0.75).clamp(1.0, 12.0)
    ..strokeCap = StrokeCap.round;
  final path = Path()
    ..moveTo(rect.left + rect.width * 0.08, rect.center.dy)
    ..cubicTo(
      rect.left + rect.width * 0.32,
      rect.top + rect.height * 0.18,
      rect.left + rect.width * 0.64,
      rect.bottom - rect.height * 0.18,
      rect.right - rect.width * 0.08,
      rect.center.dy,
    );
  canvas.drawPath(path, paint);
}

class ProBrushPreview extends StatelessWidget {
  const ProBrushPreview({
    super.key,
    required this.preset,
    required this.color,
    this.baseStrokeWidth = 4.4,
  });

  final ProBrushPreset preset;
  final Color color;
  final double baseStrokeWidth;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _FallbackBrushPreviewPainter(
        preset: preset,
        color: color,
        baseStrokeWidth: baseStrokeWidth,
      ),
    );
  }
}

class _FallbackBrushPreviewPainter extends CustomPainter {
  const _FallbackBrushPreviewPainter({
    required this.preset,
    required this.color,
    required this.baseStrokeWidth,
  });

  final ProBrushPreset preset;
  final Color color;
  final double baseStrokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    paintProBrushPreview(
      canvas,
      Offset.zero & size,
      preset,
      color,
      baseStrokeWidth: baseStrokeWidth,
    );
  }

  @override
  bool shouldRepaint(covariant _FallbackBrushPreviewPainter oldDelegate) =>
      oldDelegate.preset.id != preset.id ||
      oldDelegate.color.toARGB32() != color.toARGB32() ||
      oldDelegate.baseStrokeWidth != baseStrokeWidth;
}
