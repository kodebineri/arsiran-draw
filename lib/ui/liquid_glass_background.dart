import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';
import 'visual_effects.dart';

/// Ambient backdrop used by the Liquid Glass themes.
///
/// The design is intentionally restrained: a neutral base with one cool key
/// light, a muted secondary glow, and a subtle warm/cool falloff. Keeping large
/// areas quiet lets the drawing canvas and artwork remain the visual focus.
class LiquidGlassBackground extends StatelessWidget {
  const LiquidGlassBackground({
    super.key,
    required this.dark,
    this.child,
  });

  final bool dark;
  final Widget? child;

  List<(Alignment, Color, double, double)> _customOrbs(Color accent) {
    final hsl = HSLColor.fromColor(accent);
    final saturation = hsl.saturation.clamp(0.30, 0.72).toDouble();
    final lightness = dark
        ? hsl.lightness.clamp(0.56, 0.72).toDouble()
        : hsl.lightness.clamp(0.66, 0.82).toDouble();
    Color variant(double hueShift, double satScale, double lightShift) {
      return HSLColor.fromAHSL(
        1,
        (hsl.hue + hueShift) % 360,
        (saturation * satScale).clamp(0.18, 0.85).toDouble(),
        (lightness + lightShift).clamp(0.20, 0.90).toDouble(),
      ).toColor();
    }

    final primary = variant(0, 1.0, 0);
    final secondary = variant(34, 0.82, -0.04);
    final support = variant(-38, 0.72, 0.04);
    if (dark) {
      return [
        (Alignment.topLeft, primary, 0.20, 700.0),
        (Alignment.topRight, secondary, 0.12, 600.0),
        (Alignment.bottomRight, support, 0.06, 540.0),
      ];
    }
    return [
      (Alignment.topLeft, primary, 0.30, 720.0),
      (Alignment.topRight, secondary, 0.22, 640.0),
      (Alignment.bottomLeft, support, 0.10, 580.0),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final gpuEffects = ArsiranVisualEffects.enabled;
    final customAccent = ArsiranPalette.customAccent;
    final baseColors = customAccent == null
        ? (dark
              ? const [
                  Color(0xFF06070A),
                  Color(0xFF0A0C11),
                  Color(0xFF0D1017),
                  Color(0xFF080A10),
                ]
              : const [
                  Color(0xFFF6F5F2),
                  Color(0xFFF4F5F8),
                  Color(0xFFF7F4F0),
                  Color(0xFFF2F5F9),
                ])
        : () {
            final hsl = HSLColor.fromColor(customAccent);
            Color wash(double hueShift, double lightness) => HSLColor.fromAHSL(
              1,
              (hsl.hue + hueShift) % 360,
              dark ? 0.26 : 0.16,
              lightness,
            ).toColor();
            return [
              wash(0, dark ? 0.05 : 0.955),
              wash(28, dark ? 0.07 : 0.965),
              wash(-28, dark ? 0.06 : 0.96),
              wash(56, dark ? 0.065 : 0.97),
            ];
          }();
    final orbs = customAccent == null
        ? (dark
              ? const [
                  (Alignment.topLeft, Color(0xFF6E9FFF), 0.20, 720.0),
                  (Alignment.topRight, Color(0xFF9D8BE8), 0.12, 620.0),
                  (Alignment.bottomRight, Color(0xFFE0A46E), 0.06, 560.0),
                ]
              : const [
                  (Alignment.topLeft, Color(0xFFBFD9FF), 0.34, 760.0),
                  (Alignment.topRight, Color(0xFFFFD9C2), 0.28, 700.0),
                  (Alignment.bottomLeft, Color(0xFFE0D2FF), 0.12, 600.0),
                ])
        : _customOrbs(customAccent);
    final overlayColors = customAccent == null
        ? (dark
              ? const [
                  Color(0x10FFFFFF),
                  Color(0x00FFFFFF),
                  Color(0x2E030508),
                ]
              : const [
                  Color(0x4DFFFFFF),
                  Color(0x00FFFFFF),
                  Color(0x0F1B2230),
                ])
        : [
            dark ? const Color(0x10FFFFFF) : const Color(0x4DFFFFFF),
            const Color(0x00FFFFFF),
            Color.lerp(
              customAccent,
              dark ? Colors.black : Colors.white,
              dark ? 0.35 : 0.55,
            )!.withValues(alpha: dark ? 0.18 : 0.10),
          ];
    final backdrop = ClipRect(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: baseColors,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (gpuEffects)
              for (final (alignment, color, opacity, size) in orbs)
                IgnorePointer(
                  child: Align(
                    alignment: alignment,
                    child: SizedBox(
                      width: size,
                      height: size,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              color.withValues(alpha: opacity),
                              color.withValues(alpha: 0),
                            ],
                            stops: const [0.0, 1.0],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            if (gpuEffects)
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: overlayColors,
                  ),
                ),
              ),
            if (gpuEffects)
              IgnorePointer(
                child: CustomPaint(painter: _GlassGrainPainter(dark: dark)),
              ),
          ],
        ),
      ),
    );
    final wrapped = RepaintBoundary(child: backdrop);
    if (child == null) return wrapped;
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(child: backdrop),
          child!,
        ],
      ),
    );
  }
}

/// Very subtle deterministic grain keeps large frosted gradients from banding
/// and adds a tactile, physical-surface feel without an image asset.
class _GlassGrainPainter extends CustomPainter {
  const _GlassGrainPainter({required this.dark});

  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final paint = Paint()
      ..color = (dark ? Colors.white : const Color(0xFF1B2230)).withValues(
        alpha: dark ? 0.022 : 0.018,
      );
    const spacing = 17.0;
    var row = 0;
    for (var y = 0.0; y < size.height; y += spacing, row++) {
      var col = 0;
      for (var x = 0.0; x < size.width; x += spacing, col++) {
        final hash = (row * 37 + col * 17 + row * col * 7) % 11;
        if (hash > 4) continue;
        final dx = (hash - 2) * 0.55;
        final dy = ((hash * 3) % 5 - 2) * 0.45;
        canvas.drawRect(
          Rect.fromLTWH(x + dx, y + dy, 1.15, 1.15),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GlassGrainPainter oldDelegate) =>
      oldDelegate.dark != dark;
}
