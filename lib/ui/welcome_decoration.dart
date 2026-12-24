import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';

/// Minimal vector-editor decoration for the welcome screen: a few faint
/// Bezier curves with anchor-node handles in two corners plus a fading dot
/// matrix. It sits behind all content, ignores pointers/semantics, and follows
/// the active palette/accent without competing with the template cards.
class WelcomeBackdropDecoration extends StatelessWidget {
  const WelcomeBackdropDecoration({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: IgnorePointer(
        child: CustomPaint(
          painter: _WelcomeBackdropPainter(
            accent: ArsiranPalette.accent,
            accentSoft: ArsiranPalette.accentSoft,
            dark: ArsiranPalette.isDark,
            liquid: ArsiranPalette.isLiquid,
          ),
        ),
      ),
    );
  }
}

class _WelcomeBackdropPainter extends CustomPainter {
  const _WelcomeBackdropPainter({
    required this.accent,
    required this.accentSoft,
    required this.dark,
    required this.liquid,
  });

  final Color accent;
  final Color accentSoft;
  final bool dark;
  final bool liquid;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    // Solid themes get a very soft accent wash in the top-right corner.
    // Liquid themes already sit on the aurora backdrop, so skip the wash there.
    if (!liquid) {
      final hazeCenter = Offset(w * 0.88, h * 0.08);
      final hazeRadius = math.max(w, h) * 0.32;
      final haze = Paint()
        ..shader = RadialGradient(
          colors: [
            accent.withValues(alpha: dark ? 0.10 : 0.06),
            accent.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: hazeCenter, radius: hazeRadius));
      canvas.drawCircle(hazeCenter, hazeRadius, haze);
    }

    final base = liquid ? (dark ? 0.10 : 0.09) : (dark ? 0.12 : 0.10);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.4
      ..color = accent.withValues(alpha: base);
    final softStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.1
      ..color = accentSoft.withValues(alpha: base * 0.62);

    // Top-right sweeping curves.
    final topA = (
      Offset(w * 0.60, -24),
      Offset(w * 0.74, h * 0.03),
      Offset(w * 0.86, h * 0.14),
      Offset(w + 24, h * 0.17),
    );
    final topB = (
      Offset(w * 0.70, -24),
      Offset(w * 0.81, h * 0.06),
      Offset(w * 0.94, h * 0.17),
      Offset(w + 24, h * 0.27),
    );
    canvas.drawPath(_curve(topA), stroke);
    canvas.drawPath(_curve(topB), softStroke);

    // Bottom-left sweeping curves.
    final bottomA = (
      Offset(-24, h * 0.72),
      Offset(w * 0.06, h * 0.75),
      Offset(w * 0.12, h * 0.87),
      Offset(w * 0.22, h + 24),
    );
    final bottomB = (
      Offset(-24, h * 0.84),
      Offset(w * 0.03, h * 0.87),
      Offset(w * 0.07, h * 0.94),
      Offset(w * 0.12, h + 24),
    );
    canvas.drawPath(_curve(bottomA), stroke);
    canvas.drawPath(_curve(bottomB), softStroke);

    // Two vector anchor nodes with lightweight tangent handles.
    _drawNode(canvas, topA, 0.42, base, dark);
    _drawNode(canvas, bottomA, 0.58, base, dark);

    // Faint dot matrix that fades away from the bottom-right corner.
    final dotPaint = Paint();
    const spacing = 26.0;
    const cols = 8;
    const rows = 6;
    for (var col = 0; col < cols; col++) {
      for (var row = 0; row < rows; row++) {
        final x = w - 24 - col * spacing;
        final y = h - 24 - row * spacing;
        if (x < 0 || y < 0) continue;
        final distance = (col / (cols - 1)) * 0.55 + (row / (rows - 1)) * 0.45;
        final strength = (1 - distance).clamp(0.0, 1.0);
        dotPaint.color = accent.withValues(alpha: base * 0.9 * strength);
        canvas.drawCircle(Offset(x, y), 1.15, dotPaint);
      }
    }
  }

  Path _curve((Offset, Offset, Offset, Offset) cubic) {
    final (p0, p1, p2, p3) = cubic;
    return Path()
      ..moveTo(p0.dx, p0.dy)
      ..cubicTo(p1.dx, p1.dy, p2.dx, p2.dy, p3.dx, p3.dy);
  }

  void _drawNode(
    Canvas canvas,
    (Offset, Offset, Offset, Offset) cubic,
    double t,
    double baseAlpha,
    bool isDark,
  ) {
    final (p0, p1, p2, p3) = cubic;
    final point = _cubicPoint(p0, p1, p2, p3, t);
    final tangent = _cubicTangent(p0, p1, p2, p3, t);
    if (tangent.distanceSquared <= 0.0001) return;
    final direction = tangent / tangent.distance;
    final handleLength = 19.0;
    final handleStart = point - direction * handleLength;
    final handleEnd = point + direction * handleLength;

    final handlePaint = Paint()
      ..color = accent.withValues(alpha: baseAlpha * 0.9)
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(handleStart, handleEnd, handlePaint);

    final handleDot = Paint()
      ..color = accentSoft.withValues(alpha: baseAlpha * 1.35);
    canvas.drawCircle(handleStart, 2.0, handleDot);
    canvas.drawCircle(handleEnd, 2.0, handleDot);

    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = accent.withValues(alpha: baseAlpha * 1.6);
    canvas.drawCircle(point, 5.0, ring);
    final center = Paint()
      ..color = accentSoft.withValues(alpha: baseAlpha * 1.5);
    canvas.drawCircle(point, 1.9, center);

    // A tiny contrasting core keeps the node readable on both themes.
    final core = Paint()
      ..color = (isDark ? ArsiranPalette.white : ArsiranPalette.primaryText)
          .withValues(alpha: baseAlpha * 0.8);
    canvas.drawCircle(point, 0.9, core);
  }

  Offset _cubicPoint(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
    final u = 1 - t;
    final a = u * u * u;
    final b = 3 * u * u * t;
    final c = 3 * u * t * t;
    final d = t * t * t;
    return Offset(
      a * p0.dx + b * p1.dx + c * p2.dx + d * p3.dx,
      a * p0.dy + b * p1.dy + c * p2.dy + d * p3.dy,
    );
  }

  Offset _cubicTangent(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
    final u = 1 - t;
    final a = 3 * u * u;
    final b = 6 * u * t;
    final c = 3 * t * t;
    return Offset(
      a * (p1.dx - p0.dx) + b * (p2.dx - p1.dx) + c * (p3.dx - p2.dx),
      a * (p1.dy - p0.dy) + b * (p2.dy - p1.dy) + c * (p3.dy - p2.dy),
    );
  }

  @override
  bool shouldRepaint(covariant _WelcomeBackdropPainter oldDelegate) =>
      oldDelegate.accent.toARGB32() != accent.toARGB32() ||
      oldDelegate.accentSoft.toARGB32() != accentSoft.toARGB32() ||
      oldDelegate.dark != dark ||
      oldDelegate.liquid != liquid;
}
