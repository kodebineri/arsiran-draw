import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kromia_studio/core/boolean_ops.dart';
import 'package:kromia_studio/core/file_service.dart';
import 'package:kromia_studio/core/font_manager.dart';
import 'package:kromia_studio/core/geometry.dart';
import 'package:kromia_studio/core/project_store.dart';
import 'package:kromia_studio/core/renderer.dart';
import 'package:kromia_studio/core/sample_document.dart';
import 'package:kromia_studio/core/text_layout.dart';
import 'package:kromia_studio/core/svg_export.dart';
import 'package:kromia_studio/core/templates.dart';
import 'package:kromia_studio/core/units.dart';
import 'package:kromia_studio/main.dart';
import 'package:kromia_studio/models/vector.dart';
import 'package:kromia_studio/state/studio_controller.dart';
import 'package:kromia_studio/ui/export_dialog.dart';
import 'package:kromia_studio/ui/font_catalog_dialog.dart';
import 'package:kromia_studio/ui/inspector_panel.dart' show showColorPickerDialog;
import 'package:kromia_studio/ui/studio_canvas.dart';
import 'package:kromia_studio/ui/studio_screen.dart';
import 'package:kromia_studio/ui/touch_pulse.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('all templates serialize to valid, non-empty SVG', () {
    for (final template in projectTemplates) {
      final doc = template.createDocument();
      final svg = serializeDocumentToSvg(doc);
      expect(svg, contains('<svg xmlns="http://www.w3.org/2000/svg"'));
      expect(svg, contains('</svg>'));
      expect(svg, isNot(contains('data-name="Backdrop & Sun"')));
    }
  });

  test('document JSON round-trip preserves objects', () {
    final doc = createSampleDocument();
    final restored = VectorDocument.fromJson(doc.toJson());
    expect(restored.objects.length, doc.objects.length);
    expect(restored.layers.length, doc.layers.length);
    expect(restored.name, doc.name);
  });

  test('geometry computes bounds and hit testing', () {
    final rect = RectObject(
      id: 'rect',
      name: 'Rect',
      layerId: 'layer',
      visible: true,
      locked: false,
      style: const ObjectStyle(),
      x: 10,
      y: 20,
      width: 100,
      height: 50,
    );
    final bounds = getObjectBounds(rect);
    expect(bounds.x, 10);
    expect(bounds.y, 20);
    expect(bounds.width, 100);
    expect(bounds.height, 50);
    expect(hitTestObject(rect, const Point(40, 40)), isTrue);
    expect(hitTestObject(rect, const Point(500, 500)), isFalse);
  });

  test('fill hit region detects open pencil loops and unfilled shapes', () {
    final loop = PathObject(
      id: 'pencil-loop',
      name: 'Pencil Loop',
      layerId: 'layer',
      visible: true,
      locked: false,
      style: const ObjectStyle(
        fillEnabled: false,
        strokeEnabled: true,
        strokeColor: '#111111',
        strokeWidth: 4,
      ),
      closed: false,
      nodes: const [
        AnchorNode(id: 'n1', x: 0, y: 0),
        AnchorNode(id: 'n2', x: 100, y: 0),
        AnchorNode(id: 'n3', x: 100, y: 100),
        AnchorNode(id: 'n4', x: 0, y: 100),
      ],
    );
    // An unfilled open path is only hit on its stroke before filling.
    expect(hitTestObject(loop, const Point(50, 50)), isFalse);
    // But fill targeting recognizes the space enclosed by the loop.
    expect(hitTestFillRegion(loop, const Point(50, 50)), isTrue);
    expect(hitTestFillRegion(loop, const Point(150, 150)), isFalse);

    // Once filled, normal selection hit-testing also matches the interior.
    final filled = loop.copyWith(
      style: loop.style.copyWith(fillEnabled: true),
    );
    expect(hitTestObject(filled, const Point(50, 50)), isTrue);

    final hollowRect = RectObject(
      id: 'hollow',
      name: 'Hollow',
      layerId: 'layer',
      visible: true,
      locked: false,
      style: const ObjectStyle(fillEnabled: false, strokeEnabled: true),
      x: 200,
      y: 200,
      width: 80,
      height: 80,
    );
    expect(hitTestFillRegion(hollowRect, const Point(240, 240)), isTrue);
  });

  test('flip transforms text, shapes and exports flipped transforms', () async {
    final text = createTextObject(
      id: 'flip-text',
      layerId: 'layer',
      textMode: TextMode.point,
      x: 100,
      y: 100,
      content: 'Hello',
      fillColor: '#FFFFFF',
      fillOpacity: 1,
      opacity: 1,
      blendMode: BlendModeType.normal,
    ).copyWith(rotation: 15);

    final flippedTextH = flipObject(
      text,
      horizontal: true,
      centerOverride: const Point(150, 120),
    ) as TextObject;
    expect(flippedTextH.flipX, isTrue);
    expect(flippedTextH.flipY, isFalse);
    expect(flippedTextH.rotation, -15);
    expect(flippedTextH.textAlign, text.textAlign);

    final flippedTextBoth = flipObject(
      flippedTextH,
      horizontal: false,
      centerOverride: const Point(150, 120),
    ) as TextObject;
    expect(flippedTextBoth.flipX, isTrue);
    expect(flippedTextBoth.flipY, isTrue);
    expect(flippedTextBoth.rotation, 15);

    final polygon = PolygonObject(
      id: 'flip-poly',
      name: 'Star',
      layerId: 'layer',
      visible: true,
      locked: false,
      style: const ObjectStyle(fillColor: '#4F7DF3'),
      cx: 200,
      cy: 180,
      radius: 80,
      innerRadius: 36,
      sides: 5,
      isStar: true,
      rotation: 22,
    );
    final mirrored = flipObject(
      polygon,
      horizontal: true,
      centerOverride: Point(polygon.cx, polygon.cy),
    ) as PolygonObject;
    expect(mirrored.flipX, isTrue);
    expect(mirrored.rotation, -22);
    final originalPts = getPolygonVertices(polygon);
    final mirroredPts = getPolygonVertices(mirrored);
    expect(mirroredPts.length, originalPts.length);
    for (var i = 0; i < originalPts.length; i++) {
      expect(mirroredPts[i].x, closeTo(2 * polygon.cx - originalPts[i].x, 0.001));
      expect(mirroredPts[i].y, closeTo(originalPts[i].y, 0.001));
    }

    final rect = RectObject(
      id: 'flip-rect',
      name: 'Rect',
      layerId: 'layer',
      visible: true,
      locked: false,
      style: const ObjectStyle(fillColor: '#F97316'),
      x: 50,
      y: 60,
      width: 120,
      height: 80,
    );
    final flippedRect = flipObject(rect, horizontal: true) as RectObject;
    expect(flippedRect.flipX, isTrue);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Flip Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.addObject(text.copyBase(layerId: controller.activeLayerId));
    controller.addObject(rect.copyBase(layerId: controller.activeLayerId));
    controller.selectObjects([text.id, rect.id]);
    controller.flipSelected(true);
    final afterFlipText = controller.doc.objects
        .firstWhere((o) => o.id == 'flip-text') as TextObject;
    final afterFlipRect = controller.doc.objects
        .firstWhere((o) => o.id == 'flip-rect') as RectObject;
    expect(afterFlipText.flipX, isTrue);
    expect(afterFlipRect.flipX, isTrue);
    final svg = serializeDocumentToSvg(controller.doc);
    expect(svg, contains('scale(-1 1)'));
  });

  testWidgets('fill tool fills empty space inside an open pencil loop',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Flood Fill Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.addObject(
      PathObject(
        id: 'pencil-loop',
        name: 'Pencil Loop',
        layerId: controller.activeLayerId,
        visible: true,
        locked: false,
        style: const ObjectStyle(
          fillEnabled: false,
          strokeEnabled: true,
          strokeColor: '#111111',
          strokeWidth: 4,
        ),
        closed: false,
        nodes: const [
          AnchorNode(id: 'a', x: 300, y: 200),
          AnchorNode(id: 'b', x: 500, y: 200),
          AnchorNode(id: 'c', x: 500, y: 400),
          AnchorNode(id: 'd', x: 300, y: 400),
        ],
      ),
    );
    controller.clearSelection();
    controller.updateActiveStyle(
      fillColor: '#22D3EE',
      fillOpacity: 0.5,
      fillType: FillType.solid,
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

    final canvasRect = tester.getRect(find.byType(StudioCanvas));
    Offset worldPoint(double x, double y) {
      final vp = controller.viewport;
      return canvasRect.topLeft +
          Offset(vp.panX + x * vp.zoom, vp.panY + y * vp.zoom);
    }

    // Tapping outside the loop reports that there is nothing to fill.
    await tester.tapAt(worldPoint(650, 500));
    await tester.pump();
    expect(
      controller.doc.objects.firstWhere((o) => o.id == 'pencil-loop').style
          .fillEnabled,
      isFalse,
    );
    expect(controller.toast, 'No enclosed area to fill');

    // Tapping the empty interior fills the loop.
    await tester.tapAt(worldPoint(400, 300));
    await tester.pump();
    final filled = controller.doc.objects
        .firstWhere((o) => o.id == 'pencil-loop') as PathObject;
    expect(filled.style.fillEnabled, isTrue);
    expect(filled.style.fillColor, '#22D3EE');
    expect(filled.style.fillOpacity, 0.5);
    expect(controller.toast, 'Filled Pencil Loop');
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('welcome screen opens a template into the studio', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(store: _MemoryProjectStore());
    await controller.init();
    await tester.pumpWidget(KromiaApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('Welcome to Kromia Studio'), findsOneWidget);
    expect(find.text('Bauhaus Poster'), findsWidgets);

    await tester.tap(find.text('Bauhaus Poster').first);
    await tester.pumpAndSettle();

    expect(controller.showWelcome, isFalse);
    expect(controller.hasActiveCanvas, isTrue);
    expect(controller.doc.name, 'Bauhaus Poster');
    expect(controller.doc.objects, isNotEmpty);
    expect(find.byType(CustomPaint), findsWidgets);
  });

  test('controller commits edits with undo/redo and persisted projects', () async {
    final store = _MemoryProjectStore();
    final controller = StudioController(store: store);
    await controller.init();
    await controller.createCustomProject(
      name: 'Test Board',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    expect(controller.showWelcome, isFalse);
    expect(controller.doc.objects, isEmpty);

    controller.addObject(
      RectObject(
        id: 'r1',
        name: 'Rect',
        layerId: controller.activeLayerId,
        visible: true,
        locked: false,
        style: const ObjectStyle(),
        x: 10,
        y: 20,
        width: 120,
        height: 80,
      ),
    );
    expect(controller.doc.objects.length, 1);
    expect(controller.historyPast.length, 1);

    controller.undo();
    expect(controller.doc.objects, isEmpty);
    controller.redo();
    expect(controller.doc.objects.length, 1);

    await controller.returnToWelcome();
    expect(controller.showWelcome, isTrue);
    expect(
      store.projects.any((p) => p.doc.name == 'Test Board'),
      isTrue,
    );
    expect(controller.projects.length, 1);
    controller.dispose();
  });

  testWidgets('canvas creates a rectangle with a drag gesture', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Draw Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: StudioScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    controller.setTool(ToolId.rect);
    await tester.pump();
    final canvasRect = tester.getRect(find.byType(StudioCanvas));
    final start = canvasRect.center - const Offset(60, 40);
    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveBy(const Offset(160, 110));
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(controller.doc.objects.length, 1);
    final created = controller.doc.objects.first;
    expect(created, isA<RectObject>());
    expect((created as RectObject).width, greaterThan(10));
    expect(created.height, greaterThan(10));
    expect(controller.historyPast.isNotEmpty, isTrue);

    controller.undo();
    expect(controller.doc.objects, isEmpty);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('inserting text opens the editor and applies without controller lifecycle errors',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Text Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: StudioScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    controller.setTool(ToolId.text);
    await tester.pump();
    final canvasRect = tester.getRect(find.byType(StudioCanvas));
    await tester.tapAt(canvasRect.center);
    await tester.pumpAndSettle();

    expect(find.text('Edit Text'), findsOneWidget);
    expect(controller.doc.objects.whereType<TextObject>().length, 1);

    final textField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(textField, 'Hello Kromia');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    final inserted = controller.doc.objects.whereType<TextObject>().single;
    expect(inserted.content, 'Hello Kromia');
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('long press opens the context menu and copy action works',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Menu Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.addObject(
      RectObject(
        id: 'menu-rect',
        name: 'Menu Rect',
        layerId: controller.activeLayerId,
        visible: true,
        locked: false,
        style: const ObjectStyle(),
        x: 300,
        y: 200,
        width: 200,
        height: 200,
      ),
    );
    controller.clearSelection();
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
    final gesture = await tester.startGesture(canvasRect.center);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(controller.contextMenu, isNotNull);
    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('Paste'), findsOneWidget);
    expect(find.text('Menu Rect'), findsWidgets);
    await gesture.up();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(controller.clipboardObjects.length, 1);
    expect(controller.contextMenu, isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('holding on an object then dragging moves it and dismisses the menu',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Touch Drag Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.addObject(
      RectObject(
        id: 'drag-rect',
        name: 'Drag Rect',
        layerId: controller.activeLayerId,
        visible: true,
        locked: false,
        style: const ObjectStyle(),
        x: 300,
        y: 200,
        width: 200,
        height: 200,
      ),
    );
    controller.clearSelection();
    controller.snapEnabled = false;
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
    final gesture = await tester.startGesture(canvasRect.center);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(controller.contextMenu, isNotNull);

    await gesture.moveBy(const Offset(120, 60));
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(controller.contextMenu, isNull);
    final moved = controller.doc.objects.single as RectObject;
    expect(moved.x, greaterThan(300));
    expect(moved.y, greaterThan(200));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('color picker shows wheel, updates hex, and applies safely',
      (tester) async {
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  picked = await showColorPickerDialog(context, '#4F7DF3');
                },
                child: const Text('Open Picker'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Picker'));
    await tester.pumpAndSettle();

    expect(find.text('Color Picker'), findsOneWidget);
    expect(find.text('Brightness'), findsOneWidget);
    expect(find.text('Presets'), findsOneWidget);
    expect(find.text('Create Palette'), findsNothing);
    expect(find.text('analogous'), findsNothing);
    final wheelFinder = find.byKey(const ValueKey('color-wheel'));
    expect(wheelFinder, findsOneWidget);
    final initialHex = (tester.widget<TextField>(find.byType(TextField))).controller!.text;
    expect(initialHex, '#4F7DF3');

    final wheelRect = tester.getRect(wheelFinder);
    await tester.tapAt(wheelRect.topCenter + Offset(20, 30));
    await tester.pump();
    final changedHex = (tester.widget<TextField>(find.byType(TextField))).controller!.text;
    expect(changedHex, isNot(initialHex));
    expect(RegExp(r'^#[0-9A-F]{6}$').hasMatch(changedHex), isTrue);

    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(picked, changedHex);
    expect(tester.takeException(), isNull);
  });

  testWidgets('multi-page creation uses current size and preserves each page',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Pages Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.addObject(
      RectObject(
        id: 'page-1-rect',
        name: 'Page 1 Rect',
        layerId: controller.activeLayerId,
        visible: true,
        locked: false,
        style: const ObjectStyle(fillColor: '#4F7DF3'),
        x: 40,
        y: 40,
        width: 120,
        height: 80,
      ),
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
    expect(find.text('Page 1 / 1'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('new-page-button')));
    await tester.pumpAndSettle();
    expect(find.text('New Page'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('new-page-width-field')),
          )
          .controller!
          .text,
      '800',
    );
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('new-page-height-field')),
          )
          .controller!
          .text,
      '600',
    );
    expect(find.textContaining('Default size matches the current page'),
        findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('new-page-create-button')));
    await tester.pumpAndSettle();

    expect(controller.doc.pages.length, 2);
    expect(controller.doc.activePageIndex, 1);
    expect(controller.doc.pages.last.name, 'Page 2');
    expect(controller.doc.artboard.width, 800);
    expect(controller.doc.artboard.height, 600);
    expect(controller.doc.objects, isEmpty);
    expect(controller.doc.pages.first.objects.single.id, 'page-1-rect');
    expect(find.text('Page 2 / 2'), findsOneWidget);

    controller.addObject(
      RectObject(
        id: 'page-2-rect',
        name: 'Page 2 Rect',
        layerId: controller.activeLayerId,
        visible: true,
        locked: false,
        style: const ObjectStyle(fillColor: '#F97316'),
        x: 60,
        y: 60,
        width: 100,
        height: 100,
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('page-prev')));
    await tester.pumpAndSettle();
    expect(controller.doc.activePageIndex, 0);
    expect(controller.doc.objects.single.id, 'page-1-rect');

    await tester.tap(find.byKey(const ValueKey('page-next')));
    await tester.pumpAndSettle();
    expect(controller.doc.activePageIndex, 1);
    expect(controller.doc.objects.single.id, 'page-2-rect');

    await tester.tap(find.byKey(const ValueKey('new-page-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('new-page-name-field')),
      'Wide Page',
    );
    await tester.enterText(
      find.byKey(const ValueKey('new-page-width-field')),
      '1024',
    );
    await tester.enterText(
      find.byKey(const ValueKey('new-page-height-field')),
      '512',
    );
    await tester.tap(find.byKey(const ValueKey('new-page-create-button')));
    await tester.pumpAndSettle();
    expect(controller.doc.pages.length, 3);
    expect(controller.doc.activePageIndex, 2);
    expect(controller.doc.pages.last.name, 'Wide Page');
    expect(controller.doc.artboard.width, 1024);
    expect(controller.doc.artboard.height, 512);
    expect(find.text('Page 3 / 3'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('page-overview-button')));
    await tester.pumpAndSettle();
    expect(find.text('Pages'), findsOneWidget);
    final firstPage = controller.doc.pages.first;
    expect(find.byKey(ValueKey('page-row-${firstPage.id}')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('page-rename-${firstPage.id}')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('rename-dialog-field')),
      'Cover',
    );
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    expect(controller.doc.pages.first.name, 'Cover');

    final widePage = controller.doc.pages.last;
    await tester.tap(find.byKey(ValueKey('page-delete-${widePage.id}')));
    await tester.pumpAndSettle();
    expect(controller.doc.pages.length, 2);
    expect(controller.doc.pages.last.name, 'Page 2');
    expect(controller.doc.activePageIndex, 1);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('page-active-name')))
          .data,
      'Page 2',
    );
    await tester.tap(find.byKey(const ValueKey('page-prev')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('page-active-name')))
          .data,
      'Cover',
    );
    expect(find.text('Page 1 / 2'), findsOneWidget);

    final restored = VectorDocument.fromJson(controller.doc.toJson());
    expect(restored.pages.length, 2);
    expect(restored.pages.first.name, 'Cover');
    expect(restored.pages.last.objects.single.id, 'page-2-rect');
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('palette menu creates, edits, and deletes palettes', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Palette Menu Test',
      width: 800,
      height: 600,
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

    final paletteToggle = find.byKey(
      const ValueKey('panel-toggle-palette'),
    );
    expect(paletteToggle, findsOneWidget);
    await tester.tap(paletteToggle);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('inspector-palette-list')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('palette-empty-state')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('new-palette-button')));
    await tester.pumpAndSettle();
    expect(find.text('New Palette'), findsWidgets);
    expect(find.byKey(const ValueKey('palette-color-wheel')), findsOneWidget);
    for (final label in [
      'custom',
      'analogous',
      'complementary',
      'triad',
      'square',
      'compound',
      'shades',
      'monochromatic',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.enterText(
      find.byKey(const ValueKey('palette-name-field')),
      'My Palette',
    );
    final customType = find.byKey(const ValueKey('palette-type-custom'));
    await tester.ensureVisible(customType);
    await tester.tap(customType);
    await tester.pump();
    expect(
      find.byKey(const ValueKey('palette-editor-swatch-#4F7DF3')),
      findsOneWidget,
    );

    final wheel = find.byKey(const ValueKey('palette-color-wheel'));
    final wheelRect = tester.getRect(wheel);
    await tester.tapAt(wheelRect.center + const Offset(45, 10));
    await tester.pump();
    final addCurrent = find.byKey(
      const ValueKey('palette-editor-add-current'),
    );
    await tester.ensureVisible(addCurrent);
    await tester.tap(addCurrent);
    await tester.pump();

    final saveButton = find.byKey(const ValueKey('palette-save-button'));
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(controller.doc.palettes.length, 1);
    final created = controller.doc.palettes.single;
    expect(created.name, 'My Palette');
    expect(created.preset, 'custom');
    expect(created.colors.length, 2);
    expect(find.text('My Palette'), findsOneWidget);

    final paletteCardId = created.id;
    await tester.tap(
      find.byKey(ValueKey('palette-rename-$paletteCardId')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('rename-dialog-field')),
      'Renamed Palette',
    );
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    expect(controller.doc.palettes.single.name, 'Renamed Palette');
    expect(find.text('Renamed Palette'), findsOneWidget);

    await tester.tap(
      find.byKey(ValueKey('palette-delete-$paletteCardId')),
    );
    await tester.pumpAndSettle();
    expect(controller.doc.palettes, isEmpty);
    expect(find.byKey(const ValueKey('palette-empty-state')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('palette editor supports every harmony preset', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Palette Modes Test',
      width: 800,
      height: 600,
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
    await tester.tap(find.byKey(const ValueKey('panel-toggle-palette')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('new-palette-button')));
    await tester.pumpAndSettle();

    const expectedCounts = {
      'analogous': 5,
      'complementary': 2,
      'triad': 3,
      'square': 4,
      'compound': 4,
      'shades': 5,
      'monochromatic': 5,
    };
    for (final entry in expectedCounts.entries) {
      final chip = find.byKey(ValueKey('palette-type-${entry.key}'));
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pump();
      expect(find.byKey(const ValueKey('palette-color-wheel')), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget.key is ValueKey<String> &&
              (widget.key! as ValueKey<String>)
                  .value
                  .startsWith('palette-editor-swatch-'),
        ),
        findsNWidgets(entry.value),
      );
    }
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('tool rail shows scroll hints when more tools are available',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Rail Scroll Test',
      width: 800,
      height: 600,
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

    final rail = find.byKey(const ValueKey('tool-rail-scroll'));
    expect(rail, findsOneWidget);
    expect(find.byKey(const ValueKey('tool-rail-scroll-down')), findsOneWidget);
    expect(find.byKey(const ValueKey('tool-rail-scroll-up')), findsNothing);

    await tester.drag(rail, const Offset(0, -180));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tool-rail-scroll-up')), findsOneWidget);

    await tester.drag(rail, const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tool-rail-scroll-up')), findsOneWidget);
    expect(find.byKey(const ValueKey('tool-rail-scroll-down')), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('welcome screen fits portrait layout without clipping buttons',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(KromiaApp(controller: controller));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final customTab = find.text('Custom Canvas').first;
    await tester.ensureVisible(customTab);
    await tester.pumpAndSettle();
    await tester.tap(customTab);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey('custom-width-field')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('custom-unit-dp')),
      findsOneWidget,
    );
    final createButton = find.text('Create Custom Project');
    await tester.ensureVisible(createButton);
    await tester.pumpAndSettle();
    expect(createButton, findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('custom project form supports cm units and DPI', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(KromiaApp(controller: controller));
    await tester.pumpAndSettle();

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
    await tester.ensureVisible(find.text('Create Custom Project'));
    await tester.tap(find.text('Create Custom Project'));
    await tester.pumpAndSettle();

    expect(controller.doc.artboard.unit, LengthUnit.cm);
    expect(controller.doc.artboard.dpi, 300);
    expect(controller.doc.artboard.width, closeTo(1181, 1));
    expect(controller.doc.artboard.height, closeTo(1772, 1));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('custom project can create a 300x100 cm canvas',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(KromiaApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Custom Canvas').first);
    await tester.tap(find.text('Custom Canvas').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('custom-unit-cm')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('custom-width-field')),
      '300',
    );
    await tester.enterText(
      find.byKey(const ValueKey('custom-height-field')),
      '100',
    );
    await tester.enterText(
      find.byKey(const ValueKey('custom-dpi-field')),
      '300',
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Create Custom Project'));
    await tester.tap(find.text('Create Custom Project'));
    await tester.pumpAndSettle();

    expect(controller.doc.artboard.unit, LengthUnit.cm);
    expect(controller.doc.artboard.dpi, 300);
    expect(
      controller.doc.artboard.width,
      closeTo(pxFromUnit(300, LengthUnit.cm, dpi: 300), 1),
    );
    expect(
      controller.doc.artboard.height,
      closeTo(pxFromUnit(100, LengthUnit.cm, dpi: 300), 1),
    );
    expect(controller.showWelcome, isFalse);
    expect(find.text('Canvas Size Limit'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('custom project alerts when canvas exceeds the max size',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(KromiaApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Custom Canvas').first);
    await tester.tap(find.text('Custom Canvas').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('custom-unit-cm')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('custom-width-field')),
      '1000',
    );
    await tester.enterText(
      find.byKey(const ValueKey('custom-height-field')),
      '100',
    );
    await tester.enterText(
      find.byKey(const ValueKey('custom-dpi-field')),
      '300',
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Create Custom Project'));
    await tester.tap(find.text('Create Custom Project'));
    await tester.pumpAndSettle();

    expect(find.text('Canvas Size Limit'), findsOneWidget);
    final limitText = tester.widget<Text>(
      find.byKey(const ValueKey('artboard-size-limit-details')),
    );
    expect(limitText.data, contains('65536'));
    expect(limitText.data, contains('554.87 cm'));
    expect(controller.showWelcome, isTrue);
    await tester.tap(find.byKey(const ValueKey('artboard-size-limit-ok')));
    await tester.pumpAndSettle();
    expect(find.text('Canvas Size Limit'), findsNothing);
    expect(controller.showWelcome, isTrue);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('custom form orders unit first and switches quick presets',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(KromiaApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Custom Canvas').first);
    await tester.pumpAndSettle();

    final unitFinder = find.text('Length Unit');
    final quickFinder = find.text('Quick Dimensions');
    expect(unitFinder, findsOneWidget);
    expect(quickFinder, findsOneWidget);
    expect(
      tester.getTopLeft(unitFinder).dy,
      lessThan(tester.getTopLeft(quickFinder).dy),
    );

    expect(
      find.byKey(const ValueKey('custom-preset-Tablet Landscape')),
      findsOneWidget,
    );
    expect(find.text('1280 x 800'), findsOneWidget);
    expect(find.byKey(const ValueKey('custom-paper-A4')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('custom-unit-dp')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('custom-preset-Tablet Landscape')),
      findsOneWidget,
    );
    expect(find.text('1280 x 800'), findsOneWidget);
    expect(find.byKey(const ValueKey('custom-paper-A4')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('custom-unit-cm')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('custom-preset-Tablet Landscape')),
      findsNothing,
    );
    final a4 = find.byKey(const ValueKey('custom-paper-A4'));
    expect(a4, findsOneWidget);
    expect(find.text('21 x 29.7 cm'), findsOneWidget);

    await tester.ensureVisible(a4);
    await tester.tap(a4);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('custom-width-field')),
          )
          .controller!
          .text,
      '21',
    );
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('custom-height-field')),
          )
          .controller!
          .text,
      '29.7',
    );

    await tester.ensureVisible(
      find.byKey(const ValueKey('custom-unit-mm')),
    );
    await tester.tap(find.byKey(const ValueKey('custom-unit-mm')));
    await tester.pumpAndSettle();
    expect(find.text('210 x 297 mm'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const ValueKey('custom-unit-inch')),
    );
    await tester.tap(find.byKey(const ValueKey('custom-unit-inch')));
    await tester.pumpAndSettle();
    expect(find.text('8.27 x 11.69 in'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('custom-unit-cm')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Create Custom Project'));
    await tester.tap(find.text('Create Custom Project'));
    await tester.pumpAndSettle();

    expect(controller.doc.artboard.unit, LengthUnit.cm);
    expect(controller.doc.artboard.dpi, 300);
    expect(controller.doc.artboard.width, closeTo(2480, 1));
    expect(controller.doc.artboard.height, closeTo(3508, 1));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('inspector can enable stroke on selected text', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Stroke Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final text = createTextObject(
      id: 'stroke-text',
      layerId: controller.activeLayerId,
      textMode: TextMode.point,
      x: 100,
      y: 100,
      content: 'Stroke Me',
      fillColor: '#FFFFFF',
      fillOpacity: 1,
      opacity: 1,
      blendMode: BlendModeType.normal,
    );
    controller.addObject(text);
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

    await tester.drag(
      find.byKey(const ValueKey('inspector-style-list')),
      const Offset(0, -700),
    );
    await tester.pumpAndSettle();
    final strokeEnabled = find.byKey(const ValueKey('stroke-enabled'));
    await tester.ensureVisible(strokeEnabled);
    await tester.pumpAndSettle();
    await tester.tap(strokeEnabled);
    await tester.pumpAndSettle();

    final updated = controller.doc.objects
        .whereType<TextObject>()
        .firstWhere((o) => o.id == 'stroke-text');
    expect(updated.style.strokeEnabled, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('layers panel can rename layer and component', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Rename Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.addObject(
      RectObject(
        id: 'rename-rect',
        name: 'Original Rect',
        layerId: controller.activeLayerId,
        visible: true,
        locked: false,
        style: const ObjectStyle(),
        x: 100,
        y: 100,
        width: 120,
        height: 80,
      ),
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

    await tester.tap(find.text('Layers').first);
    await tester.pumpAndSettle();

    // Rename the layer using the explicit pencil action.
    final layerRenameButton = find.byKey(
      ValueKey('rename-layer-${controller.activeLayerId}'),
    );
    await tester.ensureVisible(layerRenameButton);
    await tester.tap(layerRenameButton);
    await tester.pumpAndSettle();
    expect(find.text('Rename Layer'), findsWidgets);
    await tester.enterText(
      find.byKey(const ValueKey('rename-dialog-field')),
      'Ink Layer',
    );
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    expect(controller.doc.layers.first.name, 'Ink Layer');

    // Rename the component from its row pencil button.
    final componentRenameButton = find.byKey(
      const ValueKey('rename-object-rename-rect'),
    );
    await tester.ensureVisible(componentRenameButton);
    await tester.tap(componentRenameButton);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('rename-dialog-field')),
      'Hero Shape',
    );
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    expect(
      controller.doc.objects.firstWhere((o) => o.id == 'rename-rect').name,
      'Hero Shape',
    );
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('holding a layer row shows a pulse and arms drag', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Hold Drag Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final layer1 = controller.activeLayerId;
    controller.addObject(
      RectObject(
        id: 'hold-rect',
        name: 'Hold Me',
        layerId: layer1,
        visible: true,
        locked: false,
        style: const ObjectStyle(),
        x: 60,
        y: 60,
        width: 90,
        height: 90,
      ),
    );
    controller.clearSelection();
    controller.addLayer();
    final layer2 = controller.activeLayerId;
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
    await tester.tap(find.text('Layers').first);
    await tester.pumpAndSettle();

    final rowLabel = find.byKey(const ValueKey('layer-row-hold-rect'));
    await tester.ensureVisible(rowLabel);
    await tester.pumpAndSettle();
    final target = find.text('Layer 2').last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();

    final gesture = await tester.startGesture(tester.getCenter(rowLabel));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(TouchPulseIndicator), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(TouchPulseIndicator), findsNothing);

    final targetCenter = tester.getCenter(target);
    final rowCenter = tester.getCenter(rowLabel);
    await gesture.moveTo(Offset.lerp(rowCenter, targetCenter, 0.5)!);
    await tester.pump(const Duration(milliseconds: 40));
    await gesture.moveTo(targetCenter);
    await tester.pump(const Duration(milliseconds: 40));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(
      controller.doc.objects.firstWhere((o) => o.id == 'hold-rect').layerId,
      layer2,
    );
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('layers view supports touch drag to another layer and masking',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Layer Drag Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final layer1 = controller.activeLayerId;
    controller.addObject(
      RectObject(
        id: 'move-rect',
        name: 'Move Me',
        layerId: layer1,
        visible: true,
        locked: false,
        style: const ObjectStyle(),
        x: 40,
        y: 40,
        width: 80,
        height: 80,
      ),
    );
    controller.addObject(
      RectObject(
        id: 'mask-rect',
        name: 'Mask Shape',
        layerId: layer1,
        visible: true,
        locked: false,
        style: const ObjectStyle(),
        x: 200,
        y: 40,
        width: 120,
        height: 120,
      ),
    );
    controller.addObject(
      RectObject(
        id: 'mask-child',
        name: 'Mask Child',
        layerId: layer1,
        visible: true,
        locked: false,
        style: const ObjectStyle(),
        x: 230,
        y: 70,
        width: 60,
        height: 60,
      ),
    );
    controller.addLayer();
    final layer2 = controller.activeLayerId;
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

    await tester.tap(find.text('Layers').first);
    await tester.pumpAndSettle();

    // Drag the grip of a component in layer 1 onto the layer 2 card.
    final moveGrip = find.byKey(const ValueKey('layer-drag-grip-move-rect'));
    await tester.ensureVisible(moveGrip);
    await tester.pumpAndSettle();
    final layer2Target = find.text('Layer 2').last;
    await tester.ensureVisible(layer2Target);
    await tester.pumpAndSettle();
    final moveGesture = await tester.startGesture(tester.getCenter(moveGrip));
    await tester.pump(const Duration(milliseconds: 60));
    final layer2Center = tester.getCenter(layer2Target);
    await moveGesture.moveTo(
      Offset.lerp(
        tester.getCenter(moveGrip),
        layer2Center,
        const Offset(0.5, 0.5).dx,
      )!,
    );
    await tester.pump(const Duration(milliseconds: 40));
    await moveGesture.moveTo(layer2Center);
    await tester.pump(const Duration(milliseconds: 40));
    await moveGesture.up();
    await tester.pumpAndSettle();
    expect(
      controller.doc.objects.firstWhere((o) => o.id == 'move-rect').layerId,
      layer2,
    );

    // Drag a same-layer component onto another item to clip it as a mask.
    final childGrip = find.byKey(const ValueKey('layer-drag-grip-mask-child'));
    await tester.ensureVisible(childGrip);
    await tester.pumpAndSettle();
    final maskTarget = find.text('Mask Shape');
    await tester.ensureVisible(maskTarget);
    await tester.pumpAndSettle();
    final maskGesture = await tester.startGesture(tester.getCenter(childGrip));
    await tester.pump(const Duration(milliseconds: 60));
    final maskCenter = tester.getCenter(maskTarget);
    await maskGesture.moveTo(Offset.lerp(tester.getCenter(childGrip), maskCenter, 0.5)!);
    await tester.pump(const Duration(milliseconds: 40));
    await maskGesture.moveTo(maskCenter);
    await tester.pump(const Duration(milliseconds: 40));
    await maskGesture.up();
    await tester.pumpAndSettle();
    expect(
      controller.doc.objects.firstWhere((o) => o.id == 'mask-child').clipParentId,
      'mask-rect',
    );

    // Release the masked child from its row in the layers view.
    final releaseButton = find.byKey(const ValueKey('release-mask-mask-child'));
    await tester.ensureVisible(releaseButton);
    await tester.pumpAndSettle();
    await tester.tap(releaseButton);
    await tester.pumpAndSettle();
    expect(
      controller.doc.objects.firstWhere((o) => o.id == 'mask-child').clipParentId,
      isNull,
    );

    // Selecting the mask itself can release everything clipped inside it.
    controller.clipObjectToTarget('mask-child', 'mask-rect');
    controller.selectObjects(['mask-rect']);
    expect(controller.canReleaseSelectedClips, isTrue);
    controller.releaseSelectedClips();
    await tester.pumpAndSettle();
    expect(
      controller.doc.objects.firstWhere((o) => o.id == 'mask-child').clipParentId,
      isNull,
    );
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('fill tool shows floating fill info panel and edits active style',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Fill Panel Test',
      width: 800,
      height: 600,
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

    expect(find.byKey(const ValueKey('fill-floating-panel')), findsNothing);
    controller.setTool(ToolId.fill);
    await tester.pumpAndSettle();

    final panel = find.byKey(const ValueKey('fill-floating-panel'));
    expect(panel, findsOneWidget);
    expect(
      find.descendant(of: panel, matching: find.text('Fill Color')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: panel, matching: find.text('Fill Style')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: panel, matching: find.text('Fill Transparency')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: panel,
        matching: find.text(controller.activeStyle.fillColor.toUpperCase()),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('fill-panel-style-solid')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('fill-panel-style-linear')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('fill-panel-style-radial')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('fill-panel-style-reflect')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('fill-panel-style-image')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('fill-panel-style-image')));
    await tester.pump();
    final imageControls =
        find.byKey(const ValueKey('fill-panel-image-controls'));
    expect(imageControls, findsOneWidget);
    expect(
      find.descendant(
        of: imageControls,
        matching: find.byKey(const ValueKey('fill-image-import')),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('fill-panel-style-linear')));
    await tester.pump();
    expect(controller.activeStyle.fillType, FillType.linear);
    expect(controller.activeStyle.fillGradient, isNotNull);

    final initialOpacity = controller.activeStyle.fillOpacity;
    await tester.drag(
      find.byKey(const ValueKey('fill-panel-transparency')),
      const Offset(80, 0),
    );
    await tester.pump();
    expect(controller.activeStyle.fillOpacity, lessThan(initialOpacity));

    await tester.tap(find.byKey(const ValueKey('fill-panel-close')));
    await tester.pump();
    expect(controller.activeTool, ToolId.select);
    expect(find.byKey(const ValueKey('fill-floating-panel')), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  test('font catalog includes bundled and downloadable families', () {
    final manager = FontManager.instance;
    final names = manager.allFonts.map((e) => e.name.toLowerCase()).toList();
    expect(manager.bundledFonts.length, studioFonts.length);
    expect(manager.allFonts.length, greaterThan(60));
    expect(names.toSet().length, names.length);

    expect(manager.entryForStoredFamily('"Oswald", sans-serif')?.name, 'Oswald');
    final lobster = manager.entryForStoredFamily('"Lobster", cursive');
    expect(lobster?.name, 'Lobster');
    expect(lobster?.category, FontCategory.display);
    expect(lobster?.isBundled, isFalse);

    final displayMatches = manager.filter(
      query: 'lobster',
      category: FontCategory.display,
    );
    expect(displayMatches.map((e) => e.name), contains('Lobster'));
  });

  test('google fonts metadata populates searchable catalog', () {
    final manager = FontManager.instance;
    const payload = ''')]}'
{"familyMetadataList":[
  {"family":"Anek Latin","category":"Sans Serif"},
  {"family":"Zhi Mang Xing","category":"Handwriting"},
  {"family":"Bungee Spice","category":"Display"},
  {"family":"Playfair Display","category":"Serif"}
]}''';
    manager.loadGoogleFontsCatalogFromJson(payload);
    expect(manager.googleFontsLoaded, isTrue);
    expect(manager.googleFonts.length, 4);
    expect(manager.googleFontsError, isNull);
    expect(
      manager.filter(query: 'anek').map((entry) => entry.name),
      contains('Anek Latin'),
    );
    expect(
      manager.entryForStoredFamily('"Zhi Mang Xing", cursive')?.category,
      FontCategory.handwriting,
    );
    expect(
      manager.filter(
        query: 'bungee',
        category: FontCategory.display,
      ).map((entry) => entry.name),
      contains('Bungee Spice'),
    );
    final names = manager.allFonts.map((entry) => entry.name.toLowerCase()).toList();
    expect(names.toSet().length, names.length);
  });

  testWidgets('font catalog dialog searches Google Fonts catalog',
      (tester) async {
    final manager = FontManager.instance;
    manager.loadGoogleFontsCatalogFromJson(
      '{"familyMetadataList":['
      '{"family":"Anek Latin","category":"Sans Serif"},'
      '{"family":"Zhi Mang Xing","category":"Handwriting"}'
      ']}',
    );
    final anek = manager.entryForStoredFamily('"Anek Latin", sans-serif')!;
    final previewBytes = File('assets/fonts/Oswald-400.ttf').readAsBytesSync();
    await tester.runAsync(
      () => manager.loadPreviewFromBytes(anek, previewBytes),
    );
    expect(manager.isPreviewLoaded(anek), isTrue);
    expect(manager.statusFor(anek), FontDownloadStatus.notDownloaded);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showFontCatalogDialog(
                  context,
                  currentFamily: '"Plus Jakarta Sans", sans-serif',
                ),
                child: const Text('Open Google Fonts'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Google Fonts'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('font-catalog-search')),
      'Anek',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('font-row-anek_latin')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('download-font-anek_latin')),
      findsOneWidget,
    );
    final googlePreview = tester.widget<Text>(
      find.byKey(const ValueKey('font-preview-anek_latin')),
    );
    expect(googlePreview.data, contains('quick brown fox'));
    expect(googlePreview.style?.fontFamily, anek.previewFamily);

    await tester.enterText(
      find.byKey(const ValueKey('font-catalog-search')),
      'Zhi Mang',
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('font-row-zhi_mang_xing')),
      findsOneWidget,
    );
    expect(find.text('Handwriting'), findsWidgets);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('font catalog dialog searches and selects bundled font',
      (tester) async {
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  picked = await showFontCatalogDialog(
                    context,
                    currentFamily: '"Oswald", sans-serif',
                  );
                },
                child: const Text('Open Fonts'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Fonts'));
    await tester.pumpAndSettle();

    expect(find.text('Font Library'), findsOneWidget);
    expect(find.byKey(const ValueKey('font-row-inter')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('font-catalog-search')),
      'Lobster',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('font-row-lobster')), findsOneWidget);
    expect(find.byKey(const ValueKey('download-font-lobster')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('font-catalog-search')),
      'Inter',
    );
    await tester.pumpAndSettle();
    final preview = tester.widget<Text>(
      find.byKey(const ValueKey('font-preview-inter')),
    );
    expect(preview.data, contains('quick brown fox'));
    expect(preview.style?.fontFamily, 'Inter');
    await tester.tap(find.byKey(const ValueKey('font-row-inter')));
    await tester.pumpAndSettle();
    expect(picked, '"Inter", sans-serif');
    expect(tester.takeException(), isNull);
  });

  testWidgets('custom font can be imported, found, and is marked available',
      (tester) async {
    final bytes = File('assets/fonts/Oswald-400.ttf').readAsBytesSync();
    final entry = await tester.runAsync(
      () => FontManager.instance.importCustomFont(
        name: 'My Studio Font',
        bytes: bytes,
      ),
    );
    expect(entry, isNotNull);
    expect(entry!.isCustom, isTrue);
    expect(entry.name, 'My Studio Font');
    expect(entry.cssFamily, '"My Studio Font", sans-serif');
    expect(
      FontManager.instance.entryForStoredFamily(entry.cssFamily)?.name,
      'My Studio Font',
    );
    expect(
      FontManager.instance.statusFor(entry),
      FontDownloadStatus.downloaded,
    );
    expect(
      FontManager.instance
          .filter(query: 'studio font')
          .map((e) => e.name),
      contains('My Studio Font'),
    );
    await expectLater(
      FontManager.instance.importCustomFont(
        name: 'My Studio Font',
        bytes: bytes,
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('length units, DPI conversions, and artboard serialization work', () {
    expect(pxFromUnit(2.54, LengthUnit.cm, dpi: 300), closeTo(300, 0.001));
    expect(unitFromPx(300, LengthUnit.cm, dpi: 300), closeTo(2.54, 0.001));
    expect(pxFromUnit(1, LengthUnit.inch, dpi: 96), 96);
    expect(pxFromUnit(25.4, LengthUnit.mm, dpi: 300), closeTo(300, 0.001));
    expect(pxFromUnit(160, LengthUnit.dp, dpi: 160), closeTo(160, 0.001));
    expect(pxFromUnit(1, LengthUnit.dp, dpi: 300), closeTo(1.875, 0.001));
    expect(unitFromPx(300, LengthUnit.dp, dpi: 300), closeTo(160, 0.001));
    expect(unitFromMm(210, LengthUnit.cm), closeTo(21, 0.001));
    expect(unitFromMm(210, LengthUnit.mm), closeTo(210, 0.001));
    expect(unitFromMm(215.9, LengthUnit.inch, dpi: 300), closeTo(8.5, 0.001));
    expect(angleFromDegrees(180, RotationUnit.rad), closeTo(math.pi, 0.0001));
    expect(degreesFromAngle(math.pi / 2, RotationUnit.rad), closeTo(90, 0.0001));
    expect(angleFromDegrees(45, RotationUnit.deg), 45);
    expect(degreesFromAngle(45, RotationUnit.deg), 45);

    final artboard = createBlankDocument(1200, 600).artboard.copyWith(
          unit: LengthUnit.cm,
          dpi: 600,
          rotationUnit: RotationUnit.rad,
        );
    final restored = Artboard.fromJson(artboard.toJson());
    expect(restored.unit, LengthUnit.cm);
    expect(restored.dpi, 600);
    expect(restored.rotationUnit, RotationUnit.rad);
    expect(Artboard.fromJson(artboard.copyWith(unit: LengthUnit.dp).toJson()).unit,
        LengthUnit.dp);

    final dims = exportPixelDimensions(artboard, 300);
    expect(dims.width, 600);
    expect(dims.height, 300);
    final page = pdfPageSizePoints(artboard);
    expect(page.width, closeTo(144, 0.5));
    expect(page.height, closeTo(72, 0.5));

    final legacy = Artboard.fromJson({
      'width': 800,
      'height': 600,
      'backgroundColor': '#FFFFFF',
      'transparentBackground': false,
    });
    expect(legacy.unit, LengthUnit.px);
    expect(legacy.dpi, 300);
    expect(legacy.rotationUnit, RotationUnit.deg);

    final svg = serializeDocumentToSvg(
      createBlankDocument(1200, 600).copyWith(artboard: artboard),
      exportDpi: 300,
    );
    expect(svg, contains('width="600" height="300"'));
    expect(svg, contains('viewBox="0 0 1200.0 600.0"'));
  });

  testWidgets('export dialog supports PDF/JPG and DPI selection',
      (tester) async {
    ExportRequest? request;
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
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  request = await showExportDialog(context, doc: doc);
                },
                child: const Text('Open Export'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Export'));
    await tester.pumpAndSettle();
    expect(find.text('Export Artwork'), findsOneWidget);
    expect(find.byKey(const ValueKey('export-format-pdf')), findsOneWidget);
    expect(find.byKey(const ValueKey('export-format-jpg')), findsOneWidget);
    expect(find.byKey(const ValueKey('export-format-html')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('export-format-pdf')));
    await tester.pump();
    expect(find.textContaining('embedded raster'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('export-format-jpg')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('export-dpi-field')),
      '600',
    );
    await tester.pump();
    expect(find.textContaining('1200 × 800 px'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('export-confirm')));
    await tester.pumpAndSettle();
    expect(request, isNotNull);
    expect(request!.format, ExportFormat.jpg);
    expect(request!.dpi, 600);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PNG, JPG, and PDF export renderers honor DPI and formats',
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
    final results = await tester.runAsync(() async {
      final png = await ProjectFileService().renderDocumentToPngBytes(
        doc,
        exportDpi: 600,
      );
      final jpg = await ProjectFileService().renderDocumentToJpgBytes(
        doc,
        exportDpi: 300,
      );
      final pdf = await ProjectFileService().renderDocumentToPdfBytes(
        doc,
        exportDpi: 150,
      );
      return (png, jpg, pdf);
    });
    final (png, jpg, pdf) = results!;
    final pngData = ByteData.sublistView(png);
    expect(pngData.getUint32(16), 800);
    expect(pngData.getUint32(20), 400);
    expect(jpg[0], 0xFF);
    expect(jpg[1], 0xD8);
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
    expect(pdf.length, greaterThan(500));
  });

  testWidgets('text objects render with gradient fill and stroke', (tester) async {
    final text = createTextObject(
      id: 'gradient-text',
      layerId: 'layer',
      textMode: TextMode.point,
      x: 20,
      y: 20,
      content: 'Gradient',
      fillType: FillType.linear,
      fillColor: '#FFFFFF',
      fillOpacity: 1,
      fillGradient: const GradientConfig(
        angle: 90,
        cx: 0.5,
        cy: 0.5,
        r: 0.65,
        stops: [
          GradientStop(id: 'a', offset: 0, color: '#EF4444', opacity: 1),
          GradientStop(id: 'b', offset: 1, color: '#3B82F6', opacity: 1),
        ],
      ),
      opacity: 1,
      blendMode: BlendModeType.normal,
    );
    final styled = text.copyWith(
      fontSize: 64,
      style: text.style.copyWith(
        strokeEnabled: true,
        strokeWidth: 2,
        strokeColor: '#0F172A',
      ),
    );
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawRect(
      const ui.Rect.fromLTWH(0, 0, 400, 140),
      ui.Paint()..color = Colors.white,
    );
    paintVectorObject(canvas, styled);
    final picture = recorder.endRecording();
    final image = await tester.runAsync(() => picture.toImage(400, 140));
    expect(image, isNotNull);
    expect(image!.width, 400);
    image.dispose();
    picture.dispose();

    final svg = serializeDocumentToSvg(
      createBlankDocument(400, 140).copyWith(
        layers: const [Layer(id: 'layer', name: 'Layer 1')],
        objects: [styled],
      ),
    );
    expect(svg, contains('stroke="#0F172A"'));
    expect(svg, contains('stroke-width="2.0"'));
    expect(svg, contains('fill="url(#grad_gradient-text)"'));
    expect(tester.takeException(), isNull);
  });

  test('boolean operations produce a path and grouping round-trips', () {
    final a = RectObject(
      id: 'a',
      name: 'A',
      layerId: 'layer',
      visible: true,
      locked: false,
      style: const ObjectStyle(),
      x: 0,
      y: 0,
      width: 100,
      height: 100,
    );
    final b = RectObject(
      id: 'b',
      name: 'B',
      layerId: 'layer',
      visible: true,
      locked: false,
      style: const ObjectStyle(),
      x: 50,
      y: 50,
      width: 100,
      height: 100,
    );
    expect(canApplyBoolean([a, b]), isTrue);
    final result = performBooleanOperation([a, b], BooleanOpType.union);
    expect(result.object, isNotNull);
    expect(result.object!.nodes.length, greaterThan(2));
    final bounds = getObjectBounds(result.object!);
    expect(bounds.width, greaterThan(100));

    final controller = StudioController(store: _MemoryProjectStore());
    controller.doc = controller.doc.copyWith(objects: [a, b]);
    controller.activeLayerId = 'layer';
    controller.selectObjects(['a', 'b']);
    controller.groupSelected();
    expect(controller.doc.objects.whereType<GroupObject>().length, 1);
    controller.ungroupSelected();
    expect(controller.doc.objects.whereType<GroupObject>(), isEmpty);
    controller.dispose();
  });

  test('pen draft commits open and closed paths', () {
    final controller = StudioController(store: _MemoryProjectStore());
    controller.activeLayerId = 'layer';
    controller.setTool(ToolId.pen);
    controller.addPenPoint(const Point(10, 10));
    controller.addPenPoint(const Point(100, 20));
    controller.finishPen(false);
    expect(controller.doc.objects.length, 1);
    expect(controller.doc.objects.first, isA<PathObject>());
    expect((controller.doc.objects.first as PathObject).closed, isFalse);

    controller.addPenPoint(const Point(20, 20));
    controller.addPenPoint(const Point(80, 20));
    controller.addPenPoint(const Point(50, 80));
    controller.finishPen(true);
    expect(controller.doc.objects.length, 2);
    expect((controller.doc.objects.last as PathObject).closed, isTrue);
    controller.dispose();
  });
}
