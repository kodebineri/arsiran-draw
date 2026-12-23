import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:arsiran_draw/core/billing_service.dart';
import 'package:arsiran_draw/core/export_options.dart';
import 'package:arsiran_draw/core/file_service.dart';
import 'package:arsiran_draw/core/html_export.dart';
import 'package:arsiran_draw/core/print_export.dart';
import 'package:arsiran_draw/core/pro_templates.dart';
import 'package:arsiran_draw/core/project_store.dart';
import 'package:arsiran_draw/core/sample_document.dart';
import 'package:arsiran_draw/core/settings_store.dart';
import 'package:arsiran_draw/core/svg_export.dart';
import 'package:arsiran_draw/core/units.dart';
import 'package:arsiran_draw/main.dart';
import 'package:arsiran_draw/models/vector.dart';
import 'package:arsiran_draw/state/studio_controller.dart';
import 'package:arsiran_draw/ui/export_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

class _MemoryProjectStore extends ProjectStore {
  List<SavedProject> projects = [];

  @override
  Future<List<SavedProject>> loadSavedProjects() async =>
      List<SavedProject>.from(projects);

  @override
  Future<void> persistSavedProjects(List<SavedProject> next) async {
    projects = List<SavedProject>.from(next);
  }
}

class _MemorySettingsStore extends SettingsStore {
  AppSettings settings = const AppSettings();

  @override
  Future<AppSettings> loadSettings() async => settings;

  @override
  Future<void> persistSettings(AppSettings next) async {
    settings = next;
  }
}

class _FakeBillingService extends BillingService {
  _FakeBillingService({this.brushBundleUnlocked = false});

  @override
  bool brushBundleUnlocked;
  bool unlockOnPaywall = false;
  int paywallCalls = 0;

  @override
  bool get isPlatformSupported => true;

  @override
  bool get isAvailable => true;

  @override
  bool get isInitialized => true;

  @override
  bool get isBusy => false;

  @override
  BrushBundleOffer? get offer => null;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> refreshCustomerInfo() async {}

  @override
  Future<void> loadOffer() async {}

  @override
  Future<BillingActionResult> purchaseBrushBundle() async =>
      const BillingActionResult(BillingActionStatus.cancelled);

  @override
  Future<BillingActionResult> restorePurchases() async =>
      const BillingActionResult(BillingActionStatus.noPurchaseFound);

  @override
  Future<BillingActionResult> presentBrushBundlePaywall() async {
    paywallCalls++;
    if (unlockOnPaywall) {
      brushBundleUnlocked = true;
      notifyListeners();
      return const BillingActionResult(
        BillingActionStatus.success,
        message: 'Brush Bundle unlocked.',
        brushBundleUnlocked: true,
      );
    }
    return const BillingActionResult(
      BillingActionStatus.cancelled,
      message: 'Purchase cancelled.',
    );
  }

  @override
  Future<BillingActionResult> presentCustomerCenter() async =>
      const BillingActionResult(BillingActionStatus.success);
}

class _FakeExportFileService extends ProjectFileService {
  final List<(ExportFormat, double?)> saved = [];
  final List<(ExportFormat, double?)> shared = [];
  final List<ExportOptions> savedOptions = [];
  final List<ExportOptions> sharedOptions = [];

  @override
  Future<bool> saveDocument(
    VectorDocument doc,
    ExportFormat format, {
    double? exportDpi,
    ExportOptions options = const ExportOptions(),
  }) async {
    saved.add((format, exportDpi));
    savedOptions.add(options);
    return true;
  }

  @override
  Future<void> shareDocument(
    VectorDocument doc,
    ExportFormat format, {
    double? exportDpi,
    ExportOptions options = const ExportOptions(),
  }) async {
    shared.add((format, exportDpi));
    sharedOptions.add(options);
  }
}

VectorDocument _twoPageDocument() {
  const artboardA = Artboard(
    width: 200,
    height: 150,
    backgroundColor: '#FFFFFF',
    transparentBackground: false,
    dpi: 300,
  );
  const artboardB = Artboard(
    width: 150,
    height: 150,
    backgroundColor: '#FFFFFF',
    transparentBackground: false,
    dpi: 300,
  );
  const layerA = Layer(id: 'layer-a', name: 'Cover Layer');
  const layerB = Layer(id: 'layer-b', name: 'Back Layer');
  final rectA = RectObject(
    id: 'rect-a',
    name: 'Red Rect',
    layerId: 'layer-a',
    visible: true,
    locked: false,
    style: defaultStyle.copyWith(fillColor: '#FF0000', strokeEnabled: false),
    x: 10,
    y: 10,
    width: 60,
    height: 40,
  );
  final rectB = RectObject(
    id: 'rect-b',
    name: 'Green Rect',
    layerId: 'layer-b',
    visible: true,
    locked: false,
    style: defaultStyle.copyWith(fillColor: '#00FF00', strokeEnabled: false),
    x: 20,
    y: 30,
    width: 70,
    height: 70,
  );
  final pageA = DocumentPage(
    id: 'page-a',
    name: 'Cover Page',
    artboard: artboardA,
    layers: const [layerA],
    objects: [rectA],
  );
  final pageB = DocumentPage(
    id: 'page-b',
    name: 'Back Page',
    artboard: artboardB,
    layers: const [layerB],
    objects: [rectB],
  );
  return VectorDocument(
    id: 'multi-doc',
    name: 'Multi Page Art',
    artboard: artboardA,
    layers: const [layerA],
    objects: [rectA],
    pages: [pageA, pageB],
    activePageIndex: 0,
  );
}

Future<Map<String, Uint8List>> _unzip(Uint8List bytes) async {
  final archive = ZipDecoder().decodeBytes(bytes);
  final files = <String, Uint8List>{};
  for (final file in archive.files) {
    if (file.isFile) files[file.name] = file.content;
  }
  return files;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('export options, presets and custom sizes persist with validation', () {
    const options = ExportOptions(
      batchAllPages: true,
      printReadyPdf: true,
      pdfBleedMm: 5,
      pdfCropMarks: false,
      svgClean: true,
      svgMinify: true,
      outputWidth: 1200,
      outputHeight: 800,
    );
    expect(const ExportOptions().usesProFeatures, isFalse);
    expect(options.usesProFeatures, isTrue);
    const preset = ExportPreset(
      id: 'export-preset-1',
      name: 'Print Poster',
      format: ExportFormat.pdf,
      dpi: 300,
      options: options,
    );
    const size = CustomCanvasPreset(
      id: 'canvas-preset-1',
      name: 'Postcard cm',
      width: 1181,
      height: 1772,
      unit: LengthUnit.cm,
      dpi: 300,
    );
    final settings = AppSettings(
      exportPresets: const [preset],
      customCanvasPresets: const [size],
    );
    final restored = AppSettings.fromJson(settings.toJson());
    expect(restored.exportPresets, hasLength(1));
    final restoredPreset = restored.exportPresets.single;
    expect(restoredPreset.id, 'export-preset-1');
    expect(restoredPreset.name, 'Print Poster');
    expect(restoredPreset.format, ExportFormat.pdf);
    expect(restoredPreset.dpi, 300);
    expect(restoredPreset.options, options);
    expect(restored.customCanvasPresets, hasLength(1));
    final restoredSize = restored.customCanvasPresets.single;
    expect(restoredSize.name, 'Postcard cm');
    expect(restoredSize.width, 1181);
    expect(restoredSize.height, 1772);
    expect(restoredSize.unit, LengthUnit.cm);
    expect(restoredSize.dpi, 300);
    expect(const AppSettings().toJson().containsKey('exportPresets'), isFalse);

    final dirty = AppSettings.fromJson({
      'exportPresets': [
        {
          'id': 'bad id',
          'name': '  My   Preset  ',
          'format': 'pdf',
          'dpi': 99999,
          'pdfBleedMm': 99,
          'batchAllPages': true,
          'outputWidth': 99999,
          'outputHeight': 0,
        },
        {
          'id': 'bad id',
          'name': '',
          'format': 'not-a-format',
          'dpi': 'invalid',
        },
      ],
      'customCanvasPresets': [
        {
          'id': 'size bad',
          'name': '  ',
          'width': -5,
          'height': 999999,
          'unit': 'cm',
          'dpi': -1,
        },
      ],
    });
    expect(dirty.exportPresets, hasLength(2));
    expect(dirty.exportPresets[0].id, isNotEmpty);
    expect(dirty.exportPresets[0].id, isNot(dirty.exportPresets[1].id));
    expect(dirty.exportPresets[0].name, 'My Preset');
    expect(dirty.exportPresets[0].dpi, 2400);
    expect(dirty.exportPresets[0].options.pdfBleedMm, 20);
    expect(dirty.exportPresets[0].options.batchAllPages, isTrue);
    expect(dirty.exportPresets[0].options.outputWidth, 8192);
    expect(dirty.exportPresets[0].options.outputHeight, isNull);
    expect(dirty.exportPresets[1].format, ExportFormat.png);
    expect(dirty.exportPresets[1].name, 'Export Preset');
    expect(dirty.exportPresets[1].dpi, 300);
    expect(dirty.customCanvasPresets, hasLength(1));
    expect(dirty.customCanvasPresets.single.id, isNotEmpty);
    expect(dirty.customCanvasPresets.single.name, 'Custom Size');
    expect(dirty.customCanvasPresets.single.width, minArtboardPixels);
    expect(dirty.customCanvasPresets.single.height, maxArtboardPixels);
    expect(dirty.customCanvasPresets.single.dpi, defaultDpi);
  });

  test('SVG clean and minify options optimize markup without breaking it', () {
    final blank = createBlankDocument(300, 200);
    final layerId = blank.layers.first.id;
    final rect = RectObject(
      id: 'clean-rect',
      name: 'Clean Rect',
      layerId: layerId,
      visible: true,
      locked: false,
      style: defaultStyle.copyWith(
        fillColor: '#3366FF',
        fillOpacity: 1,
        strokeEnabled: false,
        opacity: 1,
      ),
      x: 20,
      y: 30,
      width: 120,
      height: 80,
      rx: 12,
    );
    final doc = blank.copyWith(objects: [rect]);
    final plain = serializeDocumentToSvg(doc);
    expect(plain, startsWith('<?xml version="1.0"'));
    expect(plain, contains('fill-opacity="1.0"'));
    expect(plain, contains('stroke="none"'));
    expect(plain, contains('\n'));

    final clean = serializeDocumentToSvg(doc, clean: true);
    expect(clean, startsWith('<?xml version="1.0"'));
    expect(clean, contains('<rect'));
    expect(clean, contains('fill="#3366FF"'));
    expect(clean, isNot(contains('fill-opacity="1')));
    expect(clean, isNot(contains('stroke="none"')));

    final minified = serializeDocumentToSvg(doc, minify: true);
    expect(minified, isNot(startsWith('<?xml')));
    expect(minified, isNot(contains('\n')));
    expect(RegExp(r'>\s+<').hasMatch(minified), isFalse);
    expect(minified.length, lessThan(plain.length));
    expect(minified, contains('<rect'));

    final both = serializeDocumentToSvg(doc, clean: true, minify: true);
    expect(both, isNot(contains('\n')));
    expect(both, isNot(contains('fill-opacity="1')));
    expect(both, startsWith('<svg'));

    final emptyDoc = createBlankDocument(300, 200);
    final emptyPlain = serializeDocumentToSvg(emptyDoc);
    expect(emptyPlain, contains('id="${emptyDoc.layers.first.id}"'));
    final emptyClean = serializeDocumentToSvg(emptyDoc, clean: true);
    expect(emptyClean, isNot(contains('id="${emptyDoc.layers.first.id}"')));
    expect(emptyClean, contains('</svg>'));
  });

  test('print-ready layout uses Pro art-print guides and draws crop marks', () {
    final printTemplate = proProjectTemplates.firstWhere(
      (template) => template.id == 'pro-print-gallery',
    );
    final doc = printTemplate.createDocument();
    final layout = computePdfPrintLayout(
      doc.artboard,
      doc.guides,
      bleedMm: 3,
      cropMarks: true,
    );
    expect(layout.usesTrimGuides, isTrue);
    expect(layout.finalWidthMm, closeTo(210, 0.5));
    expect(layout.finalHeightMm, closeTo(297, 0.5));
    expect(layout.bleedMm, closeTo(3.05, 0.35));
    expect(layout.bleedWidthMm, closeTo(216.07, 0.6));
    expect(layout.bleedHeightMm, closeTo(303.11, 0.7));
    expect(layout.mediaWidthMm, closeTo(layout.bleedWidthMm + 19, 0.01));
    expect(layout.mediaHeightMm, closeTo(layout.bleedHeightMm + 19, 0.01));
    expect(layout.trimBoxX, greaterThan(layout.bleedBoxX));
    expect(layout.trimBoxY, greaterThan(layout.bleedBoxY));
    expect(layout.trimBoxX + layout.trimBoxWidth,
        lessThan(layout.bleedBoxX + layout.bleedBoxWidth));
    expect(layout.trimBoxY + layout.trimBoxHeight,
        lessThan(layout.bleedBoxY + layout.bleedBoxHeight));
    expect(layout.cropMarks, hasLength(8));
    for (final mark in layout.cropMarks) {
      final outsideBleed = mark.y1 == mark.y2
          ? (mark.x2 <= layout.bleedBoxX + 0.001 ||
              mark.x1 >= layout.bleedBoxX + layout.bleedBoxWidth - 0.001)
          : (mark.y2 <= layout.bleedBoxY + 0.001 ||
              mark.y1 >= layout.bleedBoxY + layout.bleedBoxHeight - 0.001);
      expect(outsideBleed, isTrue, reason: '${mark.x1},${mark.y1}');
    }

    const artboard = Artboard(
      width: 1000,
      height: 500,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
      dpi: 300,
    );
    final expanded = computePdfPrintLayout(
      artboard,
      const [],
      bleedMm: 3,
      cropMarks: true,
    );
    expect(expanded.usesTrimGuides, isFalse);
    expect(expanded.trimBoxWidth, closeTo(240, 0.01));
    expect(expanded.bleedBoxWidth, closeTo(240 + 2 * 3 * 72 / 25.4, 0.01));
    expect(expanded.bleedBoxHeight, closeTo(120 + 2 * 3 * 72 / 25.4, 0.01));
    expect(expanded.cropMarks, hasLength(8));

    final noBleedNoMarks = computePdfPrintLayout(
      artboard,
      const [],
      bleedMm: 0,
      cropMarks: false,
    );
    expect(noBleedNoMarks.cropMarks, isEmpty);
    expect(noBleedNoMarks.pageWidth, closeTo(240, 0.01));
    expect(noBleedNoMarks.pageHeight, closeTo(120, 0.01));
    expect(noBleedNoMarks.trimBoxWidth, closeTo(240, 0.01));
    expect(noBleedNoMarks.bleedMm, 0);

    final asymmetricGuides = computePdfPrintLayout(
      artboard,
      const [
        Guide(id: 'g1', position: 18, vertical: true),
        Guide(id: 'g2', position: 970, vertical: true),
        Guide(id: 'g3', position: 18, vertical: false),
        Guide(id: 'g4', position: 482, vertical: false),
      ],
      bleedMm: 3,
      cropMarks: true,
    );
    expect(asymmetricGuides.usesTrimGuides, isFalse);
  });

  testWidgets('explicit output size overrides DPI across export formats',
      (tester) async {
    final doc = createBlankDocument(400, 200).copyWith(
      artboard: const Artboard(
        width: 400,
        height: 200,
        backgroundColor: '#FFFFFF',
        transparentBackground: false,
        dpi: 300,
      ),
    );
    final service = ProjectFileService();
    final result = await tester.runAsync(() async {
      final png = await service.renderDocumentToPngBytes(
        doc,
        exportDpi: 300,
        outputWidth: 1200,
        outputHeight: 600,
      );
      final jpg = await service.renderDocumentToJpgBytes(
        doc,
        exportDpi: 300,
        outputWidth: 640,
      );
      final pdf = await service.buildExportPayload(
        doc,
        ExportFormat.pdf,
        exportDpi: 300,
        options: const ExportOptions(
          outputWidth: 1000,
          outputHeight: 500,
        ),
      );
      final svg = serializeDocumentToSvg(
        doc,
        exportDpi: 300,
        outputWidth: 800,
        outputHeight: 400,
      );
      final html = serializeDocumentToHtml(
        doc,
        outputWidth: 600,
      );
      return (
        png: png,
        jpg: jpg,
        pdf: pdf,
        svg: svg,
        html: html,
      );
    });
    expect(result, isNotNull);
    final r = result!;
    final pngView = ByteData.sublistView(r.png);
    expect(pngView.getUint32(16), 1200);
    expect(pngView.getUint32(20), 600);
    final jpgImage = img.decodeJpg(r.jpg);
    expect(jpgImage, isNotNull);
    expect(jpgImage!.width, 640);
    expect(jpgImage.height, 320);
    expect(r.pdf.filename, 'untitled-artwork.pdf');
    expect(r.pdf.mimeType, 'application/pdf');
    final pdfText = latin1.decode(r.pdf.bytes);
    expect(pdfText.substring(0, 4), '%PDF');
    expect(pdfText, contains('/Width 1000'));
    expect(pdfText, contains('/Height 500'));
    expect(r.svg, contains('width="800" height="400"'));
    expect(r.svg, contains('viewBox="0 0 400.0 200.0"'));
    expect(r.html, contains('--artboard-w: 600px;'));
    expect(r.html, contains('--artboard-h: 300px;'));
  });

  testWidgets('batch export zips non-PDF formats and keeps PDF as one multi-page PDF',
      (tester) async {
    final doc = _twoPageDocument();
    final service = ProjectFileService();
    final result = await tester.runAsync(() async {
      final svgPayload = await service.buildExportPayload(
        doc,
        ExportFormat.svg,
        exportDpi: 300,
        options: const ExportOptions(
          batchAllPages: true,
          svgClean: true,
        ),
      );
      final svgFiles = await _unzip(svgPayload.bytes);
      final firstSvg = utf8.decode(svgFiles.values.first);
      final secondSvg = utf8.decode(svgFiles.values.last);

      final pngPayload = await service.buildExportPayload(
        doc,
        ExportFormat.png,
        exportDpi: 300,
        options: const ExportOptions(batchAllPages: true),
      );
      final pngFiles = await _unzip(pngPayload.bytes);
      final firstPng = pngFiles.values.first;
      final pngView = ByteData.sublistView(firstPng);

      final pdfPayload = await service.buildExportPayload(
        doc,
        ExportFormat.pdf,
        exportDpi: 150,
        options: const ExportOptions(
          batchAllPages: true,
          printReadyPdf: true,
          pdfBleedMm: 4,
          pdfCropMarks: true,
        ),
      );
      final jsonPayload = await service.buildExportPayload(
        doc,
        ExportFormat.json,
        options: const ExportOptions(batchAllPages: true),
      );
      final singlePayload = await service.buildExportPayload(
        doc,
        ExportFormat.png,
        exportDpi: 300,
      );
      final singlePdf = await service.renderDocumentToPdfBytes(
        doc,
        exportDpi: 150,
      );
      return (
        svgPayload: svgPayload,
        svgFiles: svgFiles,
        firstSvg: firstSvg,
        secondSvg: secondSvg,
        pngPayload: pngPayload,
        pngFiles: pngFiles,
        firstPngWidth: pngView.getUint32(16),
        firstPngHeight: pngView.getUint32(20),
        pdfPayload: pdfPayload,
        jsonPayload: jsonPayload,
        singlePayload: singlePayload,
        singlePdf: singlePdf,
      );
    });
    expect(result, isNotNull);
    final r = result!;

    expect(r.svgPayload.filename, 'multi-page-art.zip');
    expect(r.svgPayload.mimeType, 'application/zip');
    expect(r.svgFiles.keys.toList(), ['01-cover-page.svg', '02-back-page.svg']);
    expect(r.firstSvg, contains('#FF0000'));
    expect(r.firstSvg, contains('width="60.0"'));
    expect(r.firstSvg, isNot(contains('#00FF00')));
    expect(r.firstSvg, isNot(contains('width="70.0"')));
    expect(r.secondSvg, contains('#00FF00'));
    expect(r.secondSvg, contains('width="70.0"'));
    expect(r.secondSvg, isNot(contains('#FF0000')));
    expect(r.secondSvg, isNot(contains('width="60.0"')));
    expect(r.firstSvg, isNot(contains('fill-opacity="1')));

    expect(r.pngPayload.filename, 'multi-page-art.zip');
    expect(r.pngPayload.mimeType, 'application/zip');
    expect(r.pngFiles.keys.toList(), ['01-cover-page.png', '02-back-page.png']);
    expect(r.firstPngWidth, 200);
    expect(r.firstPngHeight, 150);

    expect(r.pdfPayload.filename, 'multi-page-art.pdf');
    expect(r.pdfPayload.mimeType, 'application/pdf');
    final pdfText = latin1.decode(r.pdfPayload.bytes);
    expect(pdfText.substring(0, 4), '%PDF');
    expect(RegExp(r'/TrimBox').allMatches(pdfText).length, 2);
    expect(RegExp(r'/BleedBox').allMatches(pdfText).length, 2);
    expect(RegExp(r'/CropBox').allMatches(pdfText).length, 2);
    expect(RegExp(r'/Count\s+2').hasMatch(pdfText), isTrue);

    expect(r.jsonPayload.filename, 'multi-page-art.arsiran.json');
    expect(r.jsonPayload.mimeType, 'application/json');
    final decoded = jsonDecode(utf8.decode(r.jsonPayload.bytes)) as Map;
    expect((decoded['pages'] as List).length, 2);

    expect(r.singlePayload.filename, 'multi-page-art.png');
    expect(r.singlePayload.mimeType, 'image/png');
    final singleText = latin1.decode(r.singlePdf);
    expect(singleText, isNot(contains('/TrimBox')));
    expect(RegExp(r'/Count\s+1').hasMatch(singleText), isTrue);
  });

  test('controller gates Pro exports and presets behind the paywall', () async {
    final fake = _FakeBillingService();
    final files = _FakeExportFileService();
    final controller = StudioController(
      store: _MemoryStore(),
      fileService: files,
      billingService: fake,
      settingsStore: _MemorySettingsStore(),
    );
    addTearDown(controller.dispose);
    await controller.init();

    await controller.exportArtwork(
      ExportFormat.pdf,
      options: const ExportOptions(printReadyPdf: true),
    );
    expect(fake.paywallCalls, 1);
    expect(files.saved, isEmpty);

    final presetSaved = await controller.saveExportPreset(
      name: 'Print',
      format: ExportFormat.pdf,
      dpi: 300,
      options: const ExportOptions(batchAllPages: true),
    );
    expect(presetSaved, isFalse);
    expect(fake.paywallCalls, 2);
    expect(controller.settings.exportPresets, isEmpty);

    final sizeSaved = await controller.saveCustomSizePreset(
      name: 'Poster',
      width: 1000,
      height: 1400,
    );
    expect(sizeSaved, isFalse);
    expect(fake.paywallCalls, 3);
    expect(controller.settings.customCanvasPresets, isEmpty);

    fake.unlockOnPaywall = true;
    final files2 = files;
    await controller.exportArtwork(
      ExportFormat.svg,
      dpi: 150,
      options: const ExportOptions(batchAllPages: true, svgMinify: true),
    );
    expect(fake.paywallCalls, 4);
    expect(controller.brushBundleUnlocked, isTrue);
    expect(files2.saved, [(ExportFormat.svg, 150.0)]);
    expect(
      files2.savedOptions.single,
      const ExportOptions(batchAllPages: true, svgMinify: true),
    );
    expect(
      await controller.saveExportPreset(
        name: 'Web',
        format: ExportFormat.svg,
        dpi: 150,
        options: const ExportOptions(svgClean: true, svgMinify: true),
      ),
      isTrue,
    );
    expect(controller.settings.exportPresets.single.name, 'Web');
    expect(
      await controller.saveCustomSizePreset(
        name: 'Poster',
        width: 1000,
        height: 1400,
        unit: LengthUnit.mm,
        dpi: 300,
      ),
      isTrue,
    );
    expect(controller.settings.customCanvasPresets.single.name, 'Poster');

    await controller.setThemePreference(AppThemePreference.light);
    await controller.setDefaultUnit(LengthUnit.cm);
    await controller.resetAllSettings();
    expect(controller.settings.theme, AppThemePreference.dark);
    expect(controller.settings.defaultUnit, isNull);
    expect(controller.settings.exportPresets.single.name, 'Web');
    expect(controller.settings.customCanvasPresets.single.name, 'Poster');
  });

  testWidgets('export dialog changes output size and shows DPI cards',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final doc = createBlankDocument(600, 400).copyWith(
      artboard: const Artboard(
        width: 600,
        height: 400,
        backgroundColor: '#FFFFFF',
        transparentBackground: false,
        dpi: 300,
      ),
    );
    ExportRequest? request;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const ValueKey('open-size-export'),
                onPressed: () async {
                  request = await showExportDialog(context, doc: doc);
                },
                child: const Text('Open Size Export'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('open-size-export')));
    await tester.pumpAndSettle();
    for (final dpi in [72, 96, 150, 300, 600, 1200]) {
      expect(
        find.byKey(ValueKey('export-dpi-card-$dpi')),
        findsOneWidget,
      );
    }
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('export-width-field')))
          .controller!
          .text,
      '600',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('export-height-field')))
          .controller!
          .text,
      '400',
    );

    await tester.ensureVisible(find.byKey(const ValueKey('export-width-field')));
    await tester.enterText(
      find.byKey(const ValueKey('export-width-field')),
      '1200',
    );
    await tester.pump();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('export-height-field')))
          .controller!
          .text,
      '800',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('export-dpi-field')))
          .controller!
          .text,
      '600',
    );

    // Unlock aspect ratio for independent width/height sizing.
    await tester.tap(find.byKey(const ValueKey('export-aspect-lock')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('export-width-field')),
      '1000',
    );
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('export-height-field')),
      '700',
    );
    await tester.pump();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('export-height-field')))
          .controller!
          .text,
      '700',
    );
    await tester.tap(find.byKey(const ValueKey('export-confirm')));
    await tester.pumpAndSettle();
    expect(request, isNotNull);
    expect(request!.format, ExportFormat.png);
    expect(request!.dpi, 525);
    expect(request!.options.outputWidth, 1000);
    expect(request!.options.outputHeight, 700);

    // Choosing a DPI card resets the custom output size to the DPI result.
    await tester.tap(find.byKey(const ValueKey('open-size-export')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('export-dpi-card-300')),
    );
    await tester.tap(find.byKey(const ValueKey('export-dpi-card-300')));
    await tester.pump();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('export-width-field')))
          .controller!
          .text,
      '600',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('export-height-field')))
          .controller!
          .text,
      '400',
    );
    await tester.tap(find.byKey(const ValueKey('export-confirm')));
    await tester.pumpAndSettle();
    expect(request!.dpi, 300);
    expect(request!.options.hasExplicitOutputSize, isFalse);

    // Invalid output dimensions block export.
    await tester.tap(find.byKey(const ValueKey('open-size-export')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('export-width-field')));
    await tester.enterText(
      find.byKey(const ValueKey('export-width-field')),
      '9000',
    );
    await tester.pump();
    expect(
      find.text('Enter width and height between 1 and 8192 px.'),
      findsOneWidget,
    );
    final confirm = tester.widget<FilledButton>(
      find.byKey(const ValueKey('export-confirm')),
    );
    expect(confirm.onPressed, isNull);
  });

  testWidgets('export dialog saves, applies and emits Pro export options',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final billing = _FakeBillingService(brushBundleUnlocked: true);
    final settingsStore = _MemorySettingsStore();
    final files = _FakeExportFileService();
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: settingsStore,
      billingService: billing,
      fileService: files,
    );
    addTearDown(controller.dispose);
    await controller.init();
    controller.doc = _twoPageDocument();
    await controller.saveExportPreset(
      name: 'Print PDF',
      format: ExportFormat.pdf,
      dpi: 300,
      options: const ExportOptions(
        batchAllPages: true,
        printReadyPdf: true,
        pdfBleedMm: 5,
        pdfCropMarks: false,
      ),
    );
    final printPreset = controller.settings.exportPresets.single;

    ExportRequest? request;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const ValueKey('open-export-test'),
                onPressed: () async {
                  request = await showExportDialog(
                    context,
                    doc: controller.doc,
                    controller: controller,
                  );
                },
                child: const Text('Open Export'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open-export-test')));
    await tester.pumpAndSettle();
    expect(find.text('Export Artwork'), findsOneWidget);
    expect(find.byKey(const ValueKey('export-preset-save')), findsOneWidget);
    expect(
      find.byKey(ValueKey('export-preset-apply-${printPreset.id}')),
      findsOneWidget,
    );

    // Applying a saved preset restores format, DPI, print and batch options.
    await tester.ensureVisible(
      find.byKey(ValueKey('export-preset-apply-${printPreset.id}')),
    );
    await tester.tap(
      find.byKey(ValueKey('export-preset-apply-${printPreset.id}')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('export-pdf-print-ready')), findsOneWidget);
    expect(find.byKey(const ValueKey('export-pdf-bleed')), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('export-pdf-bleed')))
          .controller!
          .text,
      '5',
    );

    // Switch to SVG and enable clean + minify.
    await tester.ensureVisible(find.byKey(const ValueKey('export-format-svg')));
    await tester.tap(find.byKey(const ValueKey('export-format-svg')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('export-svg-clean')), findsOneWidget);
    expect(find.byKey(const ValueKey('export-svg-minify')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('export-svg-clean')));
    await tester.tap(find.byKey(const ValueKey('export-svg-clean')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('export-svg-minify')));
    await tester.pumpAndSettle();

    // Save the current SVG configuration as a named preset. Batch is still
    // enabled because applying the Print PDF preset enabled it.
    await tester.ensureVisible(
      find.byKey(const ValueKey('export-preset-save')),
    );
    await tester.tap(find.byKey(const ValueKey('export-preset-save')));
    await tester.pumpAndSettle();
    expect(find.text('Save Export Preset'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('rename-dialog-field')),
      'Web SVG',
    );
    await tester.tap(find.text('Save Preset'));
    await tester.pumpAndSettle();
    expect(controller.settings.exportPresets, hasLength(2));
    final webPreset = controller.settings.exportPresets
        .firstWhere((preset) => preset.name == 'Web SVG');
    expect(webPreset.format, ExportFormat.svg);
    expect(webPreset.options.batchAllPages, isTrue);
    expect(webPreset.options.svgClean, isTrue);
    expect(webPreset.options.svgMinify, isTrue);
    expect(settingsStore.settings.exportPresets, hasLength(2));
    expect(
      find.byKey(ValueKey('export-preset-${webPreset.id}')),
      findsOneWidget,
    );

    await tester.ensureVisible(find.byKey(const ValueKey('export-confirm')));
    await tester.tap(find.byKey(const ValueKey('export-confirm')));
    await tester.pumpAndSettle();
    expect(request, isNotNull);
    expect(request!.format, ExportFormat.svg);
    expect(request!.action, ExportAction.save);
    expect(request!.options.batchAllPages, isTrue);
    expect(request!.options.svgClean, isTrue);
    expect(request!.options.svgMinify, isTrue);

    await controller.exportArtwork(
      request!.format,
      dpi: request!.dpi,
      action: request!.action,
      options: request!.options,
    );
    expect(files.saved.single.$1, ExportFormat.svg);
    expect(files.savedOptions.single, request!.options);

    // Reopen and remove the saved preset.
    await tester.tap(find.byKey(const ValueKey('open-export-test')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(ValueKey('export-preset-delete-${webPreset.id}')),
    );
    await tester.tap(
      find.byKey(ValueKey('export-preset-delete-${webPreset.id}')),
    );
    await tester.pumpAndSettle();
    expect(
      controller.settings.exportPresets.any((p) => p.id == webPreset.id),
      isFalse,
    );
    expect(
      find.byKey(ValueKey('export-preset-${webPreset.id}')),
      findsNothing,
    );
  });

  testWidgets('export dialog configures print-ready PDF bleed and crop marks',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final billing = _FakeBillingService(brushBundleUnlocked: true);
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
      billingService: billing,
      fileService: _FakeExportFileService(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    final doc = createBlankDocument(600, 400).copyWith(
      artboard: const Artboard(
        width: 600,
        height: 400,
        backgroundColor: '#FFFFFF',
        transparentBackground: false,
        dpi: 300,
      ),
    );
    ExportRequest? request;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const ValueKey('open-print-export'),
                onPressed: () async {
                  request = await showExportDialog(
                    context,
                    doc: doc,
                    controller: controller,
                  );
                },
                child: const Text('Open Print Export'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open-print-export')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('export-format-pdf')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('export-pdf-print-ready')), findsOneWidget);
    expect(find.byKey(const ValueKey('export-pdf-bleed')), findsNothing);
    await tester.ensureVisible(
      find.byKey(const ValueKey('export-pdf-print-ready')),
    );
    await tester.tap(find.byKey(const ValueKey('export-pdf-print-ready')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('export-pdf-bleed')), findsOneWidget);
    expect(find.byKey(const ValueKey('export-pdf-crop-marks')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('export-pdf-bleed')),
      '5',
    );
    await tester.pump();
    await tester.ensureVisible(
      find.byKey(const ValueKey('export-pdf-crop-marks')),
    );
    await tester.tap(find.byKey(const ValueKey('export-pdf-crop-marks')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('export-confirm')));
    await tester.tap(find.byKey(const ValueKey('export-confirm')));
    await tester.pumpAndSettle();
    expect(request, isNotNull);
    expect(request!.format, ExportFormat.pdf);
    expect(request!.options.printReadyPdf, isTrue);
    expect(request!.options.pdfBleedMm, 5);
    expect(request!.options.pdfCropMarks, isFalse);
    expect(request!.options.batchAllPages, isFalse);

    // Invalid bleed blocks submission until corrected.
    await tester.tap(find.byKey(const ValueKey('open-print-export')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('export-format-pdf')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('export-pdf-print-ready')),
    );
    await tester.tap(find.byKey(const ValueKey('export-pdf-print-ready')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('export-pdf-bleed')),
      '25',
    );
    await tester.pump();
    expect(find.text('Enter a bleed between 0 and 20 mm.'), findsOneWidget);
    final confirm = tester.widget<FilledButton>(
      find.byKey(const ValueKey('export-confirm')),
    );
    expect(confirm.onPressed, isNull);
  });

  testWidgets('export dialog Pro features trigger the paywall when locked',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final billing = _FakeBillingService();
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
      billingService: billing,
      fileService: _FakeExportFileService(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    ExportRequest? request;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const ValueKey('open-locked-export'),
                onPressed: () async {
                  request = await showExportDialog(
                    context,
                    doc: controller.doc,
                    controller: controller,
                  );
                },
                child: const Text('Open Locked Export'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open-locked-export')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('export-batch-all')));
    await tester.tap(find.byKey(const ValueKey('export-batch-all')));
    await tester.pumpAndSettle();
    expect(billing.paywallCalls, 1);
    expect(controller.brushBundleUnlocked, isFalse);

    await tester.ensureVisible(find.byKey(const ValueKey('export-confirm')));
    await tester.tap(find.byKey(const ValueKey('export-confirm')));
    await tester.pumpAndSettle();
    expect(request, isNotNull);
    expect(request!.options.batchAllPages, isFalse);
  });

  testWidgets('custom canvas saves, applies and deletes Pro size presets',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final billing = _FakeBillingService(brushBundleUnlocked: true);
    final settingsStore = _MemorySettingsStore();
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: settingsStore,
      billingService: billing,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(ArsiranApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Custom Canvas').first);
    await tester.tap(find.text('Custom Canvas').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('custom-unit-cm')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('custom-width-field')),
      '10',
    );
    await tester.enterText(
      find.byKey(const ValueKey('custom-height-field')),
      '15',
    );
    await tester.enterText(
      find.byKey(const ValueKey('custom-dpi-field')),
      '300',
    );
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('custom-size-save')));
    await tester.tap(find.byKey(const ValueKey('custom-size-save')));
    await tester.pumpAndSettle();
    expect(find.text('Save Size Preset'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('rename-dialog-field')),
      'Postcard',
    );
    await tester.tap(find.text('Save Preset'));
    await tester.pumpAndSettle();
    expect(controller.settings.customCanvasPresets, hasLength(1));
    expect(settingsStore.settings.customCanvasPresets, hasLength(1));
    final preset = controller.settings.customCanvasPresets.single;
    expect(preset.name, 'Postcard');
    expect(preset.width, closeTo(1181, 2));
    expect(preset.height, closeTo(1772, 2));
    expect(preset.unit, LengthUnit.cm);
    expect(preset.dpi, 300);
    expect(billing.paywallCalls, 0);
    expect(find.byKey(ValueKey('saved-size-${preset.id}')), findsOneWidget);

    // Change the form, then restore the saved dimensions from the chip.
    await tester.enterText(
      find.byKey(const ValueKey('custom-width-field')),
      '4',
    );
    await tester.enterText(
      find.byKey(const ValueKey('custom-height-field')),
      '6',
    );
    await tester.pump();
    await tester.ensureVisible(
      find.byKey(ValueKey('saved-size-apply-${preset.id}')),
    );
    await tester.tap(find.byKey(ValueKey('saved-size-apply-${preset.id}')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('custom-width-field')),
          )
          .controller!
          .text,
      '10',
    );
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('custom-height-field')),
          )
          .controller!
          .text,
      '15',
    );

    await tester.ensureVisible(
      find.byKey(ValueKey('saved-size-delete-${preset.id}')),
    );
    await tester.tap(find.byKey(ValueKey('saved-size-delete-${preset.id}')));
    await tester.pumpAndSettle();
    expect(controller.settings.customCanvasPresets, isEmpty);
    expect(find.byKey(ValueKey('saved-size-${preset.id}')), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('custom canvas size save opens the branded Pro sheet when locked',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final billing = _FakeBillingService();
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
      billingService: billing,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(ArsiranApp(controller: controller));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Custom Canvas').first);
    await tester.tap(find.text('Custom Canvas').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('custom-size-save')));
    await tester.tap(find.byKey(const ValueKey('custom-size-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pro-upgrade-sheet')), findsOneWidget);
    expect(
      find.text('Save custom canvas size presets with Arsiran Pro.'),
      findsOneWidget,
    );
    expect(billing.paywallCalls, 0);
    expect(controller.settings.customCanvasPresets, isEmpty);
    expect(find.text('Save Size Preset'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('pro-sheet-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pro-upgrade-sheet')), findsNothing);
    expect(controller.settings.customCanvasPresets, isEmpty);
    await tester.pump(const Duration(seconds: 2));
  });
}

// Small alias keeps the ProjectStore import used in the controller test concise.
class _MemoryStore extends _MemoryProjectStore {}
