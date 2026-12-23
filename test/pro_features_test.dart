import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:arsiran_draw/core/billing_service.dart';
import 'package:arsiran_draw/core/brush_engine.dart';
import 'package:arsiran_draw/core/brush_presets.dart';
import 'package:arsiran_draw/core/geometry.dart';
import 'package:arsiran_draw/core/html_export.dart';
import 'package:arsiran_draw/core/pattern_fills.dart';
import 'package:arsiran_draw/core/project_store.dart';
import 'package:arsiran_draw/core/renderer.dart';
import 'package:arsiran_draw/core/sample_document.dart';
import 'package:arsiran_draw/core/svg_export.dart';
import 'package:arsiran_draw/models/vector.dart';
import 'package:arsiran_draw/state/studio_controller.dart';
import 'package:arsiran_draw/ui/brush_preview.dart';
import 'package:arsiran_draw/ui/studio_canvas.dart';
import 'package:arsiran_draw/ui/studio_screen.dart';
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
  BrushBundleOffer? get offer => const BrushBundleOffer(
        productIdentifier: 'lifetime',
        title: 'Arsiran Pro Lifetime',
        priceString: '\$9.99',
        packageIdentifier: 'lifetime',
      );

  @override
  Future<void> initialize() async {}

  @override
  Future<void> refreshCustomerInfo() async {}

  @override
  Future<void> loadOffer() async {}

  @override
  Future<BillingActionResult> purchaseBrushBundle() async =>
      const BillingActionResult(
        BillingActionStatus.cancelled,
        message: 'Purchase cancelled.',
      );

  @override
  Future<BillingActionResult> restorePurchases() async =>
      const BillingActionResult(
        BillingActionStatus.noPurchaseFound,
        message: 'No previous purchase found.',
      );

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

ObjectStyle _inkStyle({double width = 12}) => ObjectStyle(
      fillEnabled: false,
      strokeEnabled: true,
      strokeColor: '#111827',
      strokeWidth: width,
      strokeOpacity: 0.95,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('pro brush catalog has 24-36 presets across all six categories', () {
    expect(proBrushPresets.length, inInclusiveRange(24, 36));
    expect(
      proBrushPresets.map((p) => p.id).toSet().length,
      proBrushPresets.length,
    );
    expect(
      proBrushPresets.map((p) => p.category).toSet(),
      ProBrushCategory.values.toSet(),
    );
    for (final preset in proBrushPresets) {
      expect(preset.name.trim(), isNotEmpty, reason: preset.id);
      expect(preset.description.trim(), isNotEmpty, reason: preset.id);
    }
  });

  test('every pro brush builds real vector objects, not raster stamps', () {
    final points = [
      const Point(100, 100),
      const Point(140, 118),
      const Point(188, 112),
      const Point(230, 148),
      const Point(280, 160),
    ];
    final pressures = [0.25, 0.65, 0.9, 0.55, 0.3];
    final speeds = [0.2, 0.45, 0.15, 0.55, 0.8];
    for (final preset in proBrushPresets) {
      final objects = buildProBrushStroke(
        points: points,
        brush: preset,
        smoothing: 4,
        style: _inkStyle(width: 12),
        layerId: 'layer',
        pressures: pressures,
        speeds: speeds,
      );
      expect(objects, isNotEmpty, reason: preset.id);
      expect(
        objects.every((o) => o is PathObject),
        isTrue,
        reason: '${preset.id} should only create editable vector paths',
      );
      expect(
        objects.every((o) => o is! ImageObject),
        isTrue,
        reason: '${preset.id} must not create raster stamps',
      );
    }
  });

  test('pressure and speed change pro ribbon width', () {
    final preset = proBrushPresetById('super-taper')!;
    final points = [
      const Point(100, 200),
      const Point(160, 184),
      const Point(220, 184),
      const Point(280, 200),
    ];
    ObjectStyle style() => _inkStyle(width: 20);

    final lowPressure = buildProBrushStroke(
      points: points,
      brush: preset,
      smoothing: 4,
      style: style(),
      layerId: 'layer',
      pressures: List.filled(points.length, 0.15),
      speeds: List.filled(points.length, 0.2),
    ).first;
    final highPressure = buildProBrushStroke(
      points: points,
      brush: preset,
      smoothing: 4,
      style: style(),
      layerId: 'layer',
      pressures: List.filled(points.length, 0.95),
      speeds: List.filled(points.length, 0.2),
    ).first;
    expect(
      getObjectBounds(highPressure).height,
      greaterThan(getObjectBounds(lowPressure).height * 1.25),
    );

    final slow = buildProBrushStroke(
      points: points,
      brush: preset,
      smoothing: 4,
      style: style(),
      layerId: 'layer',
      pressures: List.filled(points.length, 0.7),
      speeds: List.filled(points.length, 0.05),
    ).first;
    final fast = buildProBrushStroke(
      points: points,
      brush: preset,
      smoothing: 4,
      style: style(),
      layerId: 'layer',
      pressures: List.filled(points.length, 0.7),
      speeds: List.filled(points.length, 0.95),
    ).first;
    expect(
      getObjectBounds(fast).height,
      lessThan(getObjectBounds(slow).height * 0.95),
    );
  });

  test('vector pattern catalog covers 12-20 presets in four families', () {
    expect(vectorPatternPresets.length, inInclusiveRange(12, 20));
    expect(
      vectorPatternPresets.map((p) => p.id).toSet().length,
      vectorPatternPresets.length,
    );
    expect(
      vectorPatternPresets.map((p) => p.category).toSet(),
      PatternCategory.values.toSet(),
    );
    for (final preset in vectorPatternPresets) {
      expect(preset.marks, isNotEmpty, reason: preset.id);
      expect(preset.name.trim(), isNotEmpty, reason: preset.id);
    }
  });

  test('pattern fill sanitizes, round-trips, exports and paints', () {
    const style = ObjectStyle(
      fillEnabled: true,
      fillType: FillType.pattern,
      fillColor: '#0F172A',
      fillOpacity: 0.8,
      fillPatternId: 'botanical-leaf',
      fillPatternScale: 1.5,
      fillPatternRotation: 30,
    );
    final restored = ObjectStyle.fromJson(style.toJson());
    expect(restored.fillType, FillType.pattern);
    expect(restored.fillPatternId, 'botanical-leaf');
    expect(restored.fillPatternScale, 1.5);
    expect(restored.fillPatternRotation, 30);

    final bad = ObjectStyle.fromJson({
      'fillType': 'pattern',
      'fillPatternId': '../../etc/passwd',
      'fillPatternScale': 99,
      'fillPatternRotation': -30,
    });
    expect(bad.fillPatternId, 'halftone-dots');
    expect(bad.fillPatternScale, 4);
    expect(bad.fillPatternRotation, 330);

    final doc = createBlankDocument(300, 220);
    final rect = RectObject(
      id: 'pattern-rect',
      name: 'Patterned Rect',
      layerId: doc.layers.first.id,
      visible: true,
      locked: false,
      style: style,
      x: 24,
      y: 24,
      width: 200,
      height: 150,
    );
    final withRect = doc.copyWith(objects: [rect]);
    final svg = serializeDocumentToSvg(withRect);
    expect(svg, contains('fill="url(#pat_pattern-rect)"'));
    expect(svg, contains('<pattern id="pat_pattern-rect"'));
    expect(svg, contains('patternTransform="rotate(30'));
    expect(svg, contains('id="pat_pattern-rect"'));
    final html = serializeDocumentToHtml(withRect);
    expect(html, contains('fill: url(#pat_pattern-rect)'));
    expect(html, contains('<pattern id="pat_pattern-rect"'));

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    paintVectorObject(canvas, rect);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(96, 96);
    expect(image.width, 96);
    image.dispose();
    picture.dispose();
    expect(parsePatternPath('M0 0 L10 0 L10 10 Z').getBounds().width, 10);
  });

  test('pro brushes and pattern fills are gated by entitlement', () async {
    final fake = _FakeBillingService();
    final controller = StudioController(
      store: _MemoryProjectStore(),
      billingService: fake,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Pro Gating',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );

    expect(await controller.selectProBrush('brush-pen'), isFalse);
    expect(fake.paywallCalls, 1);
    expect(controller.activeProBrush, isNull);

    fake.unlockOnPaywall = true;
    expect(await controller.selectProBrush('brush-pen'), isTrue);
    expect(fake.paywallCalls, 2);
    expect(controller.activeProBrush?.id, 'brush-pen');
    controller.setActiveBrush(BrushType.chalk);
    expect(controller.activeProBrush, isNull);

    final rect = RectObject(
      id: 'gate-rect',
      name: 'Gate Rect',
      layerId: controller.activeLayerId,
      visible: true,
      locked: false,
      style: const ObjectStyle(fillType: FillType.solid),
      x: 20,
      y: 20,
      width: 120,
      height: 80,
    );
    controller.addObject(rect);
    controller.selectObjects([rect.id]);

    // Relock and verify pattern selection presents the paywall and does not
    // apply while locked.
    fake.brushBundleUnlocked = false;
    fake.notifyListeners();
    fake.unlockOnPaywall = false;
    expect(await controller.selectPatternFill('wildflower'), isFalse);
    expect(controller.activeStyle.fillType, FillType.solid);
    final stillSolid = controller.doc.objects
        .whereType<RectObject>()
        .firstWhere((o) => o.id == 'gate-rect');
    expect(stillSolid.style.fillType, FillType.solid);

    fake.unlockOnPaywall = true;
    expect(await controller.selectPatternFill('botanical-leaf'), isTrue);
    expect(controller.activeStyle.fillType, FillType.pattern);
    expect(controller.activeStyle.fillPatternId, 'botanical-leaf');
    controller.updateActiveStyle(fillPatternScale: 2.5);
    controller.updateActiveStyle(fillPatternRotation: 45);
    final filled = controller.doc.objects
        .whereType<RectObject>()
        .firstWhere((o) => o.id == 'gate-rect');
    expect(filled.style.fillType, FillType.pattern);
    expect(filled.style.fillPatternId, 'botanical-leaf');
    expect(filled.style.fillPatternScale, 2.5);
    expect(filled.style.fillPatternRotation, 45);
  });

  testWidgets('pro brush picker shows real previews and draws a Pro stroke',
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
    await controller.createCustomProject(
      name: 'Pro Brush Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.clearSelection();
    controller.setTool(ToolId.brush);
    controller.updateActiveStyle(
      strokeColor: '#EF4444',
      strokeWidth: 12,
      strokeOpacity: 0.9,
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

    expect(find.text('Pro Brushes'), findsOneWidget);
    expect(find.text('${proBrushPresets.length} presets'), findsOneWidget);
    expect(find.byType(ProBrushPreview), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('pro-brush-category-wash')));
    await tester.pumpAndSettle();
    final card = find.byKey(const ValueKey('pro-brush-watercolor-wet'));
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(controller.activeProBrush?.id, 'watercolor-wet');

    final canvasRect = tester.getRect(find.byType(StudioCanvas));
    final start = canvasRect.center - const Offset(130, 40);
    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveBy(const Offset(55, 28), timeStamp: const Duration(milliseconds: 40));
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveBy(const Offset(65, -22), timeStamp: const Duration(milliseconds: 55));
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveBy(const Offset(75, 32), timeStamp: const Duration(milliseconds: 70));
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.up();
    await tester.pumpAndSettle();

    final group = controller.doc.objects.whereType<GroupObject>().single;
    expect(group.name, 'Watercolor Wet Stroke');
    final members = controller.doc.objects
        .where((o) => o.groupParentId == group.id)
        .toList();
    expect(members, isNotEmpty);
    expect(members.every((o) => o is PathObject), isTrue);
    expect(members.first.style.strokeColor, '#EF4444');
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('pattern fill panel gates locked users and applies a pattern',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fake = _FakeBillingService();
    final controller = StudioController(
      store: _MemoryProjectStore(),
      billingService: fake,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Pattern Fill Panel',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.setTool(ToolId.fill);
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

    expect(find.byKey(const ValueKey('fill-panel-style-pattern')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('fill-panel-style-pattern')));
    await tester.pumpAndSettle();
    expect(fake.paywallCalls, 1);
    expect(controller.activeStyle.fillType, FillType.solid);
    expect(
      find.byKey(const ValueKey('fill-panel-pattern-controls')),
      findsNothing,
    );

    fake.unlockOnPaywall = true;
    await tester.tap(find.byKey(const ValueKey('fill-panel-style-pattern')));
    await tester.pumpAndSettle();
    expect(fake.paywallCalls, 2);
    expect(controller.activeStyle.fillType, FillType.pattern);
    final patternControls =
        find.byKey(const ValueKey('fill-panel-pattern-controls'));
    expect(patternControls, findsOneWidget);

    final rings = find.descendant(
      of: patternControls,
      matching: find.byKey(const ValueKey('pattern-option-halftone-rings')),
    );
    expect(rings, findsOneWidget);
    await tester.tap(rings);
    await tester.pumpAndSettle();
    expect(controller.activeStyle.fillPatternId, 'halftone-rings');

    await tester.tap(
      find.descendant(
        of: patternControls,
        matching: find.byKey(const ValueKey('pattern-category-botanical')),
      ),
    );
    await tester.pumpAndSettle();
    final leaf = find.descendant(
      of: patternControls,
      matching: find.byKey(const ValueKey('pattern-option-botanical-leaf')),
    );
    expect(leaf, findsOneWidget);
    await tester.tap(leaf);
    await tester.pumpAndSettle();
    expect(controller.activeStyle.fillPatternId, 'botanical-leaf');
    expect(find.byType(CustomPaint), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });
}
