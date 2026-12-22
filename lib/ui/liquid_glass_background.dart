import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';
import 'visual_effects.dart';

/// Ambient aurora backdrop used by the Liquid Glass themes. Surfaces painted
/// with translucent palette colors float above this gradient like frosted
/// panes.
class LiquidGlassBackground extends StatelessWidget {
  const LiquidGlassBackground({
    super.key,
    required this.dark,
    this.child,
  });

  final bool dark;
  final Widget? child;

  List<(Alignment, Color, double, double)> _customOrbs(
    Color accent,
  ) {
    final hsl = HSLColor.fromColor(accent);
    final saturation = hsl.saturation.clamp(0.45, 0.92).toDouble();
    final lightness = dark
        ? hsl.lightness.clamp(0.52, 0.68).toDouble()
        : hsl.lightness.clamp(0.60, 0.78).toDouble();
    Color variant(double hueShift, double satScale, double lightShift) {
      return HSLColor.fromAHSL(
        1,
        (hsl.hue + hueShift) % 360,
        (saturation * satScale).clamp(0.20, 0.95).toDouble(),
        (lightness + lightShift).clamp(0.18, 0.90).toDouble(),
      ).toColor();
    }

    final primary = variant(0, 1.0, 0);
    final secondary = variant(32, 0.90, -0.04);
    final tertiary = variant(-34, 0.95, 0.02);
    final support = variant(68, 0.80, 0.06);
    if (dark) {
      return [
        (Alignment.topLeft, primary, 0.30, 540.0),
        (Alignment.topRight, secondary, 0.27, 500.0),
        (Alignment.bottomLeft, tertiary, 0.24, 540.0),
        (Alignment.bottomRight, support, 0.16, 470.0),
      ];
    }
    return [
      (Alignment.topLeft, primary, 0.52, 540.0),
      (Alignment.topRight, secondary, 0.46, 500.0),
      (Alignment.bottomLeft, tertiary, 0.44, 540.0),
      (Alignment.bottomRight, support, 0.38, 470.0),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final gpuEffects = ArsiranVisualEffects.enabled;
    final customAccent = ArsiranPalette.customAccent;
    final baseColors = customAccent == null
        ? (dark
              ? const [
                  Color(0xFF050814),
                  Color(0xFF0A1124),
                  Color(0xFF120F2C),
                  Color(0xFF071624),
                ]
              : const [
                  Color(0xFFDCEBFF),
                  Color(0xFFE8E0FF),
                  Color(0xFFDDF3FF),
                  Color(0xFFDDFBFF),
                ])
        : () {
            final hsl = HSLColor.fromColor(customAccent);
            Color wash(double hueShift, double lightness) => HSLColor.fromAHSL(
              1,
              (hsl.hue + hueShift) % 360,
              dark ? 0.50 : 0.42,
              lightness,
            ).toColor();
            return [
              wash(0, dark ? 0.06 : 0.93),
              wash(34, dark ? 0.09 : 0.94),
              wash(-34, dark ? 0.07 : 0.94),
              wash(68, dark ? 0.08 : 0.95),
            ];
          }();
    final orbs = customAccent == null
        ? (dark
              ? const [
                  (
                    Alignment.topLeft,
                    Color(0xFF2BC7FF),
                    0.28,
                    480.0,
                  ),
                  (
                    Alignment.topRight,
                    Color(0xFF8B6CFF),
                    0.25,
                    430.0,
                  ),
                  (
                    Alignment.bottomLeft,
                    Color(0xFF2D6BFF),
                    0.22,
                    470.0,
                  ),
                  (
                    Alignment.bottomRight,
                    Color(0xFF38F2D0),
                    0.14,
                    380.0,
                  ),
                ]
              : const [
                  (
                    Alignment.topLeft,
                    Color(0xFF2EB9FF),
                    0.52,
                    540.0,
                  ),
                  (
                    Alignment.topRight,
                    Color(0xFF9D7BFF),
                    0.46,
                    500.0,
                  ),
                  (
                    Alignment.bottomLeft,
                    Color(0xFF4D93FF),
                    0.44,
                    540.0,
                  ),
                  (
                    Alignment.bottomRight,
                    Color(0xFF35E4CE),
                    0.38,
                    470.0,
                  ),
                ])
        : _customOrbs(customAccent);
    final overlayColors = customAccent == null
        ? (dark
              ? const [
                  Color(0x14FFFFFF),
                  Color(0x00FFFFFF),
                  Color(0x0A7C5CFF),
                ]
              : const [
                  Color(0x66FFFFFF),
                  Color(0x00FFFFFF),
                  Color(0x1A9BC8FF),
                ])
        : [
            dark ? const Color(0x14FFFFFF) : const Color(0x66FFFFFF),
            const Color(0x00FFFFFF),
            Color.lerp(
              customAccent,
              Colors.white,
              dark ? 0.25 : 0.35,
            )!.withValues(alpha: dark ? 0.10 : 0.16),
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
                Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: FractionallySizedBox(
                      widthFactor: 1,
                      heightFactor: 1,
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
                              ),
                            ),
                          ),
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
          ],
        ),
      ),
    );
    if (child == null) return backdrop;
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(child: backdrop),
        child!,
      ],
    );
  }
}
