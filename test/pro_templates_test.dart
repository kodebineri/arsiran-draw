import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:arsiran_draw/core/billing_service.dart';
import 'package:arsiran_draw/core/pro_assets.dart';
import 'package:arsiran_draw/core/pro_license.dart';
import 'package:arsiran_draw/core/pro_templates.dart';
import 'package:arsiran_draw/core/project_store.dart';
import 'package:arsiran_draw/core/renderer.dart' show drawDocumentContent;
import 'package:arsiran_draw/core/svg_export.dart';
import 'package:arsiran_draw/core/templates.dart';
import 'package:arsiran_draw/main.dart';
import 'package:arsiran_draw/models/vector.dart';
import 'package:arsiran_draw/state/studio_controller.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('pro template catalog has 25-40 job templates across all categories', () {
    expect(proProjectTemplates.length, inInclusiveRange(25, 40));
    expect(
      proProjectTemplates.map((t) => t.id).toSet().length,
      proProjectTemplates.length,
    );
    expect(
      proProjectTemplates.map((t) => t.proCategory).toSet(),
      ProTemplateCategory.values.toSet(),
    );
    for (final template in proProjectTemplates) {
      expect(template.isPro, isTrue);
      expect(template.title.trim(), isNotEmpty, reason: template.id);
      expect(template.description.trim(), isNotEmpty, reason: template.id);
      final doc = template.createDocument();
      expect(doc.name, template.title, reason: template.id);
      expect(doc.artboard.width, template.width, reason: template.id);
      expect(doc.artboard.height, template.height, reason: template.id);
      expect(doc.objects, isNotEmpty, reason: template.id);
      expect(doc.layers, isNotEmpty, reason: template.id);
      expect(
        doc.attributions,
        isEmpty,
        reason: '${template.id} is Pro-licensed and needs no attribution',
      );
      if (template.paletteId != null) {
        expect(
          doc.palettes.any((p) => p.id == template.paletteId),
          isTrue,
          reason: '${template.id} should bundle its curated palette',
        );
      }
      final svg = serializeDocumentToSvg(doc);
      expect(svg, contains('<svg'), reason: template.id);
      expect(
        svg.contains('<path') ||
            svg.contains('<rect') ||
            svg.contains('<ellipse'),
        isTrue,
        reason: template.id,
      );
    }
  });

  test('art prints include full-bleed artboards and trim guides', () {
    final prints = proProjectTemplates
        .where((t) => t.proCategory == ProTemplateCategory.artPrints)
        .toList();
    expect(prints.length, 4);
    for (final template in prints) {
      final doc = template.createDocument();
      final vertical = doc.guides.where((g) => g.vertical).toList();
      final horizontal = doc.guides.where((g) => !g.vertical).toList();
      expect(vertical.length, 2, reason: template.id);
      expect(horizontal.length, 2, reason: template.id);
      expect(doc.artboard.dpi, lessThanOrEqualTo(150), reason: template.id);
      expect(
        doc.objects.whereType<RectObject>().any(
              (o) =>
                  o.x == 0 &&
                  o.y == 0 &&
                  o.width == doc.artboard.width &&
                  o.height == doc.artboard.height,
            ),
        isTrue,
        reason: '${template.id} should cover the full bleed artboard',
      );
    }
  });

  test('curated vector packs and palettes are complete and licensed', () {
    expect(proVectorPacks.length, 8);
    expect(proPalettes.length, 8);
    expect(
      proPalettes.map((p) => p.id).toSet().length,
      proPalettes.length,
    );
    for (final pack in proVectorPacks) {
      expect(pack.name.trim(), isNotEmpty, reason: pack.id);
      expect(pack.description.trim(), isNotEmpty, reason: pack.id);
      expect(proPalettes.any((p) => p.id == pack.paletteId), isTrue);
      final doc = buildProPackDocument(pack);
      expect(doc.name, pack.name);
      expect(doc.objects, isNotEmpty, reason: pack.id);
      expect(doc.palettes.single.id, pack.paletteId);
      expect(doc.attributions, isEmpty);
      final svg = serializeDocumentToSvg(doc);
      expect(svg, contains('<svg'), reason: pack.id);
      expect(svg.contains('<rect') || svg.contains('<path'), isTrue, reason: pack.id);
    }
    expect(proAssetLicenseSummary, contains('No attribution required'));
    expect(proAssetLicensePermitted, isNotEmpty);
    expect(proAssetLicenseRestrictions, isNotEmpty);
    expect(
      proAssetLicensePermitted.join(' ').toLowerCase(),
      contains('commercial'),
    );
  });

  test('opening Pro templates and packs requires the Pro entitlement', () async {
    final fake = _FakeBillingService();
    final controller = StudioController(
      store: _MemoryProjectStore(),
      billingService: fake,
    );
    addTearDown(controller.dispose);
    await controller.init();

    final freeTemplate = projectTemplates.first;
    expect(await controller.openTemplate(freeTemplate), isTrue);
    expect(fake.paywallCalls, 0);
    expect(controller.doc.name, freeTemplate.title);

    final proTemplate = proProjectTemplates.firstWhere(
      (t) => t.proCategory == ProTemplateCategory.artPrints,
    );
    expect(await controller.openTemplate(proTemplate), isFalse);
    expect(fake.paywallCalls, 1);
    expect(controller.doc.name, freeTemplate.title);

    fake.unlockOnPaywall = true;
    expect(await controller.openTemplate(proTemplate), isTrue);
    expect(fake.paywallCalls, 2);
    expect(controller.doc.name, proTemplate.title);
    expect(controller.doc.palettes.single.id, proTemplate.paletteId);
    expect(controller.showWelcome, isFalse);

    fake.brushBundleUnlocked = false;
    fake.unlockOnPaywall = false;
    fake.notifyListeners();
    expect(await controller.openProPack(proVectorPacks.first), isFalse);
    expect(fake.paywallCalls, 3);
    fake.unlockOnPaywall = true;
    expect(await controller.openProPack(proVectorPacks.first), isTrue);
    expect(fake.paywallCalls, 4);
    expect(controller.doc.name, proVectorPacks.first.name);
  });

  test('every Pro template and pack paints to a canvas without errors', () {
    final docs = [
      for (final template in proProjectTemplates) template.createDocument(),
      for (final pack in proVectorPacks) buildProPackDocument(pack),
    ];
    for (final doc in docs) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      drawDocumentContent(canvas, doc);
      final picture = recorder.endRecording();
      final image = picture.toImageSync(180, 180);
      expect(image.width, 180, reason: doc.name);
      image.dispose();
      picture.dispose();
    }
  });

  testWidgets('welcome Pro library shows license, categories, templates and packs',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fake = _FakeBillingService(brushBundleUnlocked: true);
    final controller = StudioController(
      store: _MemoryProjectStore(),
      billingService: fake,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(ArsiranApp(controller: controller));
    await tester.pumpAndSettle();

    final proTab = find.byKey(const ValueKey('template-library-pro'));
    await tester.ensureVisible(proTab);
    await tester.pumpAndSettle();
    await tester.tap(proTab);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('pro-template-library')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('pro-license-banner')), findsOneWidget);
    expect(find.text('Curated Vector Packs & Palettes'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('pro-template-category-artPrints')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('pro-license-open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pro-license-dialog')), findsOneWidget);
    expect(find.text('Pro Asset License'), findsWidgets);
    expect(find.text(proAssetLicenseSummary), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pro-license-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pro-license-dialog')), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('pro-template-category-artPrints')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('pro-template-pro-print-gallery')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('pro-template-pro-sticker-retro')),
      findsNothing,
    );

    final pack = find.byKey(const ValueKey('pro-pack-pack-doodle-stickers'));
    await tester.ensureVisible(pack);
    await tester.pumpAndSettle();
    await tester.tap(pack);
    await tester.pumpAndSettle();
    expect(controller.showWelcome, isFalse);
    expect(controller.doc.name, 'Doodle Sticker Pack');
    expect(controller.doc.palettes, isNotEmpty);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });
}
