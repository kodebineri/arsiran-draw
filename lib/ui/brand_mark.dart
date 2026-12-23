import 'package:material_ui/material_ui.dart';

/// Transparent ribbon-and-pen-nib logo used in the editor, welcome header and
/// Pro upgrade sheet. Uses the colorful variant in light mode and the original
/// white-accented mark in dark mode.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 32});

  /// Logo height in logical pixels; width follows the artwork aspect ratio.
  final double size;

  static const double _aspectRatio = 512 / 458;

  @override
  Widget build(BuildContext context) {
    final lightMode = Theme.of(context).brightness == Brightness.light;
    return SizedBox(
      width: size * _aspectRatio,
      height: size,
      child: Image.asset(
        lightMode
            ? 'assets/branding/header_logo_light.png'
            : 'assets/branding/header_logo.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'Arsiran Draw logo',
      ),
    );
  }
}
