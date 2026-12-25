import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive.dart' as archive_pkg;
import 'package:file_picker/file_picker.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
// The public pdf package does not export PdfArray, which is needed to add
// /TrimBox, /BleedBox, and /CropBox entries to print-ready page dictionaries.
// ignore: implementation_imports
import 'package:pdf/src/pdf/format/array.dart' show PdfArray;
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/vector.dart';
import '../pro_bridge/pro_api.dart';
import 'geometry.dart';
import 'html_export.dart';
import 'renderer.dart';
import 'svg_export.dart';
import 'units.dart';

export '../pro_bridge/pro_api.dart' show ExportFormat, ExportAction, ExportOptions;

class ExportPayload {
  const ExportPayload({
    required this.bytes,
    required this.filename,
    required this.mimeType,
  });

  final Uint8List bytes;
  final String filename;
  final String mimeType;
}

class LoadedImageAsset {
  const LoadedImageAsset({
    required this.src,
    required this.naturalWidth,
    required this.naturalHeight,
    required this.name,
  });

  final String src;
  final double naturalWidth;
  final double naturalHeight;
  final String name;
}

/// A picked source file that may be rasterized immediately, or parsed as SVG
/// / EPS and imported as editable vector objects.
class LoadedImportAsset {
  const LoadedImportAsset({
    required this.name,
    this.image,
    this.svgSource,
    this.epsSource,
  });

  final String name;
  final LoadedImageAsset? image;
  final String? svgSource;
  final String? epsSource;
}

class ProjectFileService {
  Future<VectorDocument?> pickImportProject() async {
    final file = await FilePicker.pickFile(
      dialogTitle: 'Import Arsiran Draw project',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    return decodeProjectBytes(bytes);
  }

  /// Parses an `.arsiran.json` project payload from memory (used by Google
  /// Drive open and local file open).
  VectorDocument? decodeProjectBytes(Uint8List bytes) {
    final parsed = jsonDecode(utf8.decode(bytes));
    if (parsed is! Map) {
      throw const FormatException('Invalid Arsiran Draw project file.');
    }
    final map = Map<String, dynamic>.from(parsed);
    if (!map.containsKey('artboard') ||
        map['layers'] is! List ||
        map['objects'] is! List) {
      throw const FormatException('Invalid Arsiran Draw project file.');
    }
    return VectorDocument.fromJson(map);
  }

  Future<List<LoadedImageAsset>> pickImages() async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Insert images',
      type: FileType.custom,
      allowedExtensions: const [
        'png',
        'jpg',
        'jpeg',
        'webp',
        'gif',
        'bmp',
        'psd',
        'pdf',
        'ai',
      ],
    );
    final result = <LoadedImageAsset>[];
    for (final file in files) {
      try {
        final bytes = await file.readAsBytes();
        final asset = await _decodeImportAsset(bytes, file.name);
        if (asset?.image != null) result.add(asset!.image!);
      } catch (_) {
        // Skip unreadable files.
      }
    }
    return result;
  }

  Future<List<LoadedImportAsset>> pickImportAssets() async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Insert images, SVG, PDF, AI, EPS or PSD',
      type: FileType.custom,
      allowedExtensions: const [
        'png',
        'jpg',
        'jpeg',
        'webp',
        'gif',
        'bmp',
        'psd',
        'svg',
        'pdf',
        'ai',
        'eps',
      ],
    );
    final result = <LoadedImportAsset>[];
    for (final file in files) {
      try {
        final bytes = await file.readAsBytes();
        final asset = await _decodeImportAsset(bytes, file.name);
        if (asset != null) result.add(asset);
      } catch (_) {
        // Skip unreadable files.
      }
    }
    return result;
  }

  Future<LoadedImageAsset?> decodeAssetBytes(Uint8List bytes, String name) =>
      _decodeAsset(bytes, name);

  Future<LoadedImportAsset?> decodeImportAssetBytes(
    Uint8List bytes,
    String name,
  ) => _decodeImportAsset(bytes, name);

  /// Decodes a file received via OS "Open with" / share (a temporary copied
  /// path on Android, or any filesystem path).
  Future<LoadedImportAsset?> decodeImportFilePath(String path) async {
    final file = File(path);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    return _decodeImportAsset(bytes, p.basename(path));
  }

  String _baseName(String originalName) {
    final withoutExt = originalName.replaceAll(RegExp(r'\.[^.]+$'), '');
    return withoutExt.substring(
      0,
      math.min(32, withoutExt.length),
    );
  }

  Future<LoadedImportAsset?> _decodeImportAsset(
    Uint8List bytes,
    String name,
  ) async {
    final lower = name.toLowerCase();
    if (lower.endsWith('.svg')) {
      final source = utf8.decode(bytes, allowMalformed: true);
      if (!source.contains('<svg') && !source.contains('<SVG')) return null;
      return LoadedImportAsset(
        name: _baseName(name),
        svgSource: source,
      );
    }
    if (lower.endsWith('.eps')) {
      return LoadedImportAsset(
        name: _baseName(name),
        epsSource: latin1.decode(bytes),
      );
    }
    if (lower.endsWith('.psd')) {
      final decoded = img.decodePsd(bytes) ?? img.decodeImage(bytes);
      if (decoded == null) return null;
      final png = Uint8List.fromList(img.encodePng(decoded));
      final raster = await _decodeAsset(png, name);
      if (raster == null) return null;
      return LoadedImportAsset(name: raster.name, image: raster);
    }
    if (lower.endsWith('.pdf') || lower.endsWith('.ai')) {
      final extracted = await _extractPdfPreviewRaster(bytes, name);
      if (extracted != null) {
        return LoadedImportAsset(name: extracted.name, image: extracted);
      }
      if (lower.endsWith('.ai')) {
        // Older Illustrator files are PostScript-based; try the EPS path.
        final text = latin1.decode(bytes);
        if (text.contains('%!PS') || text.contains('%%BoundingBox')) {
          return LoadedImportAsset(name: _baseName(name), epsSource: text);
        }
      }
      return null;
    }
    final raster = await _decodeAsset(bytes, name);
    if (raster == null) return null;
    return LoadedImportAsset(name: raster.name, image: raster);
  }

  Future<LoadedImageAsset?> _extractPdfPreviewRaster(
    Uint8List bytes,
    String originalName,
  ) async {
    img.Image? best;
    var bestArea = 0;
    try {
      final text = latin1.decode(bytes);
      final objReg = RegExp(r'(\d+)\s+\d+\s+obj\b');
      final matches = objReg.allMatches(text).toList();
      for (var i = 0; i < matches.length; i++) {
        final objStart = matches[i].end;
        final objEnd = i + 1 < matches.length
            ? matches[i + 1].start
            : math.min(text.length, objStart + 3000000);
        if (objEnd <= objStart) continue;
        final body = text.substring(objStart, objEnd);
        if (!body.contains('/Subtype') || !body.contains('stream')) continue;
        final dictMatch = RegExp(r'<<[\s\S]*?>>').firstMatch(body);
        final dict = dictMatch?.group(0) ?? '';
        if (!RegExp(r'/Subtype\s*/Image').hasMatch(dict)) continue;
        final width = _pdfInt(dict, 'Width');
        final height = _pdfInt(dict, 'Height');
        if (width == null || height == null || width <= 0 || height <= 0) {
          continue;
        }
        final streamMatch = RegExp(r'stream(?:\r\n|\n|\r)').firstMatch(body);
        if (streamMatch == null) continue;
        final streamStart = objStart + streamMatch.end;
        final endIndex = text.indexOf('endstream', streamStart);
        if (endIndex < 0) continue;
        var dataEnd = endIndex;
        if (dataEnd > streamStart &&
            bytes[dataEnd - 1] == 0x0A) {
          dataEnd--;
        }
        if (dataEnd > streamStart &&
            bytes[dataEnd - 1] == 0x0D) {
          dataEnd--;
        }
        if (dataEnd <= streamStart) continue;
        final raw = Uint8List.sublistView(bytes, streamStart, dataEnd);
        final filterMatch = RegExp(
          r'/Filter\s*(?:\[([^\]]*)\]|/([A-Za-z0-9]+))',
        ).firstMatch(dict);
        final filterText =
            (filterMatch?.group(1) ?? filterMatch?.group(2) ?? '')
                .toLowerCase();
        img.Image? decoded;
        if (filterText.contains('dctdecode')) {
          decoded = img.decodeJpg(raw) ?? img.decodeImage(raw);
        } else if (filterText.contains('jpxdecode')) {
          decoded = img.decodeImage(raw);
        } else if (filterText.isEmpty ||
            filterText.contains('flate')) {
          List<int> inflated;
          if (filterText.isEmpty) {
            inflated = raw;
          } else {
            try {
              inflated = ZLibDecoder().convert(raw);
            } catch (_) {
              try {
                inflated = ZLibDecoder(raw: true).convert(raw);
              } catch (_) {
                continue;
              }
            }
          }
          decoded = _pdfRawToImage(inflated, dict, width, height);
        }
        if (decoded != null) {
          final area = decoded.width * decoded.height;
          if (area > bestArea) {
            bestArea = area;
            best = decoded;
          }
        }
      }
    } catch (_) {
      return null;
    }
    if (best == null) return null;
    final png = Uint8List.fromList(img.encodePng(best));
    return _decodeAsset(png, originalName);
  }

  int? _pdfInt(String dict, String key) {
    final match = RegExp('/$key\\s+(\\d+)').firstMatch(dict);
    return match == null ? null : int.tryParse(match.group(1)!);
  }

  img.Image? _pdfRawToImage(
    List<int> data,
    String dict,
    int width,
    int height,
  ) {
    if (data.isEmpty || width <= 0 || height <= 0) return null;
    if (width * height > 40000000) return null;
    final bpcMatch = RegExp(r'/BitsPerComponent\s+(\d+)').firstMatch(dict);
    final bpc = int.tryParse(bpcMatch?.group(1) ?? '8') ?? 8;
    if (bpc != 8) return null;
    final csMatch = RegExp(
      r'/ColorSpace\s*(?:/(\w+)|\[\s*/(\w+))',
    ).firstMatch(dict);
    final colorName =
        (csMatch?.group(1) ?? csMatch?.group(2) ?? 'DeviceRGB').toLowerCase();
    var channels = 3;
    if (colorName.contains('gray')) {
      channels = 1;
    } else if (colorName.contains('cmyk')) {
      channels = 4;
    }
    final predictorMatch =
        RegExp(r'/Predictor\s+(\d+)').firstMatch(dict);
    final predictor = int.tryParse(predictorMatch?.group(1) ?? '1') ?? 1;
    List<int> pixels;
    if (predictor >= 10) {
      final rowSize = width * channels;
      final expected = height * (rowSize + 1);
      if (data.length < expected) {
        final rawExpected = width * height * channels;
        if (data.length < rawExpected) return null;
        pixels = data.sublist(0, rawExpected);
      } else {
        final output = Uint8List(height * rowSize);
        var previous = Uint8List(rowSize);
        var offset = 0;
        int paeth(int a, int b, int c) {
          final p = a + b - c;
          final pa = (p - a).abs();
          final pb = (p - b).abs();
          final pc = (p - c).abs();
          if (pa <= pb && pa <= pc) return a;
          if (pb <= pc) return b;
          return c;
        }

        for (var row = 0; row < height; row++) {
          final filter = data[offset++];
          final line = Uint8List(rowSize);
          for (var x = 0; x < rowSize; x++) {
            final raw = data[offset++];
            final left = x >= channels ? line[x - channels] : 0;
            final up = previous[x];
            final upLeft = x >= channels ? previous[x - channels] : 0;
            int value;
            switch (filter) {
              case 1:
                value = raw + left;
              case 2:
                value = raw + up;
              case 3:
                value = raw + ((left + up) >> 1);
              case 4:
                value = raw + paeth(left, up, upLeft);
              default:
                value = raw;
            }
            line[x] = value & 0xFF;
          }
          output.setRange(row * rowSize, (row + 1) * rowSize, line);
          previous = line;
        }
        pixels = output;
      }
    } else {
      final required = width * height * channels;
      if (data.length < required) return null;
      pixels = data.sublist(0, required);
    }
    final image = img.Image(width: width, height: height);
    var index = 0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        int r;
        int g;
        int b;
        if (channels == 1) {
          r = g = b = pixels[index++];
        } else if (channels == 4) {
          final c = pixels[index++] / 255;
          final m = pixels[index++] / 255;
          final yy = pixels[index++] / 255;
          final k = pixels[index++] / 255;
          r = (255 * (1 - c) * (1 - k)).round();
          g = (255 * (1 - m) * (1 - k)).round();
          b = (255 * (1 - yy) * (1 - k)).round();
        } else {
          r = pixels[index++];
          g = pixels[index++];
          b = pixels[index++];
        }
        image.setPixelRgb(x, y, r, g, b);
      }
    }
    return image;
  }

  /// Renders editable vector objects to a raster image asset (used when the
  /// user chooses to rasterize an import with missing fonts).
  Future<LoadedImageAsset?> rasterizeVectorObjects(
    List<VectorObject> objects, {
    String name = 'Artwork',
  }) async {
    if (objects.isEmpty) return null;
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = -double.infinity;
    var maxY = -double.infinity;
    for (final obj in objects) {
      final b = getObjectBounds(obj);
      if (b.x < minX) minX = b.x;
      if (b.y < minY) minY = b.y;
      if (b.right > maxX) maxX = b.right;
      if (b.bottom > maxY) maxY = b.bottom;
    }
    if (!minX.isFinite || !minY.isFinite) return null;
    final pad = 4.0;
    final width = math.max(1.0, maxX - minX);
    final height = math.max(1.0, maxY - minY);
    final maxDimension = math.max(width, height);
    final scale = (1600 / maxDimension).clamp(0.1, 4.0).toDouble();
    final pixelW = math.max(1, ((width + pad * 2) * scale).ceil());
    final pixelH = math.max(1, ((height + pad * 2) * scale).ceil());
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.scale(scale, scale);
    canvas.translate(-(minX - pad), -(minY - pad));
    for (final obj in objects) {
      paintVectorObject(canvas, obj);
    }
    final picture = recorder.endRecording();
    final rendered = await picture.toImage(pixelW, pixelH);
    picture.dispose();
    ByteData? byteData;
    try {
      byteData = await rendered.toByteData(format: ui.ImageByteFormat.png);
    } finally {
      rendered.dispose();
    }
    if (byteData == null) return null;
    final png = byteData.buffer.asUint8List();
    return LoadedImageAsset(
      src: 'data:image/png;base64,${base64Encode(png)}',
      naturalWidth: width,
      naturalHeight: height,
      name: name,
    );
  }

  Future<LoadedImageAsset?> _decodeAsset(
    Uint8List bytes,
    String originalName, {
    double maxDim = 1600,
  }) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final naturalW = math.max(1, image.width).toDouble();
    final naturalH = math.max(1, image.height).toDouble();
    final baseName = originalName
        .replaceAll(RegExp(r'\.[^.]+$'), '')
        .substring(0, math.min(32, originalName.replaceAll(RegExp(r'\.[^.]+$'), '').length));
    final lower = originalName.toLowerCase();
    String mime = 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) mime = 'image/jpeg';
    if (lower.endsWith('.webp')) mime = 'image/webp';
    if (lower.endsWith('.gif')) mime = 'image/gif';

    if (math.max(naturalW, naturalH) <= maxDim && bytes.length <= 900 * 1024) {
      final src = 'data:$mime;base64,${base64Encode(bytes)}';
      return LoadedImageAsset(
        src: src,
        naturalWidth: naturalW,
        naturalHeight: naturalH,
        name: baseName.isEmpty ? 'Image' : baseName,
      );
    }

    final scale = math.min(1.0, maxDim / math.max(naturalW, naturalH));
    final targetW = math.max(1, (naturalW * scale).round());
    final targetH = math.max(1, (naturalH * scale).round());
    final resizedCodec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: targetW,
      targetHeight: targetH,
    );
    final resizedFrame = await resizedCodec.getNextFrame();
    final byteData =
        await resizedFrame.image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return null;
    final png = byteData.buffer.asUint8List();
    return LoadedImageAsset(
      src: 'data:image/png;base64,${base64Encode(png)}',
      naturalWidth: targetW.toDouble(),
      naturalHeight: targetH.toDouble(),
      name: baseName.isEmpty ? 'Image' : baseName,
    );
  }

  String _safeName(String name, String suffix) {
    final base = (name.isEmpty ? 'artwork' : name)
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9-_]+'), '-')
        .replaceAll(RegExp(r'-+'), '-');
    return '$base$suffix';
  }

  String _formatExtension(ExportFormat format) => switch (format) {
        ExportFormat.svg => '.svg',
        ExportFormat.pdf => '.pdf',
        ExportFormat.png => '.png',
        ExportFormat.jpg => '.jpg',
        ExportFormat.json => '.arsiran.json',
        ExportFormat.html => '.html',
      };

  String _pageArchiveName(int index, String pageName, ExportFormat format) {
    final number = (index + 1).toString().padLeft(2, '0');
    return '$number-${_safeName(pageName, _formatExtension(format))}';
  }

  Future<void> _shareBytes(Uint8List bytes, String filename, String mime) async {
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, filename));
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mime, name: filename)],
        title: filename,
        fileNameOverrides: [filename],
      ),
    );
  }

  Future<bool> _saveBytes(Uint8List bytes, String filename, String mime) async {
    final uri = await FilePicker.saveFile(
      dialogTitle: 'Save $filename',
      fileName: filename,
      bytes: bytes,
      mimeType: mime,
    );
    return uri != null;
  }

  Future<ExportPayload> _buildSinglePagePayload(
    VectorDocument doc,
    ExportFormat format, {
    double? exportDpi,
    ExportOptions options = const ExportOptions(),
  }) async {
    switch (format) {
      case ExportFormat.json:
        return ExportPayload(
          bytes: Uint8List.fromList(
            utf8.encode(const JsonEncoder.withIndent('  ').convert(doc.toJson())),
          ),
          filename: _safeName(doc.name, '.arsiran.json'),
          mimeType: 'application/json',
        );
      case ExportFormat.svg:
        return ExportPayload(
          bytes: Uint8List.fromList(
            utf8.encode(
              serializeDocumentToSvg(
                doc,
                exportDpi: exportDpi,
                clean: options.svgClean,
                minify: options.svgMinify,
                outputWidth: options.outputWidth,
                outputHeight: options.outputHeight,
              ),
            ),
          ),
          filename: _safeName(doc.name, '.svg'),
          mimeType: 'image/svg+xml',
        );
      case ExportFormat.png:
        return ExportPayload(
          bytes: await renderDocumentToPngBytes(
            doc,
            exportDpi: exportDpi,
            outputWidth: options.outputWidth,
            outputHeight: options.outputHeight,
          ),
          filename: _safeName(doc.name, '.png'),
          mimeType: 'image/png',
        );
      case ExportFormat.jpg:
        return ExportPayload(
          bytes: await renderDocumentToJpgBytes(
            doc,
            exportDpi: exportDpi,
            outputWidth: options.outputWidth,
            outputHeight: options.outputHeight,
          ),
          filename: _safeName(doc.name, '.jpg'),
          mimeType: 'image/jpeg',
        );
      case ExportFormat.html:
        return ExportPayload(
          bytes: Uint8List.fromList(
            utf8.encode(
              serializeDocumentToHtml(
                doc,
                exportDpi: exportDpi,
                outputWidth: options.outputWidth,
                outputHeight: options.outputHeight,
              ),
            ),
          ),
          filename: _safeName(doc.name, '.html'),
          mimeType: 'text/html',
        );
      case ExportFormat.pdf:
        return ExportPayload(
          bytes: await renderDocumentToPdfBytes(
            doc,
            exportDpi: exportDpi,
            options: options,
          ),
          filename: _safeName(doc.name, '.pdf'),
          mimeType: 'application/pdf',
        );
    }
  }

  /// Builds the bytes, filename, and MIME type for an export. Batch exports
  /// use one multi-page PDF for PDF and a ZIP archive for SVG/PNG/JPG/HTML.
  Future<ExportPayload> buildExportPayload(
    VectorDocument doc,
    ExportFormat format, {
    double? exportDpi,
    ExportOptions options = const ExportOptions(),
  }) async {
    if (options.batchAllPages &&
        format != ExportFormat.pdf &&
        format != ExportFormat.json) {
      final synced = doc.syncActivePage();
      final archive = archive_pkg.Archive();
      for (var index = 0; index < synced.pages.length; index++) {
        final pageDoc = synced.documentForPage(index);
        final pagePayload = await _buildSinglePagePayload(
          pageDoc,
          format,
          exportDpi: exportDpi,
          options: options,
        );
        archive.addFile(
          archive_pkg.ArchiveFile.bytes(
            _pageArchiveName(index, synced.pages[index].name, format),
            pagePayload.bytes,
          ),
        );
      }
      final zipBytes = archive_pkg.ZipEncoder().encodeBytes(archive);
      return ExportPayload(
        bytes: zipBytes,
        filename: _safeName(doc.name, '.zip'),
        mimeType: 'application/zip',
      );
    }
    return _buildSinglePagePayload(
      doc,
      format,
      exportDpi: exportDpi,
      options: options,
    );
  }

  Future<bool> saveDocument(
    VectorDocument doc,
    ExportFormat format, {
    double? exportDpi,
    ExportOptions options = const ExportOptions(),
  }) async {
    final payload = await buildExportPayload(
      doc,
      format,
      exportDpi: exportDpi,
      options: options,
    );
    return _saveBytes(payload.bytes, payload.filename, payload.mimeType);
  }

  Future<void> shareDocument(
    VectorDocument doc,
    ExportFormat format, {
    double? exportDpi,
    ExportOptions options = const ExportOptions(),
  }) async {
    final payload = await buildExportPayload(
      doc,
      format,
      exportDpi: exportDpi,
      options: options,
    );
    await _shareBytes(payload.bytes, payload.filename, payload.mimeType);
  }

  Future<void> exportDocumentAsJson(VectorDocument doc) =>
      shareDocument(doc, ExportFormat.json);

  Future<void> exportDocumentAsSvg(
    VectorDocument doc, {
    double? exportDpi,
    ExportOptions options = const ExportOptions(),
  }) =>
      shareDocument(
        doc,
        ExportFormat.svg,
        exportDpi: exportDpi,
        options: options,
      );

  Future<ui.Image> _renderDocumentImage(
    VectorDocument doc, {
    double? exportDpi,
    int? outputWidth,
    int? outputHeight,
    required bool opaqueBackground,
  }) async {
    for (final obj in doc.objects.whereType<ImageObject>()) {
      await StudioImageCache.instance.ensure(obj.src);
    }
    for (final obj in doc.objects) {
      final fillSrc = obj.style.fillImageSrc;
      if (fillSrc != null && fillSrc.isNotEmpty) {
        await StudioImageCache.instance.ensure(fillSrc);
      }
    }
    final dims = resolveExportPixelDimensions(
      doc.artboard,
      exportDpi,
      outputWidth: outputWidth,
      outputHeight: outputHeight,
    );
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final artboardRect = ui.Rect.fromLTWH(
      0,
      0,
      doc.artboard.width,
      doc.artboard.height,
    );
    if (!doc.artboard.transparentBackground) {
      canvas.drawRect(
        artboardRect,
        ui.Paint()..color = parseColor(doc.artboard.backgroundColor),
      );
    } else if (opaqueBackground) {
      canvas.drawRect(
        artboardRect,
        ui.Paint()..color = const ui.Color(0xFFFFFFFF),
      );
    }
    canvas.save();
    canvas.scale(
      dims.width / doc.artboard.width,
      dims.height / doc.artboard.height,
    );
    drawDocumentContent(canvas, doc);
    canvas.restore();
    final picture = recorder.endRecording();
    final image = await picture.toImage(dims.width, dims.height);
    picture.dispose();
    return image;
  }

  Future<Uint8List> renderDocumentToPngBytes(
    VectorDocument doc, {
    double? exportDpi,
    int? outputWidth,
    int? outputHeight,
    bool opaqueBackground = false,
  }) async {
    final image = await _renderDocumentImage(
      doc,
      exportDpi: exportDpi,
      outputWidth: outputWidth,
      outputHeight: outputHeight,
      opaqueBackground: opaqueBackground,
    );
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (byteData == null) {
      throw StateError('Could not encode PNG image');
    }
    return byteData.buffer.asUint8List();
  }

  Future<Uint8List> renderDocumentToJpgBytes(
    VectorDocument doc, {
    double? exportDpi,
    int? outputWidth,
    int? outputHeight,
  }) async {
    final image = await _renderDocumentImage(
      doc,
      exportDpi: exportDpi,
      outputWidth: outputWidth,
      outputHeight: outputHeight,
      opaqueBackground: true,
    );
    final byteData =
        await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (byteData == null) {
      image.dispose();
      throw StateError('Could not encode JPG image');
    }
    final decoded = img.Image.fromBytes(
      width: image.width,
      height: image.height,
      bytes: byteData.buffer,
      order: img.ChannelOrder.rgba,
    );
    image.dispose();
    return Uint8List.fromList(img.encodeJpg(decoded, quality: 92));
  }

  Future<Uint8List> _renderPdfBytes(
    List<VectorDocument> docs, {
    double? exportDpi,
    ExportOptions options = const ExportOptions(),
  }) async {
    final pdfDoc = pw.Document(
      title: docs.isEmpty ? null : docs.first.name,
      creator: 'Arsiran Draw',
    );
    for (final doc in docs) {
      final pngBytes = await renderDocumentToPngBytes(
        doc,
        exportDpi: exportDpi,
        outputWidth: options.outputWidth,
        outputHeight: options.outputHeight,
        opaqueBackground: true,
      );
      if (options.printReadyPdf) {
        final image = PdfImage.file(pdfDoc.document, bytes: pngBytes);
        final layout = computePdfPrintLayout(
          doc.artboard,
          doc.guides,
          bleedMm: options.safeBleedMm,
          cropMarks: options.pdfCropMarks,
        );
        pdfDoc.addPage(
          pw.Page(
            pageFormat: PdfPageFormat(
              layout.pageWidth,
              layout.pageHeight,
              marginAll: 0,
            ),
            build: (context) => pw.CustomPaint(
              size: PdfPoint(layout.pageWidth, layout.pageHeight),
              painter: (canvas, size) {
                canvas.drawImage(
                  image,
                  layout.bleedBoxX,
                  layout.bleedBoxY,
                  layout.bleedBoxWidth,
                  layout.bleedBoxHeight,
                );
                if (layout.cropMarks.isNotEmpty) {
                  canvas
                    ..saveContext()
                    ..setStrokeColor(PdfColors.black)
                    ..setLineWidth(0.25);
                  for (final mark in layout.cropMarks) {
                    canvas.moveTo(mark.x1, mark.y1);
                    canvas.lineTo(mark.x2, mark.y2);
                  }
                  canvas
                    ..strokePath()
                    ..restoreContext();
                }
              },
            ),
          ),
        );
        final page = pdfDoc.document.pdfPageList.pages.last;
        page.params['/TrimBox'] = PdfArray.fromNum(layout.trimBoxPoints);
        page.params['/BleedBox'] = PdfArray.fromNum(layout.bleedBoxPoints);
        page.params['/CropBox'] = PdfArray.fromNum([
          0,
          0,
          layout.pageWidth,
          layout.pageHeight,
        ]);
      } else {
        final image = pw.MemoryImage(pngBytes);
        final pageSize = pdfPageSizePoints(doc.artboard);
        pdfDoc.addPage(
          pw.Page(
            pageFormat: PdfPageFormat(
              pageSize.width,
              pageSize.height,
              marginAll: 0,
            ),
            build: (context) => pw.FullPage(
              ignoreMargins: true,
              child: pw.Image(image, fit: pw.BoxFit.fill),
            ),
          ),
        );
      }
    }
    return Uint8List.fromList(await pdfDoc.save());
  }

  Future<Uint8List> renderDocumentToPdfBytes(
    VectorDocument doc, {
    double? exportDpi,
    ExportOptions options = const ExportOptions(),
  }) async {
    final docs = <VectorDocument>[];
    if (options.batchAllPages) {
      final synced = doc.syncActivePage();
      for (var index = 0; index < synced.pages.length; index++) {
        docs.add(synced.documentForPage(index));
      }
    } else {
      docs.add(doc.documentForPage(doc.activePageIndex));
    }
    return _renderPdfBytes(
      docs,
      exportDpi: exportDpi,
      options: options,
    );
  }

  Future<void> exportDocumentAsPng(
    VectorDocument doc, {
    double? exportDpi,
    ExportOptions options = const ExportOptions(),
  }) =>
      shareDocument(
        doc,
        ExportFormat.png,
        exportDpi: exportDpi,
        options: options,
      );

  Future<void> exportDocumentAsJpg(
    VectorDocument doc, {
    double? exportDpi,
    ExportOptions options = const ExportOptions(),
  }) =>
      shareDocument(
        doc,
        ExportFormat.jpg,
        exportDpi: exportDpi,
        options: options,
      );

  Future<void> exportDocumentAsHtml(
    VectorDocument doc, {
    double? exportDpi,
    ExportOptions options = const ExportOptions(),
  }) =>
      shareDocument(
        doc,
        ExportFormat.html,
        exportDpi: exportDpi,
        options: options,
      );

  Future<void> exportDocumentAsPdf(
    VectorDocument doc, {
    double? exportDpi,
    ExportOptions options = const ExportOptions(),
  }) =>
      shareDocument(
        doc,
        ExportFormat.pdf,
        exportDpi: exportDpi,
        options: options,
      );
}
