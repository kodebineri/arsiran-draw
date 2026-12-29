import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:arsiran_draw/core/color_palette.dart';
import 'package:arsiran_draw/core/image_trace.dart';
import 'package:arsiran_draw/core/brush_engine.dart';
import 'package:arsiran_draw/core/eps_import.dart';
import 'package:arsiran_draw/core/file_service.dart';
import 'package:arsiran_draw/core/geometry.dart';
import 'package:arsiran_draw/core/group_mask.dart';
import 'package:arsiran_draw/core/html_export.dart';
import 'package:arsiran_draw/core/import_types.dart';
import 'package:arsiran_draw/core/ids.dart';
import 'package:arsiran_draw/core/path_break_apart.dart';
import 'package:arsiran_draw/core/project_store.dart';
import 'package:arsiran_draw/core/sample_document.dart';
import 'package:arsiran_draw/core/settings_store.dart';
import 'package:arsiran_draw/core/snapping.dart';
import 'package:arsiran_draw/core/svg_export.dart';
import 'package:arsiran_draw/core/svg_import.dart';
import 'package:arsiran_draw/core/text_layout.dart';
import 'package:arsiran_draw/core/toolbar_items.dart';
import 'package:arsiran_draw/core/units.dart';
import 'package:arsiran_draw/models/vector.dart';
import 'package:arsiran_draw/pro_bridge/pro_api.dart';
import 'package:arsiran_draw/state/studio_controller.dart';
import 'package:arsiran_draw/ui/app_palette.dart';
import 'package:arsiran_draw/ui/privacy_dialog.dart';
import 'package:arsiran_draw/ui/spiral_icon.dart';
import 'package:arsiran_draw/ui/studio_canvas.dart';
import 'package:arsiran_draw/ui/trace_image_dialog.dart';
import 'package:arsiran_draw/ui/transform_panel.dart';
import 'package:arsiran_draw/ui/studio_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class _UnlockedTestBillingService extends DisabledBillingService {
  @override
  bool get isPlatformSupported => true;

  @override
  bool get isAvailable => true;

  @override
  bool get isInitialized => true;

  @override
  bool get brushBundleUnlocked => true;
}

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

class _FakeImportFileService extends ProjectFileService {
  _FakeImportFileService(this.assets, {this.pathAssets = const {}});

  List<LoadedImportAsset> assets;
  final Map<String, LoadedImportAsset> pathAssets;

  @override
  Future<List<LoadedImportAsset>> pickImportAssets() async =>
      List<LoadedImportAsset>.from(assets);

  @override
  Future<LoadedImportAsset?> decodeImportFilePath(String path) async =>
      pathAssets[path];

  @override
  Future<LoadedImageAsset?> rasterizeVectorObjects(
    List<VectorObject> objects, {
    String name = 'Artwork',
  }) async => LoadedImageAsset(
    src: 'data:image/png;base64,AA==',
    naturalWidth: 120,
    naturalHeight: 80,
    name: name,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('drop shadow style round-trips through JSON and SVG export', () {
    const effect = ObjectEffect(
      id: 'fx1',
      kind: EffectKind.shadowOuter,
      color: '#112233',
      opacity: 0.6,
      radius: 20,
      offsetX: 8,
      offsetY: 12,
    );
    final style = ObjectStyle(fillColor: '#F97316', effects: [effect]);
    final restored = ObjectStyle.fromJson(style.toJson());
    expect(restored.effects, isNotEmpty);
    final restoredEffect = restored.effects.first;
    expect(restoredEffect.kind, EffectKind.shadowOuter);
    expect(restoredEffect.color, '#112233');
    expect(restoredEffect.opacity, 0.6);
    expect(restoredEffect.radius, 20);
    expect(restoredEffect.offsetX, 8);
    expect(restoredEffect.offsetY, 12);

    final legacy = ObjectStyle.fromJson({
      'fillEnabled': true,
      'shadowEnabled': true,
      'shadowColor': '#000000',
      'shadowOpacity': 0.4,
      'shadowBlur': 16,
      'shadowOffsetX': 5,
      'shadowOffsetY': 7,
    });
    expect(legacy.effects.single.kind, EffectKind.shadowOuter);

    final doc = createBlankDocument(400, 300);
    final layerId = doc.layers.first.id;
    final docWithRect = doc.copyWith(
      objects: [
        RectObject(
          id: 'shadow-rect',
          name: 'Shadow Rect',
          layerId: layerId,
          visible: true,
          locked: false,
          style: style,
          x: 100,
          y: 80,
          width: 120,
          height: 80,
        ),
      ],
    );
    final svg = serializeDocumentToSvg(docWithRect);
    expect(svg, contains('feDropShadow'));
    expect(svg, contains('flood-color="#112233"'));
    expect(svg, contains('filter="url(#fx_shadow-rect)"'));
  });

  testWidgets('canvas paints drop shadow without errors', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Shadow Paint',
      width: 600,
      height: 400,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.addObject(
      RectObject(
        id: 'shadow-object',
        name: 'Shadow Object',
        layerId: controller.activeLayerId,
        visible: true,
        locked: false,
        style: const ObjectStyle(
          fillColor: '#4F7DF3',
          effects: [
            ObjectEffect(
              id: 'fx-shadow',
              kind: EffectKind.shadowOuter,
              radius: 16,
              offsetX: 10,
              offsetY: 10,
            ),
            ObjectEffect(id: 'fx-glow', kind: EffectKind.glowOuter),
            ObjectEffect(
              id: 'fx-blur',
              kind: EffectKind.blurGaussian,
              radius: 4,
            ),
          ],
        ),
        x: 180,
        y: 120,
        width: 160,
        height: 100,
      ),
    );
    controller.updateActiveStyle(
      effects: const [
        ObjectEffect(
          id: 'fx-glow-2',
          kind: EffectKind.glowInner,
          color: '#FF00AA',
          opacity: 0.8,
          radius: 12,
        ),
        ObjectEffect(
          id: 'fx-shadow-2',
          kind: EffectKind.shadowInner,
          color: '#000000',
          opacity: 0.5,
          radius: 10,
          offsetX: 4,
          offsetY: 4,
        ),
        ObjectEffect(
          id: 'fx-motion',
          kind: EffectKind.blurMotion,
          radius: 10,
          angle: 25,
        ),
      ],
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
    final obj = controller.doc.objects.single;
    expect(obj.style.effects.length, 3);
    expect(
      obj.style.effects.any((e) => e.kind == EffectKind.glowInner),
      isTrue,
    );
    expect(
      obj.style.effects.any((e) => e.kind == EffectKind.shadowInner),
      isTrue,
    );
    expect(
      obj.style.effects.any((e) => e.kind == EffectKind.blurMotion),
      isTrue,
    );
    expect(find.byType(StudioCanvas), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  test('brush engine produces distinct strokes for every preset', () {
    const style = ObjectStyle(
      fillEnabled: false,
      strokeEnabled: true,
      strokeColor: '#111827',
      strokeWidth: 8,
      strokeOpacity: 0.9,
    );
    final points = [
      const Point(100, 100),
      const Point(140, 120),
      const Point(190, 115),
      const Point(240, 160),
    ];
    final results = <BrushType, List<VectorObject>>{
      for (final type in BrushType.values.where((t) => t != BrushType.custom))
        type: buildBrushStroke(
          points: points,
          brush: type,
          smoothing: 4,
          style: style,
          layerId: 'layer',
        ),
    };
    for (final entry in results.entries) {
      expect(entry.value, isNotEmpty, reason: entry.key.name);
    }
    final ink = results[BrushType.ink]!.single as PathObject;
    expect(ink.style.strokeEnabled, isTrue);
    expect(ink.style.fillEnabled, isFalse);
    final marker = results[BrushType.marker]!.single as PathObject;
    expect(marker.style.strokeWidth, greaterThan(ink.style.strokeWidth));
    expect(marker.style.strokeCap, StrokeCapType.square);
    final highlighter = results[BrushType.highlighter]!.single as PathObject;
    expect(
      highlighter.style.strokeWidth,
      greaterThan(marker.style.strokeWidth),
    );
    expect(highlighter.style.strokeOpacity, lessThan(0.5));
    final calligraphy = results[BrushType.calligraphy]!.single as PathObject;
    expect(calligraphy.closed, isTrue);
    expect(calligraphy.style.fillEnabled, isTrue);
    expect(calligraphy.style.strokeEnabled, isFalse);
    final taper = results[BrushType.taper]!.single as PathObject;
    expect(taper.closed, isTrue);
    expect(taper.style.fillEnabled, isTrue);
    expect(results[BrushType.chalk]!.length, greaterThanOrEqualTo(2));
    expect(results[BrushType.watercolor]!.length, greaterThanOrEqualTo(2));
    final dotted = results[BrushType.dotted]!.single as PathObject;
    expect(dotted.style.strokeDash, StrokeDashType.dotted);
  });

  testWidgets('custom brush from image stamps images along a stroke', (
    tester,
  ) async {
    const style = ObjectStyle(
      fillEnabled: false,
      strokeEnabled: true,
      strokeColor: '#111827',
      strokeWidth: 40,
      strokeOpacity: 0.8,
    );
    final points = [
      const Point(100, 100),
      const Point(180, 120),
      const Point(260, 160),
    ];
    final stamps = buildBrushStroke(
      points: points,
      brush: BrushType.custom,
      smoothing: 4,
      style: style,
      layerId: 'layer',
      customImageSrc: 'data:image/png;base64,AA==',
      customImageWidth: 100,
      customImageHeight: 50,
      customSpacing: 0.25,
      customFollowStroke: true,
    );
    expect(stamps.length, greaterThanOrEqualTo(3));
    expect(stamps.every((o) => o is ImageObject), isTrue);
    final first = stamps.first as ImageObject;
    expect(first.width, 40);
    expect(first.height, closeTo(20, 0.01));
    expect(first.style.opacity, closeTo(0.8, 0.01));
    expect(first.rotation, isNot(0));
    final fixed = buildBrushStroke(
      points: points,
      brush: BrushType.custom,
      smoothing: 4,
      style: style,
      layerId: 'layer',
      customImageSrc: 'data:image/png;base64,AA==',
      customImageWidth: 100,
      customImageHeight: 50,
      customSpacing: 0.25,
      customFollowStroke: false,
    );
    expect((fixed.first as ImageObject).rotation, 0);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Custom Brush Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final source = ImageObject(
      id: 'brush-source',
      name: 'Dot Tip',
      layerId: controller.activeLayerId,
      visible: true,
      locked: false,
      style: const ObjectStyle(fillEnabled: false, strokeEnabled: false),
      src: 'data:image/png;base64,AA==',
      naturalWidth: 64,
      naturalHeight: 64,
      x: 20,
      y: 20,
      width: 64,
      height: 64,
    );
    controller.addObject(source);
    controller.selectObjects([source.id]);
    controller.createCustomBrushFromSelectedImage();
    expect(controller.activeBrush, BrushType.custom);
    expect(controller.customBrushSrc, source.src);
    expect(controller.customBrushNaturalWidth, 64);
    expect(controller.customBrushName, 'Dot Tip');
    expect(controller.activeStyle.strokeWidth, 48);
    expect(controller.toast, 'Custom brush created from Dot Tip');
  });

  testWidgets('brush tool draws with selected brush preset and picker', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Brush Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.clearSelection();
    controller.setTool(ToolId.brush);
    controller.updateActiveStyle(
      strokeColor: '#EF4444',
      strokeWidth: 10,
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

    expect(find.byKey(const ValueKey('brush-option-ink')), findsOneWidget);
    expect(find.byKey(const ValueKey('brush-import-image')), findsOneWidget);
    expect(find.byKey(const ValueKey('brush-option-heavy')), findsNothing);
    expect(
      find.byKey(const ValueKey('brush-option-watercolor')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('brush-option-chalk')));
    await tester.pump();
    expect(controller.activeBrush, BrushType.chalk);

    final canvasRect = tester.getRect(find.byType(StudioCanvas));
    final start = canvasRect.center - const Offset(120, 40);
    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveBy(const Offset(60, 30));
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveBy(const Offset(70, -25));
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveBy(const Offset(80, 35));
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.up();
    await tester.pumpAndSettle();

    final group = controller.doc.objects.whereType<GroupObject>().single;
    expect(group.name, 'Chalk Brush Stroke');
    final paths = controller.doc.objects.whereType<PathObject>().toList();
    expect(paths.length, greaterThanOrEqualTo(2));
    expect(paths.every((p) => p.groupParentId == group.id), isTrue);
    expect(paths.first.style.strokeColor, '#EF4444');
    expect(controller.selectedObjectIds, [group.id]);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  test(
    'palette generator supports all harmony presets and custom palettes',
    () {
      expect(PalettePreset.values.map((preset) => preset.label).toList(), [
        'analogous',
        'complementary',
        'split complementary',
        'triad',
        'square',
        'compound',
        'shades',
        'monochromatic',
        'custom',
      ]);
      const base = '#4F7DF3';
      for (final preset in PalettePreset.values) {
        if (preset == PalettePreset.custom) continue;
        final colors = generateColorPalette(base, preset);
        expect(colors, isNotEmpty);
        expect(colors, contains(base));
        expect(
          colors.every((hex) => RegExp(r'^#[0-9A-F]{6}$').hasMatch(hex)),
          isTrue,
        );
        expect(colors.toSet().length, colors.length);
      }
      expect(generateColorPalette(base, PalettePreset.analogous).length, 5);
      expect(generateColorPalette(base, PalettePreset.complementary).length, 2);
      expect(
        generateColorPalette(base, PalettePreset.splitComplementary).length,
        3,
      );
      expect(generateColorPalette(base, PalettePreset.triad).length, 3);
      expect(generateColorPalette(base, PalettePreset.square).length, 4);
      expect(generateColorPalette(base, PalettePreset.compound).length, 4);
      expect(generateColorPalette(base, PalettePreset.shades).length, 5);
      expect(generateColorPalette(base, PalettePreset.monochromatic).length, 5);

      expect(generateColorPalette(base, PalettePreset.custom), [base]);
      expect(
        generateColorPalette(
          base,
          PalettePreset.custom,
          customColors: const ['#ff0000', '#00ff00', '#FF0000'],
        ),
        ['#FF0000', '#00FF00'],
      );
    },
  );

  test('document palettes round-trip through JSON', () {
    final base = createBlankDocument(400, 300);
    final palette = ColorPalette(
      id: 'pal-test',
      name: 'Ocean Triad',
      preset: PalettePreset.triad.name,
      baseColor: '#4F7DF3',
      colors: generateColorPalette('#4F7DF3', PalettePreset.triad),
    );
    final doc = base.copyWith(palettes: [palette]);
    final restored = VectorDocument.fromJson(doc.toJson());
    expect(restored.palettes.length, 1);
    expect(restored.palettes.single.id, 'pal-test');
    expect(restored.palettes.single.name, 'Ocean Triad');
    expect(restored.palettes.single.preset, 'triad');
    expect(restored.palettes.single.baseColor, '#4F7DF3');
    expect(restored.palettes.single.colors, palette.colors);
    final legacy = VectorDocument.fromJson(base.toJson());
    expect(legacy.palettes, isEmpty);
  });

  test('resizing bounds snaps moving edges to canvas targets', () {
    final blank = createBlankDocument(800, 600);
    final layerId = blank.layers.first.id;
    final target = RectObject(
      id: 'snap-target',
      name: 'Snap Target',
      layerId: layerId,
      visible: true,
      locked: false,
      style: const ObjectStyle(),
      x: 560,
      y: 100,
      width: 100,
      height: 100,
    );
    final doc = blank.copyWith(objects: [target]);
    final targets = buildSnapTargets(doc, excludeObjectIds: {'resize-target'});
    final initial = const BoundingBox(100, 100, 200, 100);

    final snappedEdge = snapBoundsResize(
      initial,
      const BoundingBox(100, 100, 296, 100),
      targets,
      doc.artboard,
      10,
      moveLeft: false,
      moveRight: true,
      moveTop: false,
      moveBottom: false,
    );
    expect(snappedEdge.bounds.x, 100);
    expect(snappedEdge.bounds.right, closeTo(400, 0.001));
    expect(snappedEdge.bounds.width, closeTo(300, 0.001));
    expect(snappedEdge.guides.any((g) => g.axis == 'x'), isTrue);

    final snappedObjectEdge = snapBoundsResize(
      initial,
      const BoundingBox(100, 100, 456, 100),
      targets,
      doc.artboard,
      10,
      moveLeft: false,
      moveRight: true,
      moveTop: false,
      moveBottom: false,
    );
    expect(snappedObjectEdge.bounds.right, closeTo(560, 0.001));
    expect(snappedObjectEdge.bounds.width, closeTo(460, 0.001));

    final snappedRatio = snapBoundsResize(
      initial,
      const BoundingBox(100, 100, 456, 300),
      targets,
      doc.artboard,
      10,
      moveLeft: false,
      moveRight: true,
      moveTop: false,
      moveBottom: true,
      preserveRatio: true,
    );
    expect(snappedRatio.bounds.x, 100);
    expect(snappedRatio.bounds.right, closeTo(560, 0.001));
    expect(
      snappedRatio.bounds.width / snappedRatio.bounds.height,
      closeTo(2, 0.001),
    );
  });

  test('document pages round-trip through JSON and preserve active page', () {
    final base = createBlankDocument(400, 300);
    final layer = Layer(id: 'layer-p2', name: 'Layer 1');
    final rect = RectObject(
      id: 'page-2-rect',
      name: 'Page 2 Rect',
      layerId: layer.id,
      visible: true,
      locked: false,
      style: const ObjectStyle(fillColor: '#4F7DF3'),
      x: 20,
      y: 30,
      width: 80,
      height: 60,
    );
    final pages = [
      DocumentPage(
        id: 'page-a',
        name: 'Cover',
        artboard: base.artboard,
        layers: base.layers,
        objects: base.objects,
      ),
      DocumentPage(
        id: 'page-b',
        name: 'Inner',
        artboard: base.artboard.copyWith(width: 500, height: 350),
        layers: [layer],
        objects: [rect],
      ),
    ];
    final doc = base.copyWith(pages: pages, activePageIndex: 1);
    expect(doc.artboard.width, 500);
    expect(doc.objects.single.id, 'page-2-rect');
    final restored = VectorDocument.fromJson(doc.toJson());
    expect(restored.pages.length, 2);
    expect(restored.activePageIndex, 1);
    expect(restored.pages.first.name, 'Cover');
    expect(restored.pages.last.name, 'Inner');
    expect(restored.artboard.width, 500);
    expect(restored.objects.single.id, 'page-2-rect');

    final legacy = VectorDocument.fromJson({
      'id': 'legacy-doc',
      'name': 'Legacy',
      'artboard': base.artboard.toJson(),
      'layers': base.layers.map((l) => l.toJson()).toList(),
      'objects': const [],
    });
    expect(legacy.pages.length, 1);
    expect(legacy.pages.single.name, 'Page 1');
    expect(legacy.activePageIndex, 0);
  });

  test(
    'large artboards fit to screen and can zoom out to the minimum',
    () async {
      final controller = StudioController(store: _MemoryProjectStore());
      addTearDown(controller.dispose);
      await controller.init();
      await controller.openDocument(
        createBlankDocument(
          pxFromUnit(300, LengthUnit.cm, dpi: 300),
          pxFromUnit(100, LengthUnit.cm, dpi: 300),
        ).copyWith(
          artboard: createBlankDocument(
            pxFromUnit(300, LengthUnit.cm, dpi: 300),
            pxFromUnit(100, LengthUnit.cm, dpi: 300),
          ).artboard.copyWith(unit: LengthUnit.cm, dpi: 300),
        ),
      );
      final fitZoom = controller.viewport.zoom;
      expect(fitZoom, lessThan(0.1));
      expect(fitZoom, greaterThanOrEqualTo(minViewportZoom));
      expect(
        controller.doc.artboard.width * fitZoom,
        lessThanOrEqualTo(controller.canvasSize.width),
      );
      expect(
        controller.doc.artboard.height * fitZoom,
        lessThanOrEqualTo(controller.canvasSize.height),
      );
      controller.zoomBy(0.5);
      expect(controller.viewport.zoom, lessThan(fitZoom));
      for (var i = 0; i < 10; i++) {
        controller.zoomBy(0.2);
      }
      expect(controller.viewport.zoom, closeTo(minViewportZoom, 1e-9));
    },
  );

  test('HTML export produces CSS-styled standalone document', () {
    final blank = createBlankDocument(400, 200);
    final layerId = blank.layers.first.id;
    final rect = RectObject(
      id: 'html-rect',
      name: 'HTML Rect',
      layerId: layerId,
      visible: true,
      locked: false,
      style: const ObjectStyle(
        fillEnabled: true,
        fillColor: '#F97316',
        strokeEnabled: true,
        strokeColor: '#0F172A',
        strokeWidth: 4,
        effects: [
          ObjectEffect(
            id: 'fx1',
            kind: EffectKind.shadowOuter,
            radius: 10,
            offsetX: 4,
            offsetY: 6,
          ),
        ],
      ),
      x: 20,
      y: 20,
      width: 120,
      height: 80,
      rx: 12,
    );
    final text = createTextObject(
      id: 'html-text',
      layerId: layerId,
      textMode: TextMode.point,
      x: 40,
      y: 120,
      content: 'Hello HTML',
      fillColor: '#111827',
      fillOpacity: 1,
      opacity: 1,
      blendMode: BlendModeType.normal,
    );
    final doc = blank.copyWith(objects: [rect, text]);
    final html = serializeDocumentToHtml(doc, exportDpi: 600);
    expect(html, startsWith('<!DOCTYPE html>'));
    expect(html, contains('<style>'));
    expect(html, contains('--artboard-w: 800px;'));
    expect(html, contains('--artboard-h: 400px;'));
    expect(html, contains('.arsiran-artboard'));
    expect(html, contains('.k-o-html-rect {'));
    expect(html, contains('fill: #f97316;'));
    expect(html, contains('stroke: #0f172a;'));
    expect(html, contains('filter: drop-shadow(4.00px 6.00px 5.00px'));
    expect(html, contains('class="k-o-html-rect"'));
    expect(html, contains('class="k-o-html-text"'));
    expect(html, contains('font-family:'));
    expect(html, contains('Hello HTML'));
    expect(html, contains('<g class="k-l-'));
    expect(html, contains('<main class="arsiran-artboard"'));
    expect(html, isNot(contains('fill="#F97316"')));
  });

  test(
    'malicious imported project JSON is sanitized in SVG and HTML exports',
    () {
      final decoded = jsonDecode('''
{
  "id": "doc\\"><script>alert(1)</script>",
  "name": "Evil \\"><script>alert(1)</script>",
  "artboard": {
    "width": 400,
    "height": 300,
    "backgroundColor": "#fff\\" onload=\\"alert(1)",
    "transparentBackground": false
  },
  "layers": [
    {
      "id": "layer\\" onload=\\"alert(1)",
      "name": "Layer <script>alert(1)</script>",
      "visible": true
    }
  ],
  "objects": [
    {
      "type": "rect",
      "id": "rect\\"><script>alert(1)</script>",
      "name": "Rect <script>alert(1)</script>",
      "layerId": "layer\\" onload=\\"alert(1)",
      "visible": true,
      "style": {
        "fillColor": "#F97316\\" onload=\\"alert(1)",
        "strokeColor": "rgba(0,0,0,1);}</style><script>alert(1)</script>",
        "effects": [
          {
            "id": "fx\\" onload=\\"alert(1)",
            "kind": "shadowOuter",
            "color": "#000000\\" onload=\\"alert(1)"
          }
        ]
      },
      "x": 10, "y": 10, "width": 100, "height": 80
    },
    {
      "type": "text",
      "id": "text\\"><script>alert(1)</script>",
      "name": "Text <script>alert(1)</script>",
      "layerId": "layer\\" onload=\\"alert(1)",
      "content": "Hello <script>alert(1)</script>",
      "fontFamily": "Plus Jakarta Sans;}</style><script>alert(1)</script>",
      "fontWeight": "700\\" onload=\\"alert(1)",
      "textMode": "frame",
      "frameFillColor": "#fff\\" onload=\\"alert(1)",
      "frameStrokeColor": "#000\\" onload=\\"alert(1)"
    },
    {
      "type": "path",
      "id": "path\\"><script>alert(1)</script>",
      "name": "Path <script>alert(1)</script>",
      "layerId": "layer\\" onload=\\"alert(1)",
      "visible": true,
      "fillRule": "evenodd\\" onload=\\"alert(1)",
      "style": {
        "fillType": "linear",
        "fillGradient": {
          "stops": [
            {"id": "s1", "offset": 0, "color": "#ffffff\\" onload=\\"alert(1)", "opacity": 1},
            {"id": "s2", "offset": 1, "color": "#000000", "opacity": 1}
          ]
        }
      },
      "nodes": [{"id": "n1", "x": 0, "y": 0}, {"id": "n2", "x": 40, "y": 0}, {"id": "n3", "x": 20, "y": 30}],
      "closed": true
    },
    {
      "type": "image",
      "id": "img\\" onload=\\"alert(1)",
      "name": "Image <script>alert(1)</script>",
      "layerId": "layer\\" onload=\\"alert(1)",
      "visible": true,
      "src": "javascript:alert(1)\\"><script>alert(1)</script>"
    }
  ]
}
''');
      final doc = VectorDocument.fromJson(
        Map<String, dynamic>.from(decoded as Map),
      );
      final rect = doc.objects.whereType<RectObject>().single;
      expect(rect.id, isNot(contains('"')));
      expect(rect.style.fillColor, '#4F7DF3');
      expect(rect.style.strokeColor, '#0F172A');
      final text = doc.objects.whereType<TextObject>().single;
      expect(text.fontWeight, '600');
      expect(text.fontFamily, isNot(contains('<')));
      expect(text.frameFillColor, '#1E293B');
      expect(text.frameStrokeColor, '#4F7DF3');
      final path = doc.objects.whereType<PathObject>().single;
      expect(path.fillRule, isNull);
      final image = doc.objects.whereType<ImageObject>().single;
      expect(image.src, isEmpty);
      expect(doc.layers.single.id, isNot(contains('"')));
      expect(doc.artboard.backgroundColor, '#FFFFFF');

      final svg = serializeDocumentToSvg(doc);
      final html = serializeDocumentToHtml(doc);
      for (final output in [svg, html]) {
        expect(output, isNot(contains('<script')));
        expect(output.toLowerCase(), isNot(contains('onload=')));
        expect(output, isNot(contains('javascript:')));
        expect(output, isNot(contains('evenodd\\"')));
        expect(output, isNot(contains('</style><script')));
      }
    },
  );

  test(
    'directly constructed malicious document values are sanitized on export',
    () {
      const layer = Layer(
        id: 'layer" onload="alert(1)',
        name: 'Layer <script>alert(1)</script>',
      );
      final rect = RectObject(
        id: 'rect"><script>alert(1)</script>',
        name: 'Rect <script>alert(1)</script>',
        layerId: layer.id,
        visible: true,
        locked: false,
        style: const ObjectStyle(
          fillColor: '#fff" onload="alert(1)',
          strokeColor: 'url(javascript:alert(1))',
          effects: [
            ObjectEffect(
              id: 'fx',
              kind: EffectKind.shadowOuter,
              color: 'red" onload="alert(1)',
            ),
          ],
        ),
        x: 10,
        y: 10,
        width: 100,
        height: 80,
        rx: 4,
      );
      final text =
          createTextObject(
            id: 'text"><script>alert(1)</script>',
            layerId: layer.id,
            textMode: TextMode.frame,
            x: 20,
            y: 120,
            content: 'Text <script>alert(1)</script>',
            fillColor: '#111827',
            fillOpacity: 1,
            opacity: 1,
            blendMode: BlendModeType.normal,
          ).copyWith(
            fontFamily: 'Plus Jakarta Sans;}</style><script>alert(1)</script>',
            fontWeight: '700" onload="alert(1)',
            frameFillColor: '#fff" onload="alert(1)',
            frameStrokeColor: '#000" onload="alert(1)',
          );
      final path = PathObject(
        id: 'path"><script>alert(1)</script>',
        name: 'Path <script>alert(1)</script>',
        layerId: layer.id,
        visible: true,
        locked: false,
        style: const ObjectStyle(fillType: FillType.linear),
        nodes: const [
          AnchorNode(id: 'n1', x: 0, y: 0),
          AnchorNode(id: 'n2', x: 30, y: 0),
          AnchorNode(id: 'n3', x: 15, y: 30),
        ],
        closed: true,
        fillRule: 'evenodd" onload="alert(1)',
      );
      final image = ImageObject(
        id: 'img" onload="alert(1)',
        name: 'Image <script>alert(1)</script>',
        layerId: layer.id,
        visible: true,
        locked: false,
        style: const ObjectStyle(fillEnabled: false, strokeEnabled: false),
        src: 'javascript:alert(1)"><script>alert(1)</script>',
        naturalWidth: 10,
        naturalHeight: 10,
        x: 120,
        y: 20,
        width: 40,
        height: 40,
      );
      final doc = VectorDocument(
        id: 'doc"><script>alert(1)</script>',
        name: 'Evil <script>alert(1)</script>',
        artboard: const Artboard(
          width: 400,
          height: 300,
          backgroundColor: '#fff" onload="alert(1)',
          transparentBackground: false,
        ),
        layers: const [layer],
        objects: [rect, text, path, image],
      );

      final svg = serializeDocumentToSvg(doc);
      final html = serializeDocumentToHtml(doc);
      for (final output in [svg, html]) {
        expect(output, isNot(contains('<script')));
        expect(output.toLowerCase(), isNot(contains('onload=')));
        expect(output, isNot(contains('javascript:')));
        expect(output, isNot(contains('</style><script')));
        expect(output, isNot(contains('evenodd\\"')));
        expect(output, isNot(contains('fill="#fff"')));
      }
    },
  );

  test('asset attributions round-trip through JSON and reject unsafe URLs', () {
    final attribution = AssetAttribution(
      id: 'attr-1',
      creditLine: 'Mountain Scene by Ann · CC BY 4.0',
      title: 'Mountain Scene',
      creator: 'Ann',
      license: 'CC BY 4.0',
      licenseUrl: 'https://creativecommons.org/licenses/by/4.0/',
      sourceUrl: 'https://example.com/mountain',
      kind: 'vector',
      pageId: 'page-1',
      objectId: 'grp-1',
    );
    final doc = createBlankDocument(
      400,
      300,
    ).copyWith(attributions: [attribution]);
    final restored = VectorDocument.fromJson(doc.toJson());
    expect(restored.attributions.length, 1);
    final record = restored.attributions.single;
    expect(record.id, 'attr-1');
    expect(record.creditLine, attribution.creditLine);
    expect(record.title, 'Mountain Scene');
    expect(record.creator, 'Ann');
    expect(record.license, 'CC BY 4.0');
    expect(record.licenseUrl, attribution.licenseUrl);
    expect(record.sourceUrl, attribution.sourceUrl);
    expect(record.kind, 'vector');
    expect(record.pageId, 'page-1');
    expect(record.objectId, 'grp-1');

    final unsafe = AssetAttribution.fromJson({
      'id': 'bad" id',
      'creditLine': 'Unsafe source',
      'licenseUrl': 'javascript:alert(1)',
      'sourceUrl': 'data:text/html,<script>alert(1)</script>',
    });
    expect(unsafe.id, isNot(contains('"')));
    expect(unsafe.licenseUrl, isEmpty);
    expect(unsafe.sourceUrl, isEmpty);
  });

  testWidgets(
    'privacy dialog discloses local storage, network services and credits',
    (tester) async {
      const attribution = AssetAttribution(
        id: 'attr-1',
        creditLine: 'Mountain Scene by Ann · CC BY 4.0',
        title: 'Mountain Scene',
        creator: 'Ann',
        license: 'CC BY 4.0',
        licenseUrl: 'https://creativecommons.org/licenses/by/4.0/',
        sourceUrl: 'https://example.com/mountain',
        kind: 'vector',
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.dark),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => showPrivacyPolicyDialog(
                    context,
                    attributions: const [attribution],
                  ),
                  child: const Text('Open Privacy'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Privacy'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('privacy-dialog')), findsOneWidget);
      expect(find.text('Privacy & Network'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('privacy-local-storage')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('privacy-network-disclosure')),
        findsOneWidget,
      );
      expect(find.textContaining('arsiran_projects.json'), findsWidgets);
      expect(find.textContaining('Iconify'), findsWidgets);
      expect(find.textContaining('Openverse'), findsWidgets);
      expect(find.textContaining('Picsum'), findsWidgets);
      expect(find.textContaining('Google Fonts'), findsWidgets);
      expect(find.text('Mountain Scene by Ann · CC BY 4.0'), findsOneWidget);
      expect(
        find.textContaining('Source: https://example.com/mountain'),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'License: https://creativecommons.org/licenses/by/4.0/',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('privacy-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('privacy-dialog')), findsNothing);
    },
  );

  test(
    'toolbar settings default to all items and persist clear and select all',
    () {
      const defaults = AppSettings();
      expect(defaults.visibleToolbarItems, allToolbarItemIds);
      expect(defaults.isToolbarItemVisible('brush'), isTrue);
      expect(defaults.isToolbarItemVisible('constrain'), isTrue);
      expect(defaults.toJson().containsKey('toolbarItems'), isFalse);

      final customized = defaults.copyWith(
        toolbarItems: const ['pan', 'unknown', 'select', 'button'],
      );
      expect(customized.visibleToolbarItems, const ['select', 'button', 'pan']);
      final restored = AppSettings.fromJson(customized.toJson());
      expect(restored.visibleToolbarItems, const ['select', 'button', 'pan']);
      expect(restored.isToolbarItemVisible('pan'), isTrue);
      expect(restored.isToolbarItemVisible('brush'), isFalse);

      final cleared = defaults.copyWith(toolbarItems: const <String>[]);
      expect(cleared.visibleToolbarItems, isEmpty);
      expect(cleared.toJson()['toolbarItems'], isEmpty);
      expect(
        AppSettings.fromJson({'toolbarItems': const <String>[]})
            .visibleToolbarItems,
        isEmpty,
      );
      expect(
        AppSettings.fromJson({'toolbarItems': 'invalid'}).visibleToolbarItems,
        allToolbarItemIds,
      );
      expect(
        AppSettings.fromJson({
          'toolbarItems': [1, 'select', 'bogus', 'spiral'],
        }).visibleToolbarItems,
        const ['select', 'spiral'],
      );

      final selectedAll = AppSettings.fromJson(customized.toJson())
          .copyWith(toolbarItems: allToolbarItemIds);
      expect(selectedAll.visibleToolbarItems, allToolbarItemIds);
      expect(
        selectedAll.copyWith(resetToolbarItems: true).toolbarItems,
        isNull,
      );
    },
  );

  test('grid size setting sanitizes, round-trips and resets with defaults', () {
    const defaults = AppSettings();
    expect(defaults.gridSize, defaultGridSize);
    expect(defaults.toJson()['gridSize'], 20);
    final sized = defaults.copyWith(gridSize: 37.5);
    expect(sized.gridSize, 37.5);
    final restored = AppSettings.fromJson(sized.toJson());
    expect(restored.gridSize, 37.5);
    expect(AppSettings.fromJson({'gridSize': 42}).gridSize, 42);
    expect(AppSettings.fromJson({'gridSize': 0}).gridSize, 1);
    expect(AppSettings.fromJson({'gridSize': 9999}).gridSize, 500);
    expect(AppSettings.fromJson({'gridSize': 'invalid'}).gridSize, 20);
    expect(const AppSettings(gridSize: 80).gridSize, 80);
  });

  test('numeric length and angle input parsing supports unit suffixes', () {
    expect(parseLengthInput('25', defaultUnit: LengthUnit.px), 25);
    expect(parseLengthInput('25px', defaultUnit: LengthUnit.cm), 25);
    expect(
      parseLengthInput('2.54cm', defaultUnit: LengthUnit.px, dpi: 300),
      closeTo(300, 0.001),
    );
    expect(
      parseLengthInput('10mm', defaultUnit: LengthUnit.px, dpi: 300),
      closeTo(10 / 25.4 * 300, 0.001),
    );
    expect(parseLengthInput('1in', defaultUnit: LengthUnit.px, dpi: 300), 300);
    expect(
      parseLengthInput('12dp', defaultUnit: LengthUnit.px, dpi: 300),
      closeTo(22.5, 0.001),
    );
    expect(
      parseLengthInput('12', defaultUnit: LengthUnit.cm, dpi: 300),
      closeTo(12 / 2.54 * 300, 0.001),
    );
    expect(
      parseLengthInput('not-a-number', defaultUnit: LengthUnit.px),
      isNull,
    );

    expect(parseAngleInput('90', defaultUnit: RotationUnit.deg), 90);
    expect(
      parseAngleInput('1.57079632679rad', defaultUnit: RotationUnit.deg),
      closeTo(90, 0.001),
    );
    expect(parseAngleInput('180deg', defaultUnit: RotationUnit.rad), 180);
    expect(parseAngleInput('45°', defaultUnit: RotationUnit.rad), 45);
    expect(parseAngleInput('invalid', defaultUnit: RotationUnit.deg), isNull);
  });

  test(
    'perspective distortion serializes, hit-tests, transforms and exports',
    () {
      final rect = RectObject(
        id: 'persp-rect',
        name: 'Perspective Rect',
        layerId: 'layer-1',
        visible: true,
        locked: false,
        style: const ObjectStyle(
          fillEnabled: true,
          fillColor: '#4F7DF3',
          strokeEnabled: true,
          strokeColor: '#0F172A',
          strokeWidth: 2,
        ),
        x: 100,
        y: 80,
        width: 180,
        height: 100,
      );
      const quad = [
        Point(120, 60),
        Point(300, 90),
        Point(260, 210),
        Point(80, 190),
      ];
      final warped = rect.copyWith(
        style: rect.style.copyWith(perspectiveCorners: quad),
      );
      final doc = createBlankDocument(500, 400)
          .copyWith(
            layers: [Layer(id: 'layer-1', name: 'Layer 1')],
          )
          .copyWith(objects: [warped]);
      final restored = VectorDocument.fromJson(doc.toJson()).objects.single;
      final restoredCorners = restored.style.perspectiveCorners;
      expect(restoredCorners, isNotNull);
      expect(restoredCorners!.length, 4);
      expect(restoredCorners[0].x, closeTo(120, 0.001));
      expect(restoredCorners[1].y, closeTo(90, 0.001));
      expect(restoredCorners[3].y, closeTo(190, 0.001));

      final bounds = getObjectBounds(restored);
      expect(bounds.x, closeTo(80, 0.001));
      expect(bounds.y, closeTo(60, 0.001));
      expect(bounds.width, closeTo(220, 0.001));
      expect(bounds.height, closeTo(150, 0.001));
      final baseBounds = getObjectBounds(restored, ignorePerspective: true);
      expect(baseBounds.x, 100);
      expect(baseBounds.y, 80);
      expect(baseBounds.width, 180);
      expect(baseBounds.height, 100);
      final restoredQuad = perspectiveQuadFor(restored);
      expect(restoredQuad.length, 4);
      for (var i = 0; i < 4; i++) {
        expect(restoredQuad[i].x, closeTo(quad[i].x, 0.001));
        expect(restoredQuad[i].y, closeTo(quad[i].y, 0.001));
      }

      final transform = perspectiveTransformFor(restored);
      expect(transform, isNotNull);
      final centerOnScreen = transform!.apply(const Point(190, 130));
      expect(hitTestObject(restored, centerOnScreen), isTrue);
      expect(hitTestObject(restored, const Point(10, 10)), isFalse);
      expect(hitTestFillRegion(restored, centerOnScreen), isTrue);
      final inverse = transform.inverse();
      expect(inverse, isNotNull);
      final roundTrip = inverse!.apply(centerOnScreen);
      expect(roundTrip.x, closeTo(190, 0.001));
      expect(roundTrip.y, closeTo(130, 0.001));

      final moved = translateObject(restored, 20, 15);
      expect(moved.style.perspectiveCorners![0].x, closeTo(140, 0.001));
      expect(moved.style.perspectiveCorners![0].y, closeTo(75, 0.001));
      expect(getObjectBounds(moved).x, closeTo(100, 0.001));

      final scaled = scaleObjectInBounds(
        restored,
        getObjectBounds(restored),
        const BoundingBox(80, 60, 440, 300),
      );
      expect(scaled.style.perspectiveCorners![0].x, closeTo(160, 0.001));
      expect(scaled.style.perspectiveCorners![0].y, closeTo(60, 0.001));
      expect(scaled.style.perspectiveCorners![2].x, closeTo(440, 0.001));
      expect(scaled.style.perspectiveCorners![2].y, closeTo(360, 0.001));

      final rotated = rotateObjectBy(restored, const Point(190, 135), 90);
      expect(rotated.style.perspectiveCorners![0].x, closeTo(265, 0.001));
      expect(rotated.style.perspectiveCorners![0].y, closeTo(65, 0.001));

      final flipped = flipObject(restored, horizontal: true);
      expect(flipped.style.perspectiveCorners![0].x, closeTo(260, 0.001));
      expect(flipped.style.perspectiveCorners![1].x, closeTo(80, 0.001));

      final clearReset = restored.copyBase(
        style: restored.style.copyWith(clearPerspective: true),
      );
      expect(clearReset.style.perspectiveCorners, isNull);
      expect(getObjectBounds(clearReset).width, 180);

      final svg = serializeDocumentToSvg(doc);
      expect(svg, contains('matrix3d('));
      expect(svg, contains('transform-box: view-box'));
      final html = serializeDocumentToHtml(doc);
      expect(html, contains('matrix3d('));
      expect(html, contains('transform-box: view-box'));

      // Invalid imported perspective data is ignored safely.
      final invalidStyle = ObjectStyle.fromJson({
        'perspectiveCorners': [
          {'x': 1, 'y': 2},
          {'x': 'bad', 'y': 4},
        ],
      });
      expect(invalidStyle.perspectiveCorners, isNull);
    },
  );

  test('svg import parses shapes and text and reports referenced fonts', () {
    const svg =
        '''<svg xmlns="http://www.w3.org/2000/svg" width="240" height="120">
      <rect x="10" y="20" width="80" height="50" fill="#FF0000" />
      <text x="120" y="60" font-family="'Missing Sans', sans-serif" font-size="20" font-weight="700" fill="#00FF00" text-anchor="middle">Hello &amp; World</text>
    </svg>''';
    expect(svgImportReferencedFonts(svg), const ['Missing Sans']);
    final result = svgToImportVector(
      svg,
      name: 'Imported SVG',
      layerId: 'layer-1',
      baseStyle: const ObjectStyle(
        fillEnabled: true,
        fillColor: '#000000',
        strokeEnabled: false,
      ),
      fontReplacements: const {'Missing Sans': 'Inter'},
    );
    expect(result.objects.whereType<PathObject>(), hasLength(1));
    final rect = result.objects.whereType<PathObject>().single;
    expect(rect.style.fillColor.toUpperCase(), '#FF0000');
    final text = result.objects.whereType<TextObject>().single;
    expect(text.content, 'Hello & World');
    expect(text.fontFamily, 'Inter');
    expect(text.fontWeight, '700');
    expect(text.fontSize, closeTo(20, 0.001));
    expect(text.textAlign, TextAlignType.center);
    expect(text.style.fillColor.toUpperCase(), '#00FF00');
    expect(result.referencedFonts, const ['Missing Sans']);
    expect(result.width, greaterThan(0));
    expect(result.height, greaterThan(0));
  });

  test('eps import parses paths, colors, transforms and text fonts', () {
    const eps = '''%!PS-Adobe-3.0 EPSF-3.0
%%BoundingBox: 0 0 200 100
/MyFont /Times-Bold findfont 24 scalefont def
1 0 0 setrgbcolor
10 10 moveto 110 10 lineto 110 60 lineto 10 60 lineto closepath fill
newpath
0 0 0 setrgbcolor 3 setlinewidth 20 80 moveto 180 80 lineto stroke
MyFont setfont
40 30 moveto (Hello EPS) show
showpage
''';
    final result = epsToImportVector(
      eps,
      name: 'Imported EPS',
      layerId: 'layer-1',
      baseStyle: const ObjectStyle(
        fillEnabled: true,
        fillColor: '#000000',
        strokeEnabled: false,
      ),
      defaultFontFamily: 'Plus Jakarta Sans',
      fontReplacements: const {'Times': 'Lora'},
    );
    final paths = result.objects.whereType<PathObject>().toList();
    expect(paths.length, 2);
    expect(paths.any((p) => p.style.fillEnabled && p.closed), isTrue);
    expect(
      paths.any((p) => p.style.strokeEnabled && p.style.strokeWidth == 3),
      isTrue,
    );
    expect(
      paths.any((p) => p.style.fillColor.toUpperCase() == '#FF0000'),
      isTrue,
    );
    final text = result.objects.whereType<TextObject>().single;
    expect(text.content, 'Hello EPS');
    expect(text.fontFamily, 'Lora');
    expect(text.fontWeight, '600');
    expect(result.referencedFonts, contains('Times'));

    // Illustrator-style EPS: prolog skipped after %%EndPageSetup, aliases and
    // the flip transform are interpreted, and binary bytes after %%EOF ignored.
    const aiEps = '''%!PS-Adobe-3.1 EPSF-3.0
%%BoundingBox: 0 0 200 100
%%EndPageSetup
1 -1 scale 0 -100 translate
pgsv
0 0 mo 200 0 li 200 100 li 0 100 li cp clp
0 0 mo 200 0 li 200 100 li 0 100 li cp
0 0 0 0 cmyk
f
pgrs
%%EOF
binary-private-data''';
    final aiResult = epsToImportVector(
      aiEps,
      name: 'AI EPS',
      layerId: 'layer-1',
      baseStyle: const ObjectStyle(
        fillEnabled: true,
        fillColor: '#000000',
        strokeEnabled: false,
      ),
      defaultFontFamily: 'Plus Jakarta Sans',
    );
    expect(aiResult.objects.whereType<PathObject>(), hasLength(1));
    expect(aiResult.width, closeTo(200, 0.01));
    expect(aiResult.height, closeTo(100, 0.01));
  });

  test('controller imports vector files and resolves missing fonts', () async {
    const svg =
        '''<svg xmlns="http://www.w3.org/2000/svg" width="160" height="80">
      <rect x="10" y="10" width="60" height="40" fill="#3366FF" />
      <text x="90" y="50" font-family="Missing Sans" font-size="18" fill="#111111">Hi</text>
    </svg>''';
    final service = _FakeImportFileService([
      const LoadedImportAsset(name: 'vector', svgSource: svg),
    ]);
    final controller = StudioController(
      store: _MemoryProjectStore(),
      fileService: service,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Import Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );

    List<String>? prompted;
    await controller.importImages(
      fontResolver: (missing) async {
        prompted = missing;
        return const MissingFontResolution(
          action: MissingFontAction.replace,
          replacementFont: 'Inter',
        );
      },
    );
    expect(prompted, const ['Missing Sans']);
    expect(controller.doc.objects.whereType<PathObject>(), hasLength(1));
    final replacedText = controller.doc.objects.whereType<TextObject>().single;
    expect(replacedText.content, 'Hi');
    expect(replacedText.fontFamily, 'Inter');
    expect(
      controller.doc.objects.any((o) => o.layerId == controller.activeLayerId),
      isTrue,
    );

    // Opening a file from the OS creates a canvas from the welcome screen.
    final openService = _FakeImportFileService(
      const [],
      pathAssets: {
        '/cache/opened.svg': const LoadedImportAsset(
          name: 'opened',
          svgSource: '<svg xmlns="http://www.w3.org/2000/svg"><rect width="30" height="20" fill="#00AA00"/></svg>',
        ),
      },
    );
    final openController = StudioController(
      store: _MemoryProjectStore(),
      fileService: openService,
    );
    addTearDown(openController.dispose);
    await openController.init();
    expect(openController.hasActiveCanvas, isFalse);
    await openController.openExternalFiles(['/cache/opened.svg']);
    expect(openController.hasActiveCanvas, isTrue);
    expect(openController.showWelcome, isFalse);
    expect(openController.doc.name, 'opened');
    expect(openController.doc.objects.whereType<PathObject>(), hasLength(1));

    // Rasterize choice flattens the import into an ImageObject.
    controller.doc = controller.doc.copyWith(objects: const []);
    bool rasterPrompted = false;
    await controller.importImages(
      fontResolver: (missing) async {
        rasterPrompted = true;
        return const MissingFontResolution(
          action: MissingFontAction.rasterize,
          replacementFont: 'Inter',
        );
      },
    );
    expect(rasterPrompted, isTrue);
    final raster = controller.doc.objects.single;
    expect(raster, isA<ImageObject>());
    expect((raster as ImageObject).src, startsWith('data:image/png;base64,'));

    // Cancel skips the file entirely.
    controller.doc = controller.doc.copyWith(objects: const []);
    await controller.importImages(
      fontResolver: (missing) async =>
          const MissingFontResolution(action: MissingFontAction.cancel),
    );
    expect(controller.doc.objects, isEmpty);
  });

  test('file service decodes SVG and PSD import bytes', () async {
    final service = ProjectFileService();
    final svgAsset = await service.decodeImportAssetBytes(
      Uint8List.fromList(
        utf8.encode(
          '<svg xmlns="http://www.w3.org/2000/svg"><rect width="20" height="20"/></svg>',
        ),
      ),
      'art.svg',
    );
    expect(svgAsset, isNotNull);
    expect(svgAsset!.svgSource, contains('<svg'));
    expect(svgAsset.image, isNull);

    final psdBuilder = BytesBuilder();
    void u16(int v) => psdBuilder.add([(v >> 8) & 0xFF, v & 0xFF]);
    void u32(int v) => psdBuilder.add([
      (v >> 24) & 0xFF,
      (v >> 16) & 0xFF,
      (v >> 8) & 0xFF,
      v & 0xFF,
    ]);
    psdBuilder.add('8BPS'.codeUnits);
    u16(1);
    psdBuilder.add(List.filled(6, 0));
    u16(3); // RGB channels
    u32(3); // height
    u32(4); // width
    u16(8); // bit depth
    u16(3); // RGB color mode
    u32(0); // color mode data
    u32(0); // image resources
    u32(8); // layer & mask info section length
    u32(0); // layer info length (no layers)
    u32(0); // global layer mask info length
    u16(0); // raw image data
    for (var channel = 0; channel < 3; channel++) {
      for (var i = 0; i < 12; i++) {
        psdBuilder.addByte(channel == 0 ? 255 : 0);
      }
    }
    final psd = psdBuilder.toBytes();
    final psdAsset = await service.decodeImportAssetBytes(psd, 'photo.psd');
    expect(psdAsset, isNotNull);
    expect(psdAsset!.image, isNotNull);
    expect(psdAsset.image!.src, startsWith('data:image/'));
    expect(psdAsset.image!.name, 'photo');

    // PDF-compatible files (including AI) extract an embedded page raster.
    final pdfDoc = createBlankDocument(120, 80).copyWith(
      layers: [Layer(id: 'layer-1', name: 'Layer 1')],
    );
    final pdfBytes = await ProjectFileService().renderDocumentToPdfBytes(
      pdfDoc,
    );
    final pdfAsset = await service.decodeImportAssetBytes(
      pdfBytes,
      'layout.pdf',
    );
    expect(pdfAsset, isNotNull);
    expect(pdfAsset!.image, isNotNull);
    expect(pdfAsset.image!.src, startsWith('data:image/png;base64,'));
    expect(pdfAsset.image!.naturalWidth, 120);
    expect(pdfAsset.image!.naturalHeight, 80);
    final aiAsset = await service.decodeImportAssetBytes(pdfBytes, 'layout.ai');
    expect(aiAsset?.image, isNotNull);
  });

  test(
    'app settings JSON validates units, resolutions, themes and accents',
    () {
      const settings = AppSettings(
        defaultUnit: LengthUnit.inch,
        defaultDpi: 600,
        theme: AppThemePreference.liquidLight,
        accentColor: '#F97316',
        visualEffects: false,
        palmRejection: true,
      );
      final restored = AppSettings.fromJson(settings.toJson());
      expect(restored.defaultUnit, LengthUnit.inch);
      expect(restored.defaultDpi, 600);
      expect(restored.theme, AppThemePreference.liquidLight);
      expect(restored.accentColor, '#F97316');
      expect(restored.visualEffects, isFalse);
      expect(restored.palmRejection, isTrue);
      expect(settings.toJson()['palmRejection'], isTrue);
      expect(const AppSettings().palmRejection, isFalse);
      expect(
        AppSettings.fromJson({'palmRejection': 'invalid'}).palmRejection,
        isFalse,
      );
      expect(restored.accessCodeUnlocked, isFalse);
      expect(
        const AppSettings(accessCodeUnlocked: true)
            .copyWith(accessCodeUnlocked: false)
            .accessCodeUnlocked,
        isFalse,
      );
      expect(
        AppSettings.fromJson({'accessCodeUnlocked': true}).accessCodeUnlocked,
        isTrue,
      );
      expect(settings.toJson()['defaultUnit'], 'in');
      expect(settings.toJson()['theme'], 'liquidLight');
      expect(settings.toJson()['accentColor'], '#F97316');
      expect(settings.toJson()['visualEffects'], isFalse);
      expect(const AppSettings().visualEffects, isTrue);
      expect(
        AppSettings.fromJson({'visualEffects': 'invalid'}).visualEffects,
        isTrue,
      );
      expect(
        AppSettings.fromJson({'hardwareAcceleration': false}).visualEffects,
        isFalse,
      );
      expect(
        AppSettings.fromJson({'hardwareAcceleration': 'invalid'}).visualEffects,
        isTrue,
      );
      expect(
        AppSettings.fromJson({'theme': 'liquidDark'}).theme,
        AppThemePreference.liquidDark,
      );
      expect(
        AppSettings.fromJson({'accentColor': 'rgb(13, 148, 136)'}).accentColor,
        '#0D9488',
      );
      expect(
        AppSettings.fromJson({'accentColor': 'rgba(249, 115, 22, 0.8)'})
            .accentColor,
        '#F97316',
      );
      expect(
        AppSettings.fromJson({'accentColor': '#4F7DF3'}).accentColor,
        isNull,
      );
      expect(
        AppSettings.fromJson({'accentColor': 'javascript:alert(1)'})
            .accentColor,
        isNull,
      );

      final legacy = AppSettings.fromJson({
        'defaultUnit': 'inch',
        'defaultDpi': 123,
        'theme': 'neon',
      });
      expect(legacy.defaultUnit, LengthUnit.inch);
      expect(legacy.defaultDpi, isNull);
      expect(legacy.theme, AppThemePreference.liquidDark);
      expect(legacy.accentColor, isNull);

      final cleared =
          const AppSettings(
            defaultUnit: LengthUnit.cm,
            defaultDpi: 300,
            accentColor: '#E5484D',
            visualEffects: false,
          ).copyWith(
            clearDefaultUnit: true,
            clearDefaultDpi: true,
            clearAccentColor: true,
            visualEffects: true,
          );
      expect(cleared.defaultUnit, isNull);
      expect(cleared.defaultDpi, isNull);
      expect(cleared.accentColor, isNull);
      expect(cleared.visualEffects, isTrue);
    },
  );

  test(
    'custom accent recolors legacy accent literals and adapts per theme',
    () {
      addTearDown(() {
        ArsiranPalette.setThemePreference(AppThemePreference.system);
        ArsiranPalette.setBrightness(Brightness.dark);
        ArsiranPalette.setAccentHex(null);
      });
      ArsiranPalette.setThemePreference(AppThemePreference.dark);
      ArsiranPalette.setBrightness(Brightness.dark);
      ArsiranPalette.setAccentHex('#F97316');
      expect(ArsiranPalette.hasCustomAccent, isTrue);
      expect(
        ArsiranPalette.accent.toARGB32(),
        const Color(0xFFF97316).toARGB32(),
      );
      expect(
        ArsiranPalette.adapt(const Color(0xFF4F7DF3)).toARGB32(),
        const Color(0xFFF97316).toARGB32(),
      );
      expect(
        ArsiranPalette.adapt(const Color(0x334F7DF3)).toARGB32(),
        const Color(0x33F97316).toARGB32(),
      );
      expect(
        ArsiranPalette.accentSoft.toARGB32(),
        isNot(const Color(0xFF7DA2FF).toARGB32()),
      );
      expect(
        ArsiranPalette.adapt(const Color(0xFF7DA2FF)).toARGB32(),
        ArsiranPalette.accentSoft.toARGB32(),
      );
      expect(
        ArsiranPalette.onAccent.toARGB32(),
        const Color(0xFF061425).toARGB32(),
      );

      ArsiranPalette.setThemePreference(AppThemePreference.light);
      ArsiranPalette.setBrightness(Brightness.light);
      expect(
        ArsiranPalette.accent.toARGB32(),
        const Color(0xFFF97316).toARGB32(),
      );
      expect(
        ArsiranPalette.adapt(const Color(0x334F7DF3)).toARGB32(),
        const Color(0x33F97316).toARGB32(),
      );

      ArsiranPalette.setThemePreference(AppThemePreference.liquidDark);
      ArsiranPalette.setBrightness(Brightness.dark);
      final liquidDarkAccent = ArsiranPalette.accent;
      expect(
        liquidDarkAccent.toARGB32(),
        isNot(const Color(0xFFF97316).toARGB32()),
      );
      expect(liquidDarkAccent.computeLuminance(), greaterThan(0.3));

      // The built-in default hex resets to theme-native accent mapping.
      ArsiranPalette.setAccentHex('#4F7DF3');
      expect(ArsiranPalette.hasCustomAccent, isFalse);
      expect(
        ArsiranPalette.accent.toARGB32(),
        const Color(0xFF86B4FF).toARGB32(),
      );
    },
  );

  test(
    'liquid glass palettes use frosted translucent surfaces and accents',
    () {
      addTearDown(() {
        ArsiranPalette.setThemePreference(AppThemePreference.system);
        ArsiranPalette.setBrightness(Brightness.dark);
      });
      ArsiranPalette.setThemePreference(AppThemePreference.liquidDark);
      ArsiranPalette.setBrightness(Brightness.dark);
      final darkPanel = ArsiranPalette.adapt(const Color(0xFF191C23));
      final darkPage = ArsiranPalette.adapt(const Color(0xFF111317));
      expect((darkPanel.toARGB32() >> 24) & 0xFF, lessThan(255));
      expect((darkPage.toARGB32() >> 24) & 0xFF, lessThan(255));
      expect(
        ArsiranPalette.adapt(const Color(0xFF4F7DF3)).toARGB32(),
        isNot(const Color(0xFF4F7DF3).toARGB32()),
      );
      expect(ArsiranPalette.isLiquid, isTrue);
      expect(ArsiranPalette.isDark, isTrue);
      final darkDialog = ArsiranPalette.dialogSurface;
      expect((darkDialog.toARGB32() >> 24) & 0xFF, greaterThanOrEqualTo(0xF0));
      expect(ArsiranPalette.onAccent, const Color(0xFF061425));

      ArsiranPalette.setThemePreference(AppThemePreference.liquidLight);
      ArsiranPalette.setBrightness(Brightness.light);
      final lightPanel = ArsiranPalette.adapt(const Color(0xFF191C23));
      final lightPage = ArsiranPalette.adapt(const Color(0xFF111317));
      expect((lightPanel.toARGB32() >> 24) & 0xFF, lessThan(255));
      expect((lightPage.toARGB32() >> 24) & 0xFF, lessThan(255));
      // Light glass panes must stay translucent enough to pick up aurora color.
      expect((lightPanel.toARGB32() >> 24) & 0xFF, lessThanOrEqualTo(0xB0));
      expect((lightPage.toARGB32() >> 24) & 0xFF, lessThanOrEqualTo(0x30));
      final lightFloating = ArsiranPalette.adapt(const Color(0xF2191C23));
      expect((lightFloating.toARGB32() >> 24) & 0xFF, lessThanOrEqualTo(0xC0));
      final lightDialog = ArsiranPalette.dialogSurface;
      expect((lightDialog.toARGB32() >> 24) & 0xFF, greaterThanOrEqualTo(0xF0));
      expect(ArsiranPalette.onAccent, const Color(0xFFFFFFFF));
      expect(ArsiranPalette.isLiquid, isTrue);
      expect(ArsiranPalette.isDark, isFalse);
    },
  );

  test('image tracer converts a black square on white into vector paths', () {
    final source = img.Image(width: 32, height: 32);
    img.fill(source, color: img.ColorRgb8(255, 255, 255));
    for (var y = 10; y < 22; y++) {
      for (var x = 10; x < 22; x++) {
        source.setPixelRgb(x, y, 0, 0, 0);
      }
    }
    final paths = traceImageToPaths(
      source,
      layerId: 'layer',
      name: 'Square Trace',
      baseStyle: const ObjectStyle(fillColor: '#4F7DF3'),
      x: 0,
      y: 0,
      width: 320,
      height: 320,
      settings: const TraceSettings(colors: 1, threshold: 0.35, detail: 0.6),
      useAverageColor: true,
    );
    expect(paths, isNotEmpty);
    final path = paths.first;
    expect(path.nodes.length, greaterThanOrEqualTo(3));
    expect(path.closed, isTrue);
    final bounds = getObjectBounds(path);
    expect(bounds.x, closeTo(100, 10));
    expect(bounds.y, closeTo(100, 10));
    expect(bounds.width, closeTo(120, 12));
    expect(bounds.height, closeTo(120, 12));
  });

  test(
    'image tracer produces smooth handled curves for a curved silhouette',
    () {
      final source = img.Image(width: 64, height: 64);
      img.fill(source, color: img.ColorRgb8(255, 255, 255));
      for (var y = 0; y < 64; y++) {
        for (var x = 0; x < 64; x++) {
          final dx = (x + 0.5 - 32) / 25;
          final dy = (y + 0.5 - 32) / 18;
          if (dx * dx + dy * dy <= 1) {
            source.setPixelRgb(x, y, 20, 40, 60);
          }
        }
      }
      final paths = traceImageToPaths(
        source,
        layerId: 'layer',
        name: 'Ellipse Trace',
        baseStyle: const ObjectStyle(fillColor: '#4F7DF3'),
        x: 0,
        y: 0,
        width: 640,
        height: 640,
        settings: const TraceSettings(colors: 1, threshold: 0.35, detail: 0.65),
        useAverageColor: true,
      );
      expect(paths, isNotEmpty);
      final path = paths.first;
      final nodes = <AnchorNode>[
        ...path.nodes,
        for (final sub in path.subpaths) ...sub.nodes,
      ];
      final smooth = nodes
          .where((n) => n.inHandle != null && n.outHandle != null)
          .length;
      final corners = nodes
          .where((n) => n.mode == NodeHandleMode.corner)
          .length;
      expect(nodes.length, greaterThanOrEqualTo(8));
      expect(smooth, greaterThanOrEqualTo((nodes.length * 0.85).floor()));
      expect(corners, lessThanOrEqualTo(1));
      final bounds = getObjectBounds(path);
      expect(bounds.x, closeTo(70, 12));
      expect(bounds.y, closeTo(140, 12));
      expect(bounds.width, closeTo(500, 15));
      expect(bounds.height, closeTo(360, 15));
    },
  );

  test(
    'image tracer detail controls node density while keeping curves smooth',
    () {
      final source = img.Image(width: 64, height: 64);
      img.fill(source, color: img.ColorRgb8(255, 255, 255));
      for (var y = 0; y < 64; y++) {
        for (var x = 0; x < 64; x++) {
          final dx = (x + 0.5 - 32) / 25;
          final dy = (y + 0.5 - 32) / 18;
          if (dx * dx + dy * dy <= 1) {
            source.setPixelRgb(x, y, 20, 40, 60);
          }
        }
      }

      List<AnchorNode> nodesFor(double detail) {
        final paths = traceImageToPaths(
          source,
          layerId: 'layer',
          name: 'Ellipse Trace',
          baseStyle: const ObjectStyle(fillColor: '#4F7DF3'),
          x: 0,
          y: 0,
          width: 640,
          height: 640,
          settings: TraceSettings(colors: 1, threshold: 0.35, detail: detail),
        );
        final path = paths.first;
        return [...path.nodes, for (final sub in path.subpaths) ...sub.nodes];
      }

      final low = nodesFor(0.15);
      final high = nodesFor(0.95);
      expect(low.length, lessThan(high.length));
      expect(
        low.where((n) => n.mode == NodeHandleMode.corner).length,
        lessThanOrEqualTo(1),
      );
      final smoothHigh = high
          .where((n) => n.inHandle != null && n.outHandle != null)
          .length;
      expect(smoothHigh, greaterThanOrEqualTo((high.length * 0.8).floor()));
    },
  );

  test('multi-color preview trace matches full-resolution canvas trace', () {
    final source = img.Image(width: 600, height: 300);
    img.fill(source, color: img.ColorRgb8(255, 255, 255));
    for (var y = 0; y < 300; y++) {
      for (var x = 0; x < 600; x++) {
        final dx = (x - 300) / 200;
        final dy = (y - 170) / 90;
        final body = dx * dx + dy * dy <= 1;
        final horn = x > 360 && x < 520 && (y - 120).abs() < (520 - x) * 0.18;
        if (body) source.setPixelRgb(x, y, 60, 110, 70);
        if (horn) source.setPixelRgb(x, y, 180, 165, 120);
      }
    }
    const settings = TraceSettings(colors: 4, threshold: 0.35, detail: 0.65);
    final prepared = img.copyResize(
      source,
      width: 384,
      height: 192,
      interpolation: img.Interpolation.average,
    );
    final previewPaths = traceImageToPaths(
      prepared,
      layerId: 'layer',
      name: 'Dino',
      baseStyle: const ObjectStyle(fillColor: '#4F7DF3'),
      x: 0,
      y: 0,
      width: 384,
      height: 192,
      settings: settings,
      useAverageColor: true,
    );
    final finalPaths = traceImageToPaths(
      source,
      layerId: 'layer',
      name: 'Dino',
      baseStyle: const ObjectStyle(fillColor: '#4F7DF3'),
      x: 0,
      y: 0,
      width: 960,
      height: 480,
      settings: settings,
      useAverageColor: true,
    );
    expect(previewPaths.length, greaterThan(1));
    expect(previewPaths.any((p) => p.name.endsWith('Base')), isTrue);
    expect(finalPaths.length, previewPaths.length);
    for (var i = 0; i < previewPaths.length; i++) {
      final previewBounds = getObjectBounds(previewPaths[i]);
      final finalBounds = getObjectBounds(finalPaths[i]);
      expect(finalBounds.x / 960, closeTo(previewBounds.x / 384, 0.02));
      expect(finalBounds.y / 480, closeTo(previewBounds.y / 192, 0.02));
      expect(finalBounds.width / 960, closeTo(previewBounds.width / 384, 0.02));
      expect(
        finalBounds.height / 480,
        closeTo(previewBounds.height / 192, 0.02),
      );
    }
  });

  testWidgets('controller traces embedded image into vector paths', (
    tester,
  ) async {
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Trace Image',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final source = img.Image(width: 24, height: 24);
    img.fill(source, color: img.ColorRgb8(255, 255, 255));
    for (var y = 6; y < 18; y++) {
      for (var x = 6; x < 18; x++) {
        source.setPixelRgb(x, y, 220, 40, 40);
      }
    }
    final png = Uint8List.fromList(img.encodePng(source));
    final image = ImageObject(
      id: 'trace-me',
      name: 'Trace Me',
      layerId: controller.activeLayerId,
      visible: true,
      locked: false,
      style: const ObjectStyle(fillEnabled: false, strokeEnabled: false),
      src: 'data:image/png;base64,${base64Encode(png)}',
      naturalWidth: 24,
      naturalHeight: 24,
      x: 100,
      y: 100,
      width: 200,
      height: 200,
      fitMode: ImageFitMode.fill,
    );
    controller.addObject(image);
    controller.selectObjects([image.id]);
    final ok = await controller.traceSelectedImage(
      const TraceSettings(colors: 1, threshold: 0.35, detail: 0.5),
    );
    expect(ok, isTrue);
    expect(controller.doc.objects.whereType<ImageObject>(), isEmpty);
    expect(controller.doc.objects.whereType<PathObject>(), isNotEmpty);
    expect(controller.toast, contains('Traced image'));
  });

  testWidgets('trace image dialog shows and updates a live preview', (
    tester,
  ) async {
    final source = img.Image(width: 32, height: 32);
    img.fill(source, color: img.ColorRgb8(255, 255, 255));
    for (var y = 8; y < 24; y++) {
      for (var x = 8; x < 24; x++) {
        source.setPixelRgb(x, y, 220, 40, 40);
      }
    }
    final png = Uint8List.fromList(img.encodePng(source));
    final image = ImageObject(
      id: 'preview-image',
      name: 'Preview Image',
      layerId: 'layer',
      visible: true,
      locked: false,
      style: const ObjectStyle(fillEnabled: false, strokeEnabled: false),
      src: 'data:image/png;base64,${base64Encode(png)}',
      naturalWidth: 32,
      naturalHeight: 32,
      x: 0,
      y: 0,
      width: 320,
      height: 320,
      fitMode: ImageFitMode.fill,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  showTraceImageDialog(context, image: image);
                },
                child: const Text('Open Trace'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Trace'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    Future<void> waitForPreview() async {
      for (var i = 0; i < 80; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        if (find
                .byKey(const ValueKey('trace-preview-loading'))
                .evaluate()
                .isEmpty &&
            find
                .byKey(const ValueKey('trace-preview-count'))
                .evaluate()
                .isNotEmpty) {
          return;
        }
      }
      fail('Trace preview did not finish loading');
    }

    await waitForPreview();
    expect(find.text('Live Preview'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('trace-preview-original')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('trace-preview-vector')), findsOneWidget);
    final beforePainter = tester
        .widget<CustomPaint>(find.byKey(const ValueKey('trace-preview-canvas')))
        .painter;
    final beforeCount = tester
        .widget<Text>(find.byKey(const ValueKey('trace-preview-count')))
        .data;
    expect(beforeCount, isNot('1 vector path'));

    final colorsSlider = tester.widget<Slider>(
      find.byKey(const ValueKey('trace-colors')),
    );
    colorsSlider.onChanged!(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await waitForPreview();
    final afterCount = tester
        .widget<Text>(find.byKey(const ValueKey('trace-preview-count')))
        .data;
    expect(afterCount, '1 vector path');
    final afterPainter = tester
        .widget<CustomPaint>(find.byKey(const ValueKey('trace-preview-canvas')))
        .painter;
    expect(identical(beforePainter, afterPainter), isFalse);

    await tester.tap(find.byKey(const ValueKey('trace-close')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('custom image fill round-trips, renders, and exports to SVG', (
    tester,
  ) async {
    final source = img.Image(width: 2, height: 2);
    img.fill(source, color: img.ColorRgb8(0, 0, 255));
    final png = Uint8List.fromList(img.encodePng(source));
    final src = 'data:image/png;base64,${base64Encode(png)}';

    final style = ObjectStyle(
      fillType: FillType.image,
      fillImageSrc: src,
      fillImageNaturalWidth: 2,
      fillImageNaturalHeight: 2,
      fillImageScale: 2.5,
      fillImageRotation: 35,
      fillImageMode: ImageFillMode.cover,
    );
    final restored = ObjectStyle.fromJson(style.toJson());
    expect(restored.fillType, FillType.image);
    expect(restored.fillImageSrc, src);
    expect(restored.fillImageNaturalWidth, 2);
    expect(restored.fillImageScale, 2.5);
    expect(restored.fillImageRotation, 35);
    expect(restored.fillImageMode, ImageFillMode.cover);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Image Fill Test',
      width: 200,
      height: 120,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final imageObj = ImageObject(
      id: 'fill-source',
      name: 'Blue Tile',
      layerId: controller.activeLayerId,
      visible: true,
      locked: false,
      style: const ObjectStyle(fillEnabled: false, strokeEnabled: false),
      src: src,
      naturalWidth: 2,
      naturalHeight: 2,
      x: 0,
      y: 0,
      width: 20,
      height: 20,
    );
    controller.addObject(imageObj);
    controller.selectObjects([imageObj.id]);
    controller.useSelectedImageAsFill();
    expect(controller.activeStyle.fillType, FillType.image);
    expect(controller.activeStyle.fillImageSrc, src);
    expect(controller.activeStyle.fillImageNaturalWidth, 2);

    final rect = RectObject(
      id: 'image-fill-rect',
      name: 'Image Filled Rect',
      layerId: controller.activeLayerId,
      visible: true,
      locked: false,
      style: const ObjectStyle(fillEnabled: false, strokeEnabled: false),
      x: 20,
      y: 20,
      width: 100,
      height: 60,
    );
    controller.addObject(rect);
    controller.applyFillToObject(rect.id);
    controller.selectObjects([rect.id]);
    controller.updateActiveStyle(
      fillImageMode: ImageFillMode.tile,
      fillImageScale: 1,
      fillImageRotation: 0,
    );
    final updated = controller.doc.objects.firstWhere(
      (o) => o.id == 'image-fill-rect',
    );
    expect(updated.style.fillEnabled, isTrue);
    expect(updated.style.fillType, FillType.image);
    expect(updated.style.fillImageSrc, src);
    expect(updated.style.fillImageMode, ImageFillMode.tile);

    final svg = serializeDocumentToSvg(controller.doc);
    expect(svg, contains('id="imgfill_image-fill-rect"'));
    expect(svg, contains('<image href="data:image/png;base64,'));

    final rendered = await tester.runAsync(
      () => ProjectFileService().renderDocumentToPngBytes(controller.doc),
    );
    expect(rendered, isNotNull);
    final decoded = img.decodeImage(rendered!)!;
    final center = decoded.getPixel(70, 50);
    expect(center.r, lessThan(30));
    expect(center.g, lessThan(30));
    expect(center.b, greaterThan(220));
  });

  testWidgets('spiral tool creates editable spiral path with options', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Spiral Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.setTool(ToolId.spiral);
    controller.setSpiralTurns(2.5);
    controller.setSpiralInnerRatio(0.15);
    controller.setSpiralLayers(3);
    controller.setSpiralLayerDistance(15);
    controller.setSpiralClockwise(false);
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
    expect(find.text('Spiral Options'), findsOneWidget);
    expect(find.text('Number of Spiral Layers'), findsOneWidget);
    expect(find.text('Distance Between Layers'), findsOneWidget);
    expect(find.byType(SpiralIcon), findsWidgets);

    final canvasRect = tester.getRect(find.byType(StudioCanvas));
    final start = canvasRect.center;
    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveBy(const Offset(100, 40));
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.up();
    await tester.pumpAndSettle();

    final spiral = controller.doc.objects.whereType<PathObject>().single;
    expect(spiral.name, 'Spiral (3 layers)');
    expect(spiral.closed, isFalse);
    expect(spiral.subpaths.length, 2);
    expect(spiral.style.fillEnabled, isFalse);
    expect(spiral.style.strokeEnabled, isTrue);
    expect(spiral.nodes.length, greaterThanOrEqualTo(55));
    expect(spiral.nodes.first.mode, NodeHandleMode.smooth);
    expect(
      controller.doc.objects.whereType<PathObject>().single.id,
      isNot(startsWith('preview')),
    );
    expect(controller.spiralTurns, 2.5);
    expect(controller.spiralLayers, 3);
    expect(controller.spiralLayerDistance, 15);
    expect(spiral.spiral, isNotNull);
    expect(spiral.spiral!.turns, 2.5);
    expect(spiral.spiral!.layers, 3);

    controller.selectObjects([spiral.id]);
    controller.updateSelectedSpiral(
      turns: 4.5,
      innerRatio: 0.3,
      layers: 2,
      layerDistance: 20,
      radius: 300,
      clockwise: true,
    );
    final edited = controller.doc.objects.whereType<PathObject>().single;
    expect(edited.spiral!.turns, 4.5);
    expect(edited.spiral!.innerRatio, 0.3);
    expect(edited.spiral!.layers, 2);
    expect(edited.spiral!.layerDistance, 20);
    expect(edited.spiral!.radius, 300);
    expect(edited.spiral!.clockwise, isTrue);
    expect(edited.subpaths.length, 1);
    expect(edited.name, 'Spiral (2 layers)');
    expect(edited.nodes.length, greaterThan(spiral.nodes.length));
    expect(PathObject.fromJson(edited.toJson()).spiral!.turns, 4.5);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('rulers create guidelines by dragging from ruler strips', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Ruler Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.setShowRulers(true);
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
    expect(find.byKey(const ValueKey('toggle-rulers')), findsOneWidget);
    expect(find.byKey(const ValueKey('ruler-guides-overlay')), findsOneWidget);

    final canvasRect = tester.getRect(find.byType(StudioCanvas));
    final topRulerStart = Offset(canvasRect.left + 240, canvasRect.top + 10);
    final topGesture = await tester.startGesture(topRulerStart);
    await tester.pump(const Duration(milliseconds: 20));
    await topGesture.moveTo(
      Offset(canvasRect.left + 240, canvasRect.top + 260),
    );
    await tester.pump(const Duration(milliseconds: 20));
    await topGesture.up();
    await tester.pumpAndSettle();
    expect(controller.doc.guides.length, 1);
    expect(controller.doc.guides.first.vertical, isFalse);
    expect(controller.doc.guides.first.position, greaterThan(0));

    final leftRulerStart = Offset(canvasRect.left + 10, canvasRect.top + 220);
    final leftGesture = await tester.startGesture(leftRulerStart);
    await tester.pump(const Duration(milliseconds: 20));
    await leftGesture.moveTo(
      Offset(canvasRect.left + 320, canvasRect.top + 220),
    );
    await tester.pump(const Duration(milliseconds: 20));
    await leftGesture.up();
    await tester.pumpAndSettle();
    expect(controller.doc.guides.length, 2);
    expect(controller.doc.guides.last.vertical, isTrue);

    final guideId = controller.doc.guides.first.id;
    final removeButton = find.byKey(ValueKey('remove-guide-$guideId'));
    expect(removeButton, findsOneWidget);
    await tester.tap(removeButton);
    await tester.pumpAndSettle();
    expect(controller.doc.guides.length, 1);
    expect(find.byKey(ValueKey('remove-guide-$guideId')), findsNothing);

    final restored = VectorDocument.fromJson(controller.doc.toJson());
    expect(restored.guides.length, 1);
    expect(restored.guides.last.vertical, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('portrait phone rulers drag guides from gesture-safe strips', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Phone Ruler Drag Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.setShowRulers(true);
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
    final canvasRect = tester.getRect(find.byType(StudioCanvas));

    // Touching the system gesture zone before the ruler must not create one.
    final edgeGesture = await tester.startGesture(
      Offset(
        canvasRect.left + 10,
        canvasRect.top + kPhoneRulerTopThickness + 180,
      ),
    );
    await tester.pump(const Duration(milliseconds: 20));
    await edgeGesture.moveBy(const Offset(110, 0));
    await tester.pump(const Duration(milliseconds: 20));
    await edgeGesture.up();
    await tester.pump();
    expect(controller.doc.guides, isEmpty);

    // The widened flush left ruler exposes a touchable band beyond the edge
    // gesture zone and creates a vertical guide from a horizontal drag.
    final leftRulerStart = Offset(
      canvasRect.left + (kPhoneRulerEdgeGuard + kPhoneRulerLeftThickness) / 2,
      canvasRect.top + kPhoneRulerTopThickness + 200,
    );
    final leftGesture = await tester.startGesture(leftRulerStart);
    await tester.pump(const Duration(milliseconds: 20));
    await leftGesture.moveBy(const Offset(140, 0));
    await tester.pump(const Duration(milliseconds: 20));
    await leftGesture.up();
    await tester.pump();
    expect(controller.doc.guides.length, 1);
    expect(controller.doc.guides.single.vertical, isTrue);

    // The top ruler creates a horizontal guide from a vertical drag.
    final topRulerStart = Offset(
      canvasRect.left + kPhoneRulerLeftThickness + 80,
      canvasRect.top + kPhoneRulerTopThickness / 2,
    );
    final topGesture = await tester.startGesture(topRulerStart);
    await tester.pump(const Duration(milliseconds: 20));
    await topGesture.moveBy(const Offset(0, 160));
    await tester.pump(const Duration(milliseconds: 20));
    await topGesture.up();
    await tester.pump();
    expect(controller.doc.guides.length, 2);
    expect(controller.doc.guides.last.vertical, isFalse);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets(
    'portrait phone guide remove buttons stay below the page pagination bar',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = StudioController(store: _MemoryProjectStore());
      addTearDown(controller.dispose);
      await controller.init();
      await controller.createCustomProject(
        name: 'Phone Guide Test',
        width: 800,
        height: 600,
        backgroundColor: '#FFFFFF',
        transparentBackground: false,
      );
      controller.setShowRulers(true);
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
      final navRect = tester.getRect(
        find.byKey(const ValueKey('page-navigator')),
      );
      final vp = controller.viewport;
      controller.addGuide(
        vertical: true,
        position: (navRect.center.dx - vp.panX) / vp.zoom,
      );
      controller.addGuide(
        vertical: false,
        position: (navRect.center.dy - vp.panY) / vp.zoom,
      );
      await tester.pump();
      final verticalGuide = controller.doc.guides.firstWhere((g) => g.vertical);
      final horizontalGuide = controller.doc.guides.firstWhere(
        (g) => !g.vertical,
      );
      final verticalButton = find.byKey(
        ValueKey('remove-guide-${verticalGuide.id}'),
      );
      final horizontalButton = find.byKey(
        ValueKey('remove-guide-${horizontalGuide.id}'),
      );
      expect(verticalButton, findsOneWidget);
      expect(horizontalButton, findsOneWidget);
      expect(
        tester.getRect(verticalButton).top,
        greaterThanOrEqualTo(navRect.bottom),
      );
      expect(
        tester.getRect(horizontalButton).top,
        greaterThanOrEqualTo(navRect.bottom),
      );

      // Real taps include a frame between down and up. The guide line sits
      // under the button center, so this guards against the canvas starting a
      // guide drag and hiding the button before onTap fires.
      final verticalPress = await tester.startGesture(
        tester.getCenter(verticalButton),
      );
      await tester.pump(const Duration(milliseconds: 120));
      await verticalPress.up();
      await tester.pumpAndSettle();
      expect(
        controller.doc.guides.any((g) => g.id == verticalGuide.id),
        isFalse,
      );
      expect(
        controller.doc.guides.any((g) => g.id == horizontalGuide.id),
        isTrue,
      );

      final horizontalPress = await tester.startGesture(
        tester.getCenter(horizontalButton),
      );
      await tester.pump(const Duration(milliseconds: 120));
      await horizontalPress.up();
      await tester.pumpAndSettle();
      expect(controller.doc.guides, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 2));
    },
  );

  testWidgets(
    'dragging a guide snaps to canvas targets when snapping is enabled',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = StudioController(store: _MemoryProjectStore());
      addTearDown(controller.dispose);
      await controller.init();
      await controller.createCustomProject(
        name: 'Guide Snap Test',
        width: 800,
        height: 600,
        backgroundColor: '#FFFFFF',
        transparentBackground: false,
      );
      controller.setShowRulers(true);
      controller.snapEnabled = true;
      controller.addGuide(vertical: true, position: 30);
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
      final canvasRect = tester.getRect(find.byType(StudioCanvas));
      final vp = controller.viewport;
      Offset screen(double wx, double wy) => Offset(
        canvasRect.left + vp.panX + wx * vp.zoom,
        canvasRect.top + vp.panY + wy * vp.zoom,
      );
      final guideId = controller.doc.guides.single.id;

      final gesture = await tester.startGesture(screen(30, 120));
      await tester.pump(const Duration(milliseconds: 20));
      await gesture.moveTo(screen(5, 120));
      await tester.pump(const Duration(milliseconds: 20));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        controller.doc.guides.firstWhere((g) => g.id == guideId).position,
        0,
      );

      controller.snapEnabled = false;
      final secondGesture = await tester.startGesture(screen(0, 120));
      await tester.pump(const Duration(milliseconds: 20));
      await secondGesture.moveTo(screen(8, 120));
      await tester.pump(const Duration(milliseconds: 20));
      await secondGesture.up();
      await tester.pumpAndSettle();
      final freePosition = controller.doc.guides
          .firstWhere((g) => g.id == guideId)
          .position;
      expect(freePosition, closeTo(8, 0.01));
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 2));
    },
  );

  testWidgets('text follows shape path when text and shape are selected', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Text On Path Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final target = RectObject(
      id: 'path-target',
      name: 'Target Shape',
      layerId: controller.activeLayerId,
      visible: true,
      locked: false,
      style: const ObjectStyle(
        fillColor: '#E5E7EB',
        fillOpacity: 0.4,
        strokeEnabled: true,
        strokeColor: '#4F7DF3',
        strokeWidth: 3,
      ),
      x: 100,
      y: 100,
      width: 300,
      height: 200,
      rx: 24,
    );
    final text = createTextObject(
      id: 'path-text',
      layerId: controller.activeLayerId,
      textMode: TextMode.point,
      x: 220,
      y: 180,
      content: 'Hello Arsiran',
      fillColor: '#111827',
      fillOpacity: 1,
      opacity: 1,
      blendMode: BlendModeType.normal,
    );
    controller.addObject(target);
    controller.addObject(text);
    controller.selectObjects([text.id, target.id]);
    expect(controller.canCreateTextOnPath, isTrue);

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
    expect(find.text('Text on Path'), findsOneWidget);

    controller.createTextOnPath();
    final updatedText = controller.doc.objects
        .whereType<TextObject>()
        .singleWhere((t) => t.id == 'path-text');
    expect(updatedText.followPathId, 'path-target');
    expect(updatedText.followPathOffset, 0);
    expect(controller.selectedObjectIds, ['path-text']);
    final effectiveBounds = getEffectiveObjectBounds(
      updatedText,
      controller.doc.objects,
    );
    expect(effectiveBounds.x, closeTo(100, 0.01));
    expect(effectiveBounds.y, closeTo(100, 0.01));
    expect(effectiveBounds.width, closeTo(300, 0.01));
    expect(effectiveBounds.height, closeTo(200, 0.01));
    expect(
      hitTestEffectiveObject(
        updatedText,
        controller.doc.objects,
        const Point(250, 200),
        8,
      ),
      isTrue,
    );

    final restoredText = TextObject.fromJson(updatedText.toJson());
    expect(restoredText.followPathId, 'path-target');

    final svg = serializeDocumentToSvg(controller.doc);
    expect(svg, contains('<textPath href="#textfollow_path-text"'));
    expect(svg, contains('Hello Arsiran'));

    await tester.pump();
    expect(tester.takeException(), isNull);
    controller.detachTextFromPath();
    expect(
      controller.doc.objects
          .whereType<TextObject>()
          .singleWhere((t) => t.id == 'path-text')
          .followPathId,
      isNull,
    );
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('precise transform updates position, size, rotation, shear', (
    tester,
  ) async {
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Precise Transform Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.addObject(
      RectObject(
        id: 'transform-rect',
        name: 'Transform Rect',
        layerId: controller.activeLayerId,
        visible: true,
        locked: false,
        style: const ObjectStyle(fillColor: '#4F7DF3'),
        x: 100,
        y: 100,
        width: 100,
        height: 60,
      ),
    );
    controller.setTransformAnchor(TransformAnchor.topLeft);
    expect(controller.transformAnchor, TransformAnchor.topLeft);
    controller.setSelectedAnchorPosition(x: 200, y: 150);
    var bounds = controller.selectedBounds!;
    expect(bounds.x, closeTo(200, 0.001));
    expect(bounds.y, closeTo(150, 0.001));
    expect(controller.selectedAnchorX, closeTo(200, 0.001));
    expect(controller.selectedAnchorY, closeTo(150, 0.001));

    controller.setSelectedSize(width: 140, height: 90);
    bounds = controller.selectedBounds!;
    expect(bounds.width, closeTo(140, 0.001));
    expect(bounds.height, closeTo(90, 0.001));
    expect(bounds.x, closeTo(200, 0.001));
    expect(bounds.y, closeTo(150, 0.001));

    controller.setSelectedRotation(35);
    var rect = controller.doc.objects.single as RectObject;
    expect(rect.rotation, closeTo(35, 0.001));
    expect(controller.selectedRotation, closeTo(35, 0.001));
    controller.setSelectedRotation(0);
    rect = controller.doc.objects.single as RectObject;
    expect(rect.rotation, closeTo(0, 0.001));

    controller.setSelectedShear(20);
    rect = controller.doc.objects.single as RectObject;
    expect(rect.shear, closeTo(20, 0.001));
    expect(controller.selectedShear, closeTo(20, 0.001));
    final shearedSvg = serializeDocumentToSvg(controller.doc);
    expect(shearedSvg, contains('skewX(20.0)'));

    controller.setTransformAnchor(TransformAnchor.center);
    controller.setSelectedRotation(30);
    final centerBefore = controller.selectedBounds!.center;
    expect(centerBefore.x.isFinite, isTrue);

    final roundTrip = RectObject.fromJson(rect.toJson());
    expect(roundTrip.shear, closeTo(20, 0.001));

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Scaffold(
          body: SingleChildScrollView(
            child: PreciseTransformPanel(controller: controller),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(
      find.byKey(const ValueKey('precise-transform-panel')),
      findsOneWidget,
    );
    expect(find.byType(TextFormField), findsNWidgets(6));
    expect(
      find.byKey(const ValueKey('transform-anchor-bottomRight')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('transform-anchor-topLeft')));
    await tester.pump();
    expect(controller.transformAnchor, TransformAnchor.topLeft);
    expect(tester.takeException(), isNull);
  });

  testWidgets('precise transform displays and accepts document units', (
    tester,
  ) async {
    final controller = StudioController(
      store: _MemoryProjectStore(),
      billingService: _UnlockedTestBillingService(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Unit Transform Test',
      width: 1200,
      height: 800,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
      unit: LengthUnit.cm,
      dpi: 300,
      rotationUnit: RotationUnit.rad,
    );
    controller.addObject(
      RectObject(
        id: 'unit-transform-rect',
        name: 'Unit Transform Rect',
        layerId: controller.activeLayerId,
        visible: true,
        locked: false,
        style: const ObjectStyle(fillColor: '#4F7DF3'),
        x: 300,
        y: 300,
        width: 300,
        height: 300,
      ),
    );
    controller.selectObjects(['unit-transform-rect']);
    controller.setTransformAnchor(TransformAnchor.topLeft);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Scaffold(
          body: SingleChildScrollView(
            child: PreciseTransformPanel(controller: controller),
          ),
        ),
      ),
    );
    await tester.pump();

    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(6));
    TextField fieldAt(int index) => tester.widget<TextField>(
      find
          .descendant(of: fields.at(index), matching: find.byType(TextField))
          .first,
    );
    for (final index in [0, 1, 2, 3]) {
      expect(fieldAt(index).decoration?.suffixText, 'cm');
    }
    for (final index in [4, 5]) {
      expect(fieldAt(index).decoration?.suffixText, 'rad');
    }
    expect(fieldAt(0).controller?.text, '2.54');
    expect(fieldAt(2).controller?.text, '2.54');

    await tester.enterText(fields.at(0), '5');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(
      controller.selectedAnchorX,
      closeTo(pxFromUnit(5, LengthUnit.cm, dpi: 300), 0.01),
    );

    await tester.enterText(find.byType(TextFormField).at(2), '10');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(
      controller.selectedBounds!.width,
      closeTo(pxFromUnit(10, LengthUnit.cm, dpi: 300), 0.01),
    );

    controller.setSelectedRotation(90);
    controller.setSelectedShear(45);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Scaffold(
          body: SingleChildScrollView(
            child: PreciseTransformPanel(controller: controller),
          ),
        ),
      ),
    );
    await tester.pump();
    final angleFields = find.byType(TextFormField);
    TextField angleFieldAt(int index) => tester.widget<TextField>(
      find
          .descendant(
            of: angleFields.at(index),
            matching: find.byType(TextField),
          )
          .first,
    );
    expect(angleFieldAt(4).decoration?.suffixText, 'rad');
    expect(angleFieldAt(5).decoration?.suffixText, 'rad');
    expect(angleFieldAt(4).controller?.text, '1.5708');
    expect(angleFieldAt(5).controller?.text, '0.7854');

    await tester.enterText(angleFields.at(4), '0.5');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(
      controller.selectedRotation,
      closeTo(degreesFromAngle(0.5, RotationUnit.rad), 0.001),
    );

    await tester.enterText(angleFields.at(5), '0.25');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(
      controller.selectedShear,
      closeTo(degreesFromAngle(0.25, RotationUnit.rad), 0.001),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('precise transform locks aspect ratio while resizing', (
    tester,
  ) async {
    final controller = StudioController(
      store: _MemoryProjectStore(),
      billingService: _UnlockedTestBillingService(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Ratio Lock Test',
      width: 1200,
      height: 800,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.addObject(
      RectObject(
        id: 'ratio-rect',
        name: 'Ratio Rect',
        layerId: controller.activeLayerId,
        visible: true,
        locked: false,
        style: const ObjectStyle(fillColor: '#4F7DF3'),
        x: 100,
        y: 100,
        width: 200,
        height: 100,
      ),
    );
    controller.selectObjects(['ratio-rect']);
    controller.setTransformAnchor(TransformAnchor.topLeft);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Scaffold(
          body: SingleChildScrollView(
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) =>
                  PreciseTransformPanel(controller: controller),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    Future<void> submitField(int index, String value) async {
      await tester.enterText(find.byType(TextFormField).at(index), value);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
    }

    expect(controller.keepAspectRatio, isFalse);
    expect(find.byKey(const ValueKey('transform-ratio-lock')), findsOneWidget);
    expect(find.byIcon(LucideIcons.lockOpen), findsOneWidget);

    // Unlocked: editing width leaves height untouched.
    await submitField(2, '300');
    expect(controller.selectedBounds!.width, closeTo(300, 0.01));
    expect(controller.selectedBounds!.height, closeTo(100, 0.01));

    // Lock ratio: editing width scales height proportionally.
    await tester.tap(find.byKey(const ValueKey('transform-ratio-lock')));
    await tester.pump();
    expect(controller.keepAspectRatio, isTrue);
    expect(find.byIcon(LucideIcons.lock), findsOneWidget);
    await submitField(2, '150');
    var bounds = controller.selectedBounds!;
    expect(bounds.width, closeTo(150, 0.01));
    expect(bounds.height, closeTo(50, 0.01));
    expect(bounds.x, closeTo(100, 0.01));
    expect(bounds.y, closeTo(100, 0.01));

    // Editing height scales width proportionally around the anchor.
    await submitField(3, '200');
    bounds = controller.selectedBounds!;
    expect(bounds.width, closeTo(600, 0.01));
    expect(bounds.height, closeTo(200, 0.01));
    expect(bounds.x, closeTo(100, 0.01));
    expect(bounds.y, closeTo(100, 0.01));

    // Unlock: width and height are independent again.
    await tester.tap(find.byKey(const ValueKey('transform-ratio-lock')));
    await tester.pump();
    expect(controller.keepAspectRatio, isFalse);
    expect(find.byIcon(LucideIcons.lockOpen), findsOneWidget);
    await submitField(2, '400');
    bounds = controller.selectedBounds!;
    expect(bounds.width, closeTo(400, 0.01));
    expect(bounds.height, closeTo(200, 0.01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('precise transform ratio lock uses image aspect lock', (
    tester,
  ) async {
    final controller = StudioController(
      store: _MemoryProjectStore(),
      billingService: _UnlockedTestBillingService(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Image Ratio Test',
      width: 1200,
      height: 800,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final image = ImageObject(
      id: 'ratio-image',
      name: 'Ratio Image',
      layerId: controller.activeLayerId,
      visible: true,
      locked: false,
      style: const ObjectStyle(fillEnabled: false, strokeEnabled: false),
      src: 'data:image/png;base64,AA==',
      naturalWidth: 400,
      naturalHeight: 200,
      x: 100,
      y: 100,
      width: 200,
      height: 100,
    );
    controller.addObject(image);
    controller.selectObjects([image.id]);
    controller.setTransformAnchor(TransformAnchor.topLeft);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Scaffold(
          body: SingleChildScrollView(
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) =>
                  PreciseTransformPanel(controller: controller),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byIcon(LucideIcons.lock), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('transform-ratio-lock')));
    await tester.pump();
    expect((controller.selectedObject! as ImageObject).aspectLocked, isFalse);
    expect(find.byIcon(LucideIcons.lockOpen), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(2), '300');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    final resized = controller.selectedObject! as ImageObject;
    expect(resized.width, closeTo(300, 0.01));
    expect(resized.height, closeTo(100, 0.01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('controller converts text and stroke into curve paths', (
    tester,
  ) async {
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Curve Conversion',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final text = createTextObject(
      id: 'curve-text',
      layerId: controller.activeLayerId,
      textMode: TextMode.point,
      x: 120,
      y: 120,
      content: 'Arsiran',
      fillColor: '#111827',
      fillOpacity: 1,
      opacity: 1,
      blendMode: BlendModeType.normal,
    );
    controller.addObject(text);
    controller.selectObjects([text.id]);
    await tester.runAsync(() async {
      await controller.convertSelectedTextToCurve();
    });
    expect(controller.doc.objects.whereType<TextObject>(), isEmpty);
    final textCurve = controller.doc.objects.whereType<PathObject>().single;
    expect(textCurve.id, 'curve-text');
    expect(textCurve.nodes.length, greaterThanOrEqualTo(3));
    expect(textCurve.style.fillEnabled, isTrue);
    expect(textCurve.fillRule, 'nonzero');
    expect(textCurve.subpaths, isNotEmpty);
    final glyphNodes = [
      ...textCurve.nodes,
      for (final subpath in textCurve.subpaths) ...subpath.nodes,
    ];
    expect(
      glyphNodes.any((node) => node.inHandle != null || node.outHandle != null),
      isTrue,
    );

    final rect = RectObject(
      id: 'stroke-rect',
      name: 'Stroke Rect',
      layerId: controller.activeLayerId,
      visible: true,
      locked: false,
      style: const ObjectStyle(
        fillEnabled: false,
        strokeEnabled: true,
        strokeColor: '#DC2626',
        strokeWidth: 8,
      ),
      x: 240,
      y: 200,
      width: 180,
      height: 120,
    );
    controller.addObject(rect);
    controller.selectObjects([rect.id]);
    await tester.runAsync(() async {
      await controller.expandSelectedStrokeToCurve();
    });
    expect(controller.doc.objects.whereType<RectObject>(), isEmpty);
    final strokeCurve = controller.doc.objects
        .whereType<PathObject>()
        .firstWhere((p) => p.id == 'stroke-rect');
    expect(strokeCurve.nodes.length, greaterThanOrEqualTo(3));
    expect(strokeCurve.style.fillEnabled, isTrue);
    expect(strokeCurve.style.fillColor, '#DC2626');
    expect(strokeCurve.style.strokeEnabled, isFalse);
    expect(controller.toast, 'Stroke converted to curve');
  });

  testWidgets(
    'text to curve fallback traces smooth contours for missing fonts',
    (tester) async {
      final controller = StudioController(store: _MemoryProjectStore());
      addTearDown(controller.dispose);
      await controller.init();
      await controller.createCustomProject(
        name: 'Fallback Curve Conversion',
        width: 800,
        height: 600,
        backgroundColor: '#FFFFFF',
        transparentBackground: false,
      );
      final text = createTextObject(
        id: 'fallback-curve-text',
        layerId: controller.activeLayerId,
        textMode: TextMode.point,
        x: 120,
        y: 120,
        content: 'ハン',
        fillColor: '#EF4444',
        fillOpacity: 1,
        opacity: 1,
        blendMode: BlendModeType.normal,
      ).copyWith(fontFamily: '"Missing CJK", sans-serif');
      controller.addObject(text);
      controller.selectObjects([text.id]);
      await tester.runAsync(() async {
        await controller.convertSelectedTextToCurve();
      });
      final curve = controller.doc.objects.whereType<PathObject>().single;
      expect(curve.fillRule, 'evenodd');
      expect(curve.nodes.length, greaterThanOrEqualTo(3));
      final nodes = [
        ...curve.nodes,
        for (final subpath in curve.subpaths) ...subpath.nodes,
      ];
      expect(
        nodes.any((node) => node.inHandle != null || node.outHandle != null),
        isTrue,
      );
    },
  );

  test('break apart splits compound curves and keeps their holes', () {
    List<AnchorNode> square(
      double x,
      double y,
      double size, {
      bool reverse = false,
    }) {
      final pts = [
        Point(x, y),
        Point(x + size, y),
        Point(x + size, y + size),
        Point(x, y + size),
      ];
      if (reverse) {
        final r = pts.reversed.toList();
        return [for (final p in r) AnchorNode(id: uid('n'), x: p.x, y: p.y)];
      }
      return [for (final p in pts) AnchorNode(id: uid('n'), x: p.x, y: p.y)];
    }

    final compound = PathObject(
      id: 'compound',
      name: 'Logo (Curve)',
      layerId: 'layer',
      visible: true,
      locked: false,
      style: const ObjectStyle(
        fillEnabled: true,
        fillColor: '#EF4444',
        fillOpacity: 1,
        opacity: 1,
        blendMode: BlendModeType.normal,
      ),
      nodes: square(0, 0, 100),
      closed: true,
      subpaths: [
        SubPath(nodes: square(25, 25, 50, reverse: true), closed: true),
        SubPath(nodes: square(150, 0, 100), closed: true),
        SubPath(nodes: square(175, 25, 50, reverse: true), closed: true),
      ],
      fillRule: 'evenodd',
    );

    expect(countBreakApartComponents(compound), 2);
    final pieces = breakApartPathObject(compound);
    expect(pieces, hasLength(2));
    expect(pieces.map((p) => p.name), ['Logo 1', 'Logo 2']);
    expect(pieces.map((p) => p.id).toSet(), hasLength(2));
    for (final piece in pieces) {
      expect(piece.nodes, hasLength(4));
      expect(piece.subpaths, hasLength(1));
      expect(piece.fillRule, 'evenodd');
      expect(piece.style.fillColor, '#EF4444');
      expect(piece.layerId, 'layer');
    }
  });

  testWidgets('controller breaks apart converted text curves by whitespace', (
    tester,
  ) async {
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Break Apart Curves',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final text = createTextObject(
      id: 'break-apart-text',
      layerId: controller.activeLayerId,
      textMode: TextMode.point,
      x: 120,
      y: 120,
      content: 'AB',
      fillColor: '#111827',
      fillOpacity: 1,
      opacity: 1,
      blendMode: BlendModeType.normal,
    );
    controller.addObject(text);
    controller.selectObjects([text.id]);
    await tester.runAsync(() async {
      await controller.convertSelectedTextToCurve();
    });
    expect(controller.doc.objects.whereType<PathObject>(), hasLength(1));
    expect(controller.canBreakApartSelectedCurves, isTrue);

    controller.breakApartSelectedCurves();
    final pieces = controller.doc.objects.whereType<PathObject>().toList();
    expect(pieces, hasLength(2));
    expect(controller.selectedObjectIds, hasLength(2));
    expect(controller.toast, 'Broke apart curve into 2 curves');
    expect(pieces.map((p) => p.style.fillColor).toSet(), {'#111827'});
    expect(pieces.any((p) => p.subpaths.isNotEmpty), isTrue);
    expect(controller.canBreakApartSelectedCurves, isFalse);
  });

  testWidgets('break apart action is available in path inspector', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Break Apart UI',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final text = createTextObject(
      id: 'break-apart-ui-text',
      layerId: controller.activeLayerId,
      textMode: TextMode.point,
      x: 120,
      y: 120,
      content: 'AB',
      fillColor: '#111827',
      fillOpacity: 1,
      opacity: 1,
      blendMode: BlendModeType.normal,
    );
    controller.addObject(text);
    controller.selectObjects([text.id]);
    await tester.runAsync(() async {
      await controller.convertSelectedTextToCurve();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: StudioScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    final button = find.byKey(const ValueKey('break-apart-path'));
    expect(button, findsOneWidget);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(controller.doc.objects.whereType<PathObject>(), hasLength(2));
    await tester.pump(const Duration(seconds: 2));
  });

  test('button elements serialize, hit-test, transform and export', () {
    final layer = Layer(id: 'btn-layer', name: 'Button Layer');
    final docBase = createBlankDocument(400, 300).copyWith(layers: [layer]);
    final button =
        createButtonObject(
          id: 'btn-1',
          layerId: layer.id,
          x: 100,
          y: 80,
          content: 'Launch',
        ).copyWith(
          padding: 24,
          cornerRadius: 18,
          fontSize: 20,
          textAlign: TextAlignType.right,
          textColor: '#FFFFFF',
        );
    final doc = docBase.copyWith(objects: [button]);
    final restored = VectorDocument.fromJson(doc.toJson());
    final restoredButton = restored.objects.single;
    expect(restoredButton, isA<ButtonObject>());
    final b = restoredButton as ButtonObject;
    expect(b.content, 'Launch');
    expect(b.padding, 24);
    expect(b.cornerRadius, 18);
    expect(b.fontSize, 20);
    expect(b.textAlign, TextAlignType.right);
    expect(b.textColor, '#FFFFFF');

    expect(getObjectBounds(b).width, 180);
    expect(getObjectBounds(b).height, 64);
    expect(hitTestObject(b, const Point(150, 100)), isTrue);
    expect(hitTestObject(b, const Point(10, 10)), isFalse);

    final moved = translateObject(b, 20, 30) as ButtonObject;
    expect(moved.x, 120);
    expect(moved.y, 110);
    final scaled = scaleObjectInBounds(
      b,
      getObjectBounds(b),
      const BoundingBox(50, 60, 120, 48),
    ) as ButtonObject;
    expect(scaled.width, 120);
    expect(scaled.height, 48);
    final rotated =
        rotateObjectBy(b, const Point(190, 112), 30) as ButtonObject;
    expect(rotated.rotation, 30);
    final flipped = flipObject(b, horizontal: true) as ButtonObject;
    expect(flipped.flipX, isTrue);

    final svg = serializeDocumentToSvg(doc);
    expect(svg, contains('>Launch</tspan>'));
    expect(svg, contains('rx="18.0"'));
    expect(svg, contains('fill="#FFFFFF"'));
    expect(svg, contains('font-size="20.0"'));

    final html = serializeDocumentToHtml(doc);
    expect(html, contains('Launch'));
    expect(html, contains('k-btn-text-'));
    expect(html, contains('fill: #ffffff'));
    expect(html, contains('text-anchor: end'));
  });

  test('framed text padding resizes the frame on all sides', () {
    final frame = createTextObject(
      id: 'frame-text',
      layerId: 'layer-1',
      textMode: TextMode.frame,
      x: 60,
      y: 40,
      width: 420,
      height: 220,
      content: 'Frame',
      fillColor: '#111827',
      fillOpacity: 1,
      opacity: 1,
      blendMode: BlendModeType.normal,
    );
    final initialLayout = layoutTextObject(frame);
    final grown = applyTextPadding(frame, 26);
    expect(grown.padding, 26);
    expect(grown.x, frame.x);
    expect(grown.y, frame.y);
    expect(grown.width, closeTo(frame.width + 20, 0.001));
    expect(grown.height, closeTo(frame.height + 20, 0.001));
    expect(
      grown.width - grown.padding * 2,
      closeTo(frame.width - frame.padding * 2, 0.001),
    );
    expect(
      grown.height - grown.padding * 2,
      closeTo(frame.height - frame.padding * 2, 0.001),
    );
    expect(grown.width, greaterThanOrEqualTo(initialLayout.contentWidth + 52));
    expect(
      grown.height,
      greaterThanOrEqualTo(initialLayout.contentHeight + 52),
    );

    final shrunk = applyTextPadding(grown, 16);
    expect(shrunk.padding, 16);
    expect(shrunk.width, closeTo(frame.width, 0.001));
    expect(shrunk.height, closeTo(frame.height, 0.001));

    // A tight frame grows so the text stays fully padded instead of clipping.
    final tight = frame.copyWith(width: 80, height: 40, padding: 16);
    final tightLayout = layoutTextObject(tight);
    final fixed = applyTextPadding(tight, 30);
    expect(fixed.width, greaterThanOrEqualTo(tightLayout.contentWidth + 60));
    expect(fixed.height, greaterThanOrEqualTo(tightLayout.contentHeight + 60));

    // Point text ignores frame padding entirely.
    final point = createTextObject(
      id: 'point-text',
      layerId: 'layer-1',
      textMode: TextMode.point,
      x: 60,
      y: 40,
      content: 'Point',
      fillColor: '#111827',
      fillOpacity: 1,
      opacity: 1,
      blendMode: BlendModeType.normal,
    );
    expect(identical(applyTextPadding(point, 24), point), isTrue);
  });

  test('button padding resizes bounds automatically on all sides', () {
    final button = createButtonObject(
      id: 'pad-btn',
      layerId: 'layer-1',
      x: 80,
      y: 60,
      content: 'Button',
    );
    final initialLayout = layoutButtonObject(button);
    final grown = applyButtonPadding(button, 30);
    expect(grown.padding, 30);
    expect(grown.x, button.x);
    expect(grown.y, button.y);
    expect(grown.width, closeTo(button.width + 20, 0.001));
    expect(grown.height, closeTo(button.height + 20, 0.001));
    expect(
      grown.width - grown.padding * 2,
      closeTo(button.width - button.padding * 2, 0.001),
    );
    expect(
      grown.height - grown.padding * 2,
      closeTo(button.height - button.padding * 2, 0.001),
    );
    expect(grown.width, greaterThanOrEqualTo(initialLayout.contentWidth + 60));
    expect(
      grown.height,
      greaterThanOrEqualTo(initialLayout.contentHeight + 60),
    );

    final shrunk = applyButtonPadding(grown, 20);
    expect(shrunk.padding, 20);
    expect(shrunk.width, closeTo(button.width, 0.001));
    expect(shrunk.height, closeTo(button.height, 0.001));

    // A tight button grows to keep the label fully padded instead of clipping.
    final tight = button.copyWith(width: 80, height: 20, padding: 20);
    final fixed = applyButtonPadding(tight, 40);
    final tightLayout = layoutButtonObject(tight);
    expect(fixed.width, greaterThanOrEqualTo(40));
    expect(fixed.height, greaterThanOrEqualTo(tightLayout.contentHeight + 80));
    expect(fixed.width, greaterThanOrEqualTo(tightLayout.contentWidth + 80));
  });

  test('connector arrows serialize, hit-test, transform and export', () {
    final layer = Layer(id: 'conn-layer', name: 'Connector Layer');
    final docBase = createBlankDocument(600, 400).copyWith(layers: [layer]);
    final connector = ConnectorObject(
      id: 'conn-1',
      name: 'Elbow Arrow',
      layerId: layer.id,
      visible: true,
      locked: false,
      style: const ObjectStyle(
        fillEnabled: false,
        fillOpacity: 0,
        strokeEnabled: true,
        strokeColor: '#334155',
        strokeWidth: 3,
        strokeOpacity: 1,
      ),
      x1: 100,
      y1: 80,
      x2: 320,
      y2: 220,
      route: ConnectorRoute.elbow,
      direction: ConnectorDirection.both,
      tip: ConnectorTip.circle,
      tipSize: 20,
      cornerRadius: 24,
    );
    final doc = docBase.copyWith(objects: [connector]);
    final restored =
        VectorDocument.fromJson(doc.toJson()).objects.single as ConnectorObject;
    expect(restored.route, ConnectorRoute.elbow);
    expect(restored.direction, ConnectorDirection.both);
    expect(restored.tip, ConnectorTip.circle);
    expect(restored.tipSize, 20);
    expect(restored.cornerRadius, 24);
    expect(restored.x1, 100);
    expect(restored.y1, 80);
    expect(restored.x2, 320);
    expect(restored.y2, 220);

    final bounds = getObjectBounds(connector);
    expect(bounds.x, 100);
    expect(bounds.y, 80);
    expect(bounds.width, 220);
    expect(bounds.height, 140);
    expect(hitTestObject(connector, const Point(200, 80)), isTrue);
    expect(hitTestObject(connector, const Point(320, 150)), isTrue);
    expect(hitTestObject(connector, const Point(40, 40)), isFalse);

    final moved = translateObject(connector, 20, 15) as ConnectorObject;
    expect(moved.x1, 120);
    expect(moved.y1, 95);
    expect(moved.x2, 340);
    expect(moved.y2, 235);

    final scaled = scaleObjectInBounds(
      connector,
      bounds,
      const BoundingBox(100, 80, 110, 70),
    ) as ConnectorObject;
    expect(scaled.x1, closeTo(100, 0.001));
    expect(scaled.y1, closeTo(80, 0.001));
    expect(scaled.x2, closeTo(210, 0.001));
    expect(scaled.y2, closeTo(150, 0.001));

    final rotated =
        rotateObjectBy(connector, const Point(210, 150), 90) as ConnectorObject;
    expect(rotated.x1, closeTo(280, 0.001));
    expect(rotated.y1, closeTo(40, 0.001));
    expect(rotated.x2, closeTo(140, 0.001));
    expect(rotated.y2, closeTo(260, 0.001));

    final flipped = flipObject(connector, horizontal: true) as ConnectorObject;
    expect(flipped.x1, closeTo(320, 0.001));
    expect(flipped.x2, closeTo(100, 0.001));

    final curve = shapeToPathObject(connector);
    expect(curve.closed, isFalse);
    expect(curve.nodes.length, greaterThan(3));

    final svg = serializeDocumentToSvg(doc);
    expect(svg, contains('fill="none"'));
    expect(svg, contains('stroke="#334155"'));
    expect(svg, contains('<circle cx='));
    expect(svg, contains('stroke-linecap="round"'));

    final html = serializeDocumentToHtml(doc);
    expect(html, contains('k-conn-tip-'));
    expect(html, contains('<circle class="k-conn-tip-'));
    expect(html, contains('fill: #334155'));

    for (final route in ConnectorRoute.values) {
      for (final tip in ConnectorTip.values) {
        final variant = connector.copyWith(
          route: route,
          tip: tip,
          direction: ConnectorDirection.both,
        );
        final variantDoc = docBase.copyWith(objects: [variant]);
        final variantSvg = serializeDocumentToSvg(variantDoc);
        expect(variantSvg, contains('stroke="#334155"'));
        if (tip == ConnectorTip.arrow ||
            tip == ConnectorTip.triangle ||
            tip == ConnectorTip.diamond) {
          expect(variantSvg, contains('fill="#334155"'));
        }
        expect(
          serializeDocumentToHtml(variantDoc),
          contains('data-name="Elbow Arrow"'),
        );
      }
    }
  });

  test('resolution labels identify common HD/FHD/2K/4K/8K sizes', () {
    expect(resolutionLabelForPixels(1280, 720), 'HD');
    expect(resolutionLabelForPixels(720, 1280), 'HD');
    expect(resolutionLabelForPixels(1366, 768), 'HD');
    expect(resolutionLabelForPixels(1920, 1080), 'FHD');
    expect(resolutionLabelForPixels(1080, 1920), 'FHD');
    expect(resolutionLabelForPixels(2560, 1440), '2K');
    expect(resolutionLabelForPixels(2048, 1080), '2K DCI');
    expect(resolutionLabelForPixels(3840, 2160), '4K');
    expect(resolutionLabelForPixels(4096, 2160), '4K DCI');
    expect(resolutionLabelForPixels(5120, 2880), '5K');
    expect(resolutionLabelForPixels(7680, 4320), '8K');
    expect(resolutionLabelForPixels(800, 600), isNull);
    expect(resolutionLabelForPixels(0, 1080), isNull);
  });
}
