import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/brush_engine.dart';
import '../core/brush_presets.dart';
import '../core/renderer.dart' show paintVectorObject;
import '../models/vector.dart';

String _hexColor(Color color) {
  final rgb = color.toARGB32() & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

List<Point> _samplePoints() {
  return [
    for (var i = 0; i <= 22; i++)
      () {
        final t = i / 22;
        return Point(
          8 + 124 * t,
          17 - 6.0 * math.sin(t * math.pi) + 1.8 * math.sin(t * math.pi * 2),
        );
      }(),
  ];
}

List<double> _samplePressures() {
  return [
    for (var i = 0; i <= 22; i++)
      (() {
        final t = i / 22;
        final arc = math.sin(t * math.pi).clamp(0.0, 1.0);
        return 0.2 + 0.72 * math.pow(arc, 0.72).toDouble();
      })(),
  ];
}

List<double> _sampleSpeeds() {
  return [
    for (var i = 0; i <= 22; i++)
      (() {
        final t = i / 22;
        final arc = math.sin(t * math.pi).clamp(0.0, 1.0);
        // Quick entry and exit, slower through the belly of the stroke.
        return 0.15 + 0.65 * math.pow(arc, 1.3).toDouble();
      })(),
  ];
}

/// Paints an actual sample stroke built by the Pro brush engine, so the
/// picker card shows the real mark instead of a generic icon.
void paintProBrushPreview(
  Canvas canvas,
  Rect rect,
  ProBrushPreset preset,
  Color color, {
  double baseStrokeWidth = 4.4,
}) {
  if (rect.width <= 0 || rect.height <= 0) return;
  final style = ObjectStyle(
    fillEnabled: false,
    strokeEnabled: true,
    strokeColor: _hexColor(color),
    strokeWidth: baseStrokeWidth,
    strokeOpacity: 0.94,
    strokeCap: StrokeCapType.round,
    strokeJoin: StrokeJoinType.round,
  );
  final objects = buildProBrushStroke(
    points: _samplePoints(),
    brush: preset,
    smoothing: 4,
    style: style,
    layerId: 'preview',
    pressures: _samplePressures(),
    speeds: _sampleSpeeds(),
  );
  if (objects.isEmpty) return;

  const designWidth = 140.0;
  const designHeight = 34.0;
  final scale = math.min(rect.width / designWidth, rect.height / designHeight);
  final offsetX = rect.left + (rect.width - designWidth * scale) / 2;
  final offsetY = rect.top + (rect.height - designHeight * scale) / 2;
  canvas.save();
  canvas.clipRect(rect);
  canvas.translate(offsetX, offsetY);
  canvas.scale(scale);
  for (final obj in objects) {
    paintVectorObject(canvas, obj, drawEffects: false);
  }
  canvas.restore();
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
      painter: _ProBrushPreviewPainter(
        preset: preset,
        color: color,
        baseStrokeWidth: baseStrokeWidth,
      ),
    );
  }
}

class _ProBrushPreviewPainter extends CustomPainter {
  const _ProBrushPreviewPainter({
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
  bool shouldRepaint(covariant _ProBrushPreviewPainter oldDelegate) =>
      oldDelegate.preset.id != preset.id ||
      oldDelegate.color.toARGB32() != color.toARGB32() ||
      oldDelegate.baseStrokeWidth != baseStrokeWidth;
}
