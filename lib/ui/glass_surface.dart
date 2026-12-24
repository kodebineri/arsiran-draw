import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';
import 'visual_effects.dart';

/// Translucent frosted panel used by the Liquid Glass themes.
///
/// In standard themes it behaves like a regular decorated container. In Liquid
/// Glass it blurs the ambient backdrop, uses a low-opacity neutral tint, a
/// restrained top sheen, a gradient rim light, and layered elevation shadows.
/// Set [matte] for nested cards/list surfaces that should stay quiet instead of
/// stacking blur-on-blur.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.color,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
    this.border,
    this.boxShadow,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.constraints,
    this.alignment,
    this.blurSigma = 18,
    this.matte = false,
  });

  final Widget child;
  final Color? color;
  final BorderRadius borderRadius;
  final BoxBorder? border;
  final List<BoxShadow>? boxShadow;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final BoxConstraints? constraints;
  final AlignmentGeometry? alignment;
  final double blurSigma;

  /// Disables frosted backdrop blur for nested cards and dense list surfaces.
  final bool matte;

  /// Keeps the panel tint roughly constant while adding a very subtle vertical
  /// light falloff. Unlike a full-surface white wash, this doesn't turn the
  /// glass milky or hide the blurred backdrop.
  LinearGradient _glassGradient(Color fill, {required bool dark}) {
    final a = ((fill.toARGB32() >> 24) & 0xFF) / 255.0;
    final base = fill.withValues(alpha: 1);
    final topTint = dark ? const Color(0xFFDCE9FF) : const Color(0xFFFFFFFF);
    final bottomTint = dark
        ? const Color(0xFF02040A)
        : const Color(0xFFDDE2EA);
    final top = Color.lerp(base, topTint, dark ? 0.085 : 0.28)!
        .withValues(alpha: a);
    final bottom = Color.lerp(base, bottomTint, dark ? 0.13 : 0.08)!
        .withValues(alpha: a);
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      stops: const [0, 0.5, 1],
      colors: [top, fill, bottom],
    );
  }

  @override
  Widget build(BuildContext context) {
    final liquid = ArsiranPalette.isLiquid;
    final dark = ArsiranPalette.isDark;
    final gpuEffects = ArsiranVisualEffects.enabled;
    final rawFill = color ?? ArsiranPalette.panel;
    final fillAlpha = ((rawFill.toARGB32() >> 24) & 0xFF) / 255.0;
    final frosted = liquid && !matte;
    Color fill;
    if (frosted && !gpuEffects) {
      // Without backdrop blur, keep the same tint slightly more opaque for
      // text legibility.
      fill = rawFill.withValues(
        alpha: (fillAlpha + 0.18).clamp(0.0, 0.94).toDouble(),
      );
    } else if (liquid && matte) {
      // Matte nested surfaces should read as quiet solid cards over the glass.
      fill = rawFill.withValues(
        alpha: (fillAlpha + 0.20).clamp(0.0, 0.92).toDouble(),
      );
    } else {
      fill = rawFill;
    }

    final radius = borderRadius;
    final defaultBorder = liquid
        ? (matte
              ? Border.all(
                  color: dark
                      ? const Color(0x14FFFFFF)
                      : const Color(0x141B2230),
                )
              : Border.all(color: Colors.transparent))
        : Border.all(color: ArsiranPalette.border);
    final effectiveBorder = border ?? defaultBorder;
    final effectiveBlur = frosted
        ? (blurSigma < 26 ? blurSigma + 12 : blurSigma).toDouble()
        : 0.0;

    final content = padding == null
        ? child
        : Padding(padding: padding!, child: child);

    Widget body = DecoratedBox(
      decoration: frosted && gpuEffects
          ? BoxDecoration(
              gradient: _glassGradient(fill, dark: dark),
              borderRadius: radius,
              border: effectiveBorder,
            )
          : BoxDecoration(
              color: fill,
              borderRadius: radius,
              border: effectiveBorder,
            ),
      child: content,
    );

    if (frosted) {
      body = AdaptiveBackdropFilter(
        blurSigma: effectiveBlur,
        child: body,
      );
      if (gpuEffects && border == null) {
        body = CustomPaint(
          foregroundPainter: _GlassRimPainter(
            borderRadius: radius,
            dark: dark,
          ),
          child: body,
        );
      }
    }
    if (radius != BorderRadius.zero || frosted) {
      // BackdropFilter must always be clipped to its panel bounds; without a
      // clip even radius-zero chrome (header, tool rail, panel) can blur the
      // whole backdrop layer.
      body = ClipRRect(borderRadius: radius, child: body);
    }

    final shadows = boxShadow ??
        (frosted && gpuEffects && radius != BorderRadius.zero
            ? [
                BoxShadow(
                  color: dark
                      ? const Color(0x66000000)
                      : const Color(0x1A1B2230),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: dark
                      ? const Color(0x38000000)
                      : const Color(0x0F1B2230),
                  blurRadius: 3,
                  offset: const Offset(0, 1),
                ),
              ]
            : null);

    return Container(
      width: width,
      height: height,
      constraints: constraints,
      margin: margin,
      alignment: alignment,
      decoration: shadows == null || !gpuEffects
          ? null
          : BoxDecoration(borderRadius: radius, boxShadow: shadows),
      child: body,
    );
  }
}

class _GlassRimPainter extends CustomPainter {
  const _GlassRimPainter({
    required this.borderRadius,
    required this.dark,
  });

  final BorderRadius borderRadius;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 1.2 || size.height <= 1.2) return;
    final rect = Offset.zero & size;
    final rrect = borderRadius.toRRect(rect.deflate(0.6));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0, 0.35, 0.68, 1],
        colors: dark
            ? const [
                Color(0x4DFFFFFF),
                Color(0x1AFFFFFF),
                Color(0x14000000),
                Color(0x40000000),
              ]
            : const [
                Color(0xAAFFFFFF),
                Color(0x40FFFFFF),
                Color(0x141B2230),
                Color(0x331B2230),
              ],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _GlassRimPainter oldDelegate) =>
      oldDelegate.dark != dark || oldDelegate.borderRadius != borderRadius;
}
