import '../models/vector.dart';

const double defaultDpi = 300;

extension LengthUnitInfo on LengthUnit {
  String get label {
    switch (this) {
      case LengthUnit.px:
        return 'px';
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
      case LengthUnit.cm:
        return 'Centimeters';
      case LengthUnit.mm:
        return 'Millimeters';
      case LengthUnit.inch:
        return 'Inches';
    }
  }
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

/// Rounds pixel dimensions for conversion/creation while keeping >= 1.
double pxDimensionFromUnit(
  double value,
  LengthUnit unit, {
  double dpi = defaultDpi,
}) {
  return pxFromUnit(value, unit, dpi: dpi).roundToDouble().clamp(1, 16384);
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
