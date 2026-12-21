import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/vector.dart';
import 'html_export.dart';
import 'renderer.dart';
import 'svg_export.dart';
import 'units.dart';

enum ExportFormat { svg, pdf, png, jpg, json, html }

enum ExportAction { save, share }

class _ExportPayload {
  const _ExportPayload({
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

class ProjectFileService {
  Future<VectorDocument?> pickImportProject() async {
    final file = await FilePicker.pickFile(
      dialogTitle: 'Import Kromia project',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    final parsed = jsonDecode(utf8.decode(bytes));
    if (parsed is! Map) throw const FormatException('Invalid Kromia project file.');
    final map = Map<String, dynamic>.from(parsed);
    if (!map.containsKey('artboard') ||
        map['layers'] is! List ||
        map['objects'] is! List) {
      throw const FormatException('Invalid Kromia project file.');
    }
    return VectorDocument.fromJson(map);
  }

  Future<List<LoadedImageAsset>> pickImages() async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Insert images',
      type: FileType.image,
    );
    final result = <LoadedImageAsset>[];
    for (final file in files) {
      try {
        final bytes = await file.readAsBytes();
        final asset = await _decodeAsset(bytes, file.name);
        if (asset != null) result.add(asset);
      } catch (_) {
        // Skip unreadable files.
      }
    }
    return result;
  }

  Future<LoadedImageAsset?> decodeAssetBytes(Uint8List bytes, String name) =>
      _decodeAsset(bytes, name);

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

  Future<_ExportPayload> _buildExportPayload(
    VectorDocument doc,
    ExportFormat format, {
    double? exportDpi,
  }) async {
    switch (format) {
      case ExportFormat.json:
        return _ExportPayload(
          bytes: Uint8List.fromList(
            utf8.encode(const JsonEncoder.withIndent('  ').convert(doc.toJson())),
          ),
          filename: _safeName(doc.name, '.kromia.json'),
          mimeType: 'application/json',
        );
      case ExportFormat.svg:
        return _ExportPayload(
          bytes: Uint8List.fromList(
            utf8.encode(serializeDocumentToSvg(doc, exportDpi: exportDpi)),
          ),
          filename: _safeName(doc.name, '.svg'),
          mimeType: 'image/svg+xml',
        );
      case ExportFormat.png:
        return _ExportPayload(
          bytes: await renderDocumentToPngBytes(doc, exportDpi: exportDpi),
          filename: _safeName(doc.name, '.png'),
          mimeType: 'image/png',
        );
      case ExportFormat.jpg:
        return _ExportPayload(
          bytes: await renderDocumentToJpgBytes(doc, exportDpi: exportDpi),
          filename: _safeName(doc.name, '.jpg'),
          mimeType: 'image/jpeg',
        );
      case ExportFormat.html:
        return _ExportPayload(
          bytes: Uint8List.fromList(
            utf8.encode(serializeDocumentToHtml(doc, exportDpi: exportDpi)),
          ),
          filename: _safeName(doc.name, '.html'),
          mimeType: 'text/html',
        );
      case ExportFormat.pdf:
        return _ExportPayload(
          bytes: await renderDocumentToPdfBytes(doc, exportDpi: exportDpi),
          filename: _safeName(doc.name, '.pdf'),
          mimeType: 'application/pdf',
        );
    }
  }

  Future<bool> saveDocument(
    VectorDocument doc,
    ExportFormat format, {
    double? exportDpi,
  }) async {
    final payload = await _buildExportPayload(
      doc,
      format,
      exportDpi: exportDpi,
    );
    return _saveBytes(payload.bytes, payload.filename, payload.mimeType);
  }

  Future<void> shareDocument(
    VectorDocument doc,
    ExportFormat format, {
    double? exportDpi,
  }) async {
    final payload = await _buildExportPayload(
      doc,
      format,
      exportDpi: exportDpi,
    );
    await _shareBytes(payload.bytes, payload.filename, payload.mimeType);
  }

  Future<void> exportDocumentAsJson(VectorDocument doc) =>
      shareDocument(doc, ExportFormat.json);

  Future<void> exportDocumentAsSvg(
    VectorDocument doc, {
    double? exportDpi,
  }) =>
      shareDocument(doc, ExportFormat.svg, exportDpi: exportDpi);

  Future<ui.Image> _renderDocumentImage(
    VectorDocument doc, {
    double? exportDpi,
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
    final dims = exportPixelDimensions(doc.artboard, exportDpi);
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
    bool opaqueBackground = false,
  }) async {
    final image = await _renderDocumentImage(
      doc,
      exportDpi: exportDpi,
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
  }) async {
    final image = await _renderDocumentImage(
      doc,
      exportDpi: exportDpi,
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

  Future<Uint8List> renderDocumentToPdfBytes(
    VectorDocument doc, {
    double? exportDpi,
  }) async {
    final pngBytes = await renderDocumentToPngBytes(
      doc,
      exportDpi: exportDpi,
      opaqueBackground: true,
    );
    final pageSize = pdfPageSizePoints(doc.artboard);
    final pdfDoc = pw.Document();
    final image = pw.MemoryImage(pngBytes);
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
    return Uint8List.fromList(await pdfDoc.save());
  }

  Future<void> exportDocumentAsPng(
    VectorDocument doc, {
    double? exportDpi,
  }) =>
      shareDocument(doc, ExportFormat.png, exportDpi: exportDpi);

  Future<void> exportDocumentAsJpg(
    VectorDocument doc, {
    double? exportDpi,
  }) =>
      shareDocument(doc, ExportFormat.jpg, exportDpi: exportDpi);

  Future<void> exportDocumentAsHtml(
    VectorDocument doc, {
    double? exportDpi,
  }) =>
      shareDocument(doc, ExportFormat.html, exportDpi: exportDpi);

  Future<void> exportDocumentAsPdf(
    VectorDocument doc, {
    double? exportDpi,
  }) =>
      shareDocument(doc, ExportFormat.pdf, exportDpi: exportDpi);
}
