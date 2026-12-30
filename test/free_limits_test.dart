import 'dart:io';

import 'package:arsiran_draw/core/file_service.dart';
import 'package:arsiran_draw/core/font_manager.dart';
import 'package:arsiran_draw/core/free_limits.dart';
import 'package:arsiran_draw/core/project_store.dart';
import 'package:arsiran_draw/core/units.dart';
import 'package:arsiran_draw/core/sample_document.dart';
import 'package:arsiran_draw/models/vector.dart';
import 'package:arsiran_draw/pro_bridge/pro_api.dart';
import 'package:arsiran_draw/state/studio_controller.dart';
import 'package:arsiran_draw/ui/export_dialog.dart';
import 'package:arsiran_draw/ui/studio_screen.dart';
import 'package:flutter_test/flutter_test.dart';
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
        message: 'Arsiran Draw Pro unlocked.',
        brushBundleUnlocked: true,
      );
    }
    return const BillingActionResult(
      BillingActionStatus.unavailable,
      message: 'Purchases are unavailable.',
    );
  }

  @override
  Future<BillingActionResult> presentCustomerCenter() async =>
      const BillingActionResult(BillingActionStatus.success);
}

class _FakeExportFileService extends ProjectFileService {
  final List<(ExportFormat, double?)> saved = [];
  final List<ExportOptions> savedOptions = [];
  final List<VectorDocument> savedDocs = [];
  final List<(ExportFormat, double?)> shared = [];
  final List<VectorDocument> sharedDocs = [];

  @override
  Future<bool> saveDocument(
    VectorDocument doc,
    ExportFormat format, {
    double? exportDpi,
    ExportOptions options = const ExportOptions(),
  }) async {
    saved.add((format, exportDpi));
    savedOptions.add(options);
    savedDocs.add(doc);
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
    sharedDocs.add(doc);
  }
}

ColorPalette _palette(String id) => ColorPalette(
      id: id,
      name: 'Palette $id',
      preset: 'analogous',
      baseColor: '#4F7DF3',
      colors: const ['#4F7DF3', '#7C3AED'],
    );

Future<StudioController> _controller(
  _FakeBillingService billing, {
  ProjectFileService? fileService,
}) async {
  final controller = StudioController(
    store: _MemoryProjectStore(),
    billingService: billing,
    fileService: fileService,
  );
  await controller.init();
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('free tier allows 3 pages while Pro allows unlimited pages', () async {
    final freeBilling = _FakeBillingService();
    final free = await _controller(freeBilling);
    addTearDown(free.dispose);
    await free.createCustomProject(
      name: 'Pages',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    for (var i = 0; i < kFreeMaxPages - 1; i++) {
      expect(
        await free.createPage(name: 'Page ${i + 2}', width: 800, height: 600),
        isTrue,
      );
    }
    expect(free.doc.pages.length, kFreeMaxPages);
    expect(free.canAddPage, isFalse);
    expect(
      await free.createPage(name: 'Over Limit', width: 800, height: 600),
      isFalse,
    );
    final duplicatePaywallStart = freeBilling.paywallCalls;
    expect(await free.duplicatePage(free.doc.pages.first.id), isFalse);
    expect(free.doc.pages.length, kFreeMaxPages);
    expect(freeBilling.paywallCalls, greaterThan(duplicatePaywallStart));

    final proBilling = _FakeBillingService(brushBundleUnlocked: true);
    final pro = await _controller(proBilling);
    addTearDown(pro.dispose);
    await pro.createCustomProject(
      name: 'Pro Pages',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    for (var i = 0; i < 5; i++) {
      expect(
        await pro.createPage(name: 'Pro Page ${i + 2}', width: 800, height: 600),
        isTrue,
      );
    }
    expect(pro.doc.pages.length, 6);
    expect(pro.canAddPage, isTrue);
    expect(await pro.duplicatePage(pro.doc.pages.first.id), isTrue);
    expect(pro.doc.pages.length, 7);
    expect(pro.doc.pages[1].name, 'Page 1 Copy');
  });

  test('free tier caps custom palettes at 3 while Pro is unlimited', () async {
    final freeBilling = _FakeBillingService();
    final free = await _controller(freeBilling);
    addTearDown(free.dispose);
    await free.createCustomProject(
      name: 'Palettes',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    for (var i = 0; i < kFreeMaxPalettes; i++) {
      expect(await free.addPalette(_palette('p$i')), isTrue);
    }
    expect(free.doc.palettes.length, kFreeMaxPalettes);
    expect(free.canAddPalette, isFalse);
    expect(await free.addPalette(_palette('over')), isFalse);
    expect(free.doc.palettes.length, kFreeMaxPalettes);
    expect(freeBilling.paywallCalls, greaterThan(0));

    final proBilling = _FakeBillingService(brushBundleUnlocked: true);
    final pro = await _controller(proBilling);
    addTearDown(pro.dispose);
    await pro.createCustomProject(
      name: 'Pro Palettes',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    for (var i = 0; i < 5; i++) {
      expect(await pro.addPalette(_palette('pro$i')), isTrue);
    }
    expect(pro.doc.palettes.length, 5);
    expect(pro.canAddPalette, isTrue);
  });

  test('free tier caps px/dp canvas at 3200 px and physical canvas at A4/Letter 300 DPI',
      () async {
    final freeBilling = _FakeBillingService();
    final free = await _controller(freeBilling);
    addTearDown(free.dispose);
    await free.createCustomProject(
      name: 'Pixel 2K',
      width: 2560,
      height: 1440,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    expect(free.doc.artboard.width, 2560);
    expect(free.doc.artboard.height, 1440);

    // QHD+ phone wallpaper 1440x3200 fits within the 3200 px longest-side cap.
    await free.returnToWelcome();
    await free.createCustomProject(
      name: 'Phone Wallpaper',
      width: 1440,
      height: 3200,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    expect(free.doc.name, 'Phone Wallpaper');

    // 4K canvas exceeds the free px/dp 3200 px limit.
    final before4k = free.doc.id;
    await free.returnToWelcome();
    await free.createCustomProject(
      name: 'Pixel 4K',
      width: 3840,
      height: 2160,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    expect(free.doc.id, before4k);
    expect(free.showWelcome, isTrue);
    expect(freeBilling.paywallCalls, greaterThan(0));
    expect(await free.createPage(name: '4K Page', width: 3840, height: 2160),
        isFalse);

    // A4 (210 x 297 mm) at 300 DPI fits Free.
    final a4W = pxFromUnit(210, LengthUnit.mm, dpi: 300);
    final a4H = pxFromUnit(297, LengthUnit.mm, dpi: 300);
    await free.returnToWelcome();
    await free.createCustomProject(
      name: 'A4 300',
      width: a4W,
      height: a4H,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
      unit: LengthUnit.mm,
      dpi: 300,
    );
    expect(free.doc.name, 'A4 300');
    expect(free.doc.artboard.width, closeTo(a4W, 1));
    expect(free.doc.artboard.height, closeTo(a4H, 1));

    // US Letter at 300 DPI also fits Free.
    await free.returnToWelcome();
    await free.createCustomProject(
      name: 'Letter 300',
      width: pxFromUnit(215.9, LengthUnit.mm, dpi: 300),
      height: pxFromUnit(279.4, LengthUnit.mm, dpi: 300),
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
      unit: LengthUnit.mm,
      dpi: 300,
    );
    expect(free.doc.name, 'Letter 300');

    // A3 at 150 DPI exceeds the A4/Letter physical limit.
    final beforeA3 = free.doc.id;
    final paywallBeforeA3 = freeBilling.paywallCalls;
    await free.returnToWelcome();
    await free.createCustomProject(
      name: 'A3 150',
      width: pxFromUnit(297, LengthUnit.mm, dpi: 150),
      height: pxFromUnit(420, LengthUnit.mm, dpi: 150),
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
      unit: LengthUnit.mm,
      dpi: 150,
    );
    expect(free.doc.id, beforeA3);
    expect(freeBilling.paywallCalls, greaterThan(paywallBeforeA3));

    // A4 above 300 DPI (e.g. 600 DPI) requires Pro.
    final paywallBeforeDpi = freeBilling.paywallCalls;
    await free.returnToWelcome();
    await free.createCustomProject(
      name: 'A4 600',
      width: pxFromUnit(210, LengthUnit.mm, dpi: 600),
      height: pxFromUnit(297, LengthUnit.mm, dpi: 600),
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
      unit: LengthUnit.mm,
      dpi: 600,
    );
    expect(free.doc.id, beforeA3);
    expect(freeBilling.paywallCalls, greaterThan(paywallBeforeDpi));

    // A2 at 300 DPI is larger than A4/Letter and requires Pro.
    final paywallBeforeA2 = freeBilling.paywallCalls;
    await free.returnToWelcome();
    await free.createCustomProject(
      name: 'A2 300',
      width: pxFromUnit(420, LengthUnit.mm, dpi: 300),
      height: pxFromUnit(594, LengthUnit.mm, dpi: 300),
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
      unit: LengthUnit.mm,
      dpi: 300,
    );
    expect(free.doc.id, beforeA3);
    expect(freeBilling.paywallCalls, greaterThan(paywallBeforeA2));

    final proBilling = _FakeBillingService(brushBundleUnlocked: true);
    final pro = await _controller(proBilling);
    addTearDown(pro.dispose);
    await pro.createCustomProject(
      name: 'Pro Large',
      width: 6000,
      height: 5000,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    expect(pro.doc.artboard.width, 6000);
    expect(pro.doc.artboard.height, 5000);
    await pro.createCustomProject(
      name: 'Pro A2 300',
      width: pxFromUnit(420, LengthUnit.mm, dpi: 300),
      height: pxFromUnit(594, LengthUnit.mm, dpi: 300),
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
      unit: LengthUnit.mm,
      dpi: 300,
    );
    expect(pro.doc.name, 'Pro A2 300');
  });

  test('existing large documents stay openable and editable in free tier',
      () async {
    final free = await _controller(_FakeBillingService());
    addTearDown(free.dispose);
    final huge = createBlankDocument(6000, 5000);
    await free.openDocument(huge);
    expect(free.doc.artboard.width, 6000);
    expect(free.doc.artboard.height, 5000);
  });

  test('free physical projects default to 150 DPI and allow up to 300 DPI',
      () async {
    final freeBilling = _FakeBillingService();
    final free = await _controller(freeBilling);
    addTearDown(free.dispose);
    await free.createCustomProject(
      name: 'Free Default',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
      unit: LengthUnit.cm,
    );
    expect(free.doc.artboard.dpi, kFreeDefaultDpi);

    await free.returnToWelcome();
    await free.createCustomProject(
      name: 'Free 300 DPI',
      width: pxFromUnit(210, LengthUnit.mm, dpi: 300),
      height: pxFromUnit(297, LengthUnit.mm, dpi: 300),
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
      unit: LengthUnit.mm,
      dpi: 300,
    );
    expect(free.doc.name, 'Free 300 DPI');
    expect(free.doc.artboard.dpi, 300);

    await free.returnToWelcome();
    await free.createCustomProject(
      name: 'Free 600 DPI',
      width: pxFromUnit(210, LengthUnit.mm, dpi: 600),
      height: pxFromUnit(297, LengthUnit.mm, dpi: 600),
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
      unit: LengthUnit.mm,
      dpi: 600,
    );
    expect(freeBilling.paywallCalls, greaterThan(0));
    expect(free.doc.name, 'Free 300 DPI');
    expect(free.showWelcome, isTrue);

    // px/dp documents ignore DPI; 2K canvas size still fits at 600 DPI.
    await free.createCustomProject(
      name: 'Free PX 600 DPI',
      width: 2560,
      height: 1440,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
      unit: LengthUnit.px,
      dpi: 600,
    );
    expect(free.doc.name, 'Free PX 600 DPI');
    expect(free.doc.artboard.dpi, 600);

    final proBilling = _FakeBillingService(brushBundleUnlocked: true);
    final pro = await _controller(proBilling);
    addTearDown(pro.dispose);
    await pro.createCustomProject(
      name: 'Pro 600 DPI',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
      unit: LengthUnit.cm,
      dpi: 600,
    );
    expect(pro.doc.name, 'Pro 600 DPI');
    expect(pro.doc.artboard.dpi, 600);
  });

  test('free tier caps physical export DPI at 300 while Pro allows more',
      () async {
    final freeFiles = _FakeExportFileService();
    final free = await _controller(
      _FakeBillingService(),
      fileService: freeFiles,
    );
    addTearDown(free.dispose);
    await free.createCustomProject(
      name: 'Physical Export',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
      unit: LengthUnit.cm,
    );
    await free.exportArtwork(
      ExportFormat.png,
      dpi: 600,
      action: ExportAction.save,
    );
    await free.exportArtwork(
      ExportFormat.pdf,
      dpi: 300,
      action: ExportAction.share,
    );
    expect(freeFiles.saved, [(ExportFormat.png, 300.0)]);
    expect(freeFiles.shared, [(ExportFormat.pdf, 300.0)]);
    expect(free.maxExportDpi, kFreeMaxExportDpi);

    await free.setDefaultDpi(600);
    expect(free.settings.defaultDpi, isNull);
    await free.setDefaultDpi(300);
    expect(free.settings.defaultDpi, 300);
    await free.setDefaultDpi(150);
    expect(free.settings.defaultDpi, 150);

    final proBilling = _FakeBillingService(brushBundleUnlocked: true);
    final proFiles = _FakeExportFileService();
    final pro = await _controller(proBilling, fileService: proFiles);
    addTearDown(pro.dispose);
    await pro.createCustomProject(
      name: 'Pro Physical Export',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
      unit: LengthUnit.cm,
    );
    await pro.exportArtwork(
      ExportFormat.png,
      dpi: 600,
      action: ExportAction.save,
    );
    await pro.setDefaultDpi(600);
    expect(proFiles.saved, [(ExportFormat.png, 600.0)]);
    expect(pro.settings.defaultDpi, 600);
    expect(pro.maxExportDpi, kMaxExportDpi);
  });

  test('free tier caps px/dp exports at 3200 px longest side', () async {
    final freeFiles = _FakeExportFileService();
    final free = await _controller(
      _FakeBillingService(),
      fileService: freeFiles,
    );
    addTearDown(free.dispose);
    await free.createCustomProject(
      name: 'Pixel Export',
      width: 1280,
      height: 800,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );

    // DPI is ignored for px/dp; high requested DPI scales down to 3200 px.
    await free.exportArtwork(
      ExportFormat.png,
      dpi: 600,
      action: ExportAction.save,
    );
    expect(freeFiles.saved.last, (ExportFormat.png, 375.0));
    expect(freeFiles.savedOptions.last.outputWidth, 3200);
    expect(freeFiles.savedOptions.last.outputHeight, 2000);

    // Explicit 4K output is capped to 3200 px longest side for Free.
    await free.exportArtwork(
      ExportFormat.png,
      dpi: 600,
      action: ExportAction.save,
      options: const ExportOptions(outputWidth: 3840, outputHeight: 2160),
    );
    expect(freeFiles.savedOptions.last.outputWidth, 3200);
    expect(freeFiles.savedOptions.last.outputHeight, 1800);

    // Output already within 3200 px is allowed at its native pixel size.
    await free.exportArtwork(
      ExportFormat.png,
      dpi: 300,
      action: ExportAction.save,
    );
    expect(freeFiles.saved.last, (ExportFormat.png, 300.0));
    expect(freeFiles.savedOptions.last.hasExplicitOutputSize, isFalse);

    final proFiles = _FakeExportFileService();
    final pro = await _controller(
      _FakeBillingService(brushBundleUnlocked: true),
      fileService: proFiles,
    );
    addTearDown(pro.dispose);
    await pro.createCustomProject(
      name: 'Pro Pixel Export',
      width: 1280,
      height: 800,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    await pro.exportArtwork(
      ExportFormat.png,
      dpi: 600,
      action: ExportAction.save,
      options: const ExportOptions(outputWidth: 3840, outputHeight: 2160),
    );
    expect(proFiles.savedOptions.last.outputWidth, 3840);
    expect(proFiles.savedOptions.last.outputHeight, 2160);
  });

  test('free tier exports selected objects cropped with transparent background',
      () async {
    final billing = _FakeBillingService();
    final files = _FakeExportFileService();
    final controller = await _controller(billing, fileService: files);
    addTearDown(controller.dispose);
    await controller.createCustomProject(
      name: 'Sticker Sheet',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final layerId = controller.doc.layers.first.id;
    final sticker = RectObject(
      id: 'sticker',
      name: 'Fox Sticker',
      layerId: layerId,
      visible: true,
      locked: false,
      style: const ObjectStyle(strokeEnabled: false),
      x: 100,
      y: 120,
      width: 80,
      height: 50,
    );
    final other = RectObject(
      id: 'other',
      name: 'Other Sticker',
      layerId: layerId,
      visible: true,
      locked: false,
      style: const ObjectStyle(strokeEnabled: false),
      x: 400,
      y: 300,
      width: 120,
      height: 90,
    );
    controller.addObject(sticker);
    controller.addObject(other, select: false);
    controller.selectObjects(['sticker']);

    final paywallCalls = billing.paywallCalls;
    expect(
      await controller.exportArtwork(
        ExportFormat.png,
        selectionOnly: true,
        // Selection exports ignore batch mode even if a caller passes it.
        options: const ExportOptions(batchAllPages: true),
      ),
      isTrue,
    );
    expect(billing.paywallCalls, paywallCalls);
    expect(files.savedDocs, hasLength(1));
    final exportedDoc = files.savedDocs.single;
    expect(exportedDoc.name, 'Fox Sticker');
    expect(exportedDoc.artboard.width, 80);
    expect(exportedDoc.artboard.height, 50);
    expect(exportedDoc.artboard.transparentBackground, isTrue);
    expect(exportedDoc.objects, hasLength(1));
    final exportedSticker = exportedDoc.objects.single as RectObject;
    expect(exportedSticker.id, 'sticker');
    expect(exportedSticker.x, 0);
    expect(exportedSticker.y, 0);
    expect(files.savedOptions.single.batchAllPages, isFalse);
    // The original page, selection, and objects stay untouched.
    expect(controller.doc.artboard.width, 800);
    expect(controller.doc.objects, hasLength(2));
    expect(controller.selectedObjectIds, ['sticker']);

    // Stroke overflow is included in the crop bounds so strokes are not cut.
    final stroked = RectObject(
      id: 'stroked',
      name: 'Stroked Sticker',
      layerId: layerId,
      visible: true,
      locked: false,
      style: const ObjectStyle(strokeEnabled: true, strokeWidth: 10),
      x: 100,
      y: 120,
      width: 80,
      height: 50,
    );
    controller.addObject(stroked);
    expect(
      await controller.exportArtwork(ExportFormat.svg, selectionOnly: true),
      isTrue,
    );
    final strokedDoc = files.savedDocs.last;
    expect(strokedDoc.artboard.width, 90);
    expect(strokedDoc.artboard.height, 60);
    final exportedStroke = strokedDoc.objects.single as RectObject;
    expect(exportedStroke.x, 5);
    expect(exportedStroke.y, 5);

    // Sharing and printing route through the same cropped document.
    controller.selectObjects(['sticker']);
    expect(
      await controller.exportArtwork(
        ExportFormat.png,
        action: ExportAction.share,
        selectionOnly: true,
      ),
      isTrue,
    );
    expect(files.sharedDocs.single.artboard.width, 80);

    // Without a selection the export is refused without writing a file.
    final savedCount = files.saved.length;
    controller.clearSelection();
    expect(
      await controller.exportArtwork(
        ExportFormat.png,
        selectionOnly: true,
      ),
      isFalse,
    );
    expect(files.saved.length, savedCount);
  });

  test('free tier limits custom font imports to 1 while Pro is unlimited',
      () async {
    final bytes = File('assets/fonts/Oswald-400.ttf').readAsBytesSync();
    FontManager.instance.resetCustomFontsForTesting();
    addTearDown(FontManager.instance.resetCustomFontsForTesting);
    final first = await FontManager.instance.importCustomFont(
      name: 'Free Font One',
      bytes: bytes,
    );
    expect(first.isCustom, isTrue);
    await expectLater(
      FontManager.instance.importCustomFont(
        name: 'Free Font Two',
        bytes: bytes,
      ),
      throwsA(isA<FormatException>()),
    );
    FontManager.instance.setProUnlocked(true, owner: 'test');
    final second = await FontManager.instance.importCustomFont(
      name: 'Free Font Two',
      bytes: bytes,
    );
    expect(second.isCustom, isTrue);
    FontManager.instance.clearProUnlocked('test');
    expect(FontManager.instance.proUnlocked, isFalse);
  });

  testWidgets('studio header shows PRO badge only while Pro plan is active',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final billing = _FakeBillingService();
    final controller = await _controller(billing);
    addTearDown(controller.dispose);
    await controller.createCustomProject(
      name: 'Header Check',
      width: 600,
      height: 400,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => StudioScreen(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('header-pro-badge')), findsNothing);
    expect(tester.takeException(), isNull);

    billing.brushBundleUnlocked = true;
    billing.notifyListeners();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('header-pro-badge')), findsOneWidget);
    expect(tester.takeException(), isNull);

    billing.brushBundleUnlocked = false;
    billing.notifyListeners();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('header-pro-badge')), findsNothing);
  });

  testWidgets('export dialog caps free physical-unit exports at 300 DPI',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final billing = _FakeBillingService();
    final controller = await _controller(billing);
    addTearDown(controller.dispose);
    final doc = createBlankDocument(600, 400).copyWith(
      artboard: const Artboard(
        width: 600,
        height: 400,
        backgroundColor: '#FFFFFF',
        transparentBackground: false,
        unit: LengthUnit.cm,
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
                key: const ValueKey('open-free-export'),
                onPressed: () async {
                  request = await showExportDialog(
                    context,
                    doc: doc,
                    controller: controller,
                  );
                },
                child: const Text('Open Free Export'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open-free-export')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('export-dpi-field')))
          .controller!
          .text,
      '300',
    );
    expect(find.byKey(const ValueKey('export-dpi-limit-hint')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('export-dpi-field')),
      '600',
    );
    await tester.pump();
    expect(
      find.byKey(const ValueKey('export-dpi-limit-message')),
      findsOneWidget,
    );
    final confirm = tester.widget<FilledButton>(
      find.byKey(const ValueKey('export-confirm')),
    );
    expect(confirm.onPressed, isNull);

    await tester.tap(find.byKey(const ValueKey('export-dpi-card-600')));
    await tester.pumpAndSettle();
    expect(billing.paywallCalls, greaterThan(0));
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('export-dpi-field')))
          .controller!
          .text,
      '600',
    );

    // Restore a valid free DPI and submit.
    await tester.tap(find.byKey(const ValueKey('export-dpi-card-300')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('export-confirm')));
    await tester.pumpAndSettle();
    expect(request, isNotNull);
    expect(request!.dpi, 300);
  });

  testWidgets('free px export allows FHD/2K/QHD+ and caps at 3200 px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final billing = _FakeBillingService();
    final controller = await _controller(billing);
    addTearDown(controller.dispose);
    await controller.createCustomProject(
      name: 'Full HD Export',
      width: 1280,
      height: 800,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    ExportRequest? request;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const ValueKey('open-hd-export'),
                onPressed: () async {
                  request = await showExportDialog(
                    context,
                    doc: controller.doc,
                    controller: controller,
                  );
                },
                child: const Text('Open HD Export'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open-hd-export')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('export-dpi-field')), findsNothing);
    expect(find.byKey(const ValueKey('export-pixel-limit-hint')), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('export-width-field')))
          .controller!
          .text,
      '1280',
    );
    await tester.enterText(
      find.byKey(const ValueKey('export-width-field')),
      '1920',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('export-aspect-lock')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('export-height-field')),
      '1080',
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('export-pixel-limit-message')), findsNothing);
    final resolutionBadge = find.byKey(
      const ValueKey('export-resolution-label'),
    );
    expect(resolutionBadge, findsOneWidget);
    expect(
      tester
          .widget<Text>(
            find.descendant(of: resolutionBadge, matching: find.byType(Text)),
          )
          .data,
      'FHD',
    );
    expect(find.textContaining('(FHD)'), findsOneWidget);
    var confirm = tester.widget<FilledButton>(
      find.byKey(const ValueKey('export-confirm')),
    );
    expect(confirm.onPressed, isNotNull);

    // 2K (2560x1440) is still allowed on Free.
    await tester.enterText(
      find.byKey(const ValueKey('export-width-field')),
      '2560',
    );
    await tester.enterText(
      find.byKey(const ValueKey('export-height-field')),
      '1440',
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('export-pixel-limit-message')), findsNothing);
    expect(
      tester
          .widget<Text>(
            find.descendant(of: resolutionBadge, matching: find.byType(Text)),
          )
          .data,
      '2K',
    );
    confirm = tester.widget<FilledButton>(
      find.byKey(const ValueKey('export-confirm')),
    );
    expect(confirm.onPressed, isNotNull);

    // QHD+ phone wallpaper 1440x3200 is still allowed on Free.
    await tester.enterText(
      find.byKey(const ValueKey('export-width-field')),
      '1440',
    );
    await tester.enterText(
      find.byKey(const ValueKey('export-height-field')),
      '3200',
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('export-pixel-limit-message')), findsNothing);
    confirm = tester.widget<FilledButton>(
      find.byKey(const ValueKey('export-confirm')),
    );
    expect(confirm.onPressed, isNotNull);

    // 4K requires Pro.
    await tester.enterText(
      find.byKey(const ValueKey('export-width-field')),
      '3840',
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('export-pixel-limit-message')), findsOneWidget);
    confirm = tester.widget<FilledButton>(
      find.byKey(const ValueKey('export-confirm')),
    );
    expect(confirm.onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('export-pixel-unlock')));
    await tester.pumpAndSettle();
    expect(billing.paywallCalls, greaterThan(0));

    // Back to FHD and submit.
    await tester.enterText(
      find.byKey(const ValueKey('export-width-field')),
      '1920',
    );
    await tester.enterText(
      find.byKey(const ValueKey('export-height-field')),
      '1080',
    );
    await tester.pump();
    confirm = tester.widget<FilledButton>(
      find.byKey(const ValueKey('export-confirm')),
    );
    expect(confirm.onPressed, isNotNull);
    await tester.tap(find.byKey(const ValueKey('export-confirm')));
    await tester.pumpAndSettle();
    expect(request, isNotNull);
    expect(request!.options.outputWidth, 1920);
    expect(request!.options.outputHeight, 1080);
  });
}
