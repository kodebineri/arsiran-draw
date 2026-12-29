import 'dart:io';

import 'package:arsiran_draw/core/file_service.dart';
import 'package:arsiran_draw/core/font_manager.dart';
import 'package:arsiran_draw/core/free_limits.dart';
import 'package:arsiran_draw/core/project_store.dart';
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
  final List<(ExportFormat, double?)> shared = [];

  @override
  Future<bool> saveDocument(
    VectorDocument doc,
    ExportFormat format, {
    double? exportDpi,
    ExportOptions options = const ExportOptions(),
  }) async {
    saved.add((format, exportDpi));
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
    expect(free.doc.pages.length, kFreeMaxPages);
    expect(freeBilling.paywallCalls, greaterThan(0));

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

  test('free tier caps canvas at 4096 px while Pro offers larger sizes',
      () async {
    final freeBilling = _FakeBillingService();
    final free = await _controller(freeBilling);
    addTearDown(free.dispose);
    await free.createCustomProject(
      name: 'At Limit',
      width: kFreeMaxCanvasPixels,
      height: kFreeMaxCanvasPixels,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    expect(free.doc.artboard.width, kFreeMaxCanvasPixels);
    expect(free.doc.artboard.height, kFreeMaxCanvasPixels);

    final beforeId = free.doc.id;
    await free.createCustomProject(
      name: 'Too Large',
      width: kFreeMaxCanvasPixels + 1,
      height: 1000,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    expect(free.doc.id, beforeId);
    expect(freeBilling.paywallCalls, greaterThan(0));
    expect(
      await free.createPage(
        name: 'Large Page',
        width: kFreeMaxCanvasPixels + 1,
        height: 1000,
      ),
      isFalse,
    );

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

  test('free tier custom projects default to 150 DPI and gate 300 DPI',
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
    );
    expect(free.doc.artboard.dpi, kFreeMaxExportDpi);

    await free.returnToWelcome();
    await free.createCustomProject(
      name: 'Free 300 DPI',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
      dpi: 300,
    );
    expect(freeBilling.paywallCalls, greaterThan(0));
    expect(free.doc.name, 'Free Default');
    expect(free.showWelcome, isTrue);

    final proBilling = _FakeBillingService(brushBundleUnlocked: true);
    final pro = await _controller(proBilling);
    addTearDown(pro.dispose);
    await pro.createCustomProject(
      name: 'Pro 300 DPI',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
      dpi: 300,
    );
    expect(pro.doc.name, 'Pro 300 DPI');
    expect(pro.doc.artboard.dpi, 300);
  });

  test('free tier caps export DPI at 150 while Pro allows more', () async {
    final freeFiles = _FakeExportFileService();
    final free = await _controller(
      _FakeBillingService(),
      fileService: freeFiles,
    );
    addTearDown(free.dispose);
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
    expect(freeFiles.saved, [(ExportFormat.png, 150.0)]);
    expect(freeFiles.shared, [(ExportFormat.pdf, 150.0)]);
    expect(free.maxExportDpi, kFreeMaxExportDpi);

    await free.setDefaultDpi(300);
    expect(free.settings.defaultDpi, isNull);
    await free.setDefaultDpi(150);
    expect(free.settings.defaultDpi, 150);

    final proBilling = _FakeBillingService(brushBundleUnlocked: true);
    final proFiles = _FakeExportFileService();
    final pro = await _controller(proBilling, fileService: proFiles);
    addTearDown(pro.dispose);
    await pro.exportArtwork(
      ExportFormat.png,
      dpi: 600,
      action: ExportAction.save,
    );
    await pro.setDefaultDpi(300);
    expect(proFiles.saved, [(ExportFormat.png, 600.0)]);
    expect(pro.settings.defaultDpi, 300);
    expect(pro.maxExportDpi, kMaxExportDpi);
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

  testWidgets('export dialog defaults free exports to 150 DPI and blocks higher',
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
      '150',
    );
    expect(find.byKey(const ValueKey('export-dpi-limit-hint')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('export-dpi-field')),
      '300',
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

    await tester.tap(find.byKey(const ValueKey('export-dpi-card-300')));
    await tester.pumpAndSettle();
    expect(billing.paywallCalls, greaterThan(0));
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('export-dpi-field')))
          .controller!
          .text,
      '300',
    );

    // Restore a valid free DPI and submit.
    await tester.tap(find.byKey(const ValueKey('export-dpi-card-150')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('export-confirm')));
    await tester.pumpAndSettle();
    expect(request, isNotNull);
    expect(request!.dpi, 150);
  });
}
