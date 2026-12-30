import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:arsiran_draw/pro_bridge/pro_api.dart';
import 'package:arsiran_draw/core/access_code_service.dart';
import 'package:arsiran_draw/core/boolean_ops.dart';
import 'package:arsiran_draw/core/drag_drop_service.dart';
import 'package:arsiran_draw/core/file_service.dart';
import 'package:arsiran_draw/core/free_limits.dart';
import 'package:arsiran_draw/core/font_manager.dart';
import 'package:arsiran_draw/core/open_with_service.dart';
import 'package:arsiran_draw/core/geometry.dart';
import 'package:arsiran_draw/core/google_drive_config.dart';
import 'package:arsiran_draw/core/google_drive_service.dart';
import 'package:arsiran_draw/core/project_store.dart';
import 'package:arsiran_draw/core/print_service.dart';
import 'package:arsiran_draw/core/push_notification_service.dart';
import 'package:arsiran_draw/core/renderer.dart';
import 'package:arsiran_draw/core/settings_store.dart';
import 'package:arsiran_draw/core/sample_document.dart';
import 'package:arsiran_draw/core/text_layout.dart';
import 'package:arsiran_draw/core/svg_export.dart';
import 'package:arsiran_draw/core/templates.dart';
import 'package:arsiran_draw/core/toolbar_items.dart';
import 'package:arsiran_draw/core/units.dart';
import 'package:arsiran_draw/main.dart';
import 'package:arsiran_draw/models/vector.dart';
import 'package:arsiran_draw/state/studio_controller.dart';
import 'package:arsiran_draw/ui/access_code_dialog.dart';
import 'package:arsiran_draw/ui/app_palette.dart';
import 'package:arsiran_draw/ui/artboard_limit_dialog.dart';
import 'package:arsiran_draw/ui/brand_mark.dart';
import 'package:arsiran_draw/ui/export_dialog.dart';
import 'package:arsiran_draw/ui/google_drive_picker_dialog.dart';
import 'package:arsiran_draw/ui/font_catalog_dialog.dart';
import 'package:arsiran_draw/ui/glass_surface.dart';
import 'package:arsiran_draw/ui/liquid_glass_background.dart';
import 'package:arsiran_draw/ui/page_controls.dart';
import 'package:arsiran_draw/ui/privacy_dialog.dart';
import 'package:arsiran_draw/ui/rename_dialog.dart';
import 'package:arsiran_draw/ui/review_prompt.dart';
import 'package:arsiran_draw/ui/settings_page.dart';
import 'package:arsiran_draw/ui/visual_effects.dart';
import 'package:arsiran_draw/ui/inspector_panel.dart'
    show showColorPickerDialog;
import 'package:arsiran_draw/ui/insert_image_source_dialog.dart';
import 'package:arsiran_draw/ui/slider_batch_scope.dart';
import 'package:arsiran_draw/ui/studio_canvas.dart';
import 'package:arsiran_draw/ui/studio_screen.dart';
import 'package:arsiran_draw/ui/touch_pulse.dart';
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
  _MemorySettingsStore({AppSettings? initial})
    : settings = initial ?? const AppSettings(onboardingSeen: true);

  AppSettings settings;

  @override
  Future<AppSettings> loadSettings() async => settings;

  @override
  Future<void> persistSettings(AppSettings next) async {
    settings = next;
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
    src: 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAusB9Wl2nH0AAAAASUVORK5CYII=',
    naturalWidth: 120,
    naturalHeight: 80,
    name: name,
  );
}

class _FakeOpenWithService extends OpenWithService {
  _FakeOpenWithService({this.initial = const []});

  final List<String> initial;
  void Function(List<String>)? handler;

  @override
  Future<List<String>> initialFiles() async => initial;

  @override
  void setFileHandler(void Function(List<String>)? next) {
    handler = next;
  }
}

class _FakeDragDropService extends DragDropService {
  DragDropHandler? handler;

  @override
  void setHandler(DragDropHandler? next) {
    handler = next;
  }

  void emit(DragDropEvent event) => handler?.call(event);
}

class _FakeExportFileService extends ProjectFileService {
  final List<(ExportFormat, double?)> saved = [];
  final List<(ExportFormat, double?)> shared = [];
  final List<ExportOptions> savedOptions = [];
  final List<ExportOptions> sharedOptions = [];
  final List<(ExportFormat, double?)> builtPayloads = [];

  @override
  Future<ExportPayload> buildExportPayload(
    VectorDocument doc,
    ExportFormat format, {
    double? exportDpi,
    ExportOptions options = const ExportOptions(),
  }) {
    builtPayloads.add((format, exportDpi));
    return super.buildExportPayload(
      doc,
      format,
      exportDpi: exportDpi,
      options: options,
    );
  }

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

class _FakeGoogleDriveService implements GoogleDriveService {
  @override
  bool isAvailable = true;

  List<GoogleDriveFile> files = [];
  final Map<String, Uint8List> contents = {};
  final List<(String, Uint8List, String, String?)> uploads = [];
  final List<(String?, String)> listRequests = [];
  int signOutCalls = 0;
  GoogleDriveAccountInfo? account = const GoogleDriveAccountInfo(
    email: 'designer@example.com',
    displayName: 'Arsiran Tester',
  );

  @override
  Future<List<GoogleDriveFile>> listFiles({
    String? folderId,
    String query = '',
    required List<String> extensions,
    bool foldersOnly = false,
  }) async {
    listRequests.add((folderId, query));
    return List<GoogleDriveFile>.from(files);
  }

  @override
  Future<Uint8List> downloadFile(GoogleDriveFile file) async =>
      contents[file.id] ?? Uint8List(0);

  @override
  Future<String?> ensureAppFolderId() async => 'folder-arsiran';

  @override
  Future<GoogleDriveFile> uploadFile({
    required String filename,
    required Uint8List bytes,
    required String mimeType,
    String? folderId,
  }) async {
    uploads.add((filename, bytes, mimeType, folderId));
    return GoogleDriveFile(
      id: 'upload-${uploads.length}',
      name: filename,
      mimeType: mimeType,
      size: bytes.length,
    );
  }

  @override
  Future<GoogleDriveAccountInfo?> currentAccount() async => account;

  @override
  Future<void> signOut() async {
    signOutCalls++;
    account = null;
  }
}

class _FakeAccessCodeService implements AccessCodeService {
  Set<String> activeCodes = {'REVIEW-2026'};
  AccessCodeResult? forcedResult;
  final List<String> requests = [];

  @override
  bool isAvailable = true;

  @override
  Future<AccessCodeResult> verifyCode(String code) async {
    requests.add(code);
    if (forcedResult != null) return forcedResult!;
    if (activeCodes.contains(code.trim())) {
      return const AccessCodeResult.valid();
    }
    return const AccessCodeResult.invalid('Invalid access code.');
  }
}

class _FakePushNotificationService implements PushNotificationService {
  bool available = true;
  bool initializeResult = true;
  bool permissionResult = true;
  int initializeCalls = 0;
  int permissionRequests = 0;
  final List<String> subscribedTopics = [];
  final List<String> unsubscribedTopics = [];
  final Set<String> activeTopics = <String>{};
  Object? subscribeError;
  int subscribeFailuresRemaining = 0;
  bool disposed = false;

  @override
  bool get isAvailable => available;

  @override
  Future<bool> detectAvailability() async => available;

  @override
  Future<bool> initialize() async {
    initializeCalls++;
    return initializeResult;
  }

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return permissionResult;
  }

  @override
  Future<void> subscribeToTopic(String topic) async {
    if (subscribeError != null) throw subscribeError!;
    if (subscribeFailuresRemaining > 0) {
      subscribeFailuresRemaining--;
      throw StateError('SERVICE_NOT_AVAILABLE');
    }
    subscribedTopics.add(topic);
    activeTopics.add(topic);
  }

  @override
  Future<void> unsubscribeFromTopic(String topic) async {
    unsubscribedTopics.add(topic);
    activeTopics.remove(topic);
  }

  @override
  void dispose() {
    disposed = true;
  }
}

class _FakePackManager extends PackManager {
  _FakePackManager({
    required super.billing,
    required this.testPacks,
    required this.ownedPacks,
  });

  final List<RemotePack> testPacks;
  Set<String> ownedPacks;

  void setOwnedPacks(Set<String> keys) {
    ownedPacks = keys;
    notifyListeners();
  }

  @override
  bool get isAvailable => true;

  @override
  List<RemotePack> get catalog => testPacks;

  @override
  bool owns(RemotePack pack) => ownedPacks.contains(pack.key);

  @override
  Future<void> init() async {}
}

RemotePack _testRemotePack(String key, String entitlementId) => RemotePack(
  key: key,
  title: key,
  subtitle: '',
  category: 'Test',
  coverUrl: '',
  productId: 'pack_$key',
  memberProductId: null,
  entitlementId: entitlementId,
  version: 1,
  schemaVersion: 1,
  bundleUrl: 'https://example.com/$key.zip',
  sizeBytes: 1,
  sha256: 'test',
  minAppVersion: '1.0.0',
  available: true,
  order: 1,
  templateCount: 1,
);

class _FakePrintService implements PrintService {
  @override
  bool isAvailable = true;

  PrintStatus nextStatus = PrintStatus.printed;
  final List<(String filename, String jobName, Uint8List bytes)> calls = [];

  @override
  Future<PrintResult> printPdf({
    required String filename,
    required Uint8List bytes,
    required String jobName,
  }) async {
    calls.add((filename, jobName, bytes));
    return PrintResult(
      nextStatus,
      message: nextStatus == PrintStatus.failed ? 'Printer unavailable' : null,
    );
  }
}

class _FakeBillingService extends BillingService {
  _FakeBillingService({this.offer});

  @override
  bool get isPlatformSupported => true;

  @override
  bool get isAvailable => true;

  @override
  bool get isInitialized => true;

  @override
  bool brushBundleUnlocked = false;

  Set<String> entitledIds = <String>{};

  @override
  Set<String> get activeEntitlements => entitledIds;

  @override
  bool hasEntitlement(String entitlementId) =>
      entitledIds.contains(entitlementId);

  @override
  BrushBundleOffer? offer;

  /// Simulates an entitlement arriving later through the customer-info listener.
  void simulateExternalUnlock() {
    brushBundleUnlocked = true;
    notifyListeners();
  }

  bool busy = false;

  @override
  bool get isBusy => busy;

  int initializeCalls = 0;
  int loadOfferCalls = 0;
  int purchaseCalls = 0;
  int restoreCalls = 0;
  int paywallCalls = 0;
  int customerCenterCalls = 0;

  BillingActionResult purchaseResult = const BillingActionResult(
    BillingActionStatus.success,
    message: 'Brush Bundle unlocked.',
    brushBundleUnlocked: true,
  );
  BillingActionResult restoreResult = const BillingActionResult(
    BillingActionStatus.noPurchaseFound,
    message:
        'No previous Brush Bundle purchase was found for this store account.',
  );
  BillingActionResult paywallResult = const BillingActionResult(
    BillingActionStatus.success,
    message: 'Brush Bundle unlocked.',
    brushBundleUnlocked: true,
  );
  BillingActionResult customerCenterResult = const BillingActionResult(
    BillingActionStatus.success,
  );

  @override
  Future<void> initialize() async {
    initializeCalls++;
  }

  @override
  Future<void> refreshCustomerInfo() async {}

  @override
  Future<void> loadOffer() async {
    loadOfferCalls++;
  }

  BillingActionResult _apply(BillingActionResult result) {
    if (result.brushBundleUnlocked && !brushBundleUnlocked) {
      brushBundleUnlocked = true;
      notifyListeners();
    }
    return result;
  }

  @override
  Future<BillingActionResult> purchaseBrushBundle() async {
    purchaseCalls++;
    return _apply(purchaseResult);
  }

  @override
  Future<BillingActionResult> restorePurchases() async {
    restoreCalls++;
    return _apply(restoreResult);
  }

  @override
  Future<BillingActionResult> presentBrushBundlePaywall() async {
    paywallCalls++;
    return _apply(paywallResult);
  }

  @override
  Future<BillingActionResult> presentCustomerCenter() async {
    customerCenterCalls++;
    return customerCenterResult;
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
    final filled = loop.copyWith(style: loop.style.copyWith(fillEnabled: true));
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
      expect(
        mirroredPts[i].x,
        closeTo(2 * polygon.cx - originalPts[i].x, 0.001),
      );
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
    final afterFlipText = controller.doc.objects.firstWhere(
      (o) => o.id == 'flip-text',
    ) as TextObject;
    final afterFlipRect = controller.doc.objects.firstWhere(
      (o) => o.id == 'flip-rect',
    ) as RectObject;
    expect(afterFlipText.flipX, isTrue);
    expect(afterFlipRect.flipX, isTrue);
    final svg = serializeDocumentToSvg(controller.doc);
    expect(svg, contains('scale(-1 1)'));
  });

  testWidgets('fill tool fills empty space inside an open pencil loop', (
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
      controller.doc.objects
          .firstWhere((o) => o.id == 'pencil-loop')
          .style
          .fillEnabled,
      isFalse,
    );
    expect(controller.toast, 'No enclosed area to fill');

    // Tapping the empty interior fills the loop.
    await tester.tapAt(worldPoint(400, 300));
    await tester.pump();
    final filled = controller.doc.objects.firstWhere(
      (o) => o.id == 'pencil-loop',
    ) as PathObject;
    expect(filled.style.fillEnabled, isTrue);
    expect(filled.style.fillColor, '#22D3EE');
    expect(filled.style.fillOpacity, 0.5);
    expect(controller.toast, 'Filled Pencil Loop');
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('welcome screen opens a template into the studio', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
    );
    await controller.init();
    await tester.pumpWidget(ArsiranApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('Welcome to Arsiran Draw'), findsOneWidget);
    expect(find.text('Bauhaus Poster'), findsWidgets);
    expect(find.text('Arsiran Draw'), findsNothing);
    expect(find.byKey(const ValueKey('welcome-privacy-button')), findsNothing);
    expect(
      find.byKey(const ValueKey('welcome-settings-button')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('welcome-brand-logo')), findsOneWidget);
    expect(find.byKey(const ValueKey('welcome-mascot')), findsNothing);
    final importAction = find.text('Import Project');
    expect(importAction, findsOneWidget);
    final importRect = tester.getRect(importAction);
    expect(importRect.top, lessThan(80));
    expect(importRect.right, greaterThan(1400 - 64));

    await tester.tap(find.text('Bauhaus Poster').first);
    await tester.pumpAndSettle();

    expect(controller.showWelcome, isFalse);
    expect(controller.hasActiveCanvas, isTrue);
    expect(controller.doc.name, 'Bauhaus Poster');
    expect(controller.doc.objects, isNotEmpty);
    expect(find.byType(CustomPaint), findsWidgets);
    expect(find.byKey(const ValueKey('studio-privacy-button')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('studio-settings-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-page')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('settings-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-page')), findsNothing);
  });

  testWidgets(
    'welcome screen leads with Start New and shows work in two columns',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = StudioController(
        store: _MemoryProjectStore(),
        settingsStore: _MemorySettingsStore(),
      );
      addTearDown(controller.dispose);
      await controller.init();
      await tester.pumpWidget(ArsiranApp(controller: controller));
      await tester.pumpAndSettle();

      final startSection = find.byKey(const ValueKey('welcome-start-section'));
      final savedSection = find.byKey(const ValueKey('welcome-saved-section'));
      expect(startSection, findsOneWidget);
      expect(savedSection, findsOneWidget);
      expect(find.byKey(const ValueKey('welcome-start-new')), findsOneWidget);
      expect(find.text('Start New'), findsOneWidget);
      expect(find.text('Saved Projects'), findsOneWidget);
      expect(find.text('Create your first project'), findsOneWidget);
      final emptyMascot = tester.widget<Image>(
        find.byKey(const ValueKey('welcome-empty-mascot')),
      );
      expect(
        (emptyMascot.image as AssetImage).assetName,
        'assets/branding/onboarding_fox_hero.png',
      );

      final startRect = tester.getRect(startSection);
      final savedRect = tester.getRect(savedSection);
      expect(startRect.left, lessThan(savedRect.left));
      expect(savedRect.top, closeTo(startRect.top, 1));
      expect(savedRect.left, greaterThanOrEqualTo(startRect.right + 20));
      expect(startRect.top, lessThan(240));

      await tester.tap(find.byKey(const ValueKey('welcome-start-new')));
      await tester.pumpAndSettle();
      expect(controller.showWelcome, isFalse);
      expect(controller.doc.name, 'Untitled Artwork');
      expect(controller.doc.artboard.width, 1280);
      expect(controller.doc.artboard.height, 800);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 2));
    },
  );

  testWidgets('welcome screen continues the latest saved project', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = _MemoryProjectStore();
    final first = StudioController(store: store);
    await first.init();
    await first.createCustomProject(
      name: 'Poster One',
      width: 900,
      height: 1200,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    await first.returnToWelcome();
    first.dispose();

    final controller = StudioController(
      store: store,
      settingsStore: _MemorySettingsStore(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(ArsiranApp(controller: controller));
    await tester.pumpAndSettle();

    expect(controller.hasActiveCanvas, isFalse);
    final continueCard = find.byKey(const ValueKey('welcome-continue'));
    expect(continueCard, findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('Poster One'), findsWidgets);

    await tester.tap(continueCard);
    await tester.pumpAndSettle();
    expect(controller.showWelcome, isFalse);
    expect(controller.doc.name, 'Poster One');
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets(
    'welcome screen uses a phone layout with compact cards and saved projects first',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = _MemoryProjectStore();
      final seed = StudioController(store: store);
      await seed.init();
      await seed.createCustomProject(
        name: 'Poster One',
        width: 900,
        height: 1200,
        backgroundColor: '#FFFFFF',
        transparentBackground: false,
      );
      await seed.returnToWelcome();
      seed.dispose();

      final controller = StudioController(
        store: store,
        settingsStore: _MemorySettingsStore(),
      );
      addTearDown(controller.dispose);
      await controller.init();
      await tester.pumpWidget(ArsiranApp(controller: controller));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(find.text('Welcome to Arsiran Draw'), findsOneWidget);
      expect(find.byKey(const ValueKey('welcome-brand-logo')), findsOneWidget);

      // Phone order: primary actions -> saved projects -> create section.
      final startRect = tester.getRect(
        find.byKey(const ValueKey('welcome-start-section')),
      );
      final savedRect = tester.getRect(
        find.byKey(const ValueKey('welcome-saved-section')),
      );
      expect(savedRect.top, greaterThanOrEqualTo(startRect.bottom));
      expect(savedRect.left, closeTo(startRect.left, 1));
      expect(savedRect.height, lessThan(260));
      expect(find.text('Poster One'), findsWidgets);
      expect(find.text('Open'), findsOneWidget);

      final createHeading = find.text('Choose a Starting Point');
      expect(createHeading, findsOneWidget);
      final createTop = tester.getRect(createHeading).top;
      expect(createTop, greaterThan(savedRect.bottom - 1));

      // Template cards use the compact horizontal phone layout.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('template-bauhaus-poster')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      final templateSize = tester.getSize(
        find.byKey(const ValueKey('template-bauhaus-poster')),
      );
      expect(templateSize.height, closeTo(126, 1));
      expect(templateSize.width, closeTo(328, 1));
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 2));
    },
  );

  testWidgets(
    'welcome screen stacks Start New above saved projects when narrow',
    (tester) async {
      tester.view.physicalSize = const Size(560, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = StudioController(
        store: _MemoryProjectStore(),
        settingsStore: _MemorySettingsStore(),
      );
      addTearDown(controller.dispose);
      await controller.init();
      await tester.pumpWidget(ArsiranApp(controller: controller));
      await tester.pumpAndSettle();

      final startRect = tester.getRect(
        find.byKey(const ValueKey('welcome-start-section')),
      );
      final savedRect = tester.getRect(
        find.byKey(const ValueKey('welcome-saved-section')),
      );
      expect(startRect.left, closeTo(savedRect.left, 1));
      expect(savedRect.top, greaterThanOrEqualTo(startRect.bottom));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('brand mark switches to the colorful logo in light mode', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.light),
        home: const Scaffold(body: Center(child: BrandMark(size: 46))),
      ),
    );
    await tester.pumpAndSettle();
    var image = tester.widget<Image>(find.byType(Image));
    expect(
      (image.image as AssetImage).assetName,
      'assets/branding/header_logo_light.png',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: const Scaffold(body: Center(child: BrandMark(size: 46))),
      ),
    );
    await tester.pumpAndSettle();
    image = tester.widget<Image>(find.byType(Image));
    expect(
      (image.image as AssetImage).assetName,
      'assets/branding/header_logo.png',
    );
  });

  testWidgets('app launch shows the animated brand splash then welcome', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(
      ArsiranApp(
        controller: controller,
        enableSplash: true,
        splashDuration: const Duration(milliseconds: 600),
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('splash-screen')), findsOneWidget);
    expect(find.byKey(const ValueKey('splash-logo')), findsOneWidget);
    expect(find.byKey(const ValueKey('splash-wordmark')), findsOneWidget);
    expect(find.text('Arsiran '), findsOneWidget);
    expect(find.text('Draw'), findsOneWidget);
    final splashDefaultTextStyle = DefaultTextStyle.of(
      tester.element(find.text('Arsiran ')),
    ).style;
    expect(splashDefaultTextStyle.decoration, isNot(TextDecoration.underline));
    expect(
      splashDefaultTextStyle.decorationStyle,
      isNot(TextDecorationStyle.double),
    );
    expect(find.byKey(const ValueKey('splash-progress')), findsOneWidget);
    expect(find.byKey(const ValueKey('splash-progress-fill')), findsOneWidget);
    expect(find.byKey(const ValueKey('splash-mascot')), findsOneWidget);
    expect(find.text('Welcome to Arsiran Draw'), findsNothing);

    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const ValueKey('splash-screen')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('splash-screen')), findsNothing);
    expect(find.text('Welcome to Arsiran Draw'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('open-with files from OS open the app and import artwork', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _FakeImportFileService(
      const [],
      pathAssets: {
        '/cache/first.svg': const LoadedImportAsset(
          name: 'first',
          svgSource: '<svg xmlns="http://www.w3.org/2000/svg"><rect width="40" height="20" fill="#3366FF"/></svg>',
        ),
        '/cache/late.svg': const LoadedImportAsset(
          name: 'late',
          svgSource: '<svg xmlns="http://www.w3.org/2000/svg"><rect width="30" height="15" fill="#FF6600"/></svg>',
        ),
      },
    );
    final openWith = _FakeOpenWithService(initial: const ['/cache/first.svg']);
    final controller = StudioController(
      store: _MemoryProjectStore(),
      fileService: service,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(
      ArsiranApp(controller: controller, openWithService: openWith),
    );
    await tester.pumpAndSettle();
    expect(controller.showWelcome, isFalse);
    expect(controller.hasActiveCanvas, isTrue);
    expect(controller.doc.objects.whereType<PathObject>(), hasLength(1));
    expect(find.byType(StudioScreen), findsOneWidget);

    openWith.handler?.call(const ['/cache/late.svg']);
    await tester.pumpAndSettle();
    expect(controller.doc.objects.whereType<PathObject>(), hasLength(2));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('external files can be dragged and dropped into the canvas', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _FakeImportFileService(
      const [],
      pathAssets: {
        '/drop/art.svg': const LoadedImportAsset(
          name: 'art',
          svgSource: '<svg xmlns="http://www.w3.org/2000/svg"><rect width="40" height="20" fill="#3366FF"/></svg>',
        ),
      },
    );
    final dragDrop = _FakeDragDropService();
    final controller = StudioController(
      store: _MemoryProjectStore(),
      fileService: service,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Drag Drop',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    await tester.pumpWidget(
      ArsiranApp(
        controller: controller,
        openWithService: _FakeOpenWithService(),
        dragDropService: dragDrop,
      ),
    );
    await tester.pumpAndSettle();

    final canvasRect = tester.getRect(find.byType(StudioCanvas));
    final dropPoint = canvasRect.topLeft + const Offset(260, 170);
    dragDrop.emit(
      DragDropEvent(type: DragDropEventType.hover, position: dropPoint),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('drag-drop-overlay')), findsOneWidget);

    dragDrop.emit(const DragDropEvent(type: DragDropEventType.leave));
    await tester.pump();
    expect(find.byKey(const ValueKey('drag-drop-overlay')), findsNothing);

    dragDrop.emit(
      DragDropEvent(
        type: DragDropEventType.drop,
        position: dropPoint,
        paths: const ['/drop/art.svg'],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('drag-drop-overlay')), findsNothing);
    expect(controller.doc.objects.whereType<PathObject>(), hasLength(1));
    final inserted = controller.doc.objects.whereType<PathObject>().single;
    final bounds = getObjectBounds(inserted);
    final local = dropPoint - canvasRect.topLeft;
    final vp = controller.viewport;
    final expected = Point(
      (local.dx - vp.panX) / vp.zoom,
      (local.dy - vp.panY) / vp.zoom,
    );
    expect(bounds.x + bounds.width / 2, closeTo(expected.x, 1.5));
    expect(bounds.y + bounds.height / 2, closeTo(expected.y, 1.5));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('settings page configures defaults, theme, privacy and about', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final settingsStore = _MemorySettingsStore();
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: settingsStore,
    );
    addTearDown(controller.dispose);
    addTearDown(() => ArsiranVisualEffects.setEnabled(true));
    await controller.init();
    await tester.pumpWidget(ArsiranApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('welcome-settings-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-page')), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    Future<void> tapSetting(String key) async {
      final finder = find.byKey(ValueKey(key));
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tapSetting('settings-unit-cm');
    expect(controller.settings.defaultUnit, LengthUnit.cm);
    expect(settingsStore.settings.defaultUnit, LengthUnit.cm);

    await tapSetting('settings-dpi-150');
    expect(controller.settings.defaultDpi, 150);
    expect(settingsStore.settings.defaultDpi, 150);

    await tapSetting('settings-theme-light');
    expect(controller.settings.theme, AppThemePreference.light);
    expect(settingsStore.settings.theme, AppThemePreference.light);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.light,
    );

    await tapSetting('settings-theme-system');
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.system,
    );
    await tapSetting('settings-theme-liquidDark');
    expect(controller.settings.theme, AppThemePreference.liquidDark);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
    expect(ArsiranPalette.isLiquid, isTrue);
    expect(ArsiranPalette.isDark, isTrue);
    expect(find.byType(LiquidGlassBackground), findsWidgets);
    await tapSetting('settings-theme-liquidLight');
    expect(controller.settings.theme, AppThemePreference.liquidLight);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.light,
    );
    expect(ArsiranPalette.isLiquid, isTrue);
    expect(ArsiranPalette.isDark, isFalse);
    expect(find.byType(BackdropFilter), findsWidgets);
    await tapSetting('settings-theme-dark');
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );

    await tapSetting('settings-accent-orange');
    expect(controller.settings.accentColor, '#F97316');
    expect(settingsStore.settings.accentColor, '#F97316');
    expect(
      ArsiranPalette.accent.toARGB32(),
      const Color(0xFFF97316).toARGB32(),
    );
    await tapSetting('settings-accent-default');
    expect(controller.settings.accentColor, isNull);
    expect(settingsStore.settings.accentColor, isNull);
    expect(
      ArsiranPalette.accent.toARGB32(),
      const Color(0xFF4F7DF3).toARGB32(),
    );
    await tapSetting('settings-accent-custom');
    expect(find.text('Color Picker'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tapSetting('settings-visual-effects');
    expect(controller.settings.visualEffects, isFalse);
    expect(settingsStore.settings.visualEffects, isFalse);
    expect(ArsiranVisualEffects.enabled, isFalse);
    expect(
      find.byKey(const ValueKey('settings-visual-effects-status')),
      findsOneWidget,
    );
    await tapSetting('settings-visual-effects');
    expect(controller.settings.visualEffects, isTrue);
    expect(settingsStore.settings.visualEffects, isTrue);
    expect(ArsiranVisualEffects.enabled, isTrue);

    await tapSetting('settings-palm-rejection');
    expect(controller.settings.palmRejection, isTrue);
    expect(controller.palmRejection, isTrue);
    expect(settingsStore.settings.palmRejection, isTrue);
    expect(
      find.byKey(const ValueKey('settings-palm-rejection-beta')),
      findsOneWidget,
    );
    expect(find.text('BETA'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('settings-palm-rejection-status')),
      findsOneWidget,
    );
    await tapSetting('settings-palm-rejection');
    expect(controller.settings.palmRejection, isFalse);
    expect(settingsStore.settings.palmRejection, isFalse);

    await tapSetting('settings-privacy-tile');
    expect(find.byKey(const ValueKey('privacy-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('privacy-close')));
    await tester.pumpAndSettle();

    await tapSetting('settings-about-tile');
    expect(find.byKey(const ValueKey('about-dialog')), findsOneWidget);
    expect(find.byKey(const ValueKey('about-title')), findsNothing);
    expect(find.byKey(const ValueKey('about-banner')), findsOneWidget);
    expect(find.byKey(const ValueKey('about-version')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('about-close')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const ValueKey('settings-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-page')), findsNothing);

    await tester.tap(find.text('Custom Canvas').first);
    await tester.pumpAndSettle();
    expect(find.text('Width (cm)'), findsOneWidget);
    final dpiField = tester.widget<TextField>(
      find.byKey(const ValueKey('custom-dpi-field')),
    );
    expect(dpiField.controller?.text, '150');
    await tester.ensureVisible(find.text('Create Custom Project'));
    await tester.tap(find.text('Create Custom Project'));
    await tester.pumpAndSettle();
    expect(controller.doc.artboard.unit, LengthUnit.cm);
    expect(controller.doc.artboard.dpi, 150);
    expect(controller.doc.artboard.width, closeTo(1280, 1));
    expect(controller.doc.artboard.height, closeTo(800, 1));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('settings customizes toolbar with select all and clear all', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final settingsStore = _MemorySettingsStore();
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: settingsStore,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Toolbar Settings Test',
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
    expect(find.byTooltip('Brush'), findsOneWidget);
    expect(find.byTooltip('Insert Button'), findsOneWidget);
    expect(find.byTooltip('Lock 1:1 Aspect & 45° Angles'), findsOneWidget);

    Future<void> tapSetting(String key) async {
      final finder = find.byKey(ValueKey(key));
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byKey(const ValueKey('studio-settings-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-page')), findsOneWidget);
    expect(find.text('Customize Toolbar'), findsOneWidget);

    await tapSetting('settings-toolbar-brush');
    expect(controller.settings.isToolbarItemVisible('brush'), isFalse);
    expect(settingsStore.settings.isToolbarItemVisible('brush'), isFalse);
    expect(find.text('21 of 22 shown'), findsOneWidget);

    await tapSetting('settings-toolbar-clear-all');
    expect(controller.settings.visibleToolbarItems, isEmpty);
    expect(settingsStore.settings.visibleToolbarItems, isEmpty);
    expect(find.text('0 of 22 shown'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('settings-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-page')), findsNothing);
    expect(find.byTooltip('Brush'), findsNothing);
    expect(find.byTooltip('Insert Button'), findsNothing);
    expect(find.byTooltip('Insert Connector Arrow'), findsNothing);
    expect(find.byTooltip('Lock 1:1 Aspect & 45° Angles'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('studio-settings-button')));
    await tester.pumpAndSettle();
    await tapSetting('settings-toolbar-select-all');
    expect(controller.settings.visibleToolbarItems, allToolbarItemIds);
    expect(settingsStore.settings.visibleToolbarItems, allToolbarItemIds);
    expect(find.text('22 of 22 shown'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('settings-back')));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Brush'), findsOneWidget);
    expect(find.byTooltip('Insert Button'), findsOneWidget);
    expect(find.byTooltip('Insert Connector Arrow'), findsOneWidget);
    expect(find.byTooltip('Lock 1:1 Aspect & 45° Angles'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('settings grid size and reset all settings to defaults', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final settingsStore = _MemorySettingsStore();
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: settingsStore,
    );
    addTearDown(controller.dispose);
    addTearDown(() => ArsiranVisualEffects.setEnabled(true));
    await controller.init();
    await controller.createCustomProject(
      name: 'Grid And Reset Settings Test',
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

    Future<void> tapSetting(String key) async {
      final finder = find.byKey(ValueKey(key));
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byKey(const ValueKey('studio-settings-button')));
    await tester.pumpAndSettle();
    expect(find.text('Grid Size'), findsOneWidget);

    await tapSetting('settings-grid-size-50');
    expect(controller.gridSize, 50);
    expect(controller.settings.gridSize, 50);
    expect(settingsStore.settings.gridSize, 50);

    final gridField = find.byKey(const ValueKey('settings-grid-size-field'));
    await tester.ensureVisible(gridField);
    await tester.pumpAndSettle();
    await tester.enterText(gridField, '37.5');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(controller.gridSize, 37.5);
    expect(settingsStore.settings.gridSize, 37.5);

    await tapSetting('settings-grid-size-apply');
    expect(controller.gridSize, 37.5);

    // Change every category of settings before resetting.
    await tapSetting('settings-unit-cm');
    await tapSetting('settings-dpi-150');
    await tapSetting('settings-theme-light');
    await tapSetting('settings-accent-orange');
    await tapSetting('settings-visual-effects');
    await tapSetting('settings-toolbar-clear-all');
    expect(controller.settings.defaultUnit, LengthUnit.cm);
    expect(controller.settings.defaultDpi, 150);
    expect(controller.settings.theme, AppThemePreference.light);
    expect(controller.settings.accentColor, '#F97316');
    expect(controller.settings.visualEffects, isFalse);
    expect(controller.settings.visibleToolbarItems, isEmpty);

    await tapSetting('settings-reset-all');
    expect(controller.settings.defaultUnit, isNull);
    expect(controller.settings.defaultDpi, isNull);
    expect(controller.settings.theme, AppThemePreference.liquidDark);
    expect(controller.settings.accentColor, isNull);
    expect(controller.settings.visualEffects, isTrue);
    expect(controller.settings.toolbarItems, isNull);
    expect(controller.settings.visibleToolbarItems, allToolbarItemIds);
    expect(controller.settings.gridSize, defaultGridSize);
    expect(controller.gridSize, defaultGridSize);
    expect(settingsStore.settings.gridSize, defaultGridSize);
    expect(settingsStore.settings.theme, AppThemePreference.liquidDark);
    expect(settingsStore.settings.accentColor, isNull);
    expect(settingsStore.settings.toolbarItems, isNull);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('slider values can be edited directly including unit suffixes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Precise Slider Edit Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final rect = RectObject(
      id: 'edit-rect',
      name: 'Edit Rect',
      layerId: controller.activeLayerId,
      visible: true,
      locked: false,
      style: const ObjectStyle(fillColor: '#4F7DF3'),
      x: 120,
      y: 100,
      width: 220,
      height: 140,
    );
    controller.addObject(rect);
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

    final opacityValue = find.byKey(
      const ValueKey('slider-value-Master Opacity'),
    );
    await tester.ensureVisible(opacityValue);
    await tester.pumpAndSettle();
    await tester.tap(opacityValue);
    await tester.pump();
    final input = find.byKey(const ValueKey('slider-value-input'));
    expect(input, findsOneWidget);
    await tester.enterText(input, '35%');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(controller.selectedObject!.style.opacity, closeTo(0.35, 0.001));

    final radiusValue = find.byKey(
      const ValueKey('slider-value-Corner Radius'),
    );
    await tester.ensureVisible(radiusValue);
    await tester.pumpAndSettle();
    await tester.tap(radiusValue);
    await tester.pump();
    final radiusInput = find.byKey(const ValueKey('slider-value-input'));
    expect(radiusInput, findsOneWidget);
    await tester.enterText(radiusInput, '48px');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect((controller.selectedObject as RectObject).rx, closeTo(48, 0.001));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('perspective tool distorts an object with corner handles', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Perspective Tool Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final rect = RectObject(
      id: 'persp-edit-rect',
      name: 'Perspective Edit Rect',
      layerId: controller.activeLayerId,
      visible: true,
      locked: false,
      style: const ObjectStyle(fillColor: '#4F7DF3'),
      x: 200,
      y: 160,
      width: 220,
      height: 140,
    );
    controller.addObject(rect);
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

    final perspectiveButton = find.byTooltip('Perspective');
    await tester.ensureVisible(perspectiveButton);
    await tester.pumpAndSettle();
    await tester.tap(perspectiveButton);
    await tester.pumpAndSettle();
    expect(controller.activeTool, ToolId.perspective);
    expect(find.text('Perspective Tool'), findsOneWidget);

    controller.setSnapEnabled(false);
    controller.setViewport(const ViewportState(zoom: 1, panX: 0, panY: 0));
    await tester.pump();
    final origin = tester.getTopLeft(find.byType(StudioCanvas));
    final start = origin + const Offset(200, 160);
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(const Offset(-40, -30));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    final warped = controller.selectedObject!;
    final corners = warped.style.perspectiveCorners;
    expect(corners, isNotNull);
    expect(corners!.length, 4);
    expect(corners[0].x, closeTo(160, 1.5));
    expect(corners[0].y, closeTo(130, 1.5));
    expect(corners[1].x, closeTo(420, 0.001));
    expect(corners[2].y, closeTo(300, 0.001));
    expect(tester.takeException(), isNull);

    final resetButton = find.byKey(const ValueKey('reset-perspective-button'));
    await tester.ensureVisible(resetButton);
    await tester.pumpAndSettle();
    await tester.tap(resetButton);
    await tester.pumpAndSettle();
    expect(controller.selectedObject!.style.perspectiveCorners, isNull);
    expect(tester.takeException(), isNull);

    // Undo restores the distorted corners.
    controller.undo();
    await tester.pumpAndSettle();
    expect(controller.selectedObject!.style.perspectiveCorners, isNotNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('grid snapping only applies when grid is visible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Grid Snap Test',
      width: 1000,
      height: 800,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final rect = RectObject(
      id: 'grid-snap-rect',
      name: 'Grid Snap Rect',
      layerId: controller.activeLayerId,
      visible: true,
      locked: false,
      style: const ObjectStyle(fillColor: '#4F7DF3'),
      x: 100,
      y: 100,
      width: 100,
      height: 100,
    );
    controller.addObject(rect);
    controller.setShowGrid(false);
    controller.setSnapEnabled(true);
    controller.setGridSize(50);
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
    controller.setViewport(const ViewportState(zoom: 1, panX: 0, panY: 0));
    await tester.pump();
    final origin = tester.getTopLeft(find.byType(StudioCanvas));
    final gesture = await tester.startGesture(origin + const Offset(150, 150));
    await tester.pump();
    await gesture.moveBy(const Offset(33, 22));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    final freeMove = controller.doc.objects.single as RectObject;
    expect(freeMove.x, closeTo(133, 0.5));
    expect(freeMove.y, closeTo(122, 0.5));

    controller.setShowGrid(true);
    await tester.pumpAndSettle();
    final secondGesture = await tester.startGesture(
      origin + Offset(freeMove.x + 50, freeMove.y + 50),
    );
    await tester.pump();
    await secondGesture.moveBy(const Offset(12, 13));
    await tester.pump();
    await secondGesture.up();
    await tester.pumpAndSettle();
    final snapped = controller.doc.objects.single as RectObject;
    expect(snapped.x, closeTo(150, 0.5));
    expect(snapped.y, closeTo(150, 0.5));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('missing fonts import dialog supports replace and rasterize', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const svg =
        '''<svg xmlns="http://www.w3.org/2000/svg" width="160" height="80">
      <rect x="5" y="5" width="40" height="30" fill="#3366FF" />
      <text x="60" y="45" font-family="Missing Sans" font-size="18" fill="#111111">Hello</text>
    </svg>''';
    final service = _FakeImportFileService([
      const LoadedImportAsset(name: 'logo', svgSource: svg),
    ]);
    final controller = StudioController(
      store: _MemoryProjectStore(),
      fileService: service,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Missing Font Import Test',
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
    final importButton = find.byTooltip('Insert Image');
    await tester.ensureVisible(importButton);
    await tester.pumpAndSettle();
    await tester.tap(importButton);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('missing-fonts-dialog')), findsOneWidget);
    expect(find.text('Missing fonts found'), findsOneWidget);
    expect(find.byKey(const ValueKey('missing-fonts-list')), findsOneWidget);
    expect(find.textContaining('Missing Sans'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('missing-fonts-font-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Inter').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('missing-fonts-replace')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('missing-fonts-dialog')), findsNothing);
    expect(controller.doc.objects.whereType<PathObject>(), hasLength(1));
    final importedText = controller.doc.objects.whereType<TextObject>().single;
    expect(importedText.content, 'Hello');
    expect(importedText.fontFamily, 'Inter');

    controller.doc = controller.doc.copyWith(objects: const []);
    await tester.tap(importButton);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('missing-fonts-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('missing-fonts-rasterize')));
    await tester.pumpAndSettle();
    expect(controller.doc.objects.whereType<ImageObject>(), hasLength(1));
    final raster = controller.doc.objects.whereType<ImageObject>().single;
    expect(raster.name, 'logo');
    expect(raster.src, startsWith('data:image/png;base64,'));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  test(
    'slider preview batches suppress notifications and record one undo step',
    () async {
      final controller = StudioController(store: _MemoryProjectStore());
      addTearDown(controller.dispose);
      await controller.init();
      await controller.createCustomProject(
        name: 'Slider Batch Test',
        width: 800,
        height: 600,
        backgroundColor: '#FFFFFF',
        transparentBackground: false,
      );
      final layerId = controller.activeLayerId;
      controller.addObject(
        RectObject(
          id: 'batch-rect',
          name: 'Batch Rect',
          layerId: layerId,
          visible: true,
          locked: false,
          style: const ObjectStyle(fillColor: '#4F7DF3', opacity: 1),
          x: 100,
          y: 100,
          width: 120,
          height: 80,
        ),
      );
      controller.selectObjects(['batch-rect']);
      var notifications = 0;
      controller.addListener(() => notifications++);
      final historyBefore = controller.historyPast.length;

      controller.beginHistoryBatch();
      controller.updateActiveStyle(opacity: 0.8);
      controller.updateActiveStyle(opacity: 0.5);
      controller.updateActiveStyle(opacity: 0.35);
      expect(notifications, 0);
      expect(controller.historyPast.length, historyBefore);
      expect(controller.doc.objects.single.style.opacity, closeTo(0.35, 0.001));

      controller.finishHistoryBatch();
      expect(notifications, 1);
      expect(controller.historyPast.length, historyBefore + 1);
      controller.undo();
      expect(controller.doc.objects.single.style.opacity, 1);
    },
  );

  test(
    'controller loads and persists settings including ask-every-time defaults',
    () async {
      final store = _MemorySettingsStore()
        ..settings = const AppSettings(
          defaultUnit: LengthUnit.mm,
          defaultDpi: 600,
          theme: AppThemePreference.light,
          accentColor: '#E5484D',
        );
      final controller = StudioController(
        store: _MemoryProjectStore(),
        settingsStore: store,
      );
      addTearDown(controller.dispose);
      await controller.init();
      expect(controller.settings.defaultUnit, LengthUnit.mm);
      expect(controller.settings.defaultDpi, 600);
      expect(controller.settings.theme, AppThemePreference.light);
      expect(controller.settings.accentColor, '#E5484D');

      await controller.setDefaultUnit(null);
      await controller.setDefaultDpi(null);
      await controller.setAccentColor(null);
      expect(controller.settings.defaultUnit, isNull);
      expect(controller.settings.defaultDpi, isNull);
      expect(controller.settings.accentColor, isNull);
      expect(store.settings.defaultUnit, isNull);
      expect(store.settings.defaultDpi, isNull);
      expect(store.settings.accentColor, isNull);

      await controller.setDefaultUnit(LengthUnit.inch);
      await controller.setDefaultDpi(72);
      await controller.setThemePreference(AppThemePreference.system);
      await controller.setAccentColor('rgb(16, 185, 129)');
      await controller.setVisualEffects(false);
      expect(store.settings.defaultUnit, LengthUnit.inch);
      expect(store.settings.defaultDpi, 72);
      expect(store.settings.theme, AppThemePreference.system);
      expect(store.settings.accentColor, '#10B981');
      expect(store.settings.visualEffects, isFalse);
    },
  );

  test(
    'controller commits edits with undo/redo and persisted projects',
    () async {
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
      expect(store.projects.any((p) => p.doc.name == 'Test Board'), isTrue);
      expect(controller.projects.length, 1);
      controller.dispose();
    },
  );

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
    expect(ArsiranVisualEffects.backdropSuspended.value, isTrue);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(ArsiranVisualEffects.backdropSuspended.value, isFalse);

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

  test(
    'rotated viewport maps coordinates and keeps zoom/fit focused on center',
    () async {
      final controller = StudioController(
        store: _MemoryProjectStore(),
        settingsStore: _MemorySettingsStore(),
      );
      addTearDown(controller.dispose);
      await controller.init();
      await controller.createCustomProject(
        name: 'Rotation Math',
        width: 800,
        height: 600,
        backgroundColor: '#FFFFFF',
        transparentBackground: false,
      );
      controller.setCanvasSize(const Size(1000, 800));
      controller.setViewport(
        const ViewportState(
          panX: 40,
          panY: 60,
          zoom: 0.75,
          rotation: math.pi / 3,
        ),
      );
      final vp = controller.viewport;
      final world = vp.screenToWorld(const Point(321, 222));
      final screen = vp.worldToScreen(world);
      expect(screen.x, closeTo(321, 0.001));
      expect(screen.y, closeTo(222, 0.001));

      const center = Point(500, 400);
      final worldBeforeZoom = vp.screenToWorld(center);
      controller.zoomBy(1.5);
      final worldAfterZoom = controller.viewport.screenToWorld(center);
      expect(worldAfterZoom.x, closeTo(worldBeforeZoom.x, 0.001));
      expect(worldAfterZoom.y, closeTo(worldBeforeZoom.y, 0.001));
      expect(controller.viewport.rotation, closeTo(vp.rotation, 1e-6));
      expect(
        controller.viewport.zoom,
        closeTo(
          (vp.zoom * 1.5).clamp(minViewportZoom, maxViewportZoom),
          1e-6,
        ),
      );

      controller.fitToScreen();
      expect(controller.viewport.rotation, closeTo(vp.rotation, 1e-6));
      final centerScreen = controller.viewport.worldToScreen(
        const Point(400, 300),
      );
      expect(centerScreen.x, closeTo(500, 0.01));
      expect(centerScreen.y, closeTo(400, 0.01));

      final zoomBeforeReset = controller.viewport.zoom;
      final centerWorld = controller.viewport.screenToWorld(center);
      controller.resetViewRotation();
      expect(controller.viewport.rotation, 0);
      expect(controller.viewport.zoom, closeTo(zoomBeforeReset, 1e-6));
      final centerAfterReset = controller.viewport.screenToWorld(center);
      expect(centerAfterReset.x, closeTo(centerWorld.x, 0.001));
      expect(centerAfterReset.y, closeTo(centerWorld.y, 0.001));
    },
  );

  testWidgets('two-finger twist rotates the canvas and reset restores it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Rotate Gesture',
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
    final localCenter = Offset(
      canvasRect.width / 2,
      canvasRect.height / 2,
    );
    final initial = controller.viewport;
    final worldAtCenter = initial.screenToWorld(
      Point(localCenter.dx, localCenter.dy),
    );
    expect(find.byKey(const ValueKey('reset-view-rotation')), findsNothing);

    final first = await tester.startGesture(
      canvasRect.center - const Offset(100, 0),
      pointer: 11,
      kind: PointerDeviceKind.touch,
    );
    final second = await tester.startGesture(
      canvasRect.center + const Offset(100, 0),
      pointer: 12,
      kind: PointerDeviceKind.touch,
    );
    await tester.pump(const Duration(milliseconds: 20));
    // Twist the two fingers 90° around the pinch midpoint while keeping the
    // spacing equal so the zoom stays the same.
    await first.moveTo(canvasRect.center - const Offset(0, 100));
    await tester.pump(const Duration(milliseconds: 20));
    await second.moveTo(canvasRect.center + const Offset(0, 100));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump();

    expect(controller.viewport.rotation, closeTo(math.pi / 2, 0.05));
    expect(controller.viewport.zoom, closeTo(initial.zoom, 0.001));
    final rotatedCenter = controller.viewport.screenToWorld(
      Point(localCenter.dx, localCenter.dy),
    );
    expect(rotatedCenter.x, closeTo(worldAtCenter.x, 0.5));
    expect(rotatedCenter.y, closeTo(worldAtCenter.y, 0.5));
    expect(tester.takeException(), isNull);

    await first.up();
    await second.up();
    await tester.pumpAndSettle();
    expect(controller.viewport.rotation, closeTo(math.pi / 2, 0.05));

    final resetButton = find.byKey(const ValueKey('reset-view-rotation'));
    expect(resetButton, findsOneWidget);
    await tester.tap(resetButton);
    await tester.pumpAndSettle();
    expect(controller.viewport.rotation, 0);
    expect(controller.viewport.zoom, closeTo(initial.zoom, 0.001));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('rotated header fits tablet width and offers rotation reset', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Tablet Rotation',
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
    controller.setViewport(
      controller.viewport.copyWith(rotation: math.pi / 6),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('reset-view-rotation')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'palm rejection beta lets stylus draw while palm touches are ignored and touch pans when stylus is up',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final settingsStore = _MemorySettingsStore(
        initial: const AppSettings(onboardingSeen: true, palmRejection: true),
      );
      final controller = StudioController(
        store: _MemoryProjectStore(),
        settingsStore: settingsStore,
      );
      addTearDown(controller.dispose);
      await controller.init();
      await controller.createCustomProject(
        name: 'Palm Rejection Test',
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
      final initialViewport = controller.viewport;
      final start = canvasRect.center - const Offset(120, 80);
      final stylus = await tester.startGesture(
        start,
        kind: PointerDeviceKind.stylus,
      );
      await tester.pump(const Duration(milliseconds: 20));
      await stylus.moveBy(const Offset(140, 90));
      await tester.pump(const Duration(milliseconds: 20));

      // A palm resting while the stylus is down must be ignored.
      final palm = await tester.startGesture(
        canvasRect.center + const Offset(150, 90),
      );
      await tester.pump(const Duration(milliseconds: 20));
      await palm.moveBy(const Offset(60, 40));
      await tester.pump(const Duration(milliseconds: 20));
      await palm.up();
      await tester.pump(const Duration(milliseconds: 20));

      await stylus.moveBy(const Offset(30, 20));
      await tester.pump(const Duration(milliseconds: 20));
      await stylus.up();
      await tester.pumpAndSettle();

      expect(controller.doc.objects.length, 1);
      expect(controller.doc.objects.single, isA<RectObject>());
      expect(controller.viewport.panX, closeTo(initialViewport.panX, 0.01));
      expect(controller.viewport.panY, closeTo(initialViewport.panY, 0.01));
      expect(controller.viewport.zoom, closeTo(initialViewport.zoom, 0.001));

      // With no stylus down, touch pans instead of drawing.
      final touch = await tester.startGesture(canvasRect.center);
      await tester.pump(const Duration(milliseconds: 20));
      await touch.moveBy(const Offset(40, 30));
      await tester.pump(const Duration(milliseconds: 20));
      await touch.up();
      await tester.pumpAndSettle();
      expect(controller.doc.objects.length, 1);
      expect(controller.viewport.panX, closeTo(initialViewport.panX + 40, 1));
      expect(controller.viewport.panY, closeTo(initialViewport.panY + 30, 1));
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 2));
    },
  );

  testWidgets('palm rejection lets a stylus take over an active touch pan', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final settingsStore = _MemorySettingsStore(
      initial: const AppSettings(onboardingSeen: true, palmRejection: true),
    );
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: settingsStore,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Palm Handover Test',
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
    final initialViewport = controller.viewport;
    final touch = await tester.startGesture(
      canvasRect.center - const Offset(130, 80),
    );
    await tester.pump(const Duration(milliseconds: 20));
    await touch.moveBy(const Offset(20, 15));
    await tester.pump(const Duration(milliseconds: 20));
    final pannedViewport = controller.viewport;
    expect(pannedViewport.panX, closeTo(initialViewport.panX + 20, 1));
    expect(pannedViewport.panY, closeTo(initialViewport.panY + 15, 1));
    expect(controller.doc.objects, isEmpty);

    final stylus = await tester.startGesture(
      canvasRect.center - const Offset(60, 40),
      kind: PointerDeviceKind.stylus,
    );
    await tester.pump(const Duration(milliseconds: 20));
    await stylus.moveBy(const Offset(100, 80));
    await tester.pump(const Duration(milliseconds: 20));
    await touch.moveBy(const Offset(50, 40));
    await tester.pump(const Duration(milliseconds: 20));
    await stylus.up();
    await tester.pumpAndSettle();

    expect(controller.doc.objects.length, 1);
    expect(controller.doc.objects.single, isA<RectObject>());
    expect(controller.viewport.panX, closeTo(pannedViewport.panX, 0.5));
    expect(controller.viewport.panY, closeTo(pannedViewport.panY, 0.5));

    // The touch from before the stylus stays ignored until it lifts.
    await touch.moveBy(const Offset(30, 20));
    await tester.pump(const Duration(milliseconds: 20));
    await touch.up();
    await tester.pumpAndSettle();
    expect(controller.doc.objects.length, 1);
    expect(controller.viewport.panX, closeTo(pannedViewport.panX, 0.5));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  test('access code verification unlocks Pro locally and persists', () async {
    final service = _FakeAccessCodeService();
    final settingsStore = _MemorySettingsStore();
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: settingsStore,
      accessCodeService: service,
    );
    addTearDown(controller.dispose);
    await controller.init();
    expect(controller.isProUnlocked, isFalse);

    final invalid = await controller.redeemAccessCode('WRONG');
    expect(invalid.isValid, isFalse);
    expect(controller.isProUnlocked, isFalse);
    expect(settingsStore.settings.accessCodeUnlocked, isFalse);

    final valid = await controller.redeemAccessCode('REVIEW-2026');
    expect(valid.isValid, isTrue);
    expect(controller.isProUnlocked, isTrue);
    expect(controller.settings.accessCodeUnlocked, isTrue);
    expect(settingsStore.settings.accessCodeUnlocked, isTrue);
    expect(service.requests, ['WRONG', 'REVIEW-2026']);
    expect(controller.toast, 'Access code accepted · Arsiran Draw Pro unlocked');
    expect(controller.toastCelebrate, isTrue);

    final restored = AppSettings.fromJson(settingsStore.settings.toJson());
    expect(restored.accessCodeUnlocked, isTrue);

    await controller.resetAllSettings();
    expect(controller.isProUnlocked, isTrue);
    expect(controller.settings.accessCodeUnlocked, isTrue);
    await Future<void>.delayed(const Duration(seconds: 3));
  });

  testWidgets(
    'About version tapped 4 times opens access code modal and unlocks Pro',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final service = _FakeAccessCodeService();
      final settingsStore = _MemorySettingsStore();
      final controller = StudioController(
        store: _MemoryProjectStore(),
        settingsStore: settingsStore,
        accessCodeService: service,
      );
      addTearDown(controller.dispose);
      await controller.init();
      await tester.pumpWidget(ArsiranApp(controller: controller));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('welcome-settings-button')));
      await tester.pumpAndSettle();
      final aboutTile = find.byKey(const ValueKey('settings-about-tile'));
      await tester.ensureVisible(aboutTile);
      await tester.pumpAndSettle();
      await tester.tap(aboutTile);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('about-dialog')), findsOneWidget);

      final version = find.byKey(const ValueKey('about-version'));
      for (var i = 0; i < 3; i++) {
        await tester.tap(version);
        await tester.pump();
      }
      expect(find.byKey(const ValueKey('access-code-dialog')), findsNothing);
      await tester.tap(version);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('access-code-dialog')), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('access-code-field')),
        'WRONG',
      );
      await tester.tap(find.byKey(const ValueKey('access-code-submit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('access-code-error')), findsOneWidget);
      expect(find.text('Invalid access code.'), findsOneWidget);
      expect(controller.isProUnlocked, isFalse);

      await tester.enterText(
        find.byKey(const ValueKey('access-code-field')),
        'REVIEW-2026',
      );
      await tester.tap(find.byKey(const ValueKey('access-code-submit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('access-code-dialog')), findsNothing);
      expect(controller.isProUnlocked, isTrue);
      expect(controller.settings.accessCodeUnlocked, isTrue);
      expect(settingsStore.settings.accessCodeUnlocked, isTrue);
      expect(service.requests, ['WRONG', 'REVIEW-2026']);
      await tester.pump(const Duration(seconds: 3));
    },
  );

  testWidgets(
    'inserting text opens the editor and applies without controller lifecycle errors',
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
      await tester.enterText(textField, 'Hello Arsiran');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      final inserted = controller.doc.objects.whereType<TextObject>().single;
      expect(inserted.content, 'Hello Arsiran');
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 2));
    },
  );

  testWidgets('long press opens the context menu and copy action works', (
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
    expect(find.text('Export Selection…'), findsOneWidget);
    expect(find.text('Menu Rect'), findsWidgets);
    await gesture.up();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(controller.clipboardObjects.length, 1);
    expect(controller.contextMenu, isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('context menu Export Selection opens pre-scoped export dialog', (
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
      name: 'Sticker Sheet',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.addObject(
      RectObject(
        id: 'menu-sticker',
        name: 'Fox Sticker',
        layerId: controller.activeLayerId,
        visible: true,
        locked: false,
        style: const ObjectStyle(strokeEnabled: false),
        x: 300,
        y: 200,
        width: 200,
        height: 150,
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
    await gesture.up();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Export Selection…'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('export-selection-scope')), findsOneWidget);
    expect(
      find.text('1 object · 200 × 150 px · transparent background'),
      findsOneWidget,
    );
    expect(find.textContaining('Selection ·'), findsWidgets);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets(
    'holding on an object then dragging moves it and dismisses the menu',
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
    },
  );

  testWidgets('color picker shows wheel, updates hex, and applies safely', (
    tester,
  ) async {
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
    final initialHex = (tester.widget<TextField>(find.byType(TextField)))
        .controller!
        .text;
    expect(initialHex, '#4F7DF3');

    final wheelRect = tester.getRect(wheelFinder);
    await tester.tapAt(wheelRect.topCenter + Offset(20, 30));
    await tester.pump();
    final changedHex = (tester.widget<TextField>(find.byType(TextField)))
        .controller!
        .text;
    expect(changedHex, isNot(initialHex));
    expect(RegExp(r'^#[0-9A-F]{6}$').hasMatch(changedHex), isTrue);

    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(picked, changedHex);
    expect(tester.takeException(), isNull);
  });

  testWidgets('color picker picks colors used by document elements', (
    tester,
  ) async {
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Element Colors Picker',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final layerId = controller.doc.layers.first.id;
    controller.commitDoc(
      controller.doc.copyWith(
        objects: [
          RectObject(
            id: 'red-rect',
            name: 'Red Rect',
            layerId: layerId,
            visible: true,
            locked: false,
            style: const ObjectStyle(
              fillEnabled: true,
              fillType: FillType.solid,
              fillColor: '#EF4444',
              strokeEnabled: false,
            ),
            x: 40,
            y: 40,
            width: 100,
            height: 100,
          ),
          RectObject(
            id: 'green-rect',
            name: 'Green Rect',
            layerId: layerId,
            visible: true,
            locked: false,
            style: const ObjectStyle(
              fillEnabled: true,
              fillType: FillType.solid,
              fillColor: '#22C55E',
              strokeEnabled: false,
            ),
            x: 200,
            y: 40,
            width: 100,
            height: 100,
          ),
        ],
      ),
    );
    expect(controller.elementColors, ['#EF4444', '#22C55E']);

    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  picked = await showColorPickerDialog(
                    context,
                    '#4F7DF3',
                    controller: controller,
                  );
                },
                child: const Text('Open Element Picker'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Element Picker'));
    await tester.pumpAndSettle();
    expect(find.text('Pick from elements'), findsOneWidget);
    final elementSwatches = find.byKey(
      const ValueKey('color-picker-element-colors'),
    );
    expect(elementSwatches, findsOneWidget);
    final swatchButtons = find.descendant(
      of: elementSwatches,
      matching: find.byType(InkWell),
    );
    expect(swatchButtons, findsNWidgets(2));
    await tester.ensureVisible(swatchButtons.at(1));
    await tester.tap(swatchButtons.at(1));
    await tester.pump();
    final hexField = tester.widget<TextField>(find.byType(TextField));
    expect(hexField.controller!.text, '#22C55E');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(picked, '#22C55E');
    expect(tester.takeException(), isNull);
  });

  testWidgets('sample tool applies clicked element fill to selected element', (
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
      name: 'Eyedropper Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final layerId = controller.doc.layers.first.id;
    controller.commitDoc(
      controller.doc.copyWith(
        objects: [
          RectObject(
            id: 'target-rect',
            name: 'Target Rect',
            layerId: layerId,
            visible: true,
            locked: false,
            style: const ObjectStyle(
              fillEnabled: true,
              fillType: FillType.solid,
              fillColor: '#FFFFFF',
              strokeEnabled: true,
              strokeColor: '#111111',
              strokeWidth: 5,
            ),
            x: 60,
            y: 80,
            width: 180,
            height: 160,
          ),
          RectObject(
            id: 'source-rect',
            name: 'Source Rect',
            layerId: layerId,
            visible: true,
            locked: false,
            style: const ObjectStyle(
              fillEnabled: true,
              fillType: FillType.solid,
              fillColor: '#EF4444',
              strokeEnabled: false,
            ),
            x: 420,
            y: 120,
            width: 180,
            height: 140,
          ),
        ],
      ),
    );
    controller.selectObjects(['target-rect']);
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

    final vp = controller.viewport;
    final canvasRect = tester.getRect(find.byType(StudioCanvas));
    final sourceCenter = Offset(
      canvasRect.left + vp.panX + 510 * vp.zoom,
      canvasRect.top + vp.panY + 190 * vp.zoom,
    );
    controller.setTool(ToolId.eyedropper);
    await tester.pump();
    await tester.tapAt(sourceCenter);
    await tester.pump();

    final updated = controller.doc.objects.firstWhere(
      (o) => o.id == 'target-rect',
    );
    expect(updated.style.fillColor, '#EF4444');
    expect(updated.style.strokeColor, '#111111');
    expect(updated.style.strokeWidth, 5);
    expect(controller.selectedObjectIds, ['target-rect']);
    controller.undo();
    final restored = controller.doc.objects.firstWhere(
      (o) => o.id == 'target-rect',
    );
    expect(restored.style.fillColor, '#FFFFFF');
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('multi-page creation uses current size and preserves each page', (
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
          .widget<TextField>(find.byKey(const ValueKey('new-page-width-field')))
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
    expect(
      find.textContaining('Default size matches the current page'),
      findsOneWidget,
    );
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
      tester.widget<Text>(find.byKey(const ValueKey('page-active-name'))).data,
      'Page 2',
    );
    await tester.tap(find.byKey(const ValueKey('page-prev')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('page-active-name'))).data,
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

  testWidgets('document settings swaps width and height', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Swap Test',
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

    await tester.tap(find.byKey(const ValueKey('header-document-settings')));
    await tester.pumpAndSettle();
    final widthField = find.byKey(const ValueKey('document-width-field'));
    final heightField = find.byKey(const ValueKey('document-height-field'));
    expect(tester.widget<TextField>(widthField).controller!.text, '800');
    expect(tester.widget<TextField>(heightField).controller!.text, '600');

    await tester.tap(find.byKey(const ValueKey('document-swap-dimensions')));
    await tester.pump();
    expect(tester.widget<TextField>(widthField).controller!.text, '600');
    expect(tester.widget<TextField>(heightField).controller!.text, '800');

    await tester.tap(find.byKey(const ValueKey('document-apply')));
    await tester.pumpAndSettle();
    expect(controller.doc.artboard.width, 600);
    expect(controller.doc.artboard.height, 800);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('pages dialog duplicates a page with its content', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Duplicate Page Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.addObject(
      RectObject(
        id: 'orig-rect',
        name: 'Original Rect',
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
    controller.addGuide(vertical: true, position: 100);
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

    final source = controller.doc.pages.first;
    final sourceLayerId = source.layers.first.id;
    final sourceGuideId = source.guides.single.id;
    await tester.tap(find.byKey(const ValueKey('page-overview-button')));
    await tester.pumpAndSettle();
    final duplicateKey = ValueKey('page-duplicate-${source.id}');
    expect(find.byKey(duplicateKey), findsOneWidget);
    await tester.tap(find.byKey(duplicateKey));
    await tester.pumpAndSettle();

    expect(controller.doc.pages.length, 2);
    expect(controller.doc.activePageIndex, 1);
    final copy = controller.doc.pages[1];
    expect(copy.id, isNot(source.id));
    expect(copy.name, 'Page 1 Copy');
    expect(copy.artboard.width, 800);
    expect(copy.artboard.height, 600);
    expect(copy.layers.single.id, isNot(sourceLayerId));
    expect(copy.objects.single.id, isNot('orig-rect'));
    expect(copy.objects.single.layerId, copy.layers.single.id);
    expect(copy.guides.single.id, isNot(sourceGuideId));
    expect(copy.guides.single.position, 100);
    expect(controller.doc.objects.single.id, copy.objects.single.id);
    expect(find.byKey(ValueKey('page-row-${copy.id}')), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(controller.doc.pages.first.objects.single.id, 'orig-rect');
    expect(controller.doc.pages.first.layers.single.id, sourceLayerId);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('palette menu creates, edits, and deletes palettes', (
    tester,
  ) async {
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

    final paletteToggle = find.byKey(const ValueKey('panel-toggle-palette'));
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
    final addCurrent = find.byKey(const ValueKey('palette-editor-add-current'));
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
    await tester.tap(find.byKey(ValueKey('palette-rename-$paletteCardId')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('rename-dialog-field')),
      'Renamed Palette',
    );
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    expect(controller.doc.palettes.single.name, 'Renamed Palette');
    expect(find.text('Renamed Palette'), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('palette-delete-$paletteCardId')));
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
              (widget.key! as ValueKey<String>).value.startsWith(
                'palette-editor-swatch-',
              ),
        ),
        findsNWidgets(entry.value),
      );
    }
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('tool rail shows scroll hints when more tools are available', (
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

  testWidgets('welcome screen fits portrait layout without clipping buttons', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(ArsiranApp(controller: controller));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final customTab = find.text('Custom Canvas').first;
    await tester.ensureVisible(customTab);
    await tester.pumpAndSettle();
    await tester.tap(customTab);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('custom-width-field')), findsOneWidget);
    expect(find.byKey(const ValueKey('custom-unit-dp')), findsOneWidget);
    final createButton = find.text('Create Custom Project');
    await tester.ensureVisible(createButton);
    await tester.pumpAndSettle();
    expect(createButton, findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('studio header fits a narrow phone with panels and view menus', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Phone Header Test',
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

    // No RenderFlex overflow in the 56px header at 360dp.
    expect(tester.takeException(), isNull);

    // Portrait phone: tools sit in a horizontal bottom bar (not the side rail)
    // so the canvas gets the full 360dp width.
    expect(find.byKey(const ValueKey('tool-bottom-bar')), findsOneWidget);
    expect(find.byKey(const ValueKey('tool-rail')), findsNothing);
    expect(
      find.byKey(const ValueKey('tool-bottom-bar-scroll')),
      findsOneWidget,
    );
    expect(find.byTooltip('Select'), findsOneWidget);
    expect(find.byTooltip('Pan'), findsOneWidget);
    expect(tester.getSize(find.byType(StudioCanvas)).width, closeTo(360, 0.5));

    // The header keeps the essential buttons (back) and moves Export into ⋮.
    expect(find.byTooltip('Export artwork'), findsNothing);
    expect(find.byTooltip('Saved Projects & New Project'), findsOneWidget);
    // The document settings button stretches across the free header space up
    // to the undo/redo/overflow cluster on portrait phones.
    final documentSettingsRect = tester.getRect(
      find.byKey(const ValueKey('header-document-settings')),
    );
    final undoRect = tester.getRect(find.byTooltip('Undo'));
    expect(documentSettingsRect.width, greaterThan(150));
    expect(documentSettingsRect.right, closeTo(undoRect.left, 1));

    // The three panels are invoked directly from the phone bottom bar, not via
    // header toggles or a nested header popup menu.
    expect(find.byKey(const ValueKey('panel-toggle-palette')), findsNothing);
    expect(find.byKey(const ValueKey('panel-toggle-style')), findsNothing);
    expect(find.byKey(const ValueKey('panel-toggle-layers')), findsNothing);
    expect(find.byKey(const ValueKey('header-panels-menu')), findsNothing);
    final bottomBarRect = tester.getRect(
      find.byKey(const ValueKey('tool-bottom-bar')),
    );
    for (final tab in ['style', 'layers', 'palette']) {
      final button = find.byKey(ValueKey('phone-panel-$tab'));
      expect(button, findsOneWidget);
      // Icon-only in the phone bottom bar (no tiny caption); tooltip remains.
      expect(
        find.descendant(of: button, matching: find.byType(Text)),
        findsNothing,
      );
      expect(tester.getSize(button).width, closeTo(44, 1));
      final rect = tester.getRect(button);
      expect(rect.left, greaterThanOrEqualTo(bottomBarRect.left));
      expect(rect.right, lessThanOrEqualTo(bottomBarRect.right));
    }

    // Settings, view controls, and 1:1/Palm modifiers live in the overflow.
    expect(find.byKey(const ValueKey('studio-settings-button')), findsNothing);
    final overflow = find.byKey(const ValueKey('header-overflow-menu'));
    expect(overflow, findsOneWidget);
    final gridBefore = controller.showGrid;
    await tester.tap(overflow);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('overflow-export')), findsOneWidget);
    expect(find.byKey(const ValueKey('overflow-grid')), findsOneWidget);
    expect(find.byKey(const ValueKey('overflow-fit')), findsOneWidget);
    expect(find.byKey(const ValueKey('overflow-settings')), findsOneWidget);
    expect(find.byKey(const ValueKey('overflow-constrain')), findsOneWidget);
    expect(find.byKey(const ValueKey('overflow-stylusPen')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('overflow-grid')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(controller.showGrid, isNot(gridBefore));

    final constrainBefore = controller.constrainMode;
    await tester.tap(overflow);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('overflow-constrain')));
    await tester.pumpAndSettle();
    expect(controller.constrainMode, isNot(constrainBefore));

    // Tapping the bottom-bar palette button opens the bottom sheet directly.
    await tester.tap(find.byKey(const ValueKey('phone-panel-palette')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final sheet = find.byKey(const ValueKey('panel-sheet'));
    expect(sheet, findsOneWidget);
    expect(
      find.byKey(const ValueKey('inspector-palette-list')),
      findsOneWidget,
    );
    // Bottom sheet is anchored full-width at the bottom of the screen.
    final sheetRect = tester.getRect(sheet);
    expect(sheetRect.left, closeTo(0, 1));
    expect(sheetRect.right, closeTo(360, 1));
    expect(sheetRect.bottom, closeTo(800, 1));
    expect(sheetRect.top, closeTo(200, 2));

    // The sheet has no duplicate Style/Layers/Palette tab strip; switching
    // happens from the phone bottom toolbar buttons.
    expect(find.byKey(const ValueKey('panel-sheet-style')), findsNothing);
    expect(find.byKey(const ValueKey('panel-sheet-layers')), findsNothing);
    expect(find.byKey(const ValueKey('panel-sheet-palette')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('panel-sheet-title'))).data,
      'Palette',
    );

    // Close via the sheet close button, then invoke Style directly.
    await tester.tap(find.byKey(const ValueKey('panel-sheet-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('panel-sheet')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('phone-panel-style')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('panel-sheet')), findsOneWidget);
    expect(find.byKey(const ValueKey('inspector-style-list')), findsOneWidget);
    expect(find.byKey(const ValueKey('inspector-palette-list')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('panel-sheet-title'))).data,
      'Style',
    );
    // Panel controls must rebuild the modal sheet on controller updates.
    final fillEnabledBefore = controller.activeStyle.fillEnabled;
    await tester.tap(find.byKey(const ValueKey('fill-enabled')));
    await tester.pumpAndSettle();
    expect(controller.activeStyle.fillEnabled, isNot(fillEnabledBefore));
    expect(find.text('None'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('fill-enabled')));
    await tester.pumpAndSettle();
    expect(controller.activeStyle.fillEnabled, fillEnabledBefore);
    await tester.tap(find.byKey(const ValueKey('panel-sheet-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('panel-sheet')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('phone-panel-layers')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('panel-sheet')), findsOneWidget);
    expect(find.byKey(const ValueKey('inspector-style-list')), findsNothing);
    expect(find.byKey(const ValueKey('inspector-palette-list')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('panel-sheet-title'))).data,
      'Layers',
    );
    await tester.tap(find.byKey(const ValueKey('panel-sheet-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('panel-sheet')), findsNothing);

    // Reopen and dismiss by tapping the scrim above the sheet.
    await tester.tap(find.byKey(const ValueKey('phone-panel-palette')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('panel-sheet')), findsOneWidget);
    await tester.tapAt(const Offset(8, 100));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('panel-sheet')), findsNothing);

    // Confirm even a 320dp screen doesn't overflow.
    tester.view.physicalSize = const Size(320, 700);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('tool-bottom-bar')), findsOneWidget);
    expect(tester.getSize(find.byType(StudioCanvas)).width, closeTo(320, 0.5));

    // Sheet also fits (no overflow) on a 320dp phone.
    await tester.tap(find.byKey(const ValueKey('phone-panel-style')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('panel-sheet')), findsOneWidget);
    expect(find.byKey(const ValueKey('inspector-style-list')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets(
    'document settings and export use bottom sheets on portrait phones',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = StudioController(
        store: _MemoryProjectStore(),
        settingsStore: _MemorySettingsStore(),
      );
      addTearDown(controller.dispose);
      await controller.init();
      await controller.createCustomProject(
        name: 'Phone Modal Test',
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

      // Document settings opens as a bottom sheet with responsive fields.
      await tester.tap(find.byTooltip('Document settings'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final documentSheet = find.byKey(
        const ValueKey('document-settings-sheet'),
      );
      expect(documentSheet, findsOneWidget);
      expect(find.text('Document Settings'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('document-width-field')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('document-height-field')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('document-swap-dimensions')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('document-dpi-field')), findsNothing);
      expect(
        find.byKey(const ValueKey('document-pixel-note')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('document-unit-px')), findsOneWidget);
      expect(find.byKey(const ValueKey('document-apply')), findsOneWidget);
      final documentRect = tester.getRect(documentSheet);
      expect(documentRect.left, closeTo(0, 1));
      expect(documentRect.right, closeTo(360, 1));
      expect(documentRect.bottom, closeTo(800, 1));
      expect(documentRect.top, greaterThan(80));
      await tester.tap(find.byKey(const ValueKey('document-settings-close')));
      await tester.pumpAndSettle();
      expect(documentSheet, findsNothing);

      // Export opens as a bottom sheet from the ⋮ overflow menu.
      await tester.tap(find.byKey(const ValueKey('header-overflow-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('overflow-export')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final exportSheet = find.byKey(const ValueKey('export-sheet'));
      expect(exportSheet, findsOneWidget);
      expect(find.text('Export Artwork'), findsOneWidget);
      expect(find.byKey(const ValueKey('export-format-png')), findsOneWidget);
      expect(find.byKey(const ValueKey('export-confirm')), findsOneWidget);
      expect(find.byKey(const ValueKey('export-dpi-field')), findsNothing);
      expect(find.byKey(const ValueKey('export-width-field')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('export-pixel-limit-hint')),
        findsOneWidget,
      );
      final destination = find.byKey(const ValueKey('export-destination-save'));
      expect(destination, findsOneWidget);
      expect(tester.getSize(destination).width, greaterThan(250));
      final exportRect = tester.getRect(exportSheet);
      expect(exportRect.left, closeTo(0, 1));
      expect(exportRect.right, closeTo(360, 1));
      expect(exportRect.bottom, closeTo(800, 1));
      expect(exportRect.top, lessThan(120));
      await tester.tap(find.byKey(const ValueKey('export-sheet-close')));
      await tester.pumpAndSettle();
      expect(exportSheet, findsNothing);

      // Both sheets fit a 320dp phone without overflow.
      tester.view.physicalSize = const Size(320, 700);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Document settings'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('document-settings-sheet')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('document-settings-close')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('header-overflow-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('overflow-export')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('export-sheet')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 2));
    },
  );

  testWidgets(
    'fill tool uses a bottom-docked scrollable tray on portrait phones',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = StudioController(
        store: _MemoryProjectStore(),
        settingsStore: _MemorySettingsStore(),
      );
      addTearDown(controller.dispose);
      await controller.init();
      await controller.createCustomProject(
        name: 'Phone Fill Tray Test',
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
      controller.setTool(ToolId.fill);
      await tester.pumpAndSettle();

      final panel = find.byKey(const ValueKey('fill-floating-panel'));
      expect(panel, findsOneWidget);
      expect(
        find.byKey(const ValueKey('fill-panel-phone-scroll')),
        findsOneWidget,
      );
      final rect = tester.getRect(panel);
      expect(rect.left, closeTo(8, 1));
      expect(rect.right, closeTo(352, 1));
      // Sits above the bottom toolbar (canvas ends at y=740) with canvas visible.
      expect(rect.bottom, lessThanOrEqualTo(740 - 8 + 1));
      expect(rect.top, greaterThan(240));
      expect(rect.height, lessThanOrEqualTo(800 * 0.46 + 1));

      // Image fill controls expand the tray without overflowing; content scrolls.
      await tester.tap(find.byKey(const ValueKey('fill-panel-style-image')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('fill-panel-image-controls')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(panel).height, lessThanOrEqualTo(800 * 0.46 + 1));

      // Fits a 320dp phone too.
      tester.view.physicalSize = const Size(320, 700);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final smallRect = tester.getRect(panel);
      expect(smallRect.left, closeTo(8, 1));
      expect(smallRect.right, closeTo(312, 1));
      expect(smallRect.top, greaterThan(160));

      await tester.tap(find.byKey(const ValueKey('fill-panel-close')));
      await tester.pump();
      expect(controller.activeTool, ToolId.select);
      expect(find.byKey(const ValueKey('fill-floating-panel')), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 2));
    },
  );

  testWidgets('floating context menu wraps all actions on portrait phones', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Phone Floating Menu Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    void addRects() {
      final layerId = controller.activeLayerId;
      for (final id in ['r1', 'r2']) {
        controller.addObject(
          RectObject(
            id: id,
            name: id,
            layerId: layerId,
            visible: true,
            locked: false,
            style: const ObjectStyle(fillColor: '#4F7DF3'),
            x: id == 'r1' ? 60 : 220,
            y: 80,
            width: 120,
            height: 90,
          ),
        );
      }
    }

    addRects();
    controller.selectObjects(['r1', 'r2']);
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

    tester.view.physicalSize = const Size(360, 800);
    await tester.pumpAndSettle();
    final menu = find.byKey(const ValueKey('floating-menu-phone'));
    expect(menu, findsOneWidget);
    expect(
      find.byKey(const ValueKey('floating-menu-phone-scroll')),
      findsOneWidget,
    );
    final menuRect = tester.getRect(menu);
    expect(menuRect.left, closeTo(8, 1));
    expect(menuRect.right, closeTo(352, 1));
    expect(menuRect.bottom, lessThanOrEqualTo(740 - 8 + 1));
    expect(menuRect.height, lessThanOrEqualTo(800 * 0.46 + 1));
    final delete = find.byKey(const ValueKey('multi-select-context-delete'));
    expect(delete, findsOneWidget);
    final deleteRect = tester.getRect(delete);
    expect(deleteRect.left, greaterThanOrEqualTo(menuRect.left));
    expect(deleteRect.right, lessThanOrEqualTo(menuRect.right));
    expect(deleteRect.bottom, lessThanOrEqualTo(menuRect.bottom));
    expect(tester.takeException(), isNull);

    // The key action is visible and tappable without horizontal scrolling.
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(controller.doc.objects, isEmpty);

    // Extra multi-select action bar also wraps inside the screen.
    addRects();
    controller.selectObjects(['r1', 'r2']);
    controller.toggleMultiSelect();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('floating-menu-phone')), findsOneWidget);
    final multiDelete = find.byKey(const ValueKey('multi-select-delete'));
    expect(multiDelete, findsOneWidget);
    final multiMenuRect = tester.getRect(
      find.byKey(const ValueKey('floating-menu-phone')),
    );
    final multiDeleteRect = tester.getRect(multiDelete);
    expect(multiDeleteRect.right, lessThanOrEqualTo(multiMenuRect.right));
    expect(multiDeleteRect.bottom, lessThanOrEqualTo(multiMenuRect.bottom));
    expect(tester.takeException(), isNull);

    // 320dp phone fits as well.
    tester.view.physicalSize = const Size(320, 700);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final smallRect = tester.getRect(
      find.byKey(const ValueKey('floating-menu-phone')),
    );
    expect(smallRect.left, closeTo(8, 1));
    expect(smallRect.right, closeTo(312, 1));

    await tester.tap(multiDelete);
    await tester.pumpAndSettle();
    expect(controller.doc.objects, isEmpty);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets(
    'insert image source and color picker use bottom sheets on portrait phones',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      InsertImageSource? source;
      String? pickedColor;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.dark),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: () async {
                        source = await showInsertImageSourceDialog(
                          context,
                          googleDriveAvailable: true,
                        );
                      },
                      child: const Text('Open Insert Source'),
                    ),
                    TextButton(
                      onPressed: () async {
                        pickedColor = await showColorPickerDialog(
                          context,
                          '#4F7DF3',
                        );
                      },
                      child: const Text('Open Color Picker'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      // Insert Image source chooser: compact, content-sized bottom sheet.
      await tester.tap(find.text('Open Insert Source'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final sourceSheet = find.byKey(
        const ValueKey('insert-image-source-sheet'),
      );
      expect(sourceSheet, findsOneWidget);
      expect(find.text('Insert Image'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('insert-image-source-local')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('insert-image-source-google-drive')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('insert-image-source-close')),
        findsOneWidget,
      );
      final sourceRect = tester.getRect(sourceSheet);
      expect(sourceRect.left, closeTo(0, 1));
      expect(sourceRect.right, closeTo(360, 1));
      expect(sourceRect.bottom, closeTo(800, 1));
      expect(sourceRect.top, greaterThan(300));
      expect(sourceRect.height, lessThan(460));
      await tester.tap(find.byKey(const ValueKey('insert-image-source-local')));
      await tester.pumpAndSettle();
      expect(source, InsertImageSource.local);
      expect(sourceSheet, findsNothing);

      // Reopen and close via the sheet close button.
      await tester.tap(find.text('Open Insert Source'));
      await tester.pumpAndSettle();
      expect(sourceSheet, findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('insert-image-source-close')));
      await tester.pumpAndSettle();
      expect(sourceSheet, findsNothing);

      // Color picker: bottom sheet with wheel, hex, presets and sticky actions.
      await tester.tap(find.text('Open Color Picker'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final pickerSheet = find.byKey(const ValueKey('color-picker-sheet'));
      expect(pickerSheet, findsOneWidget);
      expect(find.text('Color Picker'), findsOneWidget);
      expect(find.text('Brightness'), findsOneWidget);
      expect(find.text('Presets'), findsOneWidget);
      expect(find.byKey(const ValueKey('color-wheel')), findsOneWidget);
      expect(find.byKey(const ValueKey('color-picker-close')), findsOneWidget);
      final pickerRect = tester.getRect(pickerSheet);
      expect(pickerRect.left, closeTo(0, 1));
      expect(pickerRect.right, closeTo(360, 1));
      expect(pickerRect.bottom, closeTo(800, 1));
      expect(pickerRect.top, greaterThan(80));
      final initialHex = tester
          .widget<TextField>(find.byType(TextField))
          .controller!
          .text;
      expect(initialHex, '#4F7DF3');
      final wheelRect = tester.getRect(
        find.byKey(const ValueKey('color-wheel')),
      );
      await tester.tapAt(wheelRect.topCenter + const Offset(20, 30));
      await tester.pump();
      final changedHex = tester
          .widget<TextField>(find.byType(TextField))
          .controller!
          .text;
      expect(changedHex, isNot(initialHex));
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(pickedColor, changedHex);
      expect(pickerSheet, findsNothing);

      // Reopen, dismiss via close button, then verify 320dp fitting.
      await tester.tap(find.text('Open Color Picker'));
      await tester.pumpAndSettle();
      expect(pickerSheet, findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('color-picker-close')));
      await tester.pumpAndSettle();
      expect(pickerSheet, findsNothing);

      tester.view.physicalSize = const Size(320, 700);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open Color Picker'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(pickerSheet, findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('color-picker-close')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open Insert Source'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(sourceSheet, findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
    },
  );

  testWidgets(
    'remaining dialogs and Google Drive picker use phone sheets on portrait phones',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      String? renamed;
      final drive = _FakeGoogleDriveService();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.dark),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: () async {
                        renamed = await showRenameDialog(
                          context,
                          title: 'Rename Layer',
                          initialValue: 'Layer 1',
                        );
                      },
                      child: const Text('Open Rename'),
                    ),
                    TextButton(
                      onPressed: () async {
                        await showPrivacyPolicyDialog(context);
                      },
                      child: const Text('Open Privacy'),
                    ),
                    TextButton(
                      onPressed: () async {
                        await showArtboardSizeLimitDialog(
                          context,
                          detail: 'Canvas too large',
                        );
                      },
                      child: const Text('Open Limit'),
                    ),
                    TextButton(
                      onPressed: () async {
                        await showGoogleDriveFilePicker(
                          context,
                          service: drive,
                          title: 'Open Project',
                          extensions: const ['json'],
                        );
                      },
                      child: const Text('Open Drive Picker'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      // Rename dialog -> adaptive sheet; enter text and confirm.
      await tester.tap(find.text('Open Rename'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final adaptiveSheet = find.byKey(const ValueKey('adaptive-dialog-sheet'));
      expect(adaptiveSheet, findsOneWidget);
      expect(find.text('Rename Layer'), findsOneWidget);
      final sheetRect = tester.getRect(adaptiveSheet);
      expect(sheetRect.left, closeTo(0, 1));
      expect(sheetRect.right, closeTo(360, 1));
      expect(sheetRect.bottom, closeTo(800, 1));
      await tester.enterText(find.byType(TextField), 'Renamed Layer');
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();
      expect(renamed, 'Renamed Layer');
      expect(adaptiveSheet, findsNothing);

      // Privacy dialog -> tall adaptive sheet with scrollable content.
      await tester.tap(find.text('Open Privacy'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(adaptiveSheet, findsOneWidget);
      expect(
        find.byKey(const ValueKey('privacy-dialog-title')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('adaptive-dialog-close')));
      await tester.pumpAndSettle();
      expect(adaptiveSheet, findsNothing);

      // Artboard limit alert -> adaptive sheet.
      await tester.tap(find.text('Open Limit'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(adaptiveSheet, findsOneWidget);
      expect(find.text('Canvas too large'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('adaptive-dialog-close')));
      await tester.pumpAndSettle();
      expect(adaptiveSheet, findsNothing);

      // Google Drive picker -> bottom sheet.
      await tester.tap(find.text('Open Drive Picker'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final driveSheet = find.byKey(
        const ValueKey('google-drive-picker-sheet'),
      );
      expect(driveSheet, findsOneWidget);
      expect(find.text('Open Project'), findsOneWidget);
      expect(find.byKey(const ValueKey('google-drive-search')), findsOneWidget);
      expect(find.byKey(const ValueKey('google-drive-unlink')), findsOneWidget);
      expect(find.byKey(const ValueKey('google-drive-close')), findsOneWidget);
      final driveRect = tester.getRect(driveSheet);
      expect(driveRect.left, closeTo(0, 1));
      expect(driveRect.right, closeTo(360, 1));
      expect(driveRect.bottom, closeTo(800, 1));
      await tester.tap(find.byKey(const ValueKey('google-drive-close')));
      await tester.pumpAndSettle();
      expect(driveSheet, findsNothing);

      // 320dp phone still fits adaptive dialogs without overflow.
      tester.view.physicalSize = const Size(320, 700);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open Privacy'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(adaptiveSheet, findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('adaptive-dialog-close')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 2));
    },
  );

  testWidgets(
    'pages and access-code dialogs fit phone sheets without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = StudioController(
        store: _MemoryProjectStore(),
        settingsStore: _MemorySettingsStore(),
      );
      addTearDown(controller.dispose);
      await controller.init();
      await controller.createCustomProject(
        name: 'Dialog Smoke Test',
        width: 800,
        height: 600,
        backgroundColor: '#FFFFFF',
        transparentBackground: false,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.dark),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: () => showNewPageDialog(context, controller),
                      child: const Text('Open New Page'),
                    ),
                    TextButton(
                      onPressed: () => showPagesDialog(context, controller),
                      child: const Text('Open Pages'),
                    ),
                    TextButton(
                      onPressed: () async {
                        await showAccessCodeDialog(
                          context,
                          controller: controller,
                        );
                      },
                      child: const Text('Open Access Code'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final adaptiveSheet = find.byKey(const ValueKey('adaptive-dialog-sheet'));

      await tester.tap(find.text('Open New Page'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(adaptiveSheet, findsOneWidget);
      expect(
        find.byKey(const ValueKey('new-page-create-button')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('adaptive-dialog-close')));
      await tester.pumpAndSettle();
      expect(adaptiveSheet, findsNothing);

      await tester.tap(find.text('Open Pages'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(adaptiveSheet, findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('adaptive-dialog-close')));
      await tester.pumpAndSettle();
      expect(adaptiveSheet, findsNothing);

      await tester.tap(find.text('Open Access Code'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(adaptiveSheet, findsOneWidget);
      expect(find.byKey(const ValueKey('access-code-field')), findsOneWidget);
      expect(find.byKey(const ValueKey('access-code-submit')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('access-code-cancel')));
      await tester.pumpAndSettle();
      expect(adaptiveSheet, findsNothing);

      // 320dp phone still fits.
      tester.view.physicalSize = const Size(320, 700);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open New Page'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(adaptiveSheet, findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('adaptive-dialog-close')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
    },
  );

  testWidgets(
    'settings page uses a two-column option grid on portrait phones',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = StudioController(
        store: _MemoryProjectStore(),
        settingsStore: _MemorySettingsStore(),
        googleDriveService: _FakeGoogleDriveService(),
      );
      addTearDown(controller.dispose);
      await controller.init();
      await tester.pumpWidget(ArsiranApp(controller: controller));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('welcome-settings-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('settings-page')), findsOneWidget);
      expect(tester.takeException(), isNull);

      final ask = find.byKey(const ValueKey('settings-unit-ask'));
      final px = find.byKey(const ValueKey('settings-unit-px'));
      expect(ask, findsOneWidget);
      expect(px, findsOneWidget);
      final askRect = tester.getRect(ask);
      final pxRect = tester.getRect(px);
      expect(askRect.width, closeTo(150, 1.5));
      expect(pxRect.width, closeTo(150, 1.5));
      expect(pxRect.top, closeTo(askRect.top, 1));
      expect(pxRect.left, greaterThan(askRect.left));

      final reset = find.byKey(const ValueKey('settings-reset-all'));
      expect(tester.getSize(reset).width, closeTo(308, 1.5));
      final gridPreset = find.byKey(const ValueKey('settings-grid-size-20'));
      expect(tester.getSize(gridPreset).width, closeTo(97.3, 1.5));
      expect(
        find.byKey(const ValueKey('settings-toolbar-select')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('settings-onboarding-tile')),
        findsOneWidget,
      );

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('settings-about-tile')),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);

      // 320dp phone still fits the compact grid without overflow.
      tester.view.physicalSize = const Size(320, 700);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getSize(ask).width, closeTo(130, 1.5));
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('settings-about-tile')),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 2));
    },
  );

  testWidgets('page navigator and page picker use phone-friendly controls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Phone Pagination Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.renamePage(
      controller.doc.pages.first.id,
      'A very long page name that should ellipsize on a phone',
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
    expect(tester.takeException(), isNull);

    final nav = find.byKey(const ValueKey('page-navigator'));
    expect(nav, findsOneWidget);
    final navRect = tester.getRect(nav);
    expect(navRect.left, closeTo(8, 1));
    expect(navRect.right, closeTo(352, 1));
    expect(navRect.width, closeTo(344, 1));
    expect(navRect.height, closeTo(54, 1));
    expect(navRect.top, closeTo(64, 1));
    for (final key in ['page-prev', 'page-next', 'new-page-button']) {
      final size = tester.getSize(find.byKey(ValueKey(key)));
      expect(size.width, closeTo(44, 1));
      expect(size.height, closeTo(44, 1));
    }
    final overview = find.byKey(const ValueKey('page-overview-button'));
    expect(tester.getSize(overview).width, greaterThan(150));
    expect(find.text('Page 1 / 1'), findsOneWidget);

    // With rulers enabled, the page bar sits clear of the thicker, gesture-safe
    // phone ruler strips.
    controller.setShowRulers(true);
    await tester.pumpAndSettle();
    final rulerNavRect = tester.getRect(nav);
    final rulerNavLeft = kPhoneRulerLeftThickness + 6;
    final rulerNavTop = kPhoneRulerTopThickness + 6;
    expect(rulerNavRect.left, closeTo(rulerNavLeft, 1));
    expect(rulerNavRect.top, closeTo(56 + rulerNavTop, 1));
    expect(rulerNavRect.width, closeTo(360 - rulerNavLeft - 8, 1));
    expect(rulerNavRect.left, greaterThan(kPhoneRulerLeftThickness));
    expect(rulerNavRect.top, greaterThan(56 + kPhoneRulerTopThickness));
    controller.setShowRulers(false);
    await tester.pumpAndSettle();
    expect(tester.getRect(nav).left, closeTo(8, 1));
    expect(tester.getRect(nav).top, closeTo(64, 1));

    // Create a page through the adaptive sheet.
    await tester.tap(find.byKey(const ValueKey('new-page-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('adaptive-dialog-sheet')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('new-page-name-field')),
      'Second Page',
    );
    await tester.tap(find.byKey(const ValueKey('new-page-create-button')));
    await tester.pumpAndSettle();
    expect(controller.doc.pages.length, 2);
    expect(find.text('Page 2 / 2'), findsOneWidget);

    // Pages sheet rows expose larger action buttons.
    await tester.tap(overview);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('adaptive-dialog-sheet')), findsOneWidget);
    final renameKey = ValueKey('page-rename-${controller.doc.pages.first.id}');
    expect(find.byKey(renameKey), findsOneWidget);
    expect(tester.getSize(find.byKey(renameKey)).width, closeTo(44, 1));
    final duplicateKey =
        ValueKey('page-duplicate-${controller.doc.pages.first.id}');
    expect(find.byKey(duplicateKey), findsOneWidget);
    expect(tester.getSize(find.byKey(duplicateKey)).width, closeTo(44, 1));
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('page-prev')));
    await tester.pumpAndSettle();
    expect(controller.doc.activePageIndex, 0);
    expect(find.text('Page 1 / 2'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('page-next')));
    await tester.pumpAndSettle();
    expect(controller.doc.activePageIndex, 1);
    expect(find.text('Page 2 / 2'), findsOneWidget);

    // 320dp phone fits the full-width page bar and pages sheet.
    tester.view.physicalSize = const Size(320, 700);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final smallRect = tester.getRect(nav);
    expect(smallRect.left, closeTo(8, 1));
    expect(smallRect.right, closeTo(312, 1));
    expect(smallRect.height, closeTo(54, 1));
    controller.setShowRulers(true);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final smallRulerNavRect = tester.getRect(nav);
    expect(smallRulerNavRect.left, closeTo(rulerNavLeft, 1));
    expect(smallRulerNavRect.width, closeTo(320 - rulerNavLeft - 8, 1));
    controller.setShowRulers(false);
    await tester.pumpAndSettle();
    await tester.tap(overview);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('adaptive-dialog-sheet')), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets(
    'tablet page navigator clears the top ruler when rulers are shown',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = StudioController(
        store: _MemoryProjectStore(),
        settingsStore: _MemorySettingsStore(),
      );
      addTearDown(controller.dispose);
      await controller.init();
      await controller.createCustomProject(
        name: 'Tablet Pagination Test',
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

      final nav = find.byKey(const ValueKey('page-navigator'));
      expect(tester.getRect(nav).top, closeTo(56 + 16, 1));
      controller.setShowRulers(true);
      await tester.pumpAndSettle();
      final rulerRect = tester.getRect(nav);
      expect(rulerRect.top, closeTo(56 + 28, 1));
      expect(rulerRect.top, greaterThan(56 + 22));
      expect(tester.takeException(), isNull);
      controller.setShowRulers(false);
      await tester.pumpAndSettle();
      expect(tester.getRect(nav).top, closeTo(56 + 16, 1));
      await tester.pump(const Duration(seconds: 2));
    },
  );

  testWidgets('custom project form supports cm units and DPI', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final billing = _FakeBillingService()..brushBundleUnlocked = true;
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
      billingService: billing,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(ArsiranApp(controller: controller));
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

  testWidgets('custom project can create a 300x100 cm canvas', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final billing = _FakeBillingService()..brushBundleUnlocked = true;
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

  testWidgets('custom project alerts when canvas exceeds the max size', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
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

  testWidgets('custom form orders unit first and switches quick presets', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(ArsiranApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Custom Canvas').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('custom-dpi-field')), findsNothing);
    expect(find.byKey(const ValueKey('custom-pixel-note')), findsOneWidget);
    expect(find.byKey(const ValueKey('custom-preset-2K')), findsOneWidget);
    expect(find.byKey(const ValueKey('custom-preset-4K')), findsOneWidget);
    expect(find.byKey(const ValueKey('custom-preset-8K')), findsOneWidget);
    final locked4K = find.byKey(const ValueKey('custom-preset-4K'));
    expect(
      find.descendant(
        of: locked4K,
        matching: find.byKey(const ValueKey('preset-crown-4K')),
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<Opacity>(
            find
                .descendant(of: locked4K, matching: find.byType(Opacity))
                .first,
          )
          .opacity,
      lessThan(1),
    );
    final free2K = find.byKey(const ValueKey('custom-preset-2K'));
    expect(
      find.descendant(
        of: free2K,
        matching: find.byKey(const ValueKey('preset-crown-2K')),
      ),
      findsNothing,
    );
    expect(
      tester
          .widget<Opacity>(
            find.descendant(of: free2K, matching: find.byType(Opacity)).first,
          )
          .opacity,
      1,
    );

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

    final preset2k = find.byKey(const ValueKey('custom-preset-2K'));
    await tester.ensureVisible(preset2k);
    await tester.tap(preset2k);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('custom-width-field')))
          .controller!
          .text,
      '2560',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('custom-height-field')))
          .controller!
          .text,
      '1440',
    );

    await tester.ensureVisible(
      find.byKey(const ValueKey('custom-unit-dp')),
    );
    await tester.tap(find.byKey(const ValueKey('custom-unit-dp')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('custom-dpi-field')), findsNothing);
    expect(
      find.byKey(const ValueKey('custom-preset-Tablet Landscape')),
      findsOneWidget,
    );
    expect(find.text('1280 x 800'), findsOneWidget);
    expect(find.byKey(const ValueKey('custom-paper-A4')), findsNothing);

    await tester.ensureVisible(
      find.byKey(const ValueKey('custom-unit-cm')),
    );
    await tester.tap(find.byKey(const ValueKey('custom-unit-cm')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('custom-dpi-field')))
          .controller!
          .text,
      '150',
    );
    expect(find.byKey(const ValueKey('custom-dpi-limit-hint')), findsOneWidget);
    // Dimensions are chosen before DPI, so the DPI field sits below width/height.
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('custom-width-field'))).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('custom-dpi-field'))).dy,
      ),
    );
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
          .widget<TextField>(find.byKey(const ValueKey('custom-width-field')))
          .controller!
          .text,
      '21',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('custom-height-field')))
          .controller!
          .text,
      '29.7',
    );

    await tester.ensureVisible(find.byKey(const ValueKey('custom-unit-mm')));
    await tester.tap(find.byKey(const ValueKey('custom-unit-mm')));
    await tester.pumpAndSettle();
    expect(find.text('210 x 297 mm'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('custom-unit-inch')));
    await tester.tap(find.byKey(const ValueKey('custom-unit-inch')));
    await tester.pumpAndSettle();
    expect(find.text('8.27 x 11.69 in'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('custom-unit-cm')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Create Custom Project'));
    await tester.tap(find.text('Create Custom Project'));
    await tester.pumpAndSettle();

    expect(controller.doc.artboard.unit, LengthUnit.cm);
    expect(controller.doc.artboard.dpi, kFreeDefaultDpi);
    expect(controller.doc.artboard.width, closeTo(1240, 1));
    expect(controller.doc.artboard.height, closeTo(1754, 1));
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

    final updated = controller.doc.objects.whereType<TextObject>().firstWhere(
      (o) => o.id == 'stroke-text',
    );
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

  testWidgets('holding a layer row shows a pulse and arms drag', (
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

  testWidgets('layers view supports touch drag to another layer and masking', (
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
    await maskGesture.moveTo(
      Offset.lerp(tester.getCenter(childGrip), maskCenter, 0.5)!,
    );
    await tester.pump(const Duration(milliseconds: 40));
    await maskGesture.moveTo(maskCenter);
    await tester.pump(const Duration(milliseconds: 40));
    await maskGesture.up();
    await tester.pumpAndSettle();
    expect(
      controller.doc.objects
          .firstWhere((o) => o.id == 'mask-child')
          .clipParentId,
      'mask-rect',
    );

    // Release the masked child from its row in the layers view.
    final releaseButton = find.byKey(const ValueKey('release-mask-mask-child'));
    await tester.ensureVisible(releaseButton);
    await tester.pumpAndSettle();
    await tester.tap(releaseButton);
    await tester.pumpAndSettle();
    expect(
      controller.doc.objects
          .firstWhere((o) => o.id == 'mask-child')
          .clipParentId,
      isNull,
    );

    // Selecting the mask itself can release everything clipped inside it.
    controller.clipObjectToTarget('mask-child', 'mask-rect');
    controller.selectObjects(['mask-rect']);
    expect(controller.canReleaseSelectedClips, isTrue);
    controller.releaseSelectedClips();
    await tester.pumpAndSettle();
    expect(
      controller.doc.objects
          .firstWhere((o) => o.id == 'mask-child')
          .clipParentId,
      isNull,
    );
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  test('reorderObjectWithinLayer reorders siblings only', () async {
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Reorder Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final layerId = controller.activeLayerId;
    VectorObject rect(String id, {String? groupParentId}) => RectObject(
      id: id,
      name: id,
      layerId: layerId,
      visible: true,
      locked: false,
      groupParentId: groupParentId,
      style: const ObjectStyle(strokeEnabled: false),
      x: 10,
      y: 10,
      width: 40,
      height: 40,
    );
    controller.addObject(rect('a'), select: false);
    controller.addObject(rect('b'), select: false);
    controller.addObject(rect('c'), select: false);
    expect(controller.doc.objects.map((o) => o.id), ['a', 'b', 'c']);

    expect(
      controller.reorderObjectWithinLayer('a', 'b', above: true),
      isTrue,
    );
    expect(controller.doc.objects.map((o) => o.id), ['b', 'a', 'c']);
    expect(
      controller.reorderObjectWithinLayer('a', 'b', above: false),
      isTrue,
    );
    expect(controller.doc.objects.map((o) => o.id), ['a', 'b', 'c']);

    // Group children can reorder among siblings, but not relative to a
    // top-level object or an object in another layer.
    controller.addObject(
      GroupObject(
        id: 'g',
        name: 'Group',
        layerId: layerId,
        visible: true,
        locked: false,
        style: const ObjectStyle(fillEnabled: false, strokeEnabled: false),
      ),
      select: false,
    );
    controller.addObject(rect('c1', groupParentId: 'g'), select: false);
    controller.addObject(rect('c2', groupParentId: 'g'), select: false);
    expect(
      controller.reorderObjectWithinLayer('c1', 'c2', above: true),
      isTrue,
    );
    final ids = controller.doc.objects.map((o) => o.id).toList();
    expect(ids.indexOf('c1'), greaterThan(ids.indexOf('c2')));
    expect(
      controller.reorderObjectWithinLayer('a', 'c1', above: true),
      isFalse,
    );
    controller.addLayer();
    final layer2 = controller.activeLayerId;
    controller.addObject(
      RectObject(
        id: 'other-layer',
        name: 'Other Layer',
        layerId: layer2,
        visible: true,
        locked: false,
        style: const ObjectStyle(strokeEnabled: false),
        x: 10,
        y: 10,
        width: 40,
        height: 40,
      ),
      select: false,
    );
    expect(
      controller.reorderObjectWithinLayer('a', 'other-layer', above: true),
      isFalse,
    );
  });

  testWidgets('layers view reorders siblings by dragging to row edges', (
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
      name: 'Layer Reorder Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final layerId = controller.activeLayerId;
    for (final id in ['a', 'b', 'c']) {
      controller.addObject(
        RectObject(
          id: id,
          name: 'Layer $id',
          layerId: layerId,
          visible: true,
          locked: false,
          style: const ObjectStyle(),
          x: 40,
          y: 40,
          width: 80,
          height: 80,
        ),
        select: false,
      );
    }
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

    final gripA = find.byKey(const ValueKey('layer-drag-grip-a'));
    await tester.ensureVisible(gripA);
    await tester.pumpAndSettle();
    final rowB = find.byKey(const ValueKey('layer-row-b'));
    await tester.ensureVisible(rowB);
    await tester.pumpAndSettle();
    final rowBRect = tester.getRect(rowB);
    final gripCenter = tester.getCenter(gripA);
    final dropPoint = Offset(
      rowBRect.center.dx,
      rowBRect.top + rowBRect.height * 0.12,
    );
    final gesture = await tester.startGesture(gripCenter);
    await tester.pump(const Duration(milliseconds: 60));
    await gesture.moveTo(Offset.lerp(gripCenter, dropPoint, 0.5)!);
    await tester.pump(const Duration(milliseconds: 40));
    await gesture.moveTo(dropPoint);
    await tester.pump(const Duration(milliseconds: 40));
    expect(
      find.byKey(const ValueKey('layer-reorder-indicator-above-b')),
      findsOneWidget,
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(
      controller.doc.objects.map((o) => o.id),
      ['b', 'a', 'c'],
    );
    final rowARect = tester.getRect(find.byKey(const ValueKey('layer-row-a')));
    final rowBRectAfter = tester.getRect(
      find.byKey(const ValueKey('layer-row-b')),
    );
    final rowCRect = tester.getRect(find.byKey(const ValueKey('layer-row-c')));
    expect(rowARect.top, lessThan(rowBRectAfter.top));
    expect(rowCRect.top, lessThan(rowARect.top));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('fill transparency readout updates live while dragging', (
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
      name: 'Transparency Live Test',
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
    final panel = find.byKey(const ValueKey('fill-floating-panel'));
    expect(panel, findsOneWidget);
    final initialOpacity = controller.activeStyle.fillOpacity;
    final initialLabel = '${((1 - initialOpacity) * 100).round()}%';
    expect(
      find.descendant(of: panel, matching: find.text(initialLabel)),
      findsOneWidget,
    );

    final slider = find.byKey(const ValueKey('fill-panel-transparency'));
    final rect = tester.getRect(slider);
    final gesture = await tester.startGesture(
      Offset(rect.left + rect.width * 0.4, rect.center.dy),
    );
    await tester.pump();
    expect(
      find.descendant(of: panel, matching: find.text(initialLabel)),
      findsNothing,
    );
    final firstOpacity = controller.activeStyle.fillOpacity;
    expect(firstOpacity, lessThan(1));
    expect(
      find.descendant(
        of: panel,
        matching: find.text('${((1 - firstOpacity) * 100).round()}%'),
      ),
      findsOneWidget,
    );

    await gesture.moveBy(Offset(rect.width * 0.2, 0));
    await tester.pump();
    final movedOpacity = controller.activeStyle.fillOpacity;
    expect(movedOpacity, isNot(closeTo(firstOpacity, 0.001)));
    expect(
      find.descendant(
        of: panel,
        matching: find.text('${((1 - movedOpacity) * 100).round()}%'),
      ),
      findsOneWidget,
    );

    await gesture.up();
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: panel,
        matching: find.text('${((1 - movedOpacity) * 100).round()}%'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('BatchedSlider reports preview values and batches once', (
    tester,
  ) async {
    var starts = 0;
    var ends = 0;
    final previews = <double?>[];
    final changed = <double>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SliderBatchScope(
            onStart: () => starts++,
            onEnd: () => ends++,
            child: BatchedSlider(
              value: 0.1,
              min: 0,
              max: 1,
              onChanged: changed.add,
              onDragValueChanged: previews.add,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final rect = tester.getRect(find.byType(Slider));
    final gesture = await tester.startGesture(
      Offset(rect.left + rect.width * 0.5, rect.center.dy),
    );
    await tester.pump();
    expect(starts, 1);
    expect(previews, isNotEmpty);
    expect(previews.last, isNotNull);
    await gesture.moveBy(const Offset(40, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(ends, 1);
    expect(previews.last, isNull);
    expect(changed, isNotEmpty);
  });

  testWidgets('button element inserts and edits label and shape in inspector', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Button Element Test',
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

    final insertButton = find.byTooltip('Insert Button');
    await tester.ensureVisible(insertButton);
    await tester.pumpAndSettle();
    await tester.tap(insertButton);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'after insert');
    expect(controller.selectedObject, isA<ButtonObject>());
    expect(controller.doc.objects.whereType<ButtonObject>().length, 1);
    expect(find.text('Button Element'), findsOneWidget);
    expect(find.text('Button Shape'), findsOneWidget);
    expect(find.text('Padding'), findsOneWidget);
    expect(find.text('Corner Radius'), findsOneWidget);
    expect(find.text('Text Alignment'), findsOneWidget);

    final labelField = find.byKey(const ValueKey('button-label-field'));
    expect(labelField, findsOneWidget);
    await tester.enterText(labelField, 'Get Started');
    await tester.pump();
    expect(tester.takeException(), isNull, reason: 'after label edit');
    final edited = controller.selectedObject as ButtonObject;
    expect(edited.content, 'Get Started');
    expect(edited.textAlign, TextAlignType.center);
    expect(edited.cornerRadius, 12);
    expect(edited.padding, 20);

    // Increasing the padding grows the button on all sides so the bottom and
    // right padding adjust together with the top and left.
    final paddingSlider = find.byKey(const ValueKey('button-padding-slider'));
    await tester.ensureVisible(paddingSlider);
    await tester.pumpAndSettle();
    final beforePadding = controller.selectedObject as ButtonObject;
    final sliderRect = tester.getRect(paddingSlider);
    final paddingGesture = await tester.startGesture(
      Offset(sliderRect.left + sliderRect.width * 0.25, sliderRect.center.dy),
    );
    await tester.pump();
    await paddingGesture.moveBy(Offset(sliderRect.width * 0.15, 0));
    await tester.pump();
    await paddingGesture.up();
    await tester.pumpAndSettle();
    final afterPadding = controller.selectedObject as ButtonObject;
    expect(afterPadding.padding, greaterThan(beforePadding.padding));
    final padDelta = afterPadding.padding - beforePadding.padding;
    expect(afterPadding.width, closeTo(beforePadding.width + padDelta * 2, 1));
    expect(
      afterPadding.height,
      greaterThanOrEqualTo(beforePadding.height + padDelta * 2 - 1),
    );
    expect(afterPadding.x, beforePadding.x);
    expect(afterPadding.y, beforePadding.y);
    controller.undo();
    await tester.pumpAndSettle();
    final undonePadding = controller.selectedObject as ButtonObject;
    expect(undonePadding.padding, closeTo(beforePadding.padding, 0.001));
    expect(undonePadding.width, closeTo(beforePadding.width, 0.001));
    expect(undonePadding.height, closeTo(beforePadding.height, 0.001));

    await tester.ensureVisible(find.text('Padding'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('framed text padding slider resizes frame on all sides', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Framed Padding Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final frame = createTextObject(
      id: 'frame-padding-text',
      layerId: controller.activeLayerId,
      textMode: TextMode.frame,
      x: 100,
      y: 80,
      width: 280,
      height: 120,
      content: 'Framed Text',
      fillColor: '#111827',
      fillOpacity: 1,
      opacity: 1,
      blendMode: BlendModeType.normal,
    );
    controller.addObject(frame);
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
    final paddingSlider = find.byKey(
      const ValueKey('text-frame-padding-slider'),
    );
    expect(paddingSlider, findsOneWidget);
    await tester.ensureVisible(paddingSlider);
    await tester.pumpAndSettle();
    final before = controller.selectedObject as TextObject;
    final rect = tester.getRect(paddingSlider);
    final gesture = await tester.startGesture(
      Offset(rect.left + rect.width * 0.4, rect.center.dy),
    );
    await tester.pump();
    await gesture.moveBy(Offset(rect.width * 0.15, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    final after = controller.selectedObject as TextObject;
    expect(after.padding, greaterThan(before.padding));
    final padDelta = after.padding - before.padding;
    expect(after.width, closeTo(before.width + padDelta * 2, 1));
    expect(
      after.height,
      greaterThanOrEqualTo(before.height + padDelta * 2 - 1),
    );
    expect(after.x, before.x);
    expect(after.y, before.y);
    expect(tester.takeException(), isNull);
    controller.undo();
    await tester.pumpAndSettle();
    final undone = controller.selectedObject as TextObject;
    expect(undone.padding, closeTo(before.padding, 0.001));
    expect(undone.width, closeTo(before.width, 0.001));
    expect(undone.height, closeTo(before.height, 0.001));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets(
    'connector arrow inserts, edits route tip and direction, and drags endpoints',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = StudioController(store: _MemoryProjectStore());
      addTearDown(controller.dispose);
      await controller.init();
      await controller.createCustomProject(
        name: 'Connector Arrow Test',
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

      final insertConnector = find.byTooltip('Insert Connector Arrow');
      await tester.ensureVisible(insertConnector);
      await tester.pumpAndSettle();
      await tester.tap(insertConnector);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'after connector insert');
      expect(controller.selectedObject, isA<ConnectorObject>());
      final inserted = controller.selectedObject as ConnectorObject;
      expect(inserted.route, ConnectorRoute.straight);
      expect(inserted.direction, ConnectorDirection.end);
      expect(inserted.tip, ConnectorTip.arrow);
      expect(find.text('Connector Arrow'), findsWidgets);
      expect(find.text('Route'), findsOneWidget);
      expect(find.text('Direction'), findsOneWidget);
      expect(find.text('Tip Style'), findsOneWidget);

      await tester.ensureVisible(find.text('Elbow'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elbow'));
      await tester.pumpAndSettle();
      expect(
        (controller.selectedObject as ConnectorObject).route,
        ConnectorRoute.elbow,
      );

      await tester.ensureVisible(find.text('Curved'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Straight'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Curved'));
      await tester.pumpAndSettle();
      expect(
        (controller.selectedObject as ConnectorObject).route,
        ConnectorRoute.curved,
      );

      await tester.ensureVisible(find.text('Both'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Both'));
      await tester.pumpAndSettle();
      expect(
        (controller.selectedObject as ConnectorObject).direction,
        ConnectorDirection.both,
      );

      await tester.ensureVisible(find.text('Diamond'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Diamond'));
      await tester.pumpAndSettle();
      expect(
        (controller.selectedObject as ConnectorObject).tip,
        ConnectorTip.diamond,
      );

      expect(find.text('Tip Size'), findsOneWidget);
      expect(find.text('Corner Radius'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Drag the end endpoint on canvas.
      controller.setSnapEnabled(false);
      controller.setViewport(const ViewportState(zoom: 1, panX: 0, panY: 0));
      await tester.pump();
      final origin = tester.getTopLeft(find.byType(StudioCanvas));
      final before = controller.selectedObject as ConnectorObject;
      final start = origin + Offset(before.x2, before.y2);
      final gesture = await tester.startGesture(start);
      await gesture.moveBy(const Offset(40, 30));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      final after = controller.selectedObject as ConnectorObject;
      expect(after.x1, closeTo(before.x1, 0.001));
      expect(after.y1, closeTo(before.y1, 0.001));
      expect(after.x2, closeTo(before.x2 + 40, 2));
      expect(after.y2, closeTo(before.y2 + 30, 2));
      expect(tester.takeException(), isNull);

      // Undo restores the dragged connector in one step.
      controller.undo();
      await tester.pumpAndSettle();
      final undone = controller.selectedObject as ConnectorObject;
      expect(undone.x2, closeTo(before.x2, 0.001));
      expect(undone.y2, closeTo(before.y2, 0.001));
      await tester.pump(const Duration(seconds: 2));
    },
  );

  testWidgets('inspector measurements follow the document length unit', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudioController(
      store: _MemoryProjectStore(),
      billingService: _FakeBillingService()..brushBundleUnlocked = true,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Unit Inspector Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
      unit: LengthUnit.dp,
      dpi: 300,
      rotationUnit: RotationUnit.rad,
    );
    final text =
        createTextObject(
          id: 'unit-text',
          layerId: controller.activeLayerId,
          textMode: TextMode.frame,
          x: 80,
          y: 80,
          content: 'Hello',
          fillColor: '#111111',
          fillOpacity: 1,
          opacity: 1,
          blendMode: BlendModeType.normal,
        ).copyWith(
          padding: pxFromUnit(10, LengthUnit.dp, dpi: 300),
          frameRadius: pxFromUnit(20, LengthUnit.dp, dpi: 300),
          frameStrokeEnabled: true,
          frameStrokeWidth: pxFromUnit(2, LengthUnit.dp, dpi: 300),
          fontSize: pxFromUnit(24, LengthUnit.dp, dpi: 300),
          letterSpacing: pxFromUnit(1, LengthUnit.dp, dpi: 300),
        );
    controller.addObject(text);
    controller.selectObjects([text.id]);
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

    expect(find.text('10dp'), findsOneWidget);
    expect(find.text('20dp'), findsOneWidget);
    expect(find.text('2dp'), findsOneWidget);
    expect(find.text('24dp'), findsOneWidget);
    expect(find.text('1dp'), findsOneWidget);
    expect(find.textContaining('px'), findsNothing);
    expect(find.textContaining('°'), findsNothing);

    await tester.ensureVisible(find.text('Padding'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('inspector slider readout updates live during preview drag', (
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
      name: 'Inspector Slider Live Test',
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
    final label = find.text('Master Opacity');
    await tester.ensureVisible(label);
    await tester.pumpAndSettle();
    final column = find
        .ancestor(of: label, matching: find.byType(Column))
        .first;
    final readout = find.descendant(
      of: column,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Text && RegExp(r'^\d+%$').hasMatch(widget.data ?? ''),
      ),
    );
    expect(readout, findsOneWidget);
    final initialReadout = tester.widget<Text>(readout).data;
    final slider = find.descendant(of: column, matching: find.byType(Slider));
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();
    final rect = tester.getRect(slider);
    final gesture = await tester.startGesture(
      Offset(rect.left + rect.width * 0.65, rect.center.dy),
    );
    await gesture.moveBy(const Offset(-80, 0));
    await tester.pump();
    final previewOpacity = controller.activeStyle.opacity;
    final previewReadout = tester.widget<Text>(readout).data;
    expect(previewOpacity, lessThan(1));
    expect(previewReadout, isNot(initialReadout));
    expect(previewReadout, '${(previewOpacity * 100).round()}%');
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets(
    'fill tool shows floating fill info panel and edits active style',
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
      final imageControls = find.byKey(
        const ValueKey('fill-panel-image-controls'),
      );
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
    },
  );

  testWidgets('gradient color stops can be dragged for every gradient fill', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Gradient Stop Drag',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    const baseStyle = ObjectStyle(
      fillEnabled: true,
      fillType: FillType.linear,
      fillColor: '#EF4444',
      fillOpacity: 1,
      opacity: 1,
      blendMode: BlendModeType.normal,
    );
    const resetGradient = GradientConfig(
      angle: 45,
      cx: 0.5,
      cy: 0.5,
      r: 0.65,
      stops: [
        GradientStop(id: 'a', offset: 0, color: '#EF4444', opacity: 1),
        GradientStop(id: 'b', offset: 1, color: '#3B82F6', opacity: 1),
      ],
    );
    final rect = RectObject(
      id: 'gradient-stop-rect',
      name: 'Gradient Rect',
      layerId: controller.activeLayerId,
      visible: true,
      locked: false,
      style: baseStyle.copyWith(fillGradient: resetGradient),
      x: 100,
      y: 100,
      width: 240,
      height: 180,
    );
    controller.addObject(rect);
    controller.selectObjects([rect.id]);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: StudioScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    for (final type in [FillType.linear, FillType.radial, FillType.reflect]) {
      final current = controller.doc.objects.whereType<RectObject>().single;
      controller.commitObjectChange(
        current.copyWith(
          style: current.style.copyWith(
            fillType: type,
            fillGradient: resetGradient,
          ),
        ),
      );
      controller.selectObjects([rect.id]);
      await tester.pumpAndSettle();

      final handle = find.byKey(const ValueKey('gradient-stop-b'));
      final styleScrollable = find
          .descendant(
            of: find.byKey(const ValueKey('inspector-style-list')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(handle, 200, scrollable: styleScrollable);
      await tester.pumpAndSettle();
      await tester.drag(handle, const Offset(-60, 0));
      await tester.pumpAndSettle();

      final dragged = controller.doc.objects.whereType<RectObject>().single;
      final moved = dragged.style.fillGradient!.stops
          .firstWhere((s) => s.id == 'b')
          .offset;
      expect(moved, inInclusiveRange(0.45, 0.95), reason: '$type');

      controller.undo();
      await tester.pumpAndSettle();
      final reverted = controller.doc.objects.whereType<RectObject>().single;
      expect(
        reverted.style.fillGradient!.stops
            .firstWhere((s) => s.id == 'b')
            .offset,
        1.0,
      );
    }
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  test('font catalog includes bundled and downloadable families', () {
    final manager = FontManager.instance;
    final names = manager.allFonts.map((e) => e.name.toLowerCase()).toList();
    expect(manager.bundledFonts.length, studioFonts.length);
    expect(manager.allFonts.length, greaterThan(60));
    expect(names.toSet().length, names.length);

    expect(
      manager.entryForStoredFamily('"Oswald", sans-serif')?.name,
      'Oswald',
    );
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
      manager
          .filter(query: 'bungee', category: FontCategory.display)
          .map((entry) => entry.name),
      contains('Bungee Spice'),
    );
    final names = manager.allFonts
        .map((entry) => entry.name.toLowerCase())
        .toList();
    expect(names.toSet().length, names.length);
  });

  testWidgets('font catalog dialog searches Google Fonts catalog', (
    tester,
  ) async {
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
    expect(
      find.byKey(const ValueKey('font-network-disclosure')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('font-privacy-button')), findsOneWidget);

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

  testWidgets('font catalog dialog searches and selects bundled font', (
    tester,
  ) async {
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

  testWidgets('custom font can be imported, found, and is marked available', (
    tester,
  ) async {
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
      FontManager.instance.filter(query: 'studio font').map((e) => e.name),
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
    expect(formatLengthInUnit(16, LengthUnit.px), '16px');
    expect(
      formatLengthInUnit(
        pxFromUnit(10, LengthUnit.dp, dpi: 300),
        LengthUnit.dp,
        dpi: 300,
      ),
      '10dp',
    );
    expect(
      formatLengthInUnit(
        pxFromUnit(2.54, LengthUnit.cm, dpi: 300),
        LengthUnit.cm,
        dpi: 300,
      ),
      '2.54cm',
    );
    expect(formatAngleInUnit(180, RotationUnit.rad), '3.1416rad');
    expect(formatAngleInUnit(45, RotationUnit.deg), '45°');
    expect(angleFromDegrees(180, RotationUnit.rad), closeTo(math.pi, 0.0001));
    expect(
      degreesFromAngle(math.pi / 2, RotationUnit.rad),
      closeTo(90, 0.0001),
    );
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
    expect(
      Artboard.fromJson(artboard.copyWith(unit: LengthUnit.dp).toJson()).unit,
      LengthUnit.dp,
    );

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

  testWidgets('export dialog supports PDF/JPG and DPI selection', (
    tester,
  ) async {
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
      attributions: const [
        AssetAttribution(
          id: 'attr-export',
          creditLine: 'Green Hills by Alice · CC BY 4.0',
          title: 'Green Hills',
          creator: 'Alice',
          license: 'CC BY 4.0',
          kind: 'image',
        ),
      ],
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
    expect(find.byKey(const ValueKey('export-attributions')), findsOneWidget);
    expect(find.text('Green Hills by Alice · CC BY 4.0'), findsOneWidget);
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
    expect(find.textContaining('1200 × 800 px'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('export-confirm')));
    await tester.pumpAndSettle();
    expect(request, isNotNull);
    expect(request!.format, ExportFormat.jpg);
    expect(request!.dpi, 600);
    expect(request!.action, ExportAction.save);

    await tester.tap(find.text('Open Export'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('export-destination-share')));
    await tester.pump();
    expect(find.text('Share PNG'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('export-confirm')));
    await tester.pumpAndSettle();
    expect(request!.action, ExportAction.share);
    expect(request!.format, ExportFormat.png);
    expect(tester.takeException(), isNull);
  });

  testWidgets('export dialog offers free selection-only cropped export', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Sticker Sheet',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final layerId = controller.doc.layers.first.id;
    controller.addObject(
      RectObject(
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
                key: const ValueKey('open-selection-export'),
                onPressed: () async {
                  request = await showExportDialog(
                    context,
                    doc: controller.doc,
                    controller: controller,
                  );
                },
                child: const Text('Open Selection Export'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open-selection-export')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('export-selection-scope')), findsOneWidget);
    expect(
      find.text('1 object · 80 × 50 px · transparent background'),
      findsOneWidget,
    );
    // Selection-only export does not apply to project JSON; switching to
    // selection mode falls back to PNG and disables the JSON card.
    await tester.tap(find.byKey(const ValueKey('export-format-json')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('export-selection-only')));
    await tester.pump();
    expect(find.textContaining('Selection ·'), findsWidgets);
    expect(
      find.textContaining('80 × 50 px'),
      findsWidgets,
    );
    final jsonCard = tester.widget<InkWell>(
      find.byKey(const ValueKey('export-format-json')),
    );
    expect(jsonCard.onTap, isNull);
    await tester.tap(find.byKey(const ValueKey('export-confirm')));
    await tester.pumpAndSettle();
    expect(request, isNotNull);
    expect(request!.format, ExportFormat.png);
    expect(request!.selectionOnly, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('liquid glass surfaces blur the aurora backdrop', (tester) async {
    addTearDown(() {
      ArsiranPalette.setThemePreference(AppThemePreference.system);
      ArsiranPalette.setBrightness(Brightness.dark);
      ArsiranVisualEffects.setEnabled(true);
      ArsiranVisualEffects.setBackdropSuspended(false);
    });
    ArsiranPalette.setThemePreference(AppThemePreference.liquidLight);
    ArsiranPalette.setBrightness(Brightness.light);
    Widget buildTree() => MaterialApp(
      theme: ThemeData(brightness: Brightness.light),
      home: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(child: LiquidGlassBackground(dark: false)),
            Center(
              child: GlassSurface(
                width: 240,
                padding: const EdgeInsets.all(24),
                child: const Text('Frosted Glass'),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpWidget(buildTree());
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(find.text('Frosted Glass'), findsOneWidget);
    expect(tester.takeException(), isNull);

    ArsiranVisualEffects.setEnabled(false);
    await tester.pumpWidget(buildTree());
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.text('Frosted Glass'), findsOneWidget);
    expect(tester.takeException(), isNull);

    ArsiranVisualEffects.setEnabled(true);
    await tester.pumpWidget(buildTree());
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsOneWidget);

    // During active canvas gestures the backdrop blur is suspended so
    // Liquid Glass stays responsive, then restored when the pointer lifts.
    ArsiranVisualEffects.setBackdropSuspended(true);
    await tester.pump();
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.text('Frosted Glass'), findsOneWidget);
    ArsiranVisualEffects.setBackdropSuspended(false);
    await tester.pump();
    expect(find.byType(BackdropFilter), findsOneWidget);
  });

  testWidgets('export dialog stays readable in liquid glass themes', (
    tester,
  ) async {
    addTearDown(() {
      ArsiranPalette.setThemePreference(AppThemePreference.system);
      ArsiranPalette.setBrightness(Brightness.dark);
    });
    for (final preference in [
      AppThemePreference.liquidDark,
      AppThemePreference.liquidLight,
    ]) {
      final dark = preference == AppThemePreference.liquidDark;
      ArsiranPalette.setThemePreference(preference);
      ArsiranPalette.setBrightness(dark ? Brightness.dark : Brightness.light);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            brightness: dark ? Brightness.dark : Brightness.light,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => showExportDialog(
                    context,
                    doc: createBlankDocument(600, 400),
                  ),
                  child: const Text('Open Liquid Export'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Liquid Export'));
      await tester.pumpAndSettle();

      final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
      final surface = dialog.backgroundColor!;
      expect(surface.toARGB32(), ArsiranPalette.dialogSurface.toARGB32());
      expect((surface.toARGB32() >> 24) & 0xFF, greaterThanOrEqualTo(0xF0));

      final confirm = tester.widget<FilledButton>(
        find.byKey(const ValueKey('export-confirm')),
      );
      final confirmStyle = confirm.style!;
      expect(
        confirmStyle.backgroundColor?.resolve(<WidgetState>{}),
        ArsiranPalette.accent,
      );
      expect(
        confirmStyle.foregroundColor?.resolve(<WidgetState>{}),
        ArsiranPalette.onAccent,
      );
      if (dark) {
        // Bright cyan accent needs a dark label rather than white.
        expect(ArsiranPalette.onAccent, const Color(0xFF061425));
      } else {
        expect(ArsiranPalette.onAccent, const Color(0xFFFFFFFF));
      }

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    }
  });

  test(
    'controller routes export action to save or share file service',
    () async {
      final files = _FakeExportFileService();
      final controller = StudioController(
        store: _MemoryProjectStore(),
        fileService: files,
      );
      addTearDown(controller.dispose);
      await controller.init();

      await controller.exportArtwork(
        ExportFormat.png,
        dpi: 600,
        action: ExportAction.save,
      );
      // The free tier ignores DPI for px/dp; output pixels are capped at 2K.
      expect(files.saved, [(ExportFormat.png, 600.0)]);
      expect(files.shared, isEmpty);

      await controller.exportArtwork(
        ExportFormat.svg,
        dpi: 96,
        action: ExportAction.share,
      );
      expect(files.saved.length, 1);
      expect(files.shared, [(ExportFormat.svg, 96.0)]);
    },
  );

  test('first export and batch export show celebratory toasts', () async {
    final files = _FakeExportFileService();
    final settingsStore = _MemorySettingsStore();
    final fakeBilling = _FakeBillingService()..brushBundleUnlocked = true;
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: settingsStore,
      fileService: files,
      billingService: fakeBilling,
    );
    addTearDown(controller.dispose);
    await controller.init();
    expect(controller.settings.firstExportSeen, isFalse);

    await controller.exportArtwork(ExportFormat.png);
    expect(controller.toast, 'First export saved · PNG');
    expect(controller.toastCelebrate, isTrue);
    expect(controller.settings.firstExportSeen, isTrue);
    expect(settingsStore.settings.firstExportSeen, isTrue);

    await controller.exportArtwork(ExportFormat.svg);
    expect(controller.toast, 'Saved SVG to device');
    expect(controller.toastCelebrate, isFalse);

    await controller.createPage(name: 'Page 2', width: 800, height: 600);
    await controller.exportArtwork(
      ExportFormat.png,
      options: const ExportOptions(batchAllPages: true),
    );
    expect(controller.toast, 'Batch export complete · 2 pages saved');
    expect(controller.toastCelebrate, isTrue);

    await controller.shareArtwork(
      ExportFormat.pdf,
      options: const ExportOptions(batchAllPages: true),
    );
    expect(controller.toast, 'Batch export complete · 2 pages shared');
    expect(controller.toastCelebrate, isTrue);
  });

  test(
    'Google Drive open/insert free, single export free, batch export gated',
    () async {
      final drive = _FakeGoogleDriveService();
      final files = _FakeExportFileService();
      final projectDoc = createSampleDocument().copyWith(name: 'Drive Project');
      final jsonFile = const GoogleDriveFile(
        id: 'drive-json',
        name: 'drive-project.arsiran.json',
        mimeType: 'application/json',
      );
      drive.contents['drive-json'] = Uint8List.fromList(
        utf8.encode(jsonEncode(projectDoc.toJson())),
      );
      const svg =
          '<svg xmlns="http://www.w3.org/2000/svg" width="120" '
          'height="120"><rect x="10" y="10" width="100" height="100" '
          'fill="#4F7DF3"/></svg>';
      final svgFile = const GoogleDriveFile(
        id: 'drive-svg',
        name: 'Drive Vector.svg',
        mimeType: 'image/svg+xml',
      );
      drive.contents['drive-svg'] = Uint8List.fromList(utf8.encode(svg));

      final controller = StudioController(
        store: _MemoryProjectStore(),
        settingsStore: _MemorySettingsStore(),
        fileService: files,
        googleDriveService: drive,
      );
      addTearDown(controller.dispose);
      await controller.init();

      expect(await controller.openFromGoogleDriveFile(jsonFile), isTrue);
      expect(controller.doc.name, 'Drive Project');
      expect(controller.hasActiveCanvas, isTrue);

      expect(await controller.openFromGoogleDriveFile(svgFile), isTrue);
      expect(controller.doc.name, 'Drive Vector');
      expect(controller.doc.objects, isNotEmpty);

      await controller.createCustomProject(
        name: 'Drive Insert',
        width: 800,
        height: 600,
        backgroundColor: '#FFFFFF',
        transparentBackground: false,
      );
      final beforeInsert = controller.doc.objects.length;
      expect(await controller.insertImagesFromGoogleDrive(svgFile), isTrue);
      expect(controller.doc.objects.length, greaterThan(beforeInsert));

      expect(
        await controller.exportArtworkToGoogleDrive(ExportFormat.svg),
        isTrue,
      );
      expect(drive.uploads, hasLength(1));
      expect(drive.uploads.single.$1, endsWith('.svg'));
      expect(drive.uploads.single.$3, 'image/svg+xml');
      expect(controller.settings.firstExportSeen, isTrue);
      expect(controller.toast, 'First export saved · SVG to Google Drive');
      expect(controller.toastCelebrate, isTrue);

      // Free tier cannot batch-export to Drive; the Pro gate blocks the upload.
      expect(
        await controller.exportArtworkToGoogleDrive(
          ExportFormat.svg,
          options: const ExportOptions(batchAllPages: true),
        ),
        isFalse,
      );
      expect(drive.uploads, hasLength(1));

      expect(await controller.unlinkGoogleDriveAccount(), isTrue);
      expect(drive.signOutCalls, 1);
      expect(controller.toast, 'Google Drive account unlinked');
      expect(await controller.googleDriveAccount(), isNull);
    },
  );

  test('Pro batch export uploads one archive to Google Drive', () async {
    final drive = _FakeGoogleDriveService();
    final fakeBilling = _FakeBillingService()..brushBundleUnlocked = true;
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
      fileService: _FakeExportFileService(),
      billingService: fakeBilling,
      googleDriveService: drive,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createPage(name: 'Page 2', width: 800, height: 600);
    expect(
      await controller.exportArtworkToGoogleDrive(
        ExportFormat.svg,
        options: const ExportOptions(batchAllPages: true),
      ),
      isTrue,
    );
    expect(drive.uploads, hasLength(1));
    expect(drive.uploads.single.$1, endsWith('.zip'));
    expect(drive.uploads.single.$3, 'application/zip');
    expect(
      controller.toast,
      'Batch export complete · 2 pages saved to Google Drive',
    );
    expect(controller.toastCelebrate, isTrue);
  });

  testWidgets('Google Drive picker browses folders and selects a file', (
    tester,
  ) async {
    final drive = _FakeGoogleDriveService()
      ..files = const [
        GoogleDriveFile(
          id: 'folder-1',
          name: 'Artwork',
          mimeType: 'application/vnd.google-apps.folder',
        ),
        GoogleDriveFile(
          id: 'file-1',
          name: 'Poster.arsiran.json',
          mimeType: 'application/json',
        ),
      ];
    GoogleDriveFile? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  picked = await showGoogleDriveFilePicker(
                    context,
                    service: drive,
                    title: 'Open from Google Drive',
                    extensions: GoogleDriveConfig.openExtensions,
                  );
                },
                child: const Text('Drive'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Drive'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('google-drive-picker')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('google-drive-item-folder-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('google-drive-item-file-1')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('google-drive-unlink')));
    await tester.pumpAndSettle();
    expect(drive.signOutCalls, 1);
    expect(drive.listRequests.length, 2);
    expect(
      find.byKey(const ValueKey('google-drive-item-folder-1')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('google-drive-item-folder-1')));
    await tester.pumpAndSettle();
    expect(drive.listRequests.first.$1, 'root');
    expect(drive.listRequests.last.$1, 'folder-1');

    await tester.tap(find.byKey(const ValueKey('google-drive-item-file-1')));
    await tester.pumpAndSettle();
    expect(picked?.id, 'file-1');
    expect(find.byKey(const ValueKey('google-drive-picker')), findsNothing);
  });

  testWidgets('Insert Image lets user choose local device or Google Drive', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final drive = _FakeGoogleDriveService();
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
      fileService: _FakeImportFileService([]),
      googleDriveService: drive,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Insert Source Test',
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
    expect(find.byTooltip('Insert from Google Drive'), findsNothing);
    final insertButton = find.byTooltip('Insert Image');
    await tester.ensureVisible(insertButton);
    await tester.pumpAndSettle();
    await tester.tap(insertButton);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('insert-image-source-dialog')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('insert-image-source-local')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('insert-image-source-google-drive')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey('insert-image-source-google-drive')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('google-drive-picker')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('google-drive-close')));
    await tester.pumpAndSettle();

    await tester.tap(insertButton);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('insert-image-source-local')));
    await tester.pumpAndSettle();
    expect(
      controller.toast,
      'Please select a valid image, SVG, PDF, AI, EPS, or PSD file',
    );
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('welcome shows Google Drive open action when available', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final drive = _FakeGoogleDriveService();
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
      googleDriveService: drive,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(ArsiranApp(controller: controller));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('welcome-drive-button')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('welcome-drive-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('google-drive-picker')), findsOneWidget);
    expect(find.text('No supported files found here.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('google-drive-close')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('welcome-settings-button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('settings-google-drive-linked')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('settings-google-drive-linked')),
      findsOneWidget,
    );
    expect(find.text('Arsiran Tester'), findsOneWidget);
    expect(find.textContaining('designer@example.com'), findsOneWidget);
    final unlinkDrive = find.byKey(
      const ValueKey('settings-google-drive-unlink'),
    );
    await tester.ensureVisible(unlinkDrive);
    await tester.pumpAndSettle();
    expect(find.text('Unlink Google Drive Account'), findsOneWidget);
    await tester.tap(unlinkDrive);
    await tester.pumpAndSettle();
    expect(drive.signOutCalls, 1);
    expect(
      find.byKey(const ValueKey('settings-google-drive-unlinked')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('settings-google-drive-feedback')),
      findsOneWidget,
    );
    expect(find.text('Google Drive account unlinked'), findsWidgets);
    expect(
      find.byKey(const ValueKey('settings-google-drive-unlink')),
      findsNothing,
    );
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('export dialog offers Save to Drive when Drive is available', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
      googleDriveService: _FakeGoogleDriveService(),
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
    await tester.tap(find.text('Open Export'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('export-destination-drive')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('export-destination-drive')));
    await tester.pump();
    expect(find.text('Save to Drive'), findsNWidgets(2));
    await tester.tap(find.byKey(const ValueKey('export-confirm')));
    await tester.pumpAndSettle();
    expect(request?.action, ExportAction.drive);
    expect(tester.takeException(), isNull);
  });

  test(
    'free print sends current page PDF at 300 DPI; batch print is Pro only',
    () async {
      final printer = _FakePrintService();
      final files = _FakeExportFileService();
      final controller = StudioController(
        store: _MemoryProjectStore(),
        settingsStore: _MemorySettingsStore(),
        fileService: files,
        printService: printer,
      );
      addTearDown(controller.dispose);
      await controller.init();
      await controller.createCustomProject(
        name: 'Print Test',
        width: 1240,
        height: 1754,
        backgroundColor: '#FFFFFF',
        transparentBackground: false,
        unit: LengthUnit.cm,
      );

      expect(await controller.printArtwork(dpi: 600), isTrue);
      expect(files.builtPayloads, [(ExportFormat.pdf, 300.0)]);
      expect(printer.calls, hasLength(1));
      expect(printer.calls.single.$1, endsWith('.pdf'));
      expect(printer.calls.single.$3, isNotEmpty);
      expect(controller.toast, 'Sent page to print');

      // Export action routing goes through the same print path.
      await controller.exportArtwork(
        ExportFormat.png,
        action: ExportAction.print,
      );
      expect(printer.calls, hasLength(2));

      printer.nextStatus = PrintStatus.cancelled;
      expect(await controller.printArtwork(), isFalse);

      // Free tier cannot batch-print all pages.
      printer.nextStatus = PrintStatus.printed;
      expect(
        await controller.printArtwork(
          options: const ExportOptions(batchAllPages: true),
        ),
        isFalse,
      );
      expect(printer.calls, hasLength(3));
    },
  );

  test('Pro batch print-ready sends all pages as one PDF', () async {
    final printer = _FakePrintService();
    final fakeBilling = _FakeBillingService()..brushBundleUnlocked = true;
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
      fileService: _FakeExportFileService(),
      billingService: fakeBilling,
      printService: printer,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createPage(name: 'Page 2', width: 800, height: 600);
    expect(
      await controller.printArtwork(
        options: const ExportOptions(
          batchAllPages: true,
          printReadyPdf: true,
          pdfBleedMm: 3,
        ),
      ),
      isTrue,
    );
    expect(printer.calls, hasLength(1));
    expect(printer.calls.single.$1, endsWith('.pdf'));
    expect(latin1.decode(printer.calls.single.$3.take(4).toList()), '%PDF');
    expect(controller.toast, 'Sent print-ready 2 pages to print');
  });

  testWidgets('export dialog offers Print when printing is available', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
      printService: _FakePrintService(),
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
    await tester.tap(find.text('Open Export'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('export-destination-print')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('export-destination-print')));
    await tester.pump();
    expect(find.text('Print PDF'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('export-confirm')));
    await tester.pumpAndSettle();
    expect(request?.action, ExportAction.print);
    expect(request?.format, ExportFormat.png);
    expect(request?.options.printReadyPdf, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('celebration toast shows the fox mascot and then dismisses', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
      fileService: _FakeExportFileService(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(ArsiranApp(controller: controller));
    await tester.pumpAndSettle();

    await controller.exportArtwork(ExportFormat.png);
    await tester.pump();
    expect(find.byKey(const ValueKey('app-toast-banner')), findsOneWidget);
    expect(find.text('First export saved · PNG'), findsOneWidget);
    final mascotFinder = find.byKey(const ValueKey('toast-mascot'));
    expect(mascotFinder, findsOneWidget);
    final mascot = tester.widget<Image>(mascotFinder);
    expect(
      (mascot.image as AssetImage).assetName,
      'assets/branding/onboarding_fox_celebrate.png',
    );

    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.byKey(const ValueKey('app-toast-banner')), findsNothing);
    expect(controller.toast, isNull);
    expect(controller.toastCelebrate, isFalse);
  });

  testWidgets('PNG, JPG, and PDF export renderers honor DPI and formats', (
    tester,
  ) async {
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

  testWidgets('text objects render with gradient fill and stroke', (
    tester,
  ) async {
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

  testWidgets('multi-selection floating menus delete all selected objects', (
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
      name: 'Multi Delete',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    void addRects() {
      final layerId = controller.activeLayerId;
      for (final id in ['r1', 'r2']) {
        controller.addObject(
          RectObject(
            id: id,
            name: id,
            layerId: layerId,
            visible: true,
            locked: false,
            style: const ObjectStyle(fillColor: '#4F7DF3'),
            x: id == 'r1' ? 60 : 220,
            y: 80,
            width: 120,
            height: 90,
          ),
        );
      }
    }

    addRects();
    controller.selectObjects(['r1', 'r2']);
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

    final contextDelete = find.byKey(
      const ValueKey('multi-select-context-delete'),
    );
    expect(contextDelete, findsOneWidget);
    await tester.tap(contextDelete);
    await tester.pumpAndSettle();
    expect(controller.doc.objects, isEmpty);

    addRects();
    controller.selectObjects(['r1', 'r2']);
    controller.toggleMultiSelect();
    await tester.pumpAndSettle();
    final multiDelete = find.byKey(const ValueKey('multi-select-delete'));
    expect(multiDelete, findsOneWidget);
    await tester.tap(multiDelete);
    await tester.pumpAndSettle();
    expect(controller.doc.objects, isEmpty);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('insert tools show keep ratio toggle before drawing', (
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
      name: 'Insert Ratio',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.setTool(ToolId.rect);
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

    expect(find.byKey(const ValueKey('keep-ratio-on')), findsOneWidget);
    expect(find.byKey(const ValueKey('keep-ratio-free')), findsOneWidget);
    expect(controller.keepAspectRatio, isFalse);

    await tester.tap(find.byKey(const ValueKey('keep-ratio-on')));
    await tester.pumpAndSettle();
    expect(controller.keepAspectRatio, isTrue);

    final canvasRect = tester.getRect(find.byType(StudioCanvas));
    Future<void> dragShape(Offset delta) async {
      final start = canvasRect.center - const Offset(60, 50);
      final gesture = await tester.startGesture(start);
      await tester.pump(const Duration(milliseconds: 20));
      await gesture.moveBy(delta);
      await tester.pump(const Duration(milliseconds: 20));
      await gesture.up();
      await tester.pumpAndSettle();
    }

    await dragShape(const Offset(160, 110));
    final square = controller.doc.objects.single as RectObject;
    expect(square.width, greaterThan(10));
    expect(square.width, closeTo(square.height, 0.5));

    controller.undo();
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('keep-ratio-free')));
    await tester.pumpAndSettle();
    expect(controller.keepAspectRatio, isFalse);
    await dragShape(const Offset(160, 110));
    final freeRect = controller.doc.objects.single as RectObject;
    expect(freeRect.width, isNot(closeTo(freeRect.height, 1)));

    controller.undo();
    controller.setTool(ToolId.ellipse);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('keep-ratio-on')));
    await tester.pumpAndSettle();
    expect(controller.keepAspectRatio, isTrue);
    await dragShape(const Offset(140, 90));
    final circle = controller.doc.objects.single as EllipseObject;
    expect(circle.rx, greaterThan(5));
    expect(circle.rx, closeTo(circle.ry, 0.5));

    for (final tool in [
      ToolId.pen,
      ToolId.pencil,
      ToolId.brush,
      ToolId.polygon,
      ToolId.text,
    ]) {
      controller.setTool(tool);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('keep-ratio-on')),
        findsNothing,
        reason: 'keep ratio toggle should not show for $tool',
      );
    }
    controller.clearSelection();
    controller.setTool(ToolId.select);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('keep-ratio-on')), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('select tool resize and rotate follow the chosen anchor point', (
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
      name: 'Anchor Transform',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.addObject(
      RectObject(
        id: 'anchor-rect',
        name: 'Anchor Rect',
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
    controller.setTool(ToolId.select);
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
    controller.setSnapEnabled(false);
    controller.setViewport(const ViewportState(zoom: 1, panX: 0, panY: 0));
    controller.setTransformAnchor(TransformAnchor.bottomRight);
    await tester.pump();
    final origin = tester.getTopLeft(find.byType(StudioCanvas));

    // Drag the SE handle outward: the bottom-right anchor must stay fixed.
    final resizeGesture = await tester.startGesture(
      origin + const Offset(200, 160),
    );
    await tester.pump(const Duration(milliseconds: 20));
    await resizeGesture.moveBy(const Offset(40, 30));
    await tester.pump(const Duration(milliseconds: 20));
    await resizeGesture.up();
    await tester.pumpAndSettle();
    var rect = controller.doc.objects.single as RectObject;
    expect(rect.x, closeTo(60, 0.5));
    expect(rect.y, closeTo(70, 0.5));
    expect(rect.width, closeTo(140, 0.5));
    expect(rect.height, closeTo(90, 0.5));
    expect(rect.x + rect.width, closeTo(200, 0.5));
    expect(rect.y + rect.height, closeTo(160, 0.5));

    controller.undo();
    controller.setTransformAnchor(TransformAnchor.topLeft);
    await tester.pumpAndSettle();
    // Rotate the handle 90 degrees around the top-left anchor.
    final rotateGesture = await tester.startGesture(
      origin + const Offset(150, 72),
    );
    await tester.pump(const Duration(milliseconds: 20));
    await rotateGesture.moveBy(const Offset(-22, 78));
    await tester.pump(const Duration(milliseconds: 20));
    await rotateGesture.up();
    await tester.pumpAndSettle();
    rect = controller.doc.objects.single as RectObject;
    expect(rect.rotation, closeTo(90, 1));
    expect(rect.x + rect.width / 2, closeTo(70, 1));
    expect(rect.y + rect.height / 2, closeTo(150, 1));
    await tester.pump(const Duration(seconds: 2));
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

  test('RevenueCat config selects Test Store in debug and requires keys in release', () {
    expect(RevenueCatConfig.entitlementId, 'entitlement_pro_lifetime');
    expect(RevenueCatConfig.lifetimePackageId, 'offering_pro_lifetime');
    expect(RevenueCatConfig.lifetimeProductId, 'product_pro_lifetime');
    expect(
      RevenueCatConfig.apiKeyFor(TargetPlatform.android, debugOverride: true),
      RevenueCatConfig.testStoreApiKey,
    );
    expect(
      RevenueCatConfig.apiKeyFor(TargetPlatform.iOS, debugOverride: true),
      RevenueCatConfig.testStoreApiKey,
    );
    expect(
      RevenueCatConfig.apiKeyFor(TargetPlatform.android, debugOverride: false),
      RevenueCatConfig.androidApiKey.trim().isEmpty
          ? null
          : RevenueCatConfig.androidApiKey,
    );
    expect(
      RevenueCatConfig.apiKeyFor(TargetPlatform.iOS, debugOverride: false),
      RevenueCatConfig.iosApiKey.trim().isEmpty
          ? null
          : RevenueCatConfig.iosApiKey,
    );
    expect(
      RevenueCatConfig.apiKeyFor(TargetPlatform.windows, debugOverride: true),
      isNull,
    );
    expect(RevenueCatConfig.testStoreApiKey, startsWith('test_'));
  });

  test('billing controller exposes entitlement, purchase, restore and paywall flows', () async {
    final fake = _FakeBillingService(
      offer: const BrushBundleOffer(
        productIdentifier: 'product_pro_lifetime',
        title: 'Lifetime',
        priceString: '\$9.99',
        packageIdentifier: 'offering_pro_lifetime',
      ),
    );
    final controller = StudioController(
      store: _MemoryProjectStore(),
      billingService: fake,
    );
    addTearDown(controller.dispose);
    await controller.init();

    expect(fake.initializeCalls, 1);
    expect(controller.billingAvailable, isTrue);
    expect(controller.brushBundleUnlocked, isFalse);
    expect(controller.brushBundleOffer?.priceString, '\$9.99');
    expect(await controller.ensureBrushBundleUnlocked(), isTrue);
    expect(fake.paywallCalls, 1);
    expect(controller.brushBundleUnlocked, isTrue);
    expect(controller.toast, 'Brush Bundle unlocked.');
    expect(controller.toastCelebrate, isTrue);

    var notifications = 0;
    controller.addListener(() => notifications++);

    fake.restoreResult = const BillingActionResult(
      BillingActionStatus.success,
      message: 'Brush Bundle restored.',
      brushBundleUnlocked: true,
    );
    final restored = await controller.restoreBrushBundlePurchases();
    expect(restored.isSuccess, isTrue);
    expect(fake.restoreCalls, 1);
    expect(controller.toast, 'Brush Bundle restored.');
    expect(notifications, greaterThan(0));

    fake.purchaseResult = const BillingActionResult(
      BillingActionStatus.cancelled,
      message: 'Purchase cancelled.',
    );
    final cancelled = await controller.purchaseBrushBundle();
    expect(cancelled.status, BillingActionStatus.cancelled);
    expect(controller.toast, 'Purchase cancelled.');
    expect(fake.purchaseCalls, 1);

    final center = await controller.openBrushBundleCustomerCenter();
    expect(center.isSuccess, isTrue);
    expect(fake.customerCenterCalls, 1);
  });

  test('restoring Pro from locked shows a celebration toast', () async {
    final fake = _FakeBillingService()
      ..restoreResult = const BillingActionResult(
        BillingActionStatus.success,
        message: 'Arsiran Draw Pro restored.',
        brushBundleUnlocked: true,
      );
    final controller = StudioController(
      store: _MemoryProjectStore(),
      billingService: fake,
    );
    addTearDown(controller.dispose);
    await controller.init();

    final restored = await controller.restoreBrushBundlePurchases();
    expect(restored.isSuccess, isTrue);
    expect(controller.brushBundleUnlocked, isTrue);
    expect(controller.toast, 'Arsiran Draw Pro restored.');
    expect(controller.toastCelebrate, isTrue);
  });

  test(
    'pending purchase unlocks later via listener with celebration toast',
    () async {
      final fake = _FakeBillingService()
        ..purchaseResult = const BillingActionResult(
          BillingActionStatus.pending,
          message: 'Your purchase is pending approval.',
        );
      final controller = StudioController(
        store: _MemoryProjectStore(),
        billingService: fake,
      );
      addTearDown(controller.dispose);
      await controller.init();

      final pending = await controller.purchaseBrushBundle();
      expect(pending.status, BillingActionStatus.pending);
      expect(controller.brushBundleUnlocked, isFalse);
      expect(controller.toast, 'Your purchase is pending approval.');
      expect(controller.toastCelebrate, isFalse);

      fake.simulateExternalUnlock();
      expect(controller.brushBundleUnlocked, isTrue);
      expect(controller.toast, 'Arsiran Draw Pro unlocked.');
      expect(controller.toastCelebrate, isTrue);
    },
  );

  test('billing errors keep brushes locked and surface a friendly toast', () async {
    final fake =
        _FakeBillingService(
            offer: const BrushBundleOffer(
              productIdentifier: 'product_pro_lifetime',
              title: 'Lifetime',
              priceString: '\$9.99',
            ),
          )
          ..paywallResult = const BillingActionResult(
            BillingActionStatus.error,
            message:
                'No internet connection. Check your connection and try again.',
          );
    final controller = StudioController(
      store: _MemoryProjectStore(),
      billingService: fake,
    );
    addTearDown(controller.dispose);
    await controller.init();

    final result = await controller.presentBrushBundlePaywall();
    expect(result.status, BillingActionStatus.error);
    expect(controller.brushBundleUnlocked, isFalse);
    expect(
      controller.toast,
      'No internet connection. Check your connection and try again.',
    );
    expect(await controller.ensureBrushBundleUnlocked(), isFalse);
    expect(fake.paywallCalls, 2);

    fake.restoreResult = const BillingActionResult(
      BillingActionStatus.noPurchaseFound,
      message:
          'No previous Brush Bundle purchase was found for this store account.',
    );
    final restore = await controller.restoreBrushBundlePurchases();
    expect(restore.status, BillingActionStatus.noPurchaseFound);
    expect(controller.brushBundleUnlocked, isFalse);
    expect(
      controller.toast,
      'No previous Brush Bundle purchase was found for this store account.',
    );
  });

  testWidgets(
    'settings opens the branded Pro sheet with purchase, restore and support',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fake = _FakeBillingService(
        offer: const BrushBundleOffer(
          productIdentifier: 'product_pro_lifetime',
          title: 'Lifetime',
          priceString: '\$9.99',
          packageIdentifier: 'offering_pro_lifetime',
        ),
      );
      final controller = StudioController(
        store: _MemoryProjectStore(),
        settingsStore: _MemorySettingsStore(),
        billingService: fake,
      );
      addTearDown(controller.dispose);
      await controller.init();
      await tester.pumpWidget(ArsiranApp(controller: controller));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('welcome-settings-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('settings-page')), findsOneWidget);

      final buyButton = find.byKey(const ValueKey('settings-brush-bundle-buy'));
      await tester.ensureVisible(buyButton);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('settings-brush-bundle-status')),
        findsOneWidget,
      );
      expect(find.text('Arsiran Draw Pro Locked'), findsOneWidget);
      expect(find.text('One-time purchase · \$9.99'), findsOneWidget);
      expect(find.text('Get Arsiran Draw Pro · \$9.99'), findsOneWidget);

      await tester.tap(buyButton);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pro-upgrade-sheet')), findsOneWidget);
      expect(find.byKey(const ValueKey('pro-sheet-mascot')), findsOneWidget);
      final mascot = tester.widget<Image>(
        find.byKey(const ValueKey('pro-sheet-mascot')),
      );
      expect(
        (mascot.image as AssetImage).assetName,
        'assets/branding/onboarding_fox_celebrate.png',
      );
      expect(
        find.byKey(const ValueKey('pro-sheet-value-brushes')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('pro-sheet-value-templates')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('pro-sheet-value-export')),
        findsOneWidget,
      );
      expect(find.text('Get Pro · \$9.99'), findsOneWidget);
      expect(
        find.text(
          'One-time purchase. No subscription. Restore with the same store account.',
        ),
        findsOneWidget,
      );
      final buyInSheet = find.byKey(const ValueKey('pro-sheet-buy'));
      await tester.ensureVisible(buyInSheet);
      await tester.tap(buyInSheet);
      await tester.pumpAndSettle();
      expect(fake.purchaseCalls, 1);
      expect(fake.paywallCalls, 0);
      expect(controller.brushBundleUnlocked, isTrue);
      expect(find.byKey(const ValueKey('pro-upgrade-sheet')), findsNothing);
      expect(find.text('Arsiran Draw Pro Owned'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('settings-brush-bundle-buy')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('settings-brush-bundle-center')),
        findsOneWidget,
      );

      final centerButton = find.byKey(
        const ValueKey('settings-brush-bundle-center'),
      );
      await tester.ensureVisible(centerButton);
      await tester.pumpAndSettle();
      await tester.tap(centerButton);
      await tester.pumpAndSettle();
      expect(fake.customerCenterCalls, 1);

      final termsButton = find.byKey(const ValueKey('settings-pro-terms'));
      await tester.ensureVisible(termsButton);
      await tester.pumpAndSettle();
      await tester.tap(termsButton);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pro-terms-dialog')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pro-terms-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pro-terms-dialog')), findsNothing);

      final restoreButton = find.byKey(
        const ValueKey('settings-brush-bundle-restore'),
      );
      await tester.ensureVisible(restoreButton);
      await tester.pumpAndSettle();
      await tester.tap(restoreButton);
      await tester.pumpAndSettle();
      expect(fake.restoreCalls, 1);
      await tester.pump(const Duration(seconds: 2));
      await tester.ensureVisible(find.byKey(const ValueKey('settings-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings-back')));
      await tester.pumpAndSettle();
    },
    skip: !arsiranProPackage,
  );

  testWidgets('brush library has no permanent banner and opens the Pro sheet', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fake = _FakeBillingService(
      offer: const BrushBundleOffer(
        productIdentifier: 'product_pro_lifetime',
        title: 'Lifetime',
        priceString: '\$9.99',
      ),
    );
    final controller = StudioController(
      store: _MemoryProjectStore(),
      billingService: fake,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Brush Bundle Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.clearSelection();
    controller.setTool(ToolId.brush);
    await tester.pumpWidget(ArsiranApp(controller: controller));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('brush-bundle-banner')), findsNothing);
    expect(find.byKey(const ValueKey('brush-bundle-unlock')), findsNothing);

    final washCategory = find.byKey(const ValueKey('pro-brush-category-wash'));
    await tester.ensureVisible(washCategory);
    await tester.pumpAndSettle();
    await tester.tap(washCategory);
    await tester.pumpAndSettle();
    final lockedBrush = find.byKey(const ValueKey('pro-brush-watercolor-wet'));
    await tester.ensureVisible(lockedBrush);
    await tester.pumpAndSettle();
    await tester.tap(lockedBrush);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pro-upgrade-sheet')), findsOneWidget);
    expect(controller.activeProBrush, isNull);
    expect(fake.purchaseCalls, 0);

    final buyInSheet = find.byKey(const ValueKey('pro-sheet-buy'));
    await tester.ensureVisible(buyInSheet);
    await tester.pumpAndSettle();
    await tester.tap(buyInSheet);
    await tester.pumpAndSettle();
    expect(fake.purchaseCalls, 1);
    expect(controller.brushBundleUnlocked, isTrue);
    expect(find.byKey(const ValueKey('pro-upgrade-sheet')), findsNothing);
    expect(controller.activeProBrush?.id, 'watercolor-wet');
    await tester.pump(const Duration(seconds: 2));
  }, skip: !arsiranProPackage);

  testWidgets(
    'branded Pro sheet fits narrow phones and opens the asset license',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fake = _FakeBillingService(
        offer: const BrushBundleOffer(
          productIdentifier: 'product_pro_lifetime',
          title: 'Lifetime',
          priceString: '\$9.99',
        ),
      );
      final controller = StudioController(
        store: _MemoryProjectStore(),
        billingService: fake,
      );
      addTearDown(controller.dispose);
      await controller.init();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.dark),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  key: const ValueKey('open-pro-sheet'),
                  onPressed: () {
                    showProUpgradeSheet(context, controller);
                  },
                  child: const Text('Open Pro'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-pro-sheet')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pro-upgrade-sheet')), findsOneWidget);
      expect(tester.takeException(), isNull);

      final license = find.byKey(const ValueKey('pro-sheet-license'));
      await tester.ensureVisible(license);
      await tester.pumpAndSettle();
      await tester.tap(license);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pro-license-dialog')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pro-license-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pro-license-dialog')), findsNothing);
      expect(tester.takeException(), isNull);

      final terms = find.byKey(const ValueKey('pro-sheet-terms'));
      await tester.ensureVisible(terms);
      await tester.pumpAndSettle();
      await tester.tap(terms);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pro-terms-dialog')), findsOneWidget);
      expect(find.text('Pro Terms of Service'), findsOneWidget);
      expect(find.text('1. Acceptance'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pro-terms-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pro-terms-dialog')), findsNothing);

      final close = find.byKey(const ValueKey('pro-sheet-close'));
      await tester.ensureVisible(close);
      await tester.pumpAndSettle();
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pro-upgrade-sheet')), findsNothing);
    },
    skip: !arsiranProPackage,
  );

  testWidgets('Pro sheet uses readable light surfaces in light themes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(640, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    ArsiranPalette.setThemePreference(AppThemePreference.light);
    ArsiranPalette.setBrightness(Brightness.light);
    addTearDown(() {
      ArsiranPalette.setThemePreference(AppThemePreference.liquidDark);
      ArsiranPalette.setBrightness(Brightness.dark);
    });
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
      billingService: _FakeBillingService(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.light),
        home: Scaffold(body: ProUpgradeSheet(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();
    final sheetFinder = find.byKey(const ValueKey('pro-upgrade-sheet'));
    expect(sheetFinder, findsOneWidget);
    final sheet = tester.widget<Container>(sheetFinder);
    final decoration = sheet.decoration! as BoxDecoration;
    final gradient = decoration.gradient! as LinearGradient;
    expect(
      gradient.colors.every((color) => color.computeLuminance() > 0.7),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  }, skip: !arsiranProPackage);

  testWidgets('Pro sheet owned state shows the celebrating fox mascot', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fake = _FakeBillingService()..brushBundleUnlocked = true;
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
      billingService: fake,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Scaffold(body: ProUpgradeSheet(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Arsiran Draw Pro is active on this store account.'),
      findsOneWidget,
    );
    final ownedMascot = find.byKey(const ValueKey('pro-owned-mascot'));
    expect(ownedMascot, findsOneWidget);
    final mascot = tester.widget<Image>(ownedMascot);
    expect(
      (mascot.image as AssetImage).assetName,
      'assets/branding/onboarding_fox_celebrate.png',
    );
    expect(tester.takeException(), isNull);
  }, skip: !arsiranProPackage);

  test(
    'billing is unavailable on unsupported platforms and defaults safely',
    () async {
      final disabled = DisabledBillingService();
      final controller = StudioController(
        store: _MemoryProjectStore(),
        billingService: disabled,
      );
      await controller.init();
      expect(controller.billingAvailable, isFalse);
      expect(controller.brushBundleUnlocked, isFalse);
      final result = await controller.presentBrushBundlePaywall();
      expect(result.status, BillingActionStatus.unavailable);
      expect(result.brushBundleUnlocked, isFalse);
      controller.dispose();
    },
  );

  test(
    'non-milestone exports count without triggering the rating prompt',
    () async {
      final store = _MemorySettingsStore(
        initial: const AppSettings(
          onboardingSeen: true,
          exportCount: 1,
          reviewPromptMilestone: 1,
        ),
      );
      final files = _FakeExportFileService();
      final controller = StudioController(
        store: _MemoryProjectStore(),
        settingsStore: store,
        fileService: files,
      );
      addTearDown(controller.dispose);
      await controller.init();
      expect(controller.settings.exportCount, 1);
      expect(controller.settings.reviewPromptMilestone, 1);
      expect(controller.settings.reviewRated, isFalse);

      expect(await controller.exportArtwork(ExportFormat.png), isTrue);
      expect(files.saved, hasLength(1));
      expect(controller.settings.exportCount, 2);
      expect(controller.takeReviewPromptMilestone(), isNull);
      expect(controller.settings.reviewPromptMilestone, 1);
      expect(store.settings.exportCount, 2);
    },
  );

  test(
    'review prompt triggers at 1st, 10th, 100th and 200th successful exports',
    () async {
      final files = _FakeExportFileService();
      final store = _MemorySettingsStore(
        initial: const AppSettings(onboardingSeen: true),
      );
      final controller = StudioController(
        store: _MemoryProjectStore(),
        settingsStore: store,
        fileService: files,
      );
      addTearDown(controller.dispose);
      await controller.init();

      expect(await controller.exportArtwork(ExportFormat.png), isTrue);
      expect(controller.settings.exportCount, 1);
      expect(controller.takeReviewPromptMilestone(), 1);
      expect(controller.takeReviewPromptMilestone(), isNull);
      expect(controller.settings.reviewPromptMilestone, 1);
      expect(controller.settings.reviewRated, isFalse);

      // Not rating ("Not now" / dismiss) allows later milestones; exports
      // between milestones stay quiet.
      for (var i = 0; i < 8; i++) {
        expect(await controller.exportArtwork(ExportFormat.png), isTrue);
        expect(controller.takeReviewPromptMilestone(), isNull);
      }
      expect(controller.settings.exportCount, 9);
      expect(await controller.exportArtwork(ExportFormat.png), isTrue);
      expect(controller.settings.exportCount, 10);
      expect(controller.takeReviewPromptMilestone(), 10);
      expect(controller.settings.reviewPromptMilestone, 10);

      for (var i = 0; i < 89; i++) {
        expect(await controller.exportArtwork(ExportFormat.png), isTrue);
        expect(controller.takeReviewPromptMilestone(), isNull);
      }
      expect(controller.settings.exportCount, 99);
      expect(await controller.exportArtwork(ExportFormat.png), isTrue);
      expect(controller.settings.exportCount, 100);
      expect(controller.takeReviewPromptMilestone(), 100);

      // Serialization and Reset Settings preserve counters/state.
      expect(store.settings.exportCount, 100);
      expect(store.settings.reviewPromptMilestone, 100);
      expect(store.settings.reviewRated, isFalse);
      expect(store.settings.toJson()['exportCount'], 100);
      expect(store.settings.toJson()['reviewPromptMilestone'], 100);
      expect(store.settings.toJson().containsKey('reviewRated'), isFalse);
      final restored = AppSettings.fromJson(store.settings.toJson());
      expect(restored.exportCount, 100);
      expect(restored.reviewPromptMilestone, 100);
      expect(restored.reviewRated, isFalse);

      // Choosing to rate persists and stops the 200th milestone prompt.
      await controller.markReviewRated();
      expect(controller.settings.reviewRated, isTrue);
      expect(store.settings.toJson()['reviewRated'], isTrue);

      // Reset Settings clears the rating-prompt counters/rated flag so the
      // schedule restarts at the 1st export.
      await controller.resetAllSettings();
      expect(controller.settings.exportCount, 0);
      expect(controller.settings.reviewPromptMilestone, 0);
      expect(controller.settings.reviewRated, isFalse);
      expect(store.settings.exportCount, 0);
      expect(store.settings.reviewPromptMilestone, 0);
      expect(store.settings.toJson().containsKey('reviewRated'), isFalse);

      final ratedStore = _MemorySettingsStore(
        initial: const AppSettings(
          onboardingSeen: true,
          exportCount: 199,
          reviewPromptMilestone: 100,
          reviewRated: true,
        ),
      );
      final ratedController = StudioController(
        store: _MemoryProjectStore(),
        settingsStore: ratedStore,
        fileService: files,
      );
      addTearDown(ratedController.dispose);
      await ratedController.init();
      expect(await ratedController.exportArtwork(ExportFormat.png), isTrue);
      expect(ratedController.settings.exportCount, 200);
      expect(ratedController.takeReviewPromptMilestone(), isNull);
      expect(ratedController.settings.reviewPromptMilestone, 100);

      // Without a rating, the 200th export triggers the final prompt.
      final notRatedStore = _MemorySettingsStore(
        initial: const AppSettings(
          onboardingSeen: true,
          exportCount: 199,
          reviewPromptMilestone: 100,
        ),
      );
      final notRated = StudioController(
        store: _MemoryProjectStore(),
        settingsStore: notRatedStore,
        fileService: files,
      );
      addTearDown(notRated.dispose);
      await notRated.init();
      expect(await notRated.exportArtwork(ExportFormat.png), isTrue);
      expect(notRated.settings.exportCount, 200);
      expect(notRated.takeReviewPromptMilestone(), 200);
      expect(notRated.settings.reviewPromptMilestone, 200);
    },
  );

  test(
    'store review URIs target Play Store and App Store with fallback',
    () async {
      final android = storeReviewUris(platform: TargetPlatform.android);
      expect(android.first.scheme, 'market');
      expect(
        android.first.queryParameters['id'],
        'com.kodebineri.arsiran.draw',
      );
      expect(android.last.toString(), arsiranPlayStoreUrl);
      expect(storeReviewUris(platform: TargetPlatform.iOS), isEmpty);
      final ios = storeReviewUris(
        platform: TargetPlatform.iOS,
        appStoreId: '123456789',
      );
      expect(ios.single.toString(), contains('id123456789'));
      expect(ios.single.queryParameters['action'], 'write-review');

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final attempted = <Uri>[];
      final opened = await openStoreReviewPage(
        launcher: (uri) async {
          attempted.add(uri);
          return uri.scheme == 'https';
        },
      );
      expect(opened, isTrue);
      expect(attempted.map((uri) => uri.scheme).toList(), ['market', 'https']);
    },
  );

  testWidgets('1st successful export shows a one-time phone rating sheet', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final files = _FakeExportFileService();
    final settingsStore = _MemorySettingsStore();
    final opened = <Uri>[];
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: settingsStore,
      fileService: files,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Review Prompt Test',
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
          builder: (context, _) => StudioScreen(
            controller: controller,
            externalUrlLauncher: (uri) async {
              opened.add(uri);
              return true;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> exportFromPhoneMenu() async {
      await tester.tap(find.byKey(const ValueKey('header-overflow-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('overflow-export')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('export-confirm')));
      await tester.pumpAndSettle();
    }

    await exportFromPhoneMenu();
    expect(files.saved, hasLength(1));
    expect(controller.settings.exportCount, 1);
    expect(controller.settings.reviewPromptMilestone, 1);
    expect(controller.settings.reviewRated, isFalse);
    expect(settingsStore.settings.exportCount, 1);
    expect(settingsStore.settings.toJson()['reviewPromptMilestone'], 1);
    expect(find.textContaining('1st export'), findsOneWidget);
    expect(find.byKey(const ValueKey('review-prompt')), findsOneWidget);
    expect(find.byKey(const ValueKey('review-prompt-sheet')), findsOneWidget);
    expect(find.byKey(const ValueKey('review-prompt-mascot')), findsOneWidget);
    expect(find.byKey(const ValueKey('review-prompt-rate')), findsOneWidget);
    expect(find.byKey(const ValueKey('review-prompt-later')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('review-prompt-rate')));
    await tester.pumpAndSettle();
    expect(opened, isNotEmpty);
    expect(opened.first.toString(), contains('com.kodebineri.arsiran.draw'));
    expect(controller.settings.reviewRated, isTrue);
    expect(settingsStore.settings.toJson()['reviewRated'], isTrue);
    expect(find.byKey(const ValueKey('review-prompt')), findsNothing);

    await exportFromPhoneMenu();
    expect(files.saved, hasLength(2));
    expect(controller.settings.exportCount, 2);
    expect(find.byKey(const ValueKey('review-prompt')), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('rating prompt returns at 10th export after Not now on 1st', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final files = _FakeExportFileService();
    final settingsStore = _MemorySettingsStore();
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: settingsStore,
      fileService: files,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Milestone Return Test',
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

    Future<void> exportFromPhoneMenu() async {
      await tester.tap(find.byKey(const ValueKey('header-overflow-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('overflow-export')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('export-confirm')));
      await tester.pumpAndSettle();
    }

    await exportFromPhoneMenu();
    expect(controller.settings.exportCount, 1);
    expect(find.byKey(const ValueKey('review-prompt-sheet')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('review-prompt-later')));
    await tester.pumpAndSettle();
    expect(controller.settings.reviewRated, isFalse);
    expect(find.byKey(const ValueKey('review-prompt')), findsNothing);

    for (var i = 0; i < 8; i++) {
      await exportFromPhoneMenu();
      expect(find.byKey(const ValueKey('review-prompt')), findsNothing);
    }
    expect(controller.settings.exportCount, 9);
    await exportFromPhoneMenu();
    expect(controller.settings.exportCount, 10);
    expect(find.byKey(const ValueKey('review-prompt-sheet')), findsOneWidget);
    expect(find.textContaining('10th export'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('review-prompt-later')));
    await tester.pumpAndSettle();
    expect(controller.settings.reviewPromptMilestone, 10);
    expect(controller.settings.reviewRated, isFalse);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('post-export rating prompt uses a dialog on tablets', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final settingsStore = _MemorySettingsStore(
      initial: const AppSettings(onboardingSeen: true, exportCount: 99),
    );
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: settingsStore,
      fileService: _FakeExportFileService(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Tablet Prompt Test',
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

    await tester.tap(find.byTooltip('Export artwork'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('export-confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('review-prompt')), findsOneWidget);
    expect(find.byKey(const ValueKey('review-prompt-dialog')), findsOneWidget);
    expect(find.byKey(const ValueKey('review-prompt-sheet')), findsNothing);
    expect(find.textContaining('100th export'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('review-prompt-later')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('review-prompt')), findsNothing);
    expect(controller.settings.exportCount, 100);
    expect(controller.settings.reviewPromptMilestone, 100);
    expect(controller.settings.reviewRated, isFalse);
    await tester.pump(const Duration(seconds: 3));
  });

  test('push notifications request permission, subscribe topic, persist and reset', () async {
    final push = _FakePushNotificationService();
    final store = _MemorySettingsStore();
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: store,
      pushNotificationService: push,
    );
    addTearDown(controller.dispose);
    await controller.init();
    expect(controller.pushNotificationsAvailable, isTrue);
    expect(controller.settings.pushNotificationsEnabled, isFalse);
    expect(push.subscribedTopics, isEmpty);

    await controller.setPushNotificationsEnabled(true);
    expect(push.initializeCalls, 1);
    expect(push.permissionRequests, 1);
    expect(push.subscribedTopics, [arsiranPushUpdatesTopic]);
    expect(controller.settings.pushNotificationsEnabled, isTrue);
    expect(store.settings.pushNotificationsEnabled, isTrue);
    expect(store.settings.toJson()['pushNotificationsEnabled'], isTrue);
    expect(
      AppSettings.fromJson(store.settings.toJson()).pushNotificationsEnabled,
      isTrue,
    );
    expect(controller.toast, 'Push notifications enabled');

    await controller.setPushNotificationsEnabled(false);
    expect(push.unsubscribedTopics, [arsiranPushUpdatesTopic]);
    expect(controller.settings.pushNotificationsEnabled, isFalse);
    expect(store.settings.pushNotificationsEnabled, isFalse);
    expect(controller.toast, 'Push notifications disabled');

    // Denied permission keeps notifications off.
    push.permissionResult = false;
    await controller.setPushNotificationsEnabled(true);
    expect(controller.settings.pushNotificationsEnabled, isFalse);
    expect(push.subscribedTopics, [arsiranPushUpdatesTopic]);
    expect(controller.toast, contains('permission was not granted'));
    push.permissionResult = true;

    // Transient Play services/topic failure keeps opt-in enabled and schedules
    // an automatic background retry instead of requiring another tap.
    push.subscribeError = StateError('SERVICE_NOT_AVAILABLE');
    await controller.setPushNotificationsEnabled(true);
    expect(controller.settings.pushNotificationsEnabled, isTrue);
    expect(controller.toast, contains('finishing Google Play services'));
    await controller.setPushNotificationsEnabled(false);
    expect(controller.settings.pushNotificationsEnabled, isFalse);
    expect(controller.toast, 'Push notifications disabled');
    push.subscribeError = null;

    // Non-retryable failure keeps push off with a generic error toast.
    push.subscribeError = StateError('invalid_config');
    await controller.setPushNotificationsEnabled(true);
    expect(controller.settings.pushNotificationsEnabled, isFalse);
    expect(controller.toast, 'Could not enable push notifications');
    push.subscribeError = null;

    // Background retry succeeds without another tap and confirms with a toast.
    final retryPush = _FakePushNotificationService()
      ..subscribeFailuresRemaining = 1;
    final retryStore = _MemorySettingsStore(
      initial: const AppSettings(onboardingSeen: true),
    );
    final retrying = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: retryStore,
      pushNotificationService: retryPush,
      pushSubscriptionRetryDelay: const Duration(milliseconds: 5),
    );
    addTearDown(retrying.dispose);
    await retrying.init();
    await retrying.setPushNotificationsEnabled(true);
    expect(retrying.settings.pushNotificationsEnabled, isTrue);
    expect(retryPush.subscribedTopics, isEmpty);
    expect(retrying.toast, contains('finishing Google Play services'));
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(retryPush.subscribedTopics, [arsiranPushUpdatesTopic]);
    expect(retrying.settings.pushNotificationsEnabled, isTrue);
    expect(retrying.toast, 'Push notifications enabled');

    // Pro and pack-collector segment topics follow local purchase state.
    final segmentPush = _FakePushNotificationService();
    final segmentBilling = _FakeBillingService()
      ..brushBundleUnlocked = true
      ..entitledIds = {'pack_a', 'pack_b'};
    final packManager = _FakePackManager(
      billing: segmentBilling,
      testPacks: [
        _testRemotePack('a', 'pack_a'),
        _testRemotePack('b', 'pack_b'),
        _testRemotePack('c', 'pack_c'),
      ],
      ownedPacks: {'a', 'b'},
    );
    final segmentController = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
      billingService: segmentBilling,
      pushNotificationService: segmentPush,
      packManager: packManager,
    );
    addTearDown(segmentController.dispose);
    await segmentController.init();
    await segmentController.setPushNotificationsEnabled(true);
    expect(segmentPush.subscribedTopics, [
      arsiranPushUpdatesTopic,
      arsiranPushProTopic,
    ]);
    expect(
      segmentPush.subscribedTopics,
      isNot(contains(arsiranPushPackCollectorsTopic)),
    );

    // Owning the 3rd pack adds the pack-collector topic.
    packManager.setOwnedPacks({'a', 'b', 'c'});
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(
      segmentPush.subscribedTopics,
      contains(arsiranPushPackCollectorsTopic),
    );

    // Losing Pro unsubscribes the Pro segment while keeping updates + packs.
    segmentBilling.brushBundleUnlocked = false;
    segmentBilling.notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(segmentPush.unsubscribedTopics, contains(arsiranPushProTopic));
    expect(segmentPush.activeTopics, isNot(contains(arsiranPushProTopic)));
    expect(
      segmentPush.activeTopics,
      containsAll([arsiranPushUpdatesTopic, arsiranPushPackCollectorsTopic]),
    );

    // A saved enabled setting restores the topic subscription on startup.
    final noGmsPush = _FakePushNotificationService()..available = false;
    final noGmsStore = _MemorySettingsStore(
      initial: const AppSettings(onboardingSeen: true),
    );
    final noGms = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: noGmsStore,
      pushNotificationService: noGmsPush,
    );
    addTearDown(noGms.dispose);
    await noGms.init();
    expect(noGms.pushNotificationsAvailable, isFalse);
    await noGms.setPushNotificationsEnabled(true);
    expect(noGms.settings.pushNotificationsEnabled, isFalse);
    expect(noGms.toast, contains('Google Play services'));

    final restoreStore = _MemorySettingsStore(
      initial: const AppSettings(
        onboardingSeen: true,
        pushNotificationsEnabled: true,
      ),
    );
    final restorePush = _FakePushNotificationService();
    final restored = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: restoreStore,
      pushNotificationService: restorePush,
    );
    addTearDown(restored.dispose);
    await restored.init();
    await Future<void>.delayed(const Duration(milliseconds: 1));
    expect(restorePush.subscribedTopics, [arsiranPushUpdatesTopic]);
    expect(restored.settings.pushNotificationsEnabled, isTrue);
    expect(restored.toast, isNull);

    // Reset Settings disables push notifications and unsubscribes.
    await restored.resetAllSettings();
    expect(restorePush.unsubscribedTopics, [arsiranPushUpdatesTopic]);
    expect(restored.settings.pushNotificationsEnabled, isFalse);
    expect(restoreStore.settings.pushNotificationsEnabled, isFalse);
  });

  testWidgets(
    'settings push notification tile requests permission and toggles',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final push = _FakePushNotificationService();
      final store = _MemorySettingsStore();
      final controller = StudioController(
        store: _MemoryProjectStore(),
        settingsStore: store,
        pushNotificationService: push,
      );
      addTearDown(controller.dispose);
      await controller.init();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.dark),
          home: SettingsPage(controller: controller),
        ),
      );
      await tester.pumpAndSettle();
      final tile = find.byKey(
        const ValueKey('settings-push-notifications-tile'),
      );
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('settings-push-notifications')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('settings-push-notifications-status')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('settings-push-notifications')),
      );
      await tester.pumpAndSettle();
      expect(push.subscribedTopics, [arsiranPushUpdatesTopic]);
      expect(controller.settings.pushNotificationsEnabled, isTrue);
      expect(store.settings.toJson()['pushNotificationsEnabled'], isTrue);
      expect(
        tester
            .widget<Switch>(
              find.byKey(const ValueKey('settings-push-notifications')),
            )
            .value,
        isTrue,
      );
      await tester.tap(
        find.byKey(const ValueKey('settings-push-notifications')),
      );
      await tester.pumpAndSettle();
      expect(controller.settings.pushNotificationsEnabled, isFalse);
      expect(push.unsubscribedTopics, [arsiranPushUpdatesTopic]);
    },
  );
}
