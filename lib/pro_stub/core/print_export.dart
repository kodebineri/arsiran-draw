import '../../core/units.dart';
import '../../models/vector.dart';

/// Free-build print layout fallback. Print-ready PDF (bleed and crop marks) is
/// a Pro production feature; the free build keeps the base single-page PDF
/// export and omits trim/bleed geometry.
class PdfCropMarkLine {
  const PdfCropMarkLine(this.x1, this.y1, this.x2, this.y2);

  final double x1;
  final double y1;
  final double x2;
  final double y2;
}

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
  final double bleedBoxX;
  final double bleedBoxY;
  final double bleedBoxWidth;
  final double bleedBoxHeight;
  final double trimBoxX;
  final double trimBoxY;
  final double trimBoxWidth;
  final double trimBoxHeight;
  final bool usesTrimGuides;
  final double bleedMm;
  final double slugPt;
  final List<PdfCropMarkLine> cropMarks;

  double get finalWidthMm => trimBoxWidth / (72 / 25.4);
  double get finalHeightMm => trimBoxHeight / (72 / 25.4);
  double get bleedWidthMm => bleedBoxWidth / (72 / 25.4);
  double get bleedHeightMm => bleedBoxHeight / (72 / 25.4);
  double get mediaWidthMm => pageWidth / (72 / 25.4);
  double get mediaHeightMm => pageHeight / (72 / 25.4);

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

({double left, double top, double right, double bottom})? detectTrimGuideInsets(
  double width,
  double height,
  List<Guide> guides,
) => null;

PdfPrintLayout computePdfPrintLayout(
  Artboard artboard,
  List<Guide> guides, {
  double bleedMm = 3,
  bool cropMarks = true,
}) {
  final ptPerPx = 72 / sanitizeDpi(artboard.dpi);
  final width = artboard.width * ptPerPx;
  final height = artboard.height * ptPerPx;
  return PdfPrintLayout(
    pageWidth: width,
    pageHeight: height,
    bleedBoxX: 0,
    bleedBoxY: 0,
    bleedBoxWidth: width,
    bleedBoxHeight: height,
    trimBoxX: 0,
    trimBoxY: 0,
    trimBoxWidth: width,
    trimBoxHeight: height,
    usesTrimGuides: false,
    bleedMm: bleedMm.isFinite ? bleedMm.clamp(0, 20).toDouble() : 3,
    slugPt: 0,
    cropMarks: const [],
  );
}
