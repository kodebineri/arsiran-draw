import 'dart:math' as math;

import '../models/vector.dart';
import 'units.dart';

const double _ptPerMm = 72 / 25.4;

/// One crop-mark stroke in PDF points, using a bottom-left origin.
class PdfCropMarkLine {
  const PdfCropMarkLine(this.x1, this.y1, this.x2, this.y2);

  final double x1;
  final double y1;
  final double x2;
  final double y2;
}

/// Resolved geometry for a print-ready PDF page. All coordinates are PDF
/// points (1/72 inch) measured from the bottom-left of the media page.
class PdfPrintLayout {
  const PdfPrintLayout({
    required this.pageWidth,
    required this.pageHeight,
    required this.bleedBoxX,
    required this.bleedBoxY,
    required this.bleedBoxWidth,
    required this.bleedBoxHeight,
    required this.trimBoxX,
    required this.trimBoxY,
    required this.trimBoxWidth,
    required this.trimBoxHeight,
    required this.usesTrimGuides,
    required this.bleedMm,
    required this.slugPt,
    required this.cropMarks,
  });

  final double pageWidth;
  final double pageHeight;

  /// BleedBox/artwork placement. The rendered artboard fills this rectangle.
  final double bleedBoxX;
  final double bleedBoxY;
  final double bleedBoxWidth;
  final double bleedBoxHeight;

  final double trimBoxX;
  final double trimBoxY;
  final double trimBoxWidth;
  final double trimBoxHeight;

  /// True when symmetric 4-edge trim guides in the document supplied the
  /// bleed/trim geometry (Pro art-print templates use this convention).
  final bool usesTrimGuides;

  /// Effective bleed per edge in millimetres.
  final double bleedMm;

  /// Extra media margin around the bleed box reserved for crop marks.
  final double slugPt;
  final List<PdfCropMarkLine> cropMarks;

  double get finalWidthMm => trimBoxWidth / _ptPerMm;
  double get finalHeightMm => trimBoxHeight / _ptPerMm;
  double get bleedWidthMm => bleedBoxWidth / _ptPerMm;
  double get bleedHeightMm => bleedBoxHeight / _ptPerMm;
  double get mediaWidthMm => pageWidth / _ptPerMm;
  double get mediaHeightMm => pageHeight / _ptPerMm;

  List<double> get bleedBoxPoints => [
        bleedBoxX,
        bleedBoxY,
        bleedBoxX + bleedBoxWidth,
        bleedBoxY + bleedBoxHeight,
      ];

  List<double> get trimBoxPoints => [
        trimBoxX,
        trimBoxY,
        trimBoxX + trimBoxWidth,
        trimBoxY + trimBoxHeight,
      ];
}

/// Detects symmetric bleed guides on all four edges of the artboard. Returns
/// insets in artboard pixels, or null when the guides are absent or do not
/// look like a full-bleed trim setup.
({double left, double top, double right, double bottom})? detectTrimGuideInsets(
  double width,
  double height,
  List<Guide> guides,
) {
  if (!width.isFinite || !height.isFinite || width <= 0 || height <= 0) {
    return null;
  }
  final vertical = guides
      .where((g) => g.vertical)
      .map((g) => g.position)
      .where((p) => p.isFinite && p > 0 && p < width)
      .toList()
    ..sort();
  final horizontal = guides
      .where((g) => !g.vertical)
      .map((g) => g.position)
      .where((p) => p.isFinite && p > 0 && p < height)
      .toList()
    ..sort();
  if (vertical.length < 2 || horizontal.length < 2) return null;
  final left = vertical.first;
  final right = width - vertical.last;
  final top = horizontal.first;
  final bottom = height - horizontal.last;
  const tolerance = 1.0;
  if ((left - right).abs() > tolerance || (top - bottom).abs() > tolerance) {
    return null;
  }
  if (left <= 0 || top <= 0 || left * 2 >= width || top * 2 >= height) {
    return null;
  }
  return (left: left, top: top, right: right, bottom: bottom);
}

/// Computes media, bleed, trim, and crop-mark geometry for print-ready PDF
/// export. Documents with symmetric bleed guides use those guides for the
/// trim box; otherwise the artboard is treated as trim and [bleedMm] expands
/// the artwork into the bleed area.
PdfPrintLayout computePdfPrintLayout(
  Artboard artboard,
  List<Guide> guides, {
  double bleedMm = 3,
  bool cropMarks = true,
}) {
  final dpi = sanitizeDpi(artboard.dpi);
  final ptPerPx = 72 / dpi;
  final boardW = artboard.width * ptPerPx;
  final boardH = artboard.height * ptPerPx;
  final trimInsets = detectTrimGuideInsets(
    artboard.width,
    artboard.height,
    guides,
  );

  final double bleedWidth;
  final double bleedHeight;
  final double insetLeft;
  final double insetRight;
  final double insetTop;
  final double insetBottom;
  final bool usesGuides;
  final double effectiveBleedMm;

  if (trimInsets != null) {
    bleedWidth = boardW;
    bleedHeight = boardH;
    insetLeft = trimInsets.left * ptPerPx;
    insetRight = trimInsets.right * ptPerPx;
    insetTop = trimInsets.top * ptPerPx;
    insetBottom = trimInsets.bottom * ptPerPx;
    usesGuides = true;
    final averagePx = (trimInsets.left +
            trimInsets.right +
            trimInsets.top +
            trimInsets.bottom) /
        4;
    effectiveBleedMm = averagePx * 25.4 / dpi;
  } else {
    final safeBleed = bleedMm.isFinite
        ? bleedMm.clamp(0, 20).toDouble()
        : 3.0;
    final bleedPt = safeBleed * _ptPerMm;
    bleedWidth = boardW + bleedPt * 2;
    bleedHeight = boardH + bleedPt * 2;
    insetLeft = bleedPt;
    insetRight = bleedPt;
    insetTop = bleedPt;
    insetBottom = bleedPt;
    usesGuides = false;
    effectiveBleedMm = safeBleed;
  }

  final trimW = bleedWidth - insetLeft - insetRight;
  final trimH = bleedHeight - insetTop - insetBottom;

  // Crop marks sit just outside the bleed box so they never print inside the
  // bleed artwork. The slug area around the bleed gives them white space.
  final markGap = cropMarks ? 3 * _ptPerMm : 0.0;
  final markLength = cropMarks ? 5 * _ptPerMm : 0.0;
  final slug = cropMarks
      ? (3 + 5 + 1.5) * _ptPerMm
      : 0.0;
  final pageW = bleedWidth + slug * 2;
  final pageH = bleedHeight + slug * 2;
  final bleedX = slug;
  final bleedY = slug;
  final trimX = bleedX + insetLeft;
  final trimBottom = bleedY + insetBottom;
  final trimRight = trimX + trimW;
  final trimTop = trimBottom + trimH;
  final bleedRight = bleedX + bleedWidth;
  final bleedTop = bleedY + bleedHeight;

  final marks = <PdfCropMarkLine>[];
  if (cropMarks) {
    // Horizontal trim-edge extensions, left and right of the bleed box.
    for (final y in [trimBottom, trimTop]) {
      marks.add(
        PdfCropMarkLine(
          bleedX - markGap - markLength,
          y,
          bleedX - markGap,
          y,
        ),
      );
      marks.add(
        PdfCropMarkLine(
          bleedRight + markGap,
          y,
          bleedRight + markGap + markLength,
          y,
        ),
      );
    }
    // Vertical trim-edge extensions, below and above the bleed box.
    for (final x in [trimX, trimRight]) {
      marks.add(
        PdfCropMarkLine(
          x,
          bleedY - markGap - markLength,
          x,
          bleedY - markGap,
        ),
      );
      marks.add(
        PdfCropMarkLine(
          x,
          bleedTop + markGap,
          x,
          bleedTop + markGap + markLength,
        ),
      );
    }
  }

  // Avoid tiny negative values from floating point rounding.
  final safeTrimW = math.max(0.0, trimW);
  final safeTrimH = math.max(0.0, trimH);

  return PdfPrintLayout(
    pageWidth: pageW,
    pageHeight: pageH,
    bleedBoxX: bleedX,
    bleedBoxY: bleedY,
    bleedBoxWidth: bleedWidth,
    bleedBoxHeight: bleedHeight,
    trimBoxX: trimX,
    trimBoxY: trimBottom,
    trimBoxWidth: safeTrimW,
    trimBoxHeight: safeTrimH,
    usesTrimGuides: usesGuides,
    bleedMm: effectiveBleedMm,
    slugPt: slug,
    cropMarks: marks,
  );
}
