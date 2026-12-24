import 'dart:math' as math;

import '../models/vector.dart';

const double defaultDpi = 300;
const double dpPerInch = 160;
const double minArtboardPixels = 120;
const double maxArtboardPixels = 65536;

String formatArtboardLimitValue(
  double pixels,
  LengthUnit unit, {
  double dpi = defaultDpi,
}) {
  final value = unitFromPx(pixels, unit, dpi: dpi);
  return '${formatDimensionValue(value)} ${unit.label}';
}

String artboardSizeLimitSummary({
  LengthUnit unit = LengthUnit.px,
  double dpi = defaultDpi,
  double maxPixels = maxArtboardPixels,
  String? freeLimitNote,
}) {
  final safeDpi = sanitizeDpi(dpi);
  final minValue = formatArtboardLimitValue(
    minArtboardPixels,
    unit,
    dpi: safeDpi,
  );
  final maxValue = formatArtboardLimitValue(
    maxPixels,
    unit,
    dpi: safeDpi,
  );
  final note = freeLimitNote == null || freeLimitNote.trim().isEmpty
      ? ''
      : ' ${freeLimitNote.trim()}';
  return 'Supported canvas size: ${minArtboardPixels.round()}–${maxPixels.round()} px per side. '
      'At ${safeDpi.round()} DPI that is $minValue to $maxValue per side.$note';
}

extension LengthUnitInfo on LengthUnit {
  String get label {
    switch (this) {
      case LengthUnit.px:
        return 'px';
      case LengthUnit.dp:
        return 'dp';
      case LengthUnit.cm:
        return 'cm';
      case LengthUnit.mm:
        return 'mm';
      case LengthUnit.inch:
        return 'in';
    }
  }

  String get displayName {
    switch (this) {
      case LengthUnit.px:
        return 'Pixels';
      case LengthUnit.dp:
        return 'Density-independent Pixels';
      case LengthUnit.cm:
        return 'Centimeters';
      case LengthUnit.mm:
        return 'Millimeters';
      case LengthUnit.inch:
        return 'Inches';
    }
  }
}

extension RotationUnitInfo on RotationUnit {
  String get label {
    switch (this) {
      case RotationUnit.deg:
        return 'deg';
      case RotationUnit.rad:
        return 'rad';
    }
  }

  String get suffix {
    switch (this) {
      case RotationUnit.deg:
        return '°';
      case RotationUnit.rad:
        return 'rad';
    }
  }

  String get displayName {
    switch (this) {
      case RotationUnit.deg:
        return 'Degrees';
      case RotationUnit.rad:
        return 'Radians';
    }
  }
}

/// Converts an angle stored in degrees into the document's rotation unit.
double angleFromDegrees(double degrees, RotationUnit unit) {
  if (unit == RotationUnit.rad) return degrees * math.pi / 180;
  return degrees;
}

/// Converts a value entered in the document's rotation unit to degrees.
double degreesFromAngle(double value, RotationUnit unit) {
  if (unit == RotationUnit.rad) return value * 180 / math.pi;
  return value;
}

final RegExp _numericUnitPattern = RegExp(
  r'^\s*([+-]?(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?)\s*([a-zA-Z°]*)\s*$',
);

/// Parses a user-entered length (optionally with a `px`/`dp`/`cm`/`mm`/`in`
/// suffix) into canonical pixels using [defaultUnit] when no suffix is given.
double? parseLengthInput(
  String raw, {
  required LengthUnit defaultUnit,
  double dpi = defaultDpi,
}) {
  final match = _numericUnitPattern.firstMatch(raw.trim());
  if (match == null) return null;
  final value = double.tryParse(match.group(1)!);
  if (value == null || !value.isFinite) return null;
  final suffix = (match.group(2) ?? '').toLowerCase();
  LengthUnit? unit;
  switch (suffix) {
    case '':
      break;
    case 'px':
      unit = LengthUnit.px;
    case 'dp':
      unit = LengthUnit.dp;
    case 'cm':
      unit = LengthUnit.cm;
    case 'mm':
      unit = LengthUnit.mm;
    case 'in':
    case 'inch':
      unit = LengthUnit.inch;
    default:
      return null;
  }
  return pxFromUnit(value, unit ?? defaultUnit, dpi: dpi);
}

/// Parses a user-entered angle (optionally suffixed with `deg`, `°`, or
/// `rad`) into canonical degrees using [defaultUnit] when no suffix is given.
double? parseAngleInput(
  String raw, {
  required RotationUnit defaultUnit,
}) {
  final match = _numericUnitPattern.firstMatch(raw.trim());
  if (match == null) return null;
  final value = double.tryParse(match.group(1)!);
  if (value == null || !value.isFinite) return null;
  final suffix = (match.group(2) ?? '').toLowerCase();
  RotationUnit? unit;
  switch (suffix) {
    case '':
      break;
    case 'deg':
    case '°':
      unit = RotationUnit.deg;
    case 'rad':
      unit = RotationUnit.rad;
    default:
      return null;
  }
  return degreesFromAngle(value, unit ?? defaultUnit);
}

double sanitizeDpi(double value) {
  if (!value.isFinite || value <= 0) return defaultDpi;
  return value.clamp(36, 2400).toDouble();
}

double pxFromUnit(
  double value,
  LengthUnit unit, {
  double dpi = defaultDpi,
}) {
  final safeDpi = sanitizeDpi(dpi);
  switch (unit) {
    case LengthUnit.px:
      return value;
    case LengthUnit.dp:
      return value * safeDpi / dpPerInch;
    case LengthUnit.inch:
      return value * safeDpi;
    case LengthUnit.cm:
      return value / 2.54 * safeDpi;
    case LengthUnit.mm:
      return value / 25.4 * safeDpi;
  }
}

double unitFromPx(
  double pixels,
  LengthUnit unit, {
  double dpi = defaultDpi,
}) {
  final safeDpi = sanitizeDpi(dpi);
  switch (unit) {
    case LengthUnit.px:
      return pixels;
    case LengthUnit.dp:
      return pixels / safeDpi * dpPerInch;
    case LengthUnit.inch:
      return pixels / safeDpi;
    case LengthUnit.cm:
      return pixels / safeDpi * 2.54;
    case LengthUnit.mm:
      return pixels / safeDpi * 25.4;
  }
}

String formatDimensionValue(double value) {
  if (!value.isFinite) return '0';
  final rounded = (value * 100).round() / 100;
  if (rounded == rounded.roundToDouble()) return rounded.round().toString();
  var text = rounded.toStringAsFixed(2);
  while (text.contains('.') && (text.endsWith('0') || text.endsWith('.'))) {
    text = text.substring(0, text.length - 1);
  }
  return text;
}

/// Formats a pixel-space length in the document's chosen length unit, e.g.
/// `10px`, `5.33dp`, `2.54cm`.
String formatLengthInUnit(
  double pixels,
  LengthUnit unit, {
  double dpi = defaultDpi,
}) {
  final value = unitFromPx(pixels, unit, dpi: dpi);
  return '${formatDimensionValue(value)}${unit.label}';
}

/// Formats an angle stored in degrees in the document's chosen rotation unit,
/// e.g. `45°` or `0.79rad`.
String formatAngleInUnit(double degrees, RotationUnit unit) {
  final value = angleFromDegrees(degrees, unit);
  if (unit == RotationUnit.rad) {
    var text = value.toStringAsFixed(4);
    while (text.contains('.') &&
        (text.endsWith('0') || text.endsWith('.'))) {
      text = text.substring(0, text.length - 1);
    }
    return '$text${unit.suffix}';
  }
  return '${formatDimensionValue(value)}${unit.suffix}';
}

/// Rounds pixel dimensions for conversion/creation within artboard limits.
double pxDimensionFromUnit(
  double value,
  LengthUnit unit, {
  double dpi = defaultDpi,
}) {
  return pxFromUnit(value, unit, dpi: dpi)
      .roundToDouble()
      .clamp(minArtboardPixels, maxArtboardPixels);
}

/// Converts a physical millimetre value into the requested display unit.
double unitFromMm(
  double millimeters,
  LengthUnit unit, {
  double dpi = defaultDpi,
}) {
  final pixels = pxFromUnit(millimeters, LengthUnit.mm, dpi: dpi);
  return unitFromPx(pixels, unit, dpi: dpi);
}

double unitValueFromPxForDisplay(
  double pixels,
  LengthUnit unit, {
  double dpi = defaultDpi,
}) {
  final value = unitFromPx(pixels, unit, dpi: dpi);
  return unit == LengthUnit.px ? value.roundToDouble() : value;
}

double exportScaleForDpi(Artboard artboard, double? exportDpi) {
  final projectDpi = sanitizeDpi(artboard.dpi);
  final targetDpi = sanitizeDpi(exportDpi ?? projectDpi);
  return targetDpi / projectDpi;
}

({int width, int height}) exportPixelDimensions(
  Artboard artboard,
  double? exportDpi,
) {
  final scale = exportScaleForDpi(artboard, exportDpi);
  return (
    width: (artboard.width * scale).round().clamp(1, 8192),
    height: (artboard.height * scale).round().clamp(1, 8192),
  );
}

/// Resolves the export pixel size. Explicit [outputWidth]/[outputHeight]
/// override the DPI calculation; a missing side follows the artboard aspect
/// ratio. All dimensions are capped at 8192 px per side.
({int width, int height}) resolveExportPixelDimensions(
  Artboard artboard,
  double? exportDpi, {
  int? outputWidth,
  int? outputHeight,
}) {
  final fallback = exportPixelDimensions(artboard, exportDpi);
  final safeW = outputWidth != null && outputWidth > 0
      ? outputWidth.clamp(1, 8192)
      : null;
  final safeH = outputHeight != null && outputHeight > 0
      ? outputHeight.clamp(1, 8192)
      : null;
  if (safeW == null && safeH == null) return fallback;
  if (safeW != null && safeH != null) {
    return (width: safeW, height: safeH);
  }
  if (safeW != null) {
    final height = (safeW * artboard.height / artboard.width)
        .round()
        .clamp(1, 8192);
    return (width: safeW, height: height);
  }
  final width = (safeH! * artboard.width / artboard.height)
      .round()
      .clamp(1, 8192);
  return (width: width, height: safeH);
}

/// PDF page size in PostScript points (1/72 inch), derived from physical size.
({double width, double height}) pdfPageSizePoints(Artboard artboard) {
  final projectDpi = sanitizeDpi(artboard.dpi);
  final widthInches = artboard.width / projectDpi;
  final heightInches = artboard.height / projectDpi;
  return (
    width: (widthInches * 72).clamp(1, 14400),
    height: (heightInches * 72).clamp(1, 14400),
  );
}

String formatPhysicalDimensions(Artboard artboard) {
  final w = unitFromPx(artboard.width, artboard.unit, dpi: artboard.dpi);
  final h = unitFromPx(artboard.height, artboard.unit, dpi: artboard.dpi);
  return '${formatDimensionValue(w)} × ${formatDimensionValue(h)} ${artboard.unit.label}';
}
