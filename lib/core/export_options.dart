import '../models/vector.dart';
import 'sanitize.dart';
import 'units.dart';

enum ExportFormat { svg, pdf, png, jpg, json, html }

enum ExportAction { save, share }

/// Optional production features for an export. The defaults preserve the
/// original single-page export behavior.
class ExportOptions {
  const ExportOptions({
    this.batchAllPages = false,
    this.printReadyPdf = false,
    this.pdfBleedMm = 3,
    this.pdfCropMarks = true,
    this.svgClean = false,
    this.svgMinify = false,
    this.outputWidth,
    this.outputHeight,
  });

  /// Export every page. PDFs become one multi-page PDF; other formats are
  /// bundled into a ZIP archive. JSON already contains every page.
  final bool batchAllPages;

  /// Add crop marks, bleed, and PDF page boxes for professional printing.
  final bool printReadyPdf;

  /// Bleed in millimetres when the document does not already contain
  /// symmetric trim guides (for example, the Pro art-print templates).
  final double pdfBleedMm;

  /// Draw crop marks around the bleed area.
  final bool pdfCropMarks;

  /// Remove redundant SVG presentation attributes and empty groups.
  final bool svgClean;

  /// Strip the XML declaration and insignificant inter-tag whitespace.
  final bool svgMinify;

  /// Optional explicit output width in pixels (1-8192). When set, this
  /// overrides the width derived from the export DPI.
  final int? outputWidth;

  /// Optional explicit output height in pixels (1-8192). When set, this
  /// overrides the height derived from the export DPI.
  final int? outputHeight;

  bool get hasExplicitOutputSize =>
      outputWidth != null || outputHeight != null;

  /// True when the selection uses one of the Pro production features.
  bool get usesProFeatures =>
      batchAllPages || printReadyPdf || svgClean || svgMinify;

  double get safeBleedMm {
    if (!pdfBleedMm.isFinite) return 3;
    return pdfBleedMm.clamp(0, 20).toDouble();
  }

  ExportOptions copyWith({
    bool? batchAllPages,
    bool? printReadyPdf,
    double? pdfBleedMm,
    bool? pdfCropMarks,
    bool? svgClean,
    bool? svgMinify,
    int? outputWidth,
    int? outputHeight,
    bool clearOutputSize = false,
  }) =>
      ExportOptions(
        batchAllPages: batchAllPages ?? this.batchAllPages,
        printReadyPdf: printReadyPdf ?? this.printReadyPdf,
        pdfBleedMm: pdfBleedMm ?? this.pdfBleedMm,
        pdfCropMarks: pdfCropMarks ?? this.pdfCropMarks,
        svgClean: svgClean ?? this.svgClean,
        svgMinify: svgMinify ?? this.svgMinify,
        outputWidth: clearOutputSize ? null : (outputWidth ?? this.outputWidth),
        outputHeight:
            clearOutputSize ? null : (outputHeight ?? this.outputHeight),
      );

  ExportOptions normalized() => ExportOptions(
        batchAllPages: batchAllPages,
        printReadyPdf: printReadyPdf,
        pdfBleedMm: safeBleedMm,
        pdfCropMarks: pdfCropMarks,
        svgClean: svgClean,
        svgMinify: svgMinify,
        outputWidth: outputWidth != null && outputWidth! > 0
            ? outputWidth!.clamp(1, 8192)
            : null,
        outputHeight: outputHeight != null && outputHeight! > 0
            ? outputHeight!.clamp(1, 8192)
            : null,
      );

  @override
  bool operator ==(Object other) =>
      other is ExportOptions &&
      other.batchAllPages == batchAllPages &&
      other.printReadyPdf == printReadyPdf &&
      other.pdfBleedMm == pdfBleedMm &&
      other.pdfCropMarks == pdfCropMarks &&
      other.svgClean == svgClean &&
      other.svgMinify == svgMinify &&
      other.outputWidth == outputWidth &&
      other.outputHeight == outputHeight;

  @override
  int get hashCode => Object.hash(
        batchAllPages,
        printReadyPdf,
        pdfBleedMm,
        pdfCropMarks,
        svgClean,
        svgMinify,
        outputWidth,
        outputHeight,
      );
}

String normalizePresetName(String? raw, {String fallback = 'Preset'}) {
  final cleaned = (raw ?? '')
      .replaceAll(RegExp(r'[\x00-\x1F\x7F]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (cleaned.isEmpty) return fallback;
  return cleaned.length <= 48 ? cleaned : cleaned.substring(0, 48).trim();
}

/// A reusable export configuration saved in [AppSettings].
class ExportPreset {
  const ExportPreset({
    required this.id,
    required this.name,
    required this.format,
    required this.dpi,
    this.options = const ExportOptions(),
  });

  final String id;
  final String name;
  final ExportFormat format;
  final double dpi;
  final ExportOptions options;

  ExportPreset copyWith({
    String? id,
    String? name,
    ExportFormat? format,
    double? dpi,
    ExportOptions? options,
  }) =>
      ExportPreset(
        id: id ?? this.id,
        name: name ?? this.name,
        format: format ?? this.format,
        dpi: dpi ?? this.dpi,
        options: options ?? this.options,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'format': format.name,
        'dpi': dpi,
        'batchAllPages': options.batchAllPages,
        'printReadyPdf': options.printReadyPdf,
        'pdfBleedMm': options.safeBleedMm,
        'pdfCropMarks': options.pdfCropMarks,
        'svgClean': options.svgClean,
        'svgMinify': options.svgMinify,
        if (options.outputWidth != null)
          'outputWidth': options.outputWidth,
        if (options.outputHeight != null)
          'outputHeight': options.outputHeight,
      };

  factory ExportPreset.fromJson(Map<String, dynamic> json) {
    final formatName = (json['format'] as String?)?.trim();
    final format = ExportFormat.values.firstWhere(
      (value) => value.name == formatName,
      orElse: () => ExportFormat.png,
    );
    final rawDpi = json['dpi'];
    final dpi = rawDpi is num && rawDpi.isFinite
        ? sanitizeDpi(rawDpi.toDouble())
        : 300.0;
    final rawBleed = json['pdfBleedMm'];
    final bleed = rawBleed is num && rawBleed.isFinite
        ? rawBleed.toDouble().clamp(0, 20).toDouble()
        : 3.0;
    return ExportPreset(
      id: sanitizeExportId(json['id'] as String?),
      name: normalizePresetName(
        json['name'] as String?,
        fallback: 'Export Preset',
      ),
      format: format,
      dpi: dpi,
      options: ExportOptions(
        batchAllPages: json['batchAllPages'] as bool? ?? false,
        printReadyPdf: json['printReadyPdf'] as bool? ?? false,
        pdfBleedMm: bleed,
        pdfCropMarks: json['pdfCropMarks'] as bool? ?? true,
        svgClean: json['svgClean'] as bool? ?? false,
        svgMinify: json['svgMinify'] as bool? ?? false,
        outputWidth: _optionalPixelSize(json['outputWidth']),
        outputHeight: _optionalPixelSize(json['outputHeight']),
      ),
    );
  }
}

int? _optionalPixelSize(dynamic raw) {
  if (raw is! num || !raw.isFinite) return null;
  final value = raw.round();
  if (value <= 0) return null;
  return value.clamp(1, 8192);
}

List<ExportPreset> normalizeExportPresets(Iterable<ExportPreset> presets) {
  final result = <ExportPreset>[];
  final seen = <String>{};
  for (final preset in presets) {
    if (result.length >= kMaxExportPresets) break;
    final rawId = sanitizeExportId(preset.id);
    final baseId = rawId.isEmpty
        ? 'export-preset-${result.length + 1}'
        : rawId;
    var id = baseId;
    var suffix = 2;
    while (!seen.add(id)) {
      id = '$baseId-${suffix++}';
    }
    result.add(
      preset.copyWith(
        id: id,
        name: normalizePresetName(
          preset.name,
          fallback: 'Export Preset ${result.length + 1}',
        ),
        dpi: sanitizeDpi(preset.dpi),
        options: preset.options.normalized(),
      ),
    );
  }
  return result;
}

const int kMaxExportPresets = 24;
const int kMaxCustomSizePresets = 24;

/// A user-saved canvas size stored as canonical artboard pixels plus the
/// authoring unit/DPI so the original dimensions can be presented again.
class CustomCanvasPreset {
  const CustomCanvasPreset({
    required this.id,
    required this.name,
    required this.width,
    required this.height,
    this.unit = LengthUnit.px,
    this.dpi = defaultDpi,
  });

  final String id;
  final String name;

  /// Canonical artboard width in pixels.
  final double width;

  /// Canonical artboard height in pixels.
  final double height;

  /// Unit used when the preset was authored, for round-tripping its readout.
  final LengthUnit unit;
  final double dpi;

  CustomCanvasPreset copyWith({
    String? id,
    String? name,
    double? width,
    double? height,
    LengthUnit? unit,
    double? dpi,
  }) =>
      CustomCanvasPreset(
        id: id ?? this.id,
        name: name ?? this.name,
        width: width ?? this.width,
        height: height ?? this.height,
        unit: unit ?? this.unit,
        dpi: dpi ?? this.dpi,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'width': width,
        'height': height,
        'unit': unit == LengthUnit.inch ? 'in' : unit.name,
        'dpi': dpi,
      };

  factory CustomCanvasPreset.fromJson(Map<String, dynamic> json) {
    final rawW = json['width'];
    final rawH = json['height'];
    final w = rawW is num && rawW.isFinite
        ? rawW.toDouble().clamp(minArtboardPixels, maxArtboardPixels).toDouble()
        : 1080.0;
    final h = rawH is num && rawH.isFinite
        ? rawH.toDouble().clamp(minArtboardPixels, maxArtboardPixels).toDouble()
        : 1080.0;
    final rawDpi = json['dpi'];
    return CustomCanvasPreset(
      id: sanitizeExportId(json['id'] as String?),
      name: normalizePresetName(
        json['name'] as String?,
        fallback: 'Custom Size',
      ),
      width: w,
      height: h,
      unit: parseLengthUnit(json['unit'] as String?),
      dpi: rawDpi is num && rawDpi.isFinite
          ? sanitizeDpi(rawDpi.toDouble())
          : defaultDpi,
    );
  }
}

List<CustomCanvasPreset> normalizeCustomCanvasPresets(
  Iterable<CustomCanvasPreset> presets,
) {
  final result = <CustomCanvasPreset>[];
  final seen = <String>{};
  for (final preset in presets) {
    if (result.length >= kMaxCustomSizePresets) break;
    final rawId = sanitizeExportId(preset.id);
    final baseId = rawId.isEmpty ? 'canvas-preset-${result.length + 1}' : rawId;
    var id = baseId;
    var suffix = 2;
    while (!seen.add(id)) {
      id = '$baseId-${suffix++}';
    }
    final width = preset.width.isFinite
        ? preset.width
            .clamp(minArtboardPixels, maxArtboardPixels)
            .toDouble()
        : 1080.0;
    final height = preset.height.isFinite
        ? preset.height
            .clamp(minArtboardPixels, maxArtboardPixels)
            .toDouble()
        : 1080.0;
    result.add(
      preset.copyWith(
        id: id,
        name: normalizePresetName(
          preset.name,
          fallback: 'Custom Size ${result.length + 1}',
        ),
        width: width,
        height: height,
        dpi: sanitizeDpi(preset.dpi),
      ),
    );
  }
  return result;
}
