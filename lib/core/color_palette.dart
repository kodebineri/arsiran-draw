import 'package:material_ui/material_ui.dart';

import 'renderer.dart' show parseColor;

enum PalettePreset {
  analogous,
  complementary,
  splitComplementary,
  triad,
  square,
  compound,
  shades,
  monochromatic,
  custom,
}

extension PalettePresetInfo on PalettePreset {
  String get label {
    switch (this) {
      case PalettePreset.analogous:
        return 'analogous';
      case PalettePreset.complementary:
        return 'complementary';
      case PalettePreset.splitComplementary:
        return 'split complementary';
      case PalettePreset.triad:
        return 'triad';
      case PalettePreset.square:
        return 'square';
      case PalettePreset.compound:
        return 'compound';
      case PalettePreset.shades:
        return 'shades';
      case PalettePreset.monochromatic:
        return 'monochromatic';
      case PalettePreset.custom:
        return 'custom';
    }
  }

  String get description {
    switch (this) {
      case PalettePreset.analogous:
        return 'Neighboring hues around the base color';
      case PalettePreset.complementary:
        return 'Base color with its opposite hue';
      case PalettePreset.splitComplementary:
        return 'Base hue with two hues opposite it';
      case PalettePreset.triad:
        return 'Three evenly spaced hues';
      case PalettePreset.square:
        return 'Four evenly spaced hues';
      case PalettePreset.compound:
        return 'Base hue with adjacent and opposite accents';
      case PalettePreset.shades:
        return 'Progressively darker shades of the base color';
      case PalettePreset.monochromatic:
        return 'Tints, tones, and shades of one hue';
      case PalettePreset.custom:
        return 'Your own hand-picked colors';
    }
  }
}

String hexFromColor(Color color) {
  final rgb = color.toARGB32() & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

String _normalizeHex(String value) => hexFromColor(parseColor(value));

List<String> _dedupeColors(Iterable<String> colors) {
  final seen = <String>{};
  final result = <String>[];
  for (final color in colors) {
    final normalized = _normalizeHex(color);
    if (seen.add(normalized)) result.add(normalized);
  }
  return result;
}

/// Generates a color palette from [baseHex] using the requested harmony preset.
/// Custom palettes return the supplied [customColors] in order, falling back to
/// the base color when no custom colors have been added yet.
List<String> generateColorPalette(
  String baseHex,
  PalettePreset preset, {
  List<String> customColors = const [],
}) {
  final base = _normalizeHex(baseHex);
  if (preset == PalettePreset.custom) {
    final custom = _dedupeColors(customColors);
    return custom.isEmpty ? [base] : custom;
  }

  final hsv = HSVColor.fromColor(parseColor(base));
  final hue = hsv.hue;
  final saturation = hsv.saturation;
  final value = hsv.value;

  String fromHsv(double hueDelta, {double? s, double? v}) {
    final nextHue = ((hue + hueDelta) % 360 + 360) % 360;
    final nextS = (s ?? saturation).clamp(0.0, 1.0).toDouble();
    final nextV = (v ?? value).clamp(0.0, 1.0).toDouble();
    return hexFromColor(HSVColor.fromAHSV(1, nextHue, nextS, nextV).toColor());
  }

  final colors = <String>[];
  switch (preset) {
    case PalettePreset.analogous:
      colors.addAll([
        fromHsv(-60),
        fromHsv(-30),
        fromHsv(0),
        fromHsv(30),
        fromHsv(60),
      ]);
      break;
    case PalettePreset.complementary:
      colors.addAll([fromHsv(0), fromHsv(180)]);
      break;
    case PalettePreset.splitComplementary:
      colors.addAll([fromHsv(0), fromHsv(150), fromHsv(210)]);
      break;
    case PalettePreset.triad:
      colors.addAll([fromHsv(0), fromHsv(120), fromHsv(240)]);
      break;
    case PalettePreset.square:
      colors.addAll([fromHsv(0), fromHsv(90), fromHsv(180), fromHsv(270)]);
      break;
    case PalettePreset.compound:
      colors.addAll([
        fromHsv(0),
        fromHsv(30),
        fromHsv(180),
        fromHsv(210),
      ]);
      break;
    case PalettePreset.shades:
      for (final factor in const [0.3, 0.45, 0.6, 0.8, 1.0]) {
        colors.add(fromHsv(0, v: value * factor));
      }
      break;
    case PalettePreset.monochromatic:
      colors.addAll([
        fromHsv(0, s: saturation * 0.45, v: value + (1 - value) * 0.6),
        fromHsv(0, s: saturation * 0.75, v: value + (1 - value) * 0.25),
        fromHsv(0),
        fromHsv(0, s: saturation, v: value * 0.75),
        fromHsv(0, s: saturation, v: value * 0.5),
      ]);
      break;
    case PalettePreset.custom:
      break;
  }
  final result = _dedupeColors(colors);
  return result.isEmpty ? [base] : result;
}
