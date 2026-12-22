import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';
import 'visual_effects.dart';

/// Translucent frosted panel used by the Liquid Glass themes. In standard
/// themes it behaves like a regular decorated container; in Liquid Glass it
/// blurs the aurora backdrop and adds a diagonal glass sheen and bright edge.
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

  /// Glass edges catch light on the top-left and pick up a cool tint on the
  /// bottom-right; this is what reads as a glass pane rather than a flat card.
  LinearGradient _glassGradient(Color fill, {required bool dark}) {
    final opaque = fill.withValues(alpha: 1);
    final a = ((fill.toARGB32() >> 24) & 0xFF) / 255.0;
    final customAccent = ArsiranPalette.hasCustomAccent
        ? ArsiranPalette.accentForTheme(dark: dark, liquid: true)
        : null;
    if (dark) {
      final topTint = customAccent == null
          ? const Color(0xFFC9EEFF)
          : Color.lerp(customAccent, Colors.white, 0.42)!;
      final bottomTint = customAccent ?? const Color(0xFF3B82F6);
      final top = Color.lerp(opaque, topTint, 0.18)!
          .withValues(alpha: (a + 0.05).clamp(0.0, 0.95).toDouble());
      final bottom = Color.lerp(opaque, bottomTint, 0.12)!
          .withValues(alpha: (a + 0.03).clamp(0.0, 1.0).toDouble());
      return LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0, 0.48, 1],
        colors: [top, fill, bottom],
      );
    }
    final bottomTint = customAccent ?? const Color(0xFF4FB7FF);
    final top = Color.lerp(opaque, Colors.white, 0.55)!
        .withValues(alpha: (a + 0.12).clamp(0.0, 0.92).toDouble());
    final bottom = Color.lerp(opaque, bottomTint, 0.24)!
        .withValues(alpha: (a - 0.08).clamp(0.0, 1.0).toDouble());
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      stops: const [0, 0.46, 1],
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
    final fill = liquid && !gpuEffects
        ? rawFill.withValues(
            alpha: (fillAlpha + 0.18).clamp(0.0, 0.96).toDouble(),
          )
        : rawFill;
    final radius = borderRadius;
    final content = padding == null
        ? child
        : Padding(padding: padding!, child: child);
    final effectiveBorder =
        border ??
        Border.all(
          color: liquid
              ? (dark
                    ? const Color(0x4DC4ECFF)
                    : const Color(0x99FFFFFF))
              : ArsiranPalette.border,
        );

    Widget body = DecoratedBox(
      decoration: liquid
          ? (gpuEffects
                ? BoxDecoration(
                    gradient: _glassGradient(fill, dark: dark),
                    borderRadius: radius,
                    border: effectiveBorder,
                  )
                : BoxDecoration(
                    color: fill,
                    borderRadius: radius,
                    border: effectiveBorder,
                  ))
          : BoxDecoration(
              color: fill,
              borderRadius: radius,
              border: effectiveBorder,
            ),
      child: content,
    );

    if (liquid) {
      body = ClipRRect(
        borderRadius: radius,
        child: AdaptiveBackdropFilter(
          blurSigma: blurSigma,
          child: body,
        ),
      );
    } else if (radius != BorderRadius.zero) {
      body = ClipRRect(borderRadius: radius, child: body);
    }

    return Container(
      width: width,
      height: height,
      constraints: constraints,
      margin: margin,
      alignment: alignment,
      decoration: boxShadow == null || !gpuEffects
          ? null
          : BoxDecoration(borderRadius: radius, boxShadow: boxShadow),
      child: body,
    );
  }
}
