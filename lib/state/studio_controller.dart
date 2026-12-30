import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../pro_bridge/pro_api.dart';
import '../core/app_info.dart';
import '../core/boolean_ops.dart';
import '../core/access_code_service.dart';
import '../core/connector.dart';
import '../core/eps_import.dart';
import '../core/file_service.dart';
import '../core/font_manager.dart';
import '../core/free_assets.dart';
import '../core/geometry.dart';
import '../core/google_drive_service.dart';
import '../core/free_limits.dart';
import '../core/group_mask.dart';
import '../core/ids.dart';
import '../core/import_types.dart';
import '../core/image_trace.dart';
import '../core/object_trace.dart';
import '../core/path_break_apart.dart';
import '../core/project_store.dart';
import '../core/print_service.dart';
import '../core/push_notification_service.dart';
import '../core/renderer.dart' show cloneGradient;
import '../core/sample_document.dart';
import '../core/settings_store.dart';
import '../core/svg_import.dart';
import '../core/templates.dart';
import '../core/text_layout.dart';
import '../core/toolbar_items.dart';
import '../core/units.dart';
import '../core/vector_import_result.dart';
import '../models/vector.dart';

const int maxHistory = 60;
const double minViewportZoom = 0.005;
const double maxViewportZoom = 6.0;

/// Hook installed by the app shell so gated actions can present the branded
/// in-app Pro sheet instead of the billing SDK's hosted paywall.
typedef ProUpgradePresenter = Future<bool> Function({String? reason});

class CanvasContextMenuState {
  const CanvasContextMenuState({
    required this.screenPosition,
    required this.worldPoint,
  });

  final Offset screenPosition;
  final Point worldPoint;
}

class PenDraft {
  const PenDraft({
    required this.nodes,
    this.hoverPoint,
    this.closingHover = false,
  });

  final List<AnchorNode> nodes;
  final Point? hoverPoint;
  final bool closingHover;

  PenDraft copyWith({
    List<AnchorNode>? nodes,
    Point? hoverPoint,
    bool clearHover = false,
    bool? closingHover,
  }) => PenDraft(
    nodes: nodes ?? this.nodes,
    hoverPoint: clearHover ? null : (hoverPoint ?? this.hoverPoint),
    closingHover: closingHover ?? this.closingHover,
  );
}

class StudioController extends ChangeNotifier {
  StudioController({
    ProjectStore? store,
    ProjectFileService? fileService,
    FreeAssetService? assetService,
    SettingsStore? settingsStore,
    BillingService? billingService,
    GoogleDriveService? googleDriveService,
    PrintService? printService,
    AccessCodeService? accessCodeService,
    PushNotificationService? pushNotificationService,
    PackManager? packManager,
    AppInfo? appInfo,
    Duration pushSubscriptionRetryDelay = const Duration(seconds: 10),
  }) : _store = store ?? ProjectStore(),
       _files = fileService ?? ProjectFileService(),
       _assets = assetService ?? FreeAssetService(),
       _settingsStore = settingsStore ?? SettingsStore(),
       _billing = billingService ?? createDefaultBillingService(),
       _googleDrive = googleDriveService ?? createDefaultGoogleDriveService(),
       _printService = printService ?? createDefaultPrintService(),
       _accessCode = accessCodeService ?? createDefaultAccessCodeService(),
       _push =
           pushNotificationService ?? createDefaultPushNotificationService(),
       _pushRetryDelay = pushSubscriptionRetryDelay {
    _appInfo = appInfo ?? AppInfo.current;
    _packs = packManager ?? PackManager(billing: _billing);
    _packs.addListener(_handlePacksChanged);
    _billing.addListener(_handleBillingChanged);
    _syncFontEntitlement();
  }

  final ProjectStore _store;
  final ProjectFileService _files;
  final FreeAssetService _assets;
  final SettingsStore _settingsStore;
  final BillingService _billing;
  final GoogleDriveService _googleDrive;
  final PrintService _printService;
  final AccessCodeService _accessCode;
  final PushNotificationService _push;
  final Duration _pushRetryDelay;
  late AppInfo _appInfo;
  late final PackManager _packs;
  static const int _kPushRetryMaxAttempts = 6;
  bool pushNotificationsBusy = false;
  bool _pushActive = false;
  bool _pushPendingConfirmation = false;
  bool _pushTopicSyncRunning = false;
  bool _pushTopicSyncAgain = false;
  Future<void>? _pushTopicSyncFuture;
  final Set<String> _pushSubscribedTopics = <String>{};
  int _pushRetryAttempt = 0;
  Timer? _pushRetryTimer;
  bool _disposed = false;
  bool _lastKnownProUnlocked = false;
  bool _awaitingUnlockConfirmation = false;
  ProUpgradePresenter? _proUpgradePresenter;
  final ValueNotifier<AppSettings> settingsNotifier = ValueNotifier(
    const AppSettings(),
  );

  AppSettings settings = const AppSettings();
  bool _previewActive = false;
  List<SavedProject> projects = [];
  VectorDocument doc = createBlankDocument();
  bool showWelcome = true;
  bool hasActiveCanvas = false;
  bool initialized = false;

  List<VectorDocument> historyPast = [];
  List<VectorDocument> historyFuture = [];
  VectorDocument? _batchSnapshot;

  ToolId activeTool = ToolId.select;
  String activeLayerId = '';
  List<String> selectedObjectIds = [];
  String? selectedNodeId;
  bool multiSelectMode = false;
  List<VectorObject> clipboardObjects = [];
  ObjectStyle activeStyle = defaultStyle;
  ViewportState viewport = const ViewportState(panX: 40, panY: 40, zoom: 0.75);
  bool showGrid = false;
  bool showRulers = false;
  bool snapEnabled = true;
  double gridSize = 20;
  bool constrainMode = false;
  bool keepAspectRatio = false;
  double pencilSmoothing = 4;
  double brushSmoothing = 4;
  BrushType activeBrush = BrushType.ink;

  /// Beta palm rejection / stylus-priority input handling (persisted in
  /// [AppSettings.palmRejection]).
  bool get palmRejection => settings.palmRejection;

  /// Selected Pro brush preset id, or null when a free/custom brush is active.
  String? activeProBrushId;
  ProBrushPreset? get activeProBrush => proBrushPresetById(activeProBrushId);
  String? customBrushSrc;
  double customBrushNaturalWidth = 1;
  double customBrushNaturalHeight = 1;
  double customBrushSpacing = 0.25;
  bool customBrushFollowStroke = true;
  String customBrushName = 'Custom Brush';
  TransformAnchor transformAnchor = TransformAnchor.center;
  int polygonSides = 5;
  double starInnerRatio = 0.42;
  double spiralTurns = 3.0;
  double spiralInnerRatio = 0.08;
  int spiralLayers = 1;
  double spiralLayerDistance = 12.0;
  bool spiralClockwise = true;
  TextMode defaultTextMode = TextMode.point;
  String? editingTextId;
  PenDraft? penDraft;
  CanvasContextMenuState? contextMenu;
  Size canvasSize = const Size(1000, 800);
  String? toast;
  bool toastCelebrate = false;
  final ValueNotifier<int> canvasRepaint = ValueNotifier<int>(0);
  final ValueNotifier<int> documentRepaint = ValueNotifier<int>(0);
  final ValueNotifier<double> zoomNotifier = ValueNotifier<double>(0.75);
  final ValueNotifier<double> rotationNotifier = ValueNotifier<double>(0);
  Timer? _toastTimer;
  Timer? _autosaveTimer;

  void _requestCanvasRepaint() {
    canvasRepaint.value++;
  }

  /// Notifies the cached canvas content layer (document artboard, viewport
  /// transform and grid), separate from lightweight overlay previews so
  /// drawing strokes do not re-rasterize the whole artwork every frame.
  void _requestDocumentRepaint() {
    documentRepaint.value++;
  }

  List<VectorObject> get selectedObjects =>
      doc.objects.where((o) => selectedObjectIds.contains(o.id)).toList();

  VectorObject? get selectedObject =>
      selectedObjects.length == 1 ? selectedObjects.first : null;

  bool get canReleaseSelectedClips {
    final selectedIds = selectedObjectIds.toSet();
    return doc.objects.any(
      (o) =>
          (selectedIds.contains(o.id) && o.clipParentId != null) ||
          (o.clipParentId != null && selectedIds.contains(o.clipParentId)),
    );
  }

  bool _canBreakApartPath(PathObject obj) {
    if (obj.locked || obj.spiral != null) return false;
    if (countBreakApartComponents(obj) <= 1) return false;
    return !doc.objects.any((o) => o.clipParentId == obj.id);
  }

  bool get canBreakApartSelectedCurves => selectedObjects.any(
    (obj) => obj is PathObject && _canBreakApartPath(obj),
  );

  BoundingBox? get selectedBounds {
    if (selectedObjects.isEmpty) return null;
    final bounds = _combinedBounds(selectedObjects);
    if (!bounds.x.isFinite || !bounds.width.isFinite) return null;
    return bounds;
  }

  /// Bounding box of the current selection including stroke width, outer
  /// effects, and blur overflow. Used by the free Export Selection feature to
  /// crop the temporary export artboard so strokes are not clipped.
  BoundingBox? get exportSelectionBounds {
    final selected = selectedObjects;
    if (selected.isEmpty) return null;
    final included = _collectWithDescendants(selected.map((o) => o.id));
    final leaves = included.where((o) => o is! GroupObject).toList();
    if (leaves.isEmpty) {
      final fallback = _combinedBounds(selected);
      if (!fallback.x.isFinite || !fallback.width.isFinite) return null;
      return fallback;
    }
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = -double.infinity;
    var maxY = -double.infinity;
    for (final leaf in leaves) {
      final box = _objectVisualBounds(leaf);
      if (box.x < minX) minX = box.x;
      if (box.y < minY) minY = box.y;
      if (box.right > maxX) maxX = box.right;
      if (box.bottom > maxY) maxY = box.bottom;
    }
    if (!minX.isFinite || !minY.isFinite) return null;
    return BoundingBox(
      minX,
      minY,
      math.max(1.0, maxX - minX),
      math.max(1.0, maxY - minY),
    );
  }

  BoundingBox _objectVisualBounds(VectorObject obj) {
    final base = getEffectiveObjectBounds(obj, doc.objects);
    var left = base.x;
    var top = base.y;
    var right = base.right;
    var bottom = base.bottom;
    final style = obj.style;
    if (style.strokeEnabled && style.strokeWidth > 0) {
      final half = style.strokeWidth / 2;
      left -= half;
      top -= half;
      right += half;
      bottom += half;
    }
    if (style.shadowEnabled) {
      final blur = style.shadowBlur.abs();
      left -= blur + math.max(0, -style.shadowOffsetX);
      right += blur + math.max(0, style.shadowOffsetX);
      top -= blur + math.max(0, -style.shadowOffsetY);
      bottom += blur + math.max(0, style.shadowOffsetY);
    }
    for (final effect in style.effects) {
      if (effect.isInner) continue;
      final radius = effect.radius.abs();
      if (effect.isOuter) {
        left -= radius + math.max(0, -effect.offsetX);
        right += radius + math.max(0, effect.offsetX);
        top -= radius + math.max(0, -effect.offsetY);
        bottom += radius + math.max(0, effect.offsetY);
      } else if (effect.kind == EffectKind.blurGaussian) {
        left -= radius;
        right += radius;
        top -= radius;
        bottom += radius;
      } else if (effect.kind == EffectKind.blurMotion) {
        final reach = radius / 2;
        final angle = effect.angle * math.pi / 180;
        final dx = (math.cos(angle) * reach).abs();
        final dy = (math.sin(angle) * reach).abs();
        left -= dx;
        right += dx;
        top -= dy;
        bottom += dy;
      }
    }
    return BoundingBox(
      left,
      top,
      math.max(1.0, right - left),
      math.max(1.0, bottom - top),
    );
  }

  /// Builds a single-page document containing only the current selection,
  /// translated to the origin and cropped to [exportSelectionBounds] with a
  /// transparent background. Returns null when nothing is selected.
  VectorDocument? _selectionExportDocument() {
    final roots = selectedObjects;
    if (roots.isEmpty) return null;
    final bounds = exportSelectionBounds;
    if (bounds == null) return null;
    final included = _collectWithDescendants(roots.map((o) => o.id));
    if (included.isEmpty) return null;
    final ids = included.map((o) => o.id).toSet();
    final dx = -bounds.x;
    final dy = -bounds.y;
    final translated = included.map((o) {
      final moved = translateObject(o, dx, dy);
      final missingClip =
          o.clipParentId != null && !ids.contains(o.clipParentId);
      final missingGroup =
          o.groupParentId != null && !ids.contains(o.groupParentId);
      if (!missingClip && !missingGroup) return moved;
      return moved.copyBase(
        clearClipParent: missingClip,
        clearGroupParent: missingGroup,
      );
    }).toList();
    final singleName = roots.length == 1 ? roots.first.name.trim() : '';
    final exportName = singleName.isNotEmpty
        ? singleName
        : '${doc.name} Selection';
    final width = math.max(1.0, bounds.width.ceilToDouble());
    final height = math.max(1.0, bounds.height.ceilToDouble());
    final artboard = doc.artboard.copyWith(
      width: width,
      height: height,
      transparentBackground: true,
    );
    return VectorDocument(
      id: doc.id,
      name: exportName,
      artboard: artboard,
      layers: doc.layers,
      objects: translated,
      attributions: doc.attributions,
    );
  }

  double get selectedRotation {
    final obj = selectedObject;
    if (obj is RectObject) return obj.rotation;
    if (obj is ButtonObject) return obj.rotation;
    if (obj is EllipseObject) return obj.rotation;
    if (obj is PolygonObject) return obj.rotation;
    if (obj is TextObject) return obj.rotation;
    if (obj is ImageObject) return obj.rotation;
    return 0;
  }

  double get selectedShear {
    final obj = selectedObject;
    if (obj is RectObject) return obj.shear;
    if (obj is ButtonObject) return obj.shear;
    if (obj is EllipseObject) return obj.shear;
    if (obj is PolygonObject) return obj.shear;
    if (obj is TextObject) return obj.shear;
    if (obj is ImageObject) return obj.shear;
    return 0;
  }

  Point anchorPointForBounds(BoundingBox bounds) => Point(
    bounds.x + bounds.width * anchorFractionX(transformAnchor),
    bounds.y + bounds.height * anchorFractionY(transformAnchor),
  );

  double get selectedAnchorX =>
      selectedBounds == null ? 0 : anchorPointForBounds(selectedBounds!).x;

  double get selectedAnchorY =>
      selectedBounds == null ? 0 : anchorPointForBounds(selectedBounds!).y;

  void setTransformAnchor(TransformAnchor anchor) {
    if (transformAnchor == anchor) return;
    transformAnchor = anchor;
    notifyListeners();
  }

  void setSelectedAnchorPosition({double? x, double? y}) {
    final bounds = selectedBounds;
    if (bounds == null) return;
    final anchor = anchorPointForBounds(bounds);
    final dx = (x ?? anchor.x) - anchor.x;
    final dy = (y ?? anchor.y) - anchor.y;
    if (dx.abs() < 1e-6 && dy.abs() < 1e-6) return;
    final objects = _collectWithDescendants(selectedObjectIds);
    final byId = <String, VectorObject>{
      for (final o in objects)
        if (o is! GroupObject) o.id: translateObject(o, dx, dy),
    };
    _setDoc(
      doc.copyWith(objects: doc.objects.map((o) => byId[o.id] ?? o).toList()),
    );
  }

  void setSelectedSize({double? width, double? height}) {
    final bounds = selectedBounds;
    if (bounds == null) return;
    final nextWidth = (width ?? bounds.width).clamp(1.0, 100000.0);
    final nextHeight = (height ?? bounds.height).clamp(1.0, 100000.0);
    if ((nextWidth - bounds.width).abs() < 1e-6 &&
        (nextHeight - bounds.height).abs() < 1e-6) {
      return;
    }
    final ax = anchorFractionX(transformAnchor);
    final ay = anchorFractionY(transformAnchor);
    final anchor = anchorPointForBounds(bounds);
    final nextBounds = BoundingBox(
      anchor.x - nextWidth * ax,
      anchor.y - nextHeight * ay,
      nextWidth,
      nextHeight,
    );
    final objects = _collectWithDescendants(selectedObjectIds);
    final byId = <String, VectorObject>{
      for (final o in objects)
        if (o is! GroupObject) o.id: scaleObjectInBounds(o, bounds, nextBounds),
    };
    _setDoc(
      doc.copyWith(objects: doc.objects.map((o) => byId[o.id] ?? o).toList()),
    );
  }

  void setSelectedRotation(double degrees) {
    final bounds = selectedBounds;
    if (bounds == null) return;
    final current = selectedRotation;
    final delta = degrees - current;
    if (delta.abs() < 1e-6) return;
    final anchor = anchorPointForBounds(bounds);
    final objects = _collectWithDescendants(selectedObjectIds);
    final byId = <String, VectorObject>{
      for (final o in objects)
        if (o is! GroupObject) o.id: rotateObjectBy(o, anchor, delta),
    };
    _setDoc(
      doc.copyWith(objects: doc.objects.map((o) => byId[o.id] ?? o).toList()),
    );
  }

  double _shearOfObject(VectorObject obj) {
    if (obj is RectObject) return obj.shear;
    if (obj is ButtonObject) return obj.shear;
    if (obj is EllipseObject) return obj.shear;
    if (obj is PolygonObject) return obj.shear;
    if (obj is TextObject) return obj.shear;
    if (obj is ImageObject) return obj.shear;
    return 0;
  }

  VectorObject _shearObjectTo(VectorObject obj, double newShear, Point anchor) {
    final oldShear = _shearOfObject(obj);
    if ((newShear - oldShear).abs() < 1e-6) return obj;
    final kDelta =
        math.tan(newShear * math.pi / 180) - math.tan(oldShear * math.pi / 180);
    if (obj.style.perspectiveCorners != null &&
        obj.style.perspectiveCorners!.length == 4) {
      final base = obj.copyBase(
        style: obj.style.copyWith(clearPerspective: true),
      );
      final shearedBase = _shearObjectTo(base, newShear, anchor);
      return shearedBase.copyBase(
        style: shearedBase.style.copyWith(
          perspectiveCorners: obj.style.perspectiveCorners!
              .map((p) => applyShearDelta(p, anchor, kDelta))
              .toList(),
        ),
      );
    }
    if (obj is RectObject) {
      final center = Point(obj.x + obj.width / 2, obj.y + obj.height / 2);
      final moved = applyShearDelta(center, anchor, kDelta);
      return obj.copyWith(
        shear: newShear,
        x: moved.x - obj.width / 2,
        y: moved.y - obj.height / 2,
      );
    }
    if (obj is ButtonObject) {
      final center = Point(obj.x + obj.width / 2, obj.y + obj.height / 2);
      final moved = applyShearDelta(center, anchor, kDelta);
      return obj.copyWith(
        shear: newShear,
        x: moved.x - obj.width / 2,
        y: moved.y - obj.height / 2,
      );
    }
    if (obj is EllipseObject) {
      final moved = applyShearDelta(Point(obj.cx, obj.cy), anchor, kDelta);
      return obj.copyWith(shear: newShear, cx: moved.x, cy: moved.y);
    }
    if (obj is PolygonObject) {
      final moved = applyShearDelta(Point(obj.cx, obj.cy), anchor, kDelta);
      return obj.copyWith(shear: newShear, cx: moved.x, cy: moved.y);
    }
    if (obj is TextObject) {
      final layout = layoutTextObject(obj);
      final center = Point(
        obj.x + layout.boxWidth / 2,
        obj.y + layout.boxHeight / 2,
      );
      final moved = applyShearDelta(center, anchor, kDelta);
      return obj.copyWith(
        shear: newShear,
        x: moved.x - layout.boxWidth / 2,
        y: moved.y - layout.boxHeight / 2,
      );
    }
    if (obj is ImageObject) {
      final center = Point(obj.x + obj.width / 2, obj.y + obj.height / 2);
      final moved = applyShearDelta(center, anchor, kDelta);
      return obj.copyWith(
        shear: newShear,
        x: moved.x - obj.width / 2,
        y: moved.y - obj.height / 2,
      );
    }
    if (obj is LineObject) {
      final p1 = applyShearDelta(Point(obj.x1, obj.y1), anchor, kDelta);
      final p2 = applyShearDelta(Point(obj.x2, obj.y2), anchor, kDelta);
      return obj.copyWith(x1: p1.x, y1: p1.y, x2: p2.x, y2: p2.y);
    }
    if (obj is ConnectorObject) {
      final p1 = applyShearDelta(Point(obj.x1, obj.y1), anchor, kDelta);
      final p2 = applyShearDelta(Point(obj.x2, obj.y2), anchor, kDelta);
      return obj.copyWith(x1: p1.x, y1: p1.y, x2: p2.x, y2: p2.y);
    }
    if (obj is PathObject) {
      Point shearHandle(Point h) => Point(h.x + kDelta * h.y, h.y);
      List<AnchorNode> mapNodes(List<AnchorNode> nodes) => nodes.map((n) {
        final p = applyShearDelta(Point(n.x, n.y), anchor, kDelta);
        return n.copyWith(
          x: p.x,
          y: p.y,
          inHandle: n.inHandle == null ? null : shearHandle(n.inHandle!),
          outHandle: n.outHandle == null ? null : shearHandle(n.outHandle!),
        );
      }).toList();
      final spiral = obj.spiral;
      SpiralMeta? shearedSpiral;
      if (spiral != null) {
        final movedCenter = applyShearDelta(
          Point(spiral.centerX, spiral.centerY),
          anchor,
          kDelta,
        );
        shearedSpiral = spiral.copyWith(
          centerX: movedCenter.x,
          centerY: movedCenter.y,
        );
      }
      return obj.copyWith(
        nodes: mapNodes(obj.nodes),
        subpaths: obj.subpaths
            .map((sp) => sp.copyWith(nodes: mapNodes(sp.nodes)))
            .toList(),
        spiral: shearedSpiral,
        clearSpiral: spiral == null,
      );
    }
    return obj;
  }

  void setSelectedShear(double degrees) {
    final bounds = selectedBounds;
    if (bounds == null) return;
    if ((degrees - selectedShear).abs() < 1e-6) return;
    final anchor = anchorPointForBounds(bounds);
    final objects = _collectWithDescendants(selectedObjectIds);
    final byId = <String, VectorObject>{
      for (final o in objects)
        if (o is! GroupObject) o.id: _shearObjectTo(o, degrees, anchor),
    };
    _setDoc(
      doc.copyWith(objects: doc.objects.map((o) => byId[o.id] ?? o).toList()),
    );
  }

  int get selectedNodeIndex {
    final obj = selectedObject;
    if (obj is! PathObject || selectedNodeId == null) return -1;
    return obj.nodes.indexWhere((n) => n.id == selectedNodeId);
  }

  Future<void> init() async {
    projects = await _store.loadSavedProjects();
    settings = await _settingsStore.loadSettings();
    // Returning users with existing projects already know the app; don't show
    // first-launch onboarding again after an update or migration.
    if (projects.isNotEmpty && !settings.onboardingSeen) {
      settings = settings.copyWith(onboardingSeen: true);
      await _settingsStore.persistSettings(settings);
    }
    gridSize = settings.gridSize;
    settingsNotifier.value = settings;
    doc = projects.isNotEmpty ? projects.first.doc : createBlankDocument();
    activeLayerId = doc.layers.isNotEmpty ? doc.layers.last.id : '';
    await _push.detectAvailability();
    initialized = true;
    notifyListeners();
    await _billing.initialize();
    unawaited(_packs.init());
    unawaited(_restorePushNotifications());
    _syncFontEntitlement();
    if (!_disposed) notifyListeners();
  }

  void _handleBillingChanged() {
    if (_disposed) return;
    final unlocked = _billing.brushBundleUnlocked;
    if (_awaitingUnlockConfirmation && unlocked && !_lastKnownProUnlocked) {
      _awaitingUnlockConfirmation = false;
      _syncFontEntitlement();
      notifyListeners();
      showToast('Arsiran Draw Pro unlocked.', celebrate: true);
      _lastKnownProUnlocked = unlocked;
      _refreshPushSegmentTopics();
      return;
    }
    _lastKnownProUnlocked = unlocked;
    _syncFontEntitlement();
    notifyListeners();
    _refreshPushSegmentTopics();
  }

  void _handlePacksChanged() {
    if (_disposed || !initialized) return;
    _refreshPushSegmentTopics();
  }

  bool get billingAvailable => _billing.isAvailable;
  bool get billingBusy => _billing.isBusy;
  bool get brushBundleUnlocked =>
      settings.accessCodeUnlocked || _billing.brushBundleUnlocked;
  BrushBundleOffer? get brushBundleOffer => _billing.offer;

  /// Whether optional push announcements can be enabled on this platform/build.
  bool get pushNotificationsAvailable => _push.isAvailable;

  /// App version metadata sourced from the platform bundle (`pubspec.yaml`).
  AppInfo get appInfo => _appInfo;

  /// Remote add-on pack catalog, downloads, and ownership checks.
  PackManager get packs => _packs;

  /// Whether this platform/build exposes the add-on pack store.
  bool get packCatalogAvailable => _packs.isAvailable;

  /// Whether the welcome-screen add-on pack offer popup has already been
  /// shown during this app session, so returning to Welcome does not repeat it.
  bool packOfferPopupShown = false;

  /// Injectable Google Drive integration used by Open/Insert/Export flows.
  GoogleDriveService get googleDriveService => _googleDrive;

  /// Injectable access-code verifier used by the hidden reviewer unlock.
  AccessCodeService get accessCodeService => _accessCode;

  /// Injectable printing service used by Print / Print Studio actions.
  PrintService get printService => _printService;

  /// Whether the active store entitlement removes all free-tier caps.
  bool get isProUnlocked => brushBundleUnlocked;

  /// Maximum canvas side in pixels for the active tier (Pro ceiling;
  /// Free limits are unit-aware via [fitsFreeCanvasLimits]).
  double get maxCanvasPixels =>
      brushBundleUnlocked ? maxArtboardPixels : kFreeMaxPixelSize.toDouble();

  /// Maximum export DPI for the active tier.
  double get maxExportDpi =>
      brushBundleUnlocked ? kMaxExportDpi : kFreeMaxExportDpi;

  /// Maximum number of custom palettes in a document, or null for unlimited.
  int? get customPaletteLimit => brushBundleUnlocked ? null : kFreeMaxPalettes;

  /// Maximum number of pages in a document, or null for unlimited.
  int? get pageLimit => brushBundleUnlocked ? null : kFreeMaxPages;

  /// Maximum number of imported custom fonts, or null for unlimited.
  int? get customFontLimit => brushBundleUnlocked ? null : kFreeMaxCustomFonts;

  bool get canAddPage =>
      brushBundleUnlocked || doc.pages.length < kFreeMaxPages;

  bool get canAddPalette =>
      brushBundleUnlocked || doc.palettes.length < kFreeMaxPalettes;

  void _syncFontEntitlement() {
    FontManager.instance.setProUnlocked(brushBundleUnlocked, owner: this);
  }

  /// Registers the branded Pro sheet presenter (owned by the app shell).
  void setProUpgradePresenter(ProUpgradePresenter? presenter) {
    _proUpgradePresenter = presenter;
  }

  Future<void> loadBrushBundleOffer() => _billing.loadOffer();

  Future<BillingActionResult> purchaseBrushBundle() => _runBillingAction(
    _billing.purchaseBrushBundle,
    successMessage: 'Arsiran Draw Pro unlocked.',
    celebrateUnlock: true,
  );

  Future<BillingActionResult> presentBrushBundlePaywall() => _runBillingAction(
    _billing.presentBrushBundlePaywall,
    successMessage: 'Arsiran Draw Pro unlocked.',
    celebrateUnlock: true,
  );

  Future<BillingActionResult> restoreBrushBundlePurchases() =>
      _runBillingAction(_billing.restorePurchases, celebrateUnlock: true);

  Future<BillingActionResult> openBrushBundleCustomerCenter() =>
      _runBillingAction(_billing.presentCustomerCenter);

  /// Purchases an add-on pack using the regular or Pro member-price SKU and
  /// downloads the owned bundle. New packs need no app-side constants.
  Future<BillingActionResult> purchasePack(RemotePack pack) async {
    final result = await _packs.purchasePack(pack, isPro: brushBundleUnlocked);
    if (_disposed) return result;
    String? message = result.message;
    switch (result.status) {
      case BillingActionStatus.success:
        message ??= '${pack.title} unlocked.';
      case BillingActionStatus.cancelled:
        message ??= 'Purchase cancelled.';
      case BillingActionStatus.pending:
        message ??= 'Purchase pending approval.';
      case BillingActionStatus.noPurchaseFound:
        message ??= 'No previous purchase was found.';
      case BillingActionStatus.unavailable:
        message ??= 'Purchases are not available.';
      case BillingActionStatus.error:
        message ??= 'Could not complete the purchase.';
    }
    if (message.isNotEmpty) showToast(message);
    return result;
  }

  /// Restores every store purchase (Pro and add-on packs) and downloads any
  /// owned pack content that is not cached on this device yet.
  Future<BillingActionResult> restoreAllPurchases() async {
    final result = await _billing.restorePurchases();
    if (_disposed) return result;
    await _packs.syncOwnedPacks();
    final message = result.message;
    if (message != null && message.isNotEmpty) showToast(message);
    return result;
  }

  /// Returns true when the Arsiran Draw Pro entitlement is active. When locked,
  /// presents the branded Pro sheet and reports the resulting access state.
  Future<bool> ensureBrushBundleUnlocked({String? reason}) async {
    if (brushBundleUnlocked) return true;
    final presenter = _proUpgradePresenter;
    if (presenter != null && billingAvailable) {
      await presenter(reason: reason);
      return brushBundleUnlocked;
    }
    await presentBrushBundlePaywall();
    return brushBundleUnlocked;
  }

  /// Shared gate for free-tier caps. Returns true when the action may proceed.
  Future<bool> ensureProFeatureUnlocked(String reason) async {
    if (brushBundleUnlocked) return true;
    final unlocked = await ensureBrushBundleUnlocked(reason: reason);
    return unlocked && !_disposed;
  }

  Future<BillingActionResult> _runBillingAction(
    Future<BillingActionResult> Function() action, {
    String? successMessage,
    bool celebrateUnlock = false,
  }) async {
    final wasUnlocked = brushBundleUnlocked;
    final result = await action();
    if (_disposed) return result;
    final newlyUnlocked =
        !wasUnlocked &&
        result.status == BillingActionStatus.success &&
        result.brushBundleUnlocked;
    if (newlyUnlocked) {
      _awaitingUnlockConfirmation = false;
    } else if (celebrateUnlock &&
        !wasUnlocked &&
        result.status == BillingActionStatus.pending &&
        !result.brushBundleUnlocked) {
      // Pending purchases unlock asynchronously via the billing listener.
      _awaitingUnlockConfirmation = true;
    }
    String? message;
    switch (result.status) {
      case BillingActionStatus.success:
        message = result.message;
        if (message == null &&
            result.brushBundleUnlocked &&
            successMessage != null) {
          message = successMessage;
        }
      case BillingActionStatus.cancelled:
        message = result.message ?? 'Purchase cancelled.';
      case BillingActionStatus.pending:
        message = result.message ?? 'Purchase pending approval.';
      case BillingActionStatus.noPurchaseFound:
        message =
            result.message ??
            'No previous Arsiran Draw Pro purchase was found.';
      case BillingActionStatus.unavailable:
        message = result.message ?? 'Purchases are not available.';
      case BillingActionStatus.error:
        message = result.message ?? 'Could not complete the purchase.';
    }
    if (message != null && message.isNotEmpty) {
      showToast(message, celebrate: celebrateUnlock && newlyUnlocked);
    }
    return result;
  }

  Future<void> updateSettings(AppSettings next) async {
    final gridChanged = (gridSize - next.gridSize).abs() > 1e-6;
    settings = next;
    gridSize = next.gridSize;
    settingsNotifier.value = next;
    if (gridChanged) _requestDocumentRepaint();
    notifyListeners();
    await _settingsStore.persistSettings(settings);
  }

  Future<void> setGridSize(double size) =>
      updateSettings(settings.copyWith(gridSize: normalizeGridSize(size)));

  Set<String> _desiredPushTopics() {
    final topics = <String>{arsiranPushUpdatesTopic};
    if (isProUnlocked) topics.add(arsiranPushProTopic);
    final catalog = _packs.catalog;
    var ownedPacks = 0;
    for (final pack in catalog) {
      if (_packs.owns(pack)) ownedPacks++;
    }
    if (ownedPacks >= arsiranPushPackCollectorMinPacks) {
      topics.add(arsiranPushPackCollectorsTopic);
    }
    return topics;
  }

  Future<void> _syncPushTopics() async {
    if (_disposed || !settings.pushNotificationsEnabled || !_push.isAvailable) {
      return;
    }
    final desired = _desiredPushTopics();
    final stale = _pushSubscribedTopics.difference(desired).toList();
    for (final topic in stale) {
      try {
        await _push.unsubscribeFromTopic(topic);
      } catch (error) {
        debugPrint('Could not unsubscribe push topic "$topic": $error');
      }
      if (_disposed) return;
      _pushSubscribedTopics.remove(topic);
    }
    for (final topic in desired) {
      if (_pushSubscribedTopics.contains(topic)) continue;
      await _push.subscribeToTopic(topic);
      if (_disposed) return;
      _pushSubscribedTopics.add(topic);
    }
  }

  Future<void> _syncPushTopicsOnce() {
    final existing = _pushTopicSyncFuture;
    if (existing != null) return existing;
    late final Future<void> tracked;
    tracked = _syncPushTopics().whenComplete(() {
      if (identical(_pushTopicSyncFuture, tracked)) {
        _pushTopicSyncFuture = null;
      }
    });
    _pushTopicSyncFuture = tracked;
    return tracked;
  }

  void _refreshPushSegmentTopics() {
    if (_disposed || !initialized) return;
    if (!settings.pushNotificationsEnabled || !_push.isAvailable) return;
    if (setEquals(_desiredPushTopics(), _pushSubscribedTopics)) return;
    if (_pushRetryTimer != null) return;
    if (_pushTopicSyncRunning) {
      _pushTopicSyncAgain = true;
      return;
    }
    unawaited(_runPushTopicRefresh());
  }

  Future<void> _runPushTopicRefresh() async {
    _pushTopicSyncRunning = true;
    try {
      do {
        _pushTopicSyncAgain = false;
        await _syncPushTopicsOnce();
        if (_disposed) return;
        _pushActive = true;
        _cancelPushRetry();
        if (!_disposed) notifyListeners();
        debugPrint(
          'Push notification topics synced: '
          '${_pushSubscribedTopics.toList()}',
        );
      } while (_pushTopicSyncAgain &&
          !_disposed &&
          settings.pushNotificationsEnabled &&
          _push.isAvailable);
    } catch (error) {
      debugPrint('Could not sync push notification topics: $error');
      if (!_disposed && _isRetryablePushError(error)) {
        _schedulePushRetry();
      }
    } finally {
      _pushTopicSyncRunning = false;
      if (_pushTopicSyncAgain &&
          !_disposed &&
          settings.pushNotificationsEnabled &&
          _push.isAvailable &&
          _pushRetryTimer == null) {
        _pushTopicSyncAgain = false;
        _refreshPushSegmentTopics();
      }
    }
  }

  Future<void> _restorePushNotifications() async {
    if (!settings.pushNotificationsEnabled) return;
    if (!_push.isAvailable) {
      await _cancelPushNotifications();
      if (!_disposed) {
        await updateSettings(
          settings.copyWith(pushNotificationsEnabled: false),
        );
      }
      return;
    }
    final ready = await _push.initialize();
    if (!ready || _disposed) return;
    final granted = await _push.requestPermission();
    if (_disposed) return;
    if (!granted) {
      await _cancelPushNotifications();
      if (!_disposed) {
        await updateSettings(
          settings.copyWith(pushNotificationsEnabled: false),
        );
      }
      return;
    }
    try {
      await _syncPushTopicsOnce();
      if (_disposed) return;
      _pushActive = true;
      _cancelPushRetry();
    } catch (error) {
      debugPrint('Could not restore push notifications: $error');
      if (!_disposed && _isRetryablePushError(error)) {
        _schedulePushRetry();
      }
    }
  }

  bool _isRetryablePushError(Object error) {
    if (error is TimeoutException) return true;
    final details = error.toString().toLowerCase();
    return details.contains('service_not_available') ||
        details.contains('network') ||
        details.contains('unavailable') ||
        details.contains('offline');
  }

  void _cancelPushRetry() {
    final timer = _pushRetryTimer;
    _pushRetryTimer = null;
    timer?.cancel();
    _pushRetryAttempt = 0;
  }

  void _schedulePushRetry() {
    if (_disposed || !settings.pushNotificationsEnabled || !_push.isAvailable) {
      return;
    }
    if (_pushRetryAttempt >= _kPushRetryMaxAttempts) return;
    _pushRetryTimer?.cancel();
    final attempt = ++_pushRetryAttempt;
    _pushRetryTimer = Timer(_pushRetryDelay * attempt, () {
      _pushRetryTimer = null;
      if (_disposed || !settings.pushNotificationsEnabled) return;
      unawaited(_retryPushSubscription());
    });
  }

  Future<void> _retryPushSubscription() async {
    if (_disposed || !settings.pushNotificationsEnabled || !_push.isAvailable) {
      return;
    }
    try {
      await _syncPushTopicsOnce();
      if (_disposed) return;
      _cancelPushRetry();
      _pushActive = true;
      debugPrint(
        'Push notification topics ready: ${_pushSubscribedTopics.toList()}',
      );
      if (_pushPendingConfirmation) {
        _pushPendingConfirmation = false;
        if (!_disposed) showToast('Push notifications enabled');
      }
      if (!_disposed) notifyListeners();
    } catch (error) {
      debugPrint('Push notification topic retry failed: $error');
      if (_disposed) return;
      if (_isRetryablePushError(error)) {
        _schedulePushRetry();
      }
    }
  }

  Future<void> _cancelPushNotifications() async {
    _cancelPushRetry();
    _pushPendingConfirmation = false;
    final topics = _pushSubscribedTopics.toList();
    final wasActive =
        _pushActive || settings.pushNotificationsEnabled || topics.isNotEmpty;
    _pushActive = false;
    _pushSubscribedTopics.clear();
    if (!wasActive) return;
    final toUnsubscribe = topics.isEmpty
        ? const <String>[arsiranPushUpdatesTopic]
        : topics;
    for (final topic in toUnsubscribe) {
      try {
        await _push.unsubscribeFromTopic(topic);
      } catch (error) {
        debugPrint('Could not unsubscribe from push topic "$topic": $error');
      }
    }
  }

  /// Enables or disables optional Arsiran Draw announcements. Enabling requests
  /// OS notification permission and subscribes this device to the FCM topic.
  Future<void> setPushNotificationsEnabled(bool enabled) async {
    if (_disposed || pushNotificationsBusy) return;
    if (!enabled) {
      final wasEnabled = settings.pushNotificationsEnabled || _pushActive;
      await _cancelPushNotifications();
      if (!_disposed) {
        await updateSettings(
          settings.copyWith(pushNotificationsEnabled: false),
        );
      }
      if (wasEnabled && !_disposed) showToast('Push notifications disabled');
      return;
    }
    if (!_push.isAvailable) {
      showToast(
        'Push notifications are not supported on this device. On Android, '
        'Google Play services is required.',
      );
      return;
    }
    pushNotificationsBusy = true;
    notifyListeners();
    try {
      final ready = await _push.initialize();
      if (!ready) {
        if (!_disposed) {
          showToast(
            'Push notifications are not available right now. Check Google '
            'Play services and your internet connection, then try again.',
          );
        }
        return;
      }
      final granted = await _push.requestPermission();
      if (!granted) {
        if (!_disposed) {
          showToast(
            'Notification permission was not granted. Enable notifications '
            'for Arsiran Draw in system settings.',
          );
        }
        return;
      }
      await updateSettings(settings.copyWith(pushNotificationsEnabled: true));
      if (_disposed) return;
      await _syncPushTopicsOnce();
      if (_disposed) return;
      _pushActive = true;
      _pushPendingConfirmation = false;
      _cancelPushRetry();
      if (!_disposed) showToast('Push notifications enabled');
    } catch (error) {
      debugPrint('Could not enable push notifications: $error');
      if (_disposed) return;
      if (_isRetryablePushError(error)) {
        if (!settings.pushNotificationsEnabled) {
          await updateSettings(
            settings.copyWith(pushNotificationsEnabled: true),
          );
        }
        if (_disposed) return;
        _pushActive = false;
        _pushPendingConfirmation = true;
        _schedulePushRetry();
        showToast(
          'Notifications enabled - finishing Google Play services setup in '
          'the background...',
        );
      } else {
        if (settings.pushNotificationsEnabled) {
          await updateSettings(
            settings.copyWith(pushNotificationsEnabled: false),
          );
        }
        if (!_disposed) showToast(_pushEnableErrorMessage(error));
      }
    } finally {
      pushNotificationsBusy = false;
      if (!_disposed) notifyListeners();
    }
  }

  String _pushEnableErrorMessage(Object error) {
    final details = error.toString().toLowerCase();
    if (error is TimeoutException ||
        details.contains('service_not_available')) {
      return 'Push notifications could not connect to Google Play services. '
          'Update Google Play services and check your internet connection, '
          'then try again.';
    }
    if (details.contains('network') ||
        details.contains('unavailable') ||
        details.contains('offline')) {
      return 'Push notifications need an internet connection. Check your '
          'connection and try again.';
    }
    return 'Could not enable push notifications';
  }

  Future<void> resetAllSettings() async {
    if (settings.pushNotificationsEnabled || _pushActive) {
      await _cancelPushNotifications();
    }
    // Preserve user-created presets, onboarding/first-export milestones, and
    // access-code unlock; reset the rating-prompt counters so Reset Settings
    // restarts the 1st/10th/100th/200th prompt schedule.
    await updateSettings(
      AppSettings(
        exportPresets: settings.exportPresets,
        customCanvasPresets: settings.customCanvasPresets,
        onboardingSeen: settings.onboardingSeen,
        firstExportSeen: settings.firstExportSeen,
        accessCodeUnlocked: settings.accessCodeUnlocked,
      ),
    );
    showToast('Settings reset to defaults');
  }

  /// Verifies an access code through [AccessCodeService] and, when active,
  /// unlocks Arsiran Draw Pro locally (persisted in app settings).
  Future<AccessCodeResult> redeemAccessCode(String code) async {
    if (_disposed) {
      return const AccessCodeResult.unavailable(
        'Access code verification is not available in this build.',
      );
    }
    final result = await _accessCode.verifyCode(code);
    if (!result.isValid || _disposed) return result;
    if (!settings.accessCodeUnlocked) {
      await updateSettings(settings.copyWith(accessCodeUnlocked: true));
      _syncFontEntitlement();
      if (!_disposed) notifyListeners();
      _refreshPushSegmentTopics();
    }
    showToast(
      'Access code accepted · Arsiran Draw Pro unlocked',
      celebrate: true,
    );
    return result;
  }

  /// True until the user completes the first-launch onboarding walkthrough.
  bool get showOnboarding => showWelcome && !settings.onboardingSeen;

  Future<void> completeOnboarding() async {
    if (settings.onboardingSeen) return;
    await updateSettings(settings.copyWith(onboardingSeen: true));
  }

  Future<void> setDefaultUnit(LengthUnit? unit) => updateSettings(
    settings.copyWith(defaultUnit: unit, clearDefaultUnit: unit == null),
  );

  Future<void> setDefaultDpi(int? dpi) async {
    if (dpi != null &&
        dpi > kFreeMaxExportDpi &&
        !await ensureProFeatureUnlocked(
          'Free resolution is limited to ${kFreeMaxExportDpi.round()} DPI. '
          'Unlock higher resolution with Arsiran Draw Pro.',
        )) {
      return;
    }
    await updateSettings(
      settings.copyWith(defaultDpi: dpi, clearDefaultDpi: dpi == null),
    );
  }

  Future<void> setThemePreference(AppThemePreference theme) =>
      updateSettings(settings.copyWith(theme: theme));

  Future<void> setAccentColor(String? color) {
    final normalized = normalizeAccentHex(color);
    return updateSettings(
      settings.copyWith(
        accentColor: normalized,
        clearAccentColor: normalized == null,
      ),
    );
  }

  Future<void> setVisualEffects(bool enabled) =>
      updateSettings(settings.copyWith(visualEffects: enabled));

  Future<void> setToolbarItems(Iterable<String> ids) => updateSettings(
    settings.copyWith(toolbarItems: normalizeToolbarItemIds(ids)),
  );

  Future<void> setToolbarItemVisible(String id, bool visible) {
    if (!allToolbarItemIds.contains(id)) return Future<void>.value();
    final enabled = settings.visibleToolbarItems.toSet();
    if (visible) {
      enabled.add(id);
    } else {
      enabled.remove(id);
    }
    return setToolbarItems(enabled);
  }

  Future<void> selectAllToolbarItems() => setToolbarItems(allToolbarItemIds);

  Future<bool> _ensureExportProAccess(String reason) async {
    if (brushBundleUnlocked) return true;
    final unlocked = await ensureBrushBundleUnlocked(reason: reason);
    return unlocked && !_disposed;
  }

  /// Saves or updates the named export preset. Pro-gated through the
  /// Arsiran Draw Pro entitlement; returns false if the sheet was dismissed.
  Future<bool> saveExportPreset({
    required String name,
    required ExportFormat format,
    required double dpi,
    ExportOptions options = const ExportOptions(),
  }) async {
    final unlocked = await _ensureExportProAccess(
      'Save export presets and unlock Pro production tools.',
    );
    if (!unlocked) return false;
    final trimmed = normalizePresetName(name, fallback: 'Export Preset');
    final existing = settings.exportPresets;
    final replaceIndex = existing.indexWhere(
      (preset) => preset.name.toLowerCase() == trimmed.toLowerCase(),
    );
    final preset = ExportPreset(
      id: replaceIndex >= 0 ? existing[replaceIndex].id : uid('export-preset'),
      name: trimmed,
      format: format,
      dpi: sanitizeDpi(dpi),
      options: options.normalized(),
    );
    final next = List<ExportPreset>.from(existing);
    if (replaceIndex >= 0) {
      next[replaceIndex] = preset;
    } else {
      if (next.length >= kMaxExportPresets) next.removeAt(0);
      next.add(preset);
    }
    await updateSettings(settings.copyWith(exportPresets: next));
    if (!_disposed) showToast('Export preset saved');
    return true;
  }

  Future<void> deleteExportPreset(String id) async {
    if (!settings.exportPresets.any((preset) => preset.id == id)) return;
    await updateSettings(
      settings.copyWith(
        exportPresets: settings.exportPresets
            .where((preset) => preset.id != id)
            .toList(),
      ),
    );
    if (!_disposed) showToast('Export preset removed');
  }

  /// Saves or updates a custom canvas size preset. Pro-gated through the
  /// Arsiran Draw Pro entitlement; returns false if the sheet was dismissed.
  Future<bool> saveCustomSizePreset({
    required String name,
    required double width,
    required double height,
    LengthUnit unit = LengthUnit.px,
    double dpi = defaultDpi,
  }) async {
    final unlocked = await _ensureExportProAccess(
      'Save custom canvas size presets with Arsiran Draw Pro.',
    );
    if (!unlocked) return false;
    final trimmed = normalizePresetName(name, fallback: 'Custom Size');
    final safeWidth = width.isFinite
        ? width.clamp(minArtboardPixels, maxArtboardPixels).toDouble()
        : 1080.0;
    final safeHeight = height.isFinite
        ? height.clamp(minArtboardPixels, maxArtboardPixels).toDouble()
        : 1080.0;
    final existing = settings.customCanvasPresets;
    final replaceIndex = existing.indexWhere(
      (preset) => preset.name.toLowerCase() == trimmed.toLowerCase(),
    );
    final preset = CustomCanvasPreset(
      id: replaceIndex >= 0 ? existing[replaceIndex].id : uid('canvas-preset'),
      name: trimmed,
      width: safeWidth,
      height: safeHeight,
      unit: unit,
      dpi: sanitizeDpi(dpi),
    );
    final next = List<CustomCanvasPreset>.from(existing);
    if (replaceIndex >= 0) {
      next[replaceIndex] = preset;
    } else {
      if (next.length >= kMaxCustomSizePresets) next.removeAt(0);
      next.add(preset);
    }
    await updateSettings(settings.copyWith(customCanvasPresets: next));
    if (!_disposed) showToast('Size preset saved');
    return true;
  }

  Future<void> deleteCustomSizePreset(String id) async {
    if (!settings.customCanvasPresets.any((preset) => preset.id == id)) return;
    await updateSettings(
      settings.copyWith(
        customCanvasPresets: settings.customCanvasPresets
            .where((preset) => preset.id != id)
            .toList(),
      ),
    );
    if (!_disposed) showToast('Size preset removed');
  }

  Future<void> clearAllToolbarItems() => setToolbarItems(const <String>[]);

  void resetSelectedPerspective() {
    final obj = selectedObject;
    if (obj == null || obj.style.perspectiveCorners == null) return;
    commitObjectChange(
      obj.copyBase(style: obj.style.copyWith(clearPerspective: true)),
    );
  }

  void showToast(String message, {bool celebrate = false, Duration? duration}) {
    toast = message;
    toastCelebrate = celebrate;
    _toastTimer?.cancel();
    _toastTimer = Timer(
      duration ??
          (celebrate
              ? const Duration(milliseconds: 2600)
              : const Duration(milliseconds: 1800)),
      () {
        toast = null;
        toastCelebrate = false;
        notifyListeners();
      },
    );
    notifyListeners();
  }

  void _scheduleAutosave() {
    if (!hasActiveCanvas) return;
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(const Duration(milliseconds: 220), () {
      projects = upsertSavedProject(projects, doc);
      unawaited(_store.persistSavedProjects(projects));
    });
  }

  Future<void> _saveProjectsNow() async {
    _autosaveTimer?.cancel();
    projects = upsertSavedProject(projects, doc);
    await _store.persistSavedProjects(projects);
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (_previewActive) return;
    super.notifyListeners();
  }

  void _setDoc(
    VectorDocument next, {
    bool recordHistory = true,
    bool autosave = true,
  }) {
    final synced = next.syncActivePage();
    if (_previewActive) {
      doc = synced;
      _ensureActiveLayer();
      if (autosave) _scheduleAutosave();
      _requestDocumentRepaint();
      _requestCanvasRepaint();
      return;
    }
    if (recordHistory) {
      historyPast = [...historyPast, doc];
      if (historyPast.length > maxHistory) {
        historyPast = historyPast.sublist(historyPast.length - maxHistory);
      }
      historyFuture = [];
    }
    doc = synced;
    _ensureActiveLayer();
    if (autosave) _scheduleAutosave();
    _requestDocumentRepaint();
    notifyListeners();
  }

  void _ensureActiveLayer() {
    if (doc.layers.isEmpty) {
      activeLayerId = '';
    } else if (!doc.layers.any((l) => l.id == activeLayerId)) {
      activeLayerId = doc.layers.last.id;
    }
  }

  void commitDoc(VectorDocument next, {bool recordHistory = true}) =>
      _setDoc(next, recordHistory: recordHistory);

  void previewObject(VectorObject updated) {
    _batchSnapshot ??= doc;
    doc = doc.copyWith(
      objects: doc.objects
          .map((o) => o.id == updated.id ? updated : o)
          .toList(),
    );
    _scheduleAutosave();
    _requestDocumentRepaint();
    _requestCanvasRepaint();
  }

  void previewObjects(List<VectorObject> updatedList) {
    final byId = {for (final o in updatedList) o.id: o};
    _batchSnapshot ??= doc;
    doc = doc.copyWith(
      objects: doc.objects.map((o) => byId[o.id] ?? o).toList(),
    );
    _scheduleAutosave();
    _requestDocumentRepaint();
    _requestCanvasRepaint();
  }

  void beginHistoryBatch() {
    _batchSnapshot ??= doc;
    _previewActive = true;
  }

  void finishHistoryBatch() {
    final snapshot = _batchSnapshot;
    _batchSnapshot = null;
    _previewActive = false;
    if (snapshot != null && !identical(snapshot, doc)) {
      historyPast = [...historyPast, snapshot];
      if (historyPast.length > maxHistory) {
        historyPast = historyPast.sublist(historyPast.length - maxHistory);
      }
      historyFuture = [];
    }
    notifyListeners();
  }

  void cancelHistoryBatch() {
    final snapshot = _batchSnapshot;
    _batchSnapshot = null;
    _previewActive = false;
    if (snapshot != null) {
      doc = snapshot;
      _requestDocumentRepaint();
      _requestCanvasRepaint();
    }
    _scheduleAutosave();
    notifyListeners();
  }

  void commitObjectChange(VectorObject updated, {bool recordHistory = true}) {
    _setDoc(
      doc.copyWith(
        objects: doc.objects
            .map((o) => o.id == updated.id ? updated : o)
            .toList(),
      ),
      recordHistory: recordHistory,
    );
  }

  void undo() {
    if (historyPast.isEmpty) return;
    final previous = historyPast.last;
    historyPast = historyPast.sublist(0, historyPast.length - 1);
    historyFuture = [doc, ...historyFuture];
    if (historyFuture.length > maxHistory) {
      historyFuture = historyFuture.sublist(0, maxHistory);
    }
    _batchSnapshot = null;
    doc = previous;
    _ensureActiveLayer();
    _scheduleAutosave();
    _requestDocumentRepaint();
    showToast('Undo');
  }

  void redo() {
    if (historyFuture.isEmpty) return;
    final next = historyFuture.first;
    historyFuture = historyFuture.sublist(1);
    historyPast = [...historyPast, doc];
    if (historyPast.length > maxHistory) {
      historyPast = historyPast.sublist(historyPast.length - maxHistory);
    }
    _batchSnapshot = null;
    doc = next;
    _ensureActiveLayer();
    _scheduleAutosave();
    _requestDocumentRepaint();
    showToast('Redo');
  }

  // Project lifecycle -----------------------------------------------------------------

  Future<void> openProjectFromSaved(SavedProject project) =>
      openDocument(project.doc);

  Future<void> openDocument(VectorDocument targetDoc) async {
    final normalized = targetDoc.id.isEmpty
        ? targetDoc.copyWith(id: uid('doc'))
        : targetDoc;
    doc = normalized;
    _requestDocumentRepaint();
    _requestCanvasRepaint();
    historyPast = [];
    historyFuture = [];
    _batchSnapshot = null;
    activeLayerId = normalized.layers.isNotEmpty
        ? normalized.layers.last.id
        : '';
    selectedObjectIds = [];
    selectedNodeId = null;
    multiSelectMode = false;
    editingTextId = null;
    penDraft = null;
    contextMenu = null;
    activeTool = ToolId.select;
    hasActiveCanvas = true;
    showWelcome = false;
    // Opening a file, template, or saved project directly means the user is
    // already working, so don't replay onboarding on their next normal launch.
    if (!settings.onboardingSeen) {
      settings = settings.copyWith(onboardingSeen: true);
      settingsNotifier.value = settings;
      await _settingsStore.persistSettings(settings);
    }
    projects = upsertSavedProject(projects, normalized);
    await _store.persistSavedProjects(projects);
    fitToScreen(doc);
    notifyListeners();
  }

  Future<void> returnToWelcome() async {
    if (hasActiveCanvas) await _saveProjectsNow();
    editingTextId = null;
    penDraft = null;
    contextMenu = null;
    showWelcome = true;
    notifyListeners();
  }

  void resumeCanvas() {
    showWelcome = false;
    fitToScreen(doc);
    notifyListeners();
  }

  Future<void> createFromTemplate(ProjectTemplate template) =>
      openDocument(template.createDocument());

  /// Opens a template, presenting the Pro paywall first when the template is
  /// part of the Pro job library and the entitlement is not active yet.
  Future<bool> openTemplate(ProjectTemplate template) async {
    if (template.isPro && !brushBundleUnlocked) {
      final unlocked = await ensureBrushBundleUnlocked(
        reason: 'Unlock "${template.title}" and the full Pro template library.',
      );
      if (!unlocked || _disposed) return false;
    }
    final entitlement = template.requiredEntitlement;
    if (template.isAddOnPack &&
        entitlement != null &&
        entitlement.isNotEmpty &&
        !_billing.hasEntitlement(entitlement)) {
      showToast('This add-on pack is not active on this store account.');
      return false;
    }
    await createFromTemplate(template);
    return true;
  }

  /// Opens a template from a downloaded add-on pack after checking its
  /// entitlement. Existing projects using pack templates still open normally.
  Future<bool> openPackTemplate(ProjectTemplate template) async {
    if (!template.isAddOnPack) return openTemplate(template);
    return openTemplate(template);
  }

  /// Opens a Pro vector pack as a new canvas containing editable elements and
  /// its curated palette. Pro-gated like Pro templates.
  Future<bool> openProPack(ProVectorPack pack) async {
    if (!brushBundleUnlocked) {
      final unlocked = await ensureBrushBundleUnlocked(
        reason: 'Unlock "${pack.name}" and all Pro vector packs.',
      );
      if (!unlocked || _disposed) return false;
    }
    await openDocument(buildProPackDocument(pack));
    return true;
  }

  Future<void> createCustomProject({
    required String name,
    required double width,
    required double height,
    required String backgroundColor,
    required bool transparentBackground,
    LengthUnit unit = LengthUnit.px,
    double? dpi,
    RotationUnit rotationUnit = RotationUnit.deg,
  }) async {
    if (width < minArtboardPixels ||
        width > maxArtboardPixels ||
        height < minArtboardPixels ||
        height > maxArtboardPixels) {
      showToast(
        'Canvas dimensions must be ${minArtboardPixels.round()}–${maxArtboardPixels.round()} px per side',
      );
      return;
    }
    final tierDefaultDpi = brushBundleUnlocked ? defaultDpi : kFreeDefaultDpi;
    final requestedDpi = dpi != null && dpi.isFinite && dpi > 0
        ? sanitizeDpi(dpi)
        : sanitizeDpi(tierDefaultDpi);
    final pixelBased = isPixelBasedUnit(unit);
    final needsCanvasPro = !fitsFreeCanvasLimits(
      widthPx: width,
      heightPx: height,
      unit: unit,
      dpi: requestedDpi,
    );
    final needsDpiPro = !pixelBased && requestedDpi > kFreeMaxExportDpi;
    if ((needsCanvasPro || needsDpiPro) && !brushBundleUnlocked) {
      final String reason;
      if (needsCanvasPro && needsDpiPro) {
        reason =
            'Free canvases are limited to '
            '${freeCanvasSizeLimitSummary(unit)} at up to '
            '${kFreeMaxExportDpi.round()} DPI. Unlock larger canvases and '
            'higher resolution with Arsiran Draw Pro.';
      } else if (needsCanvasPro) {
        reason = freeCanvasLimitReason(unit);
      } else {
        reason =
            'Free resolution is limited to ${kFreeMaxExportDpi.round()} DPI. '
            'Unlock higher resolution with Arsiran Draw Pro.';
      }
      if (!await ensureProFeatureUnlocked(reason)) return;
    }
    final base = createBlankDocument(width, height);
    final fresh = base.copyWith(
      name: name.trim().isEmpty ? 'Untitled Artwork' : name.trim(),
      artboard: base.artboard.copyWith(
        backgroundColor: backgroundColor,
        transparentBackground: transparentBackground,
        unit: unit,
        dpi: requestedDpi,
        rotationUnit: rotationUnit,
      ),
    );
    return openDocument(fresh);
  }

  void _resetPageInteractionState() {
    selectedObjectIds = [];
    selectedNodeId = null;
    multiSelectMode = false;
    editingTextId = null;
    penDraft = null;
    contextMenu = null;
    _batchSnapshot = null;
    historyPast = [];
    historyFuture = [];
  }

  Future<bool> createPage({
    required String name,
    required double width,
    required double height,
  }) async {
    final synced = doc.syncActivePage();
    if (synced.pages.length >= kFreeMaxPages &&
        !await ensureProFeatureUnlocked(
          'Free projects support up to $kFreeMaxPages pages. Unlock unlimited '
          'pages with Arsiran Draw Pro.',
        )) {
      return false;
    }
    final pixelBased = isPixelBasedUnit(synced.artboard.unit);
    final needsDpiPro = !pixelBased && synced.artboard.dpi > kFreeMaxExportDpi;
    final needsCanvasPro = !fitsFreeCanvasLimits(
      widthPx: width,
      heightPx: height,
      unit: synced.artboard.unit,
      dpi: synced.artboard.dpi,
    );
    if ((needsCanvasPro || needsDpiPro) &&
        !await ensureProFeatureUnlocked(
          needsDpiPro
              ? 'Free resolution is limited to ${kFreeMaxExportDpi.round()} DPI. Unlock higher resolution with Arsiran Draw Pro.'
              : freeCanvasLimitReason(synced.artboard.unit),
        )) {
      return false;
    }
    final maxSide = maxArtboardPixels;
    final safeWidth = width.clamp(minArtboardPixels, maxSide).toDouble();
    final safeHeight = height.clamp(minArtboardPixels, maxSide).toDouble();
    final layerId = uid('layer');
    final trimmed = name.trim();
    final page = DocumentPage(
      id: uid('page'),
      name: trimmed.isEmpty ? 'Page ${synced.pages.length + 1}' : trimmed,
      artboard: synced.artboard.copyWith(width: safeWidth, height: safeHeight),
      layers: [Layer(id: layerId, name: 'Layer 1')],
      objects: const [],
      guides: const [],
    );
    _resetPageInteractionState();
    activeTool = ToolId.select;
    activeLayerId = layerId;
    final pages = [...synced.pages, page];
    _setDoc(
      synced.copyWith(
        pages: pages,
        activePageIndex: pages.length - 1,
        artboard: page.artboard,
        layers: page.layers,
        objects: page.objects,
        guides: page.guides,
      ),
      recordHistory: false,
    );
    fitToScreen(doc);
    showToast('${page.name} created');
    return true;
  }

  /// Inserts a copy of [pageId] immediately after the source page and selects
  /// it. Copies the page artboard, layers, objects, and guides with fresh IDs
  /// and respects the Free page limit.
  Future<bool> duplicatePage(String pageId) async {
    final synced = doc.syncActivePage();
    final sourceIndex = synced.pages.indexWhere((p) => p.id == pageId);
    if (sourceIndex < 0) return false;
    if (synced.pages.length >= kFreeMaxPages &&
        !await ensureProFeatureUnlocked(
          'Free projects support up to $kFreeMaxPages pages. Unlock unlimited '
          'pages with Arsiran Draw Pro.',
        )) {
      return false;
    }
    final source = synced.pages[sourceIndex];
    final layerIdMap = {
      for (final layer in source.layers) layer.id: uid('layer'),
    };
    final newLayers = source.layers
        .map((layer) => layer.copyWith(id: layerIdMap[layer.id]))
        .toList();
    if (newLayers.isEmpty) {
      newLayers.add(Layer(id: uid('layer'), name: 'Layer 1'));
    }
    final objectIdMap = {
      for (final object in source.objects)
        object.id: uid(object is GroupObject ? 'grp' : 'obj'),
    };
    final newObjects = source.objects.map((object) {
      final clone = VectorObject.fromJson(
        Map<String, dynamic>.from(object.toJson()),
      );
      final mappedClip = object.clipParentId == null
          ? null
          : objectIdMap[object.clipParentId];
      final mappedGroup = object.groupParentId == null
          ? null
          : objectIdMap[object.groupParentId];
      return clone.copyBase(
        id: objectIdMap[object.id],
        layerId: layerIdMap[object.layerId] ?? newLayers.first.id,
        clipParentId: mappedClip,
        groupParentId: mappedGroup,
        clearClipParent: object.clipParentId == null || mappedClip == null,
        clearGroupParent: object.groupParentId == null || mappedGroup == null,
      );
    }).toList();
    final newGuides = source.guides
        .map((guide) => guide.copyWith(id: uid('guide')))
        .toList();
    final page = DocumentPage(
      id: uid('page'),
      name: '${source.name} Copy',
      artboard: source.artboard,
      layers: newLayers,
      objects: newObjects,
      guides: newGuides,
    );
    final insertIndex = sourceIndex + 1;
    final pages = [...synced.pages]..insert(insertIndex, page);
    _resetPageInteractionState();
    activeTool = ToolId.select;
    activeLayerId = newLayers.last.id;
    _setDoc(
      synced.copyWith(
        pages: pages,
        activePageIndex: insertIndex,
        artboard: page.artboard,
        layers: page.layers,
        objects: page.objects,
        guides: page.guides,
      ),
      recordHistory: false,
    );
    fitToScreen(doc);
    showToast('${page.name} created');
    return true;
  }

  void selectPage(int index) {
    final synced = doc.syncActivePage();
    if (index < 0 || index >= synced.pages.length) return;
    if (index == synced.activePageIndex) return;
    final page = synced.pages[index];
    _resetPageInteractionState();
    activeTool = ToolId.select;
    activeLayerId = page.layers.isNotEmpty ? page.layers.last.id : '';
    _setDoc(
      synced.copyWith(
        pages: synced.pages,
        activePageIndex: index,
        artboard: page.artboard,
        layers: page.layers,
        objects: page.objects,
        guides: page.guides,
      ),
      recordHistory: false,
    );
    fitToScreen(doc);
    notifyListeners();
  }

  void selectPreviousPage() {
    final index = doc.activePageIndex;
    if (index > 0) selectPage(index - 1);
  }

  void selectNextPage() {
    final index = doc.activePageIndex;
    if (index < doc.pages.length - 1) selectPage(index + 1);
  }

  void renamePage(String pageId, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final synced = doc.syncActivePage();
    if (!synced.pages.any((p) => p.id == pageId)) return;
    final pages = synced.pages
        .map((p) => p.id == pageId ? p.copyWith(name: trimmed) : p)
        .toList();
    commitDoc(synced.copyWith(pages: pages));
  }

  void deletePage(String pageId) {
    final synced = doc.syncActivePage();
    if (synced.pages.length <= 1) {
      showToast('At least one page is required');
      return;
    }
    final targetIndex = synced.pages.indexWhere((p) => p.id == pageId);
    if (targetIndex < 0) return;
    final pages = [...synced.pages]..removeAt(targetIndex);
    var nextIndex = synced.activePageIndex;
    final deletingActive = targetIndex == nextIndex;
    if (targetIndex < nextIndex) nextIndex--;
    if (nextIndex >= pages.length) nextIndex = pages.length - 1;
    final active = pages[nextIndex];
    if (deletingActive) {
      _resetPageInteractionState();
      activeTool = ToolId.select;
      activeLayerId = active.layers.isNotEmpty ? active.layers.last.id : '';
    }
    _setDoc(
      synced.copyWith(
        pages: pages,
        activePageIndex: nextIndex,
        artboard: active.artboard,
        layers: active.layers,
        objects: active.objects,
        guides: active.guides,
      ),
      recordHistory: false,
    );
    if (deletingActive) fitToScreen(doc);
    showToast('Page deleted');
  }

  Future<void> duplicateSavedProject(String projectId) async {
    final target = projects.where((p) => p.id == projectId).firstOrNull;
    if (target == null) return;
    final cloneDoc = VectorDocument.fromJson(
      Map<String, dynamic>.from(target.doc.toJson()),
    ).copyWith(id: uid('doc'), name: '${target.doc.name} Copy');
    final now = DateTime.now().millisecondsSinceEpoch;
    projects = [
      SavedProject(
        id: cloneDoc.id,
        doc: cloneDoc,
        createdAt: now,
        updatedAt: now,
      ),
      ...projects,
    ];
    await _store.persistSavedProjects(projects);
    showToast('Project duplicated');
  }

  Future<void> deleteSavedProject(String projectId) async {
    projects = projects.where((p) => p.id != projectId).toList();
    if (doc.id == projectId) hasActiveCanvas = false;
    await _store.persistSavedProjects(projects);
    notifyListeners();
  }

  Future<void> importProjectFromFile() async {
    try {
      final imported = await _files.pickImportProject();
      if (imported == null) return;
      final id =
          imported.id.isNotEmpty && !projects.any((p) => p.id == imported.id)
          ? imported.id
          : uid('doc');
      await openDocument(imported.copyWith(id: id));
    } catch (e) {
      showToast('Could not read project JSON file');
    }
  }

  String _googleDriveBaseName(String filename) {
    final dot = filename.lastIndexOf('.');
    final base = (dot > 0 ? filename.substring(0, dot) : filename).trim();
    return base.isEmpty ? 'Untitled Artwork' : base;
  }

  void _showGoogleDriveError(
    Object error, {
    String fallback = 'Could not complete the Google Drive request',
  }) {
    if (_disposed) return;
    if (error is GoogleDriveException) {
      if (error.cancelled) return;
      showToast(error.message);
      return;
    }
    showToast(fallback);
  }

  /// Returns the linked Google Drive account without prompting sign-in, or
  /// null when no account is linked / Drive is unavailable.
  Future<GoogleDriveAccountInfo?> googleDriveAccount() async {
    if (_disposed || !_googleDrive.isAvailable) return null;
    try {
      return await _googleDrive.currentAccount();
    } catch (_) {
      return null;
    }
  }

  Future<bool> unlinkGoogleDriveAccount() async {
    if (_disposed) return false;
    try {
      await _googleDrive.signOut();
      if (!_disposed) showToast('Google Drive account unlinked');
      return true;
    } catch (error) {
      _showGoogleDriveError(
        error,
        fallback: 'Could not unlink Google Drive account',
      );
      return false;
    }
  }

  /// Opens a Google Drive project JSON or importable artwork as a project.
  /// Project JSON replaces the current document; images/SVG/PDF/AI/EPS/PSD
  /// open in a new 1080×760 project with the artwork inserted.
  Future<bool> openFromGoogleDriveFile(
    GoogleDriveFile file, {
    MissingFontResolver? fontResolver,
  }) async {
    if (_disposed) return false;
    try {
      showToast('Opening ${file.name} from Google Drive…');
      final bytes = await _googleDrive.downloadFile(file);
      if (_disposed) return false;
      final lower = file.name.toLowerCase();
      if (lower.endsWith('.json')) {
        VectorDocument? imported;
        try {
          imported = _files.decodeProjectBytes(bytes);
        } catch (_) {
          imported = null;
        }
        if (imported == null) {
          showToast('Could not read project JSON file from Google Drive');
          return false;
        }
        final importedId = imported.id;
        final id =
            importedId.isNotEmpty && !projects.any((p) => p.id == importedId)
            ? importedId
            : uid('doc');
        await openDocument(imported.copyWith(id: id));
        showToast('Opened ${file.name} from Google Drive');
        return true;
      }
      final asset = await _files.decodeImportAssetBytes(bytes, file.name);
      if (asset == null) {
        showToast('Could not open this file from Google Drive');
        return false;
      }
      final projectName = _googleDriveBaseName(file.name);
      await createCustomProject(
        name: projectName,
        width: 1080,
        height: 760,
        backgroundColor: '#FFFFFF',
        transparentBackground: false,
      );
      if (_disposed) return false;
      await _insertImportAssets([asset], fontResolver: fontResolver);
      return true;
    } catch (error) {
      _showGoogleDriveError(
        error,
        fallback: 'Could not open file from Google Drive',
      );
      return false;
    }
  }

  /// Downloads one image/vector/PDF file from Google Drive and inserts it into
  /// the active canvas.
  Future<bool> insertImagesFromGoogleDrive(
    GoogleDriveFile file, {
    MissingFontResolver? fontResolver,
    Point? dropPoint,
  }) async {
    if (_disposed) return false;
    try {
      showToast('Downloading ${file.name} from Google Drive…');
      final bytes = await _googleDrive.downloadFile(file);
      if (_disposed) return false;
      final asset = await _files.decodeImportAssetBytes(bytes, file.name);
      if (asset == null) {
        showToast(
          'Please select a valid image, SVG, PDF, AI, EPS, or PSD file',
        );
        return false;
      }
      if (!hasActiveCanvas) {
        await createCustomProject(
          name: _googleDriveBaseName(file.name),
          width: 1080,
          height: 760,
          backgroundColor: '#FFFFFF',
          transparentBackground: false,
        );
      }
      if (_disposed) return false;
      await _insertImportAssets(
        [asset],
        fontResolver: fontResolver,
        dropPoint: dropPoint,
      );
      return true;
    } catch (error) {
      _showGoogleDriveError(
        error,
        fallback: 'Could not import file from Google Drive',
      );
      return false;
    }
  }

  TextObject? _buildCreditCaption(BoundingBox bounds, String creditLine) {
    final content = creditLine.trim();
    if (content.isEmpty) return null;
    final margin = math.min(16.0, doc.artboard.width * 0.05);
    final maxWidth = math.max(60.0, doc.artboard.width - margin * 2);
    final preferredWidth = math.max(180.0, math.min(bounds.width, 360.0));
    final width = preferredWidth
        .clamp(math.min(60.0, maxWidth), maxWidth)
        .toDouble();
    final maxLeft = math.max(margin, doc.artboard.width - margin - width);
    final left = (bounds.centerX - width / 2).clamp(margin, maxLeft).toDouble();
    const padding = 10.0;
    var caption =
        createTextObject(
          id: uid('text'),
          layerId: activeLayerId,
          textMode: TextMode.frame,
          x: left,
          y: bounds.bottom + 12,
          width: width,
          height: 32,
          content: content,
          fillColor: '#F8FAFC',
          fillOpacity: 1,
          opacity: 1,
          blendMode: BlendModeType.normal,
        ).copyWith(
          name: 'Credit Caption',
          fontFamily: 'Plus Jakarta Sans',
          fontSize: 13,
          fontWeight: '500',
          textAlign: TextAlignType.center,
          lineHeight: 1.35,
          letterSpacing: 0,
          padding: padding,
          frameFillEnabled: true,
          frameFillColor: '#0F172A',
          frameFillOpacity: 0.88,
          frameStrokeEnabled: true,
          frameStrokeColor: '#4F7DF3',
          frameStrokeWidth: 1,
          frameRadius: 8,
        );
    final metrics = layoutTextObject(caption);
    final height = math.max(28.0, metrics.contentHeight + padding * 2);
    var top = bounds.bottom + 12;
    final bottomLimit = doc.artboard.height - margin;
    if (top + height > bottomLimit) {
      final above = bounds.y - 12 - height;
      top = above >= margin ? above : math.max(margin, bottomLimit - height);
    }
    return caption.copyWith(y: top, height: height);
  }

  AssetAttribution? _prepareAttribution(
    AssetAttribution? attribution,
    String objectId,
  ) {
    if (attribution == null) return null;
    return attribution.copyWith(
      id: attribution.id.trim().isEmpty ? uid('attr') : attribution.id,
      creditLine: attribution.creditLine.trim(),
      pageId: doc.activePage.id,
      objectId: objectId,
    );
  }

  void _insertSvgObjects(
    List<VectorObject> objects, {
    required String name,
    required String toastMessage,
    String? creditLine,
    AssetAttribution? attribution,
  }) {
    final captionText = creditLine?.trim() ?? '';
    final caption = captionText.isEmpty
        ? null
        : _buildCreditCaption(_combinedBounds(objects), captionText);
    if (objects.length == 1) {
      final record = _prepareAttribution(attribution, objects.first.id);
      _setDoc(
        doc.copyWith(
          objects: [...doc.objects, objects.first, ?caption],
          attributions: [...doc.attributions, ?record],
        ),
      );
      selectedObjectIds = [objects.first.id];
      selectedNodeId = null;
      showToast(toastMessage);
      return;
    }
    final groupId = uid('grp');
    final group = GroupObject(
      id: groupId,
      name: name,
      layerId: activeLayerId,
      visible: true,
      locked: false,
      style: defaultStyle.copyWith(
        fillEnabled: false,
        strokeEnabled: false,
        opacity: 1,
        blendMode: BlendModeType.normal,
      ),
    );
    final grouped = objects
        .map((o) => o.copyBase(groupParentId: groupId))
        .toList();
    final record = _prepareAttribution(attribution, groupId);
    _setDoc(
      doc.copyWith(
        objects: [...doc.objects, ...grouped, group, ?caption],
        attributions: [...doc.attributions, ?record],
      ),
    );
    selectedObjectIds = [groupId];
    selectedNodeId = null;
    showToast(toastMessage);
  }

  void insertSvgIcon(String svg, {required String name}) {
    final size = math.min(doc.artboard.width, doc.artboard.height) * 0.34;
    final targetSize = size.clamp(48.0, 240.0).toDouble();
    final center = Point(doc.artboard.width / 2, doc.artboard.height / 2);
    final objects = svgToVectorObjects(
      svg,
      name: name,
      layerId: activeLayerId,
      baseStyle: activeStyle,
      targetSize: targetSize,
      center: center,
    );
    if (objects.isEmpty) {
      showToast('Could not convert this icon to vector');
      return;
    }
    _insertSvgObjects(objects, name: name, toastMessage: 'Inserted icon');
  }

  void insertSvgVector(
    String svg, {
    required String name,
    String? creditLine,
    AssetAttribution? attribution,
  }) {
    final size = math.min(doc.artboard.width, doc.artboard.height) * 0.48;
    final targetSize = size.clamp(120.0, 480.0).toDouble();
    final center = Point(doc.artboard.width / 2, doc.artboard.height / 2);
    final cleanName = name.trim().isEmpty ? 'Vector Design' : name.trim();
    final objects = svgToVectorObjects(
      svg,
      name: cleanName,
      layerId: activeLayerId,
      baseStyle: activeStyle,
      targetSize: targetSize,
      center: center,
    );
    if (objects.isEmpty) {
      showToast('Could not convert this vector design');
      return;
    }
    _insertSvgObjects(
      objects,
      name: cleanName,
      toastMessage: 'Inserted vector design',
      creditLine: creditLine,
      attribution: attribution,
    );
  }

  Future<bool> insertImageFromUrl(
    String url,
    String name, {
    String? creditLine,
    AssetAttribution? attribution,
  }) async {
    try {
      showToast('Downloading image…');
      final bytes = await _assets.fetchBytes(url);
      final asset = await _files.decodeAssetBytes(bytes, name);
      if (asset == null) {
        showToast('Could not read the downloaded image');
        return false;
      }
      final imageObj = _createImageObject(asset);
      final captionText = creditLine?.trim() ?? '';
      final caption = captionText.isEmpty
          ? null
          : _buildCreditCaption(
              BoundingBox(
                imageObj.x,
                imageObj.y,
                imageObj.width,
                imageObj.height,
              ),
              captionText,
            );
      final record = _prepareAttribution(attribution, imageObj.id);
      _setDoc(
        doc.copyWith(
          objects: [...doc.objects, imageObj, ?caption],
          attributions: [...doc.attributions, ?record],
        ),
      );
      selectedObjectIds = [imageObj.id];
      selectedNodeId = null;
      showToast('Inserted ${asset.name}');
      return true;
    } catch (_) {
      showToast('Could not download image. Check your connection.');
      return false;
    }
  }

  Future<void> importImages({MissingFontResolver? fontResolver}) async {
    final assets = await _files.pickImportAssets();
    if (assets.isEmpty) {
      showToast('Please select a valid image, SVG, PDF, AI, EPS, or PSD file');
      return;
    }
    await _insertImportAssets(assets, fontResolver: fontResolver);
  }

  /// Handles files sent by the OS "Open with" or share sheet. If the app is
  /// still on the welcome screen, a fresh canvas is created first.
  Future<void> openExternalFiles(
    List<String> paths, {
    MissingFontResolver? fontResolver,
    Point? dropPoint,
  }) async {
    final cleanPaths = paths.where((p) => p.trim().isNotEmpty).toList();
    if (cleanPaths.isEmpty) return;
    var insertCenter = dropPoint;
    if (!hasActiveCanvas) {
      final first = cleanPaths.first;
      final rawName = first
          .split(RegExp(r'[\\/]'))
          .last
          .replaceAll(RegExp(r'\.[^.]+$'), '')
          .trim();
      await createCustomProject(
        name: rawName.isEmpty ? 'Untitled Artwork' : rawName,
        width: 1080,
        height: 760,
        backgroundColor: '#FFFFFF',
        transparentBackground: false,
      );
      insertCenter = null;
    }
    final assets = <LoadedImportAsset>[];
    for (final path in cleanPaths) {
      try {
        final asset = await _files.decodeImportFilePath(path);
        if (asset != null) assets.add(asset);
      } catch (_) {
        // Skip unreadable paths.
      }
    }
    if (assets.isEmpty) {
      showToast('Could not open selected file(s)');
      return;
    }
    await _insertImportAssets(
      assets,
      fontResolver: fontResolver,
      dropPoint: insertCenter,
    );
  }

  Future<void> _insertImportAssets(
    List<LoadedImportAsset> assets, {
    MissingFontResolver? fontResolver,
    Point? dropPoint,
  }) async {
    final added = <VectorObject>[];
    var skipped = 0;
    for (var assetIndex = 0; assetIndex < assets.length; assetIndex++) {
      final asset = assets[assetIndex];
      final targetCenter = dropPoint == null
          ? null
          : Point(dropPoint.x + assetIndex * 24, dropPoint.y + assetIndex * 24);
      if (asset.image != null) {
        added.add(
          _createImageObject(
            asset.image!,
            index: added.length,
            center: targetCenter,
          ),
        );
        continue;
      }
      final imported = await _importVectorAsset(
        asset,
        fontResolver: fontResolver,
        dropCenter: targetCenter,
      );
      if (imported.isEmpty) {
        skipped++;
      } else {
        added.addAll(imported);
      }
    }
    if (added.isEmpty) {
      showToast(
        skipped > 0
            ? 'Could not import selected file(s)'
            : 'Please select a valid image, SVG, PDF, AI, EPS, or PSD file',
      );
      return;
    }
    _setDoc(doc.copyWith(objects: [...doc.objects, ...added]));
    selectedObjectIds = added.map((o) => o.id).toList();
    showToast(
      'Inserted ${added.length} element${added.length == 1 ? '' : 's'}',
    );
  }

  String get _defaultImportedFontFamily {
    final available = FontManager.instance.availableFontFamilies;
    if (available.isEmpty) return 'Plus Jakarta Sans';
    return available.firstWhere(
      (family) => family.toLowerCase() == 'plus jakarta sans',
      orElse: () => available.first,
    );
  }

  Future<List<VectorObject>> _importVectorAsset(
    LoadedImportAsset asset, {
    MissingFontResolver? fontResolver,
    Point? dropCenter,
  }) async {
    VectorImportResult build(Map<String, String> replacements) {
      if (asset.svgSource != null) {
        return svgToImportVector(
          asset.svgSource!,
          name: asset.name,
          layerId: activeLayerId,
          baseStyle: activeStyle,
          defaultFontFamily: _defaultImportedFontFamily,
          fontReplacements: replacements,
        );
      }
      return epsToImportVector(
        asset.epsSource ?? '',
        name: asset.name,
        layerId: activeLayerId,
        baseStyle: activeStyle,
        defaultFontFamily: _defaultImportedFontFamily,
        fontReplacements: replacements,
      );
    }

    var result = build(const {});
    if (result.objects.isEmpty) return const [];
    final missing = result.referencedFonts
        .where((family) => !FontManager.instance.isFontAvailable(family))
        .toList();
    if (missing.isNotEmpty) {
      final fallback = _defaultImportedFontFamily;
      final resolution = fontResolver == null
          ? MissingFontResolution(
              action: MissingFontAction.replace,
              replacementFont: fallback,
            )
          : await fontResolver(missing);
      if (resolution == null || resolution.action == MissingFontAction.cancel) {
        return const [];
      }
      if (resolution.action == MissingFontAction.rasterize) {
        final renderFont =
            FontManager.instance.isFontAvailable(
              resolution.replacementFont ?? '',
            )
            ? resolution.replacementFont!
            : fallback;
        final replacements = {for (final family in missing) family: renderFont};
        final rasterResult = build(replacements);
        final raster = await _files.rasterizeVectorObjects(
          rasterResult.objects,
          name: asset.name,
        );
        if (raster == null) return const [];
        return [_createImageObject(raster, center: dropCenter)];
      }
      final replacement =
          FontManager.instance.isFontAvailable(resolution.replacementFont ?? '')
          ? resolution.replacementFont!
          : fallback;
      result = build({for (final family in missing) family: replacement});
    }
    return _placeImportedVectorObjects(result.objects, center: dropCenter);
  }

  List<VectorObject> _placeImportedVectorObjects(
    List<VectorObject> objects, {
    Point? center,
  }) {
    if (objects.isEmpty) return const [];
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
    if (!minX.isFinite || !minY.isFinite) return const [];
    final sourceW = math.max(1.0, maxX - minX);
    final sourceH = math.max(1.0, maxY - minY);
    final maxW = (doc.artboard.width * 0.56)
        .clamp(120, double.infinity)
        .toDouble();
    final maxH = (doc.artboard.height * 0.56)
        .clamp(120, double.infinity)
        .toDouble();
    final scale = math.min(maxW / sourceW, maxH / sourceH);
    final targetW = sourceW * scale;
    final targetH = sourceH * scale;
    final anchorX = center?.x ?? doc.artboard.width / 2;
    final anchorY = center?.y ?? doc.artboard.height / 2;
    final targetX = anchorX - targetW / 2;
    final targetY = anchorY - targetH / 2;
    return objects.map((obj) {
      final b = getObjectBounds(obj);
      final mapped = BoundingBox(
        targetX + (b.x - minX) * scale,
        targetY + (b.y - minY) * scale,
        math.max(1.0, b.width * scale),
        math.max(1.0, b.height * scale),
      );
      return scaleObjectInBounds(obj, b, mapped);
    }).toList();
  }

  ImageObject _createImageObject(
    LoadedImageAsset asset, {
    int index = 0,
    Point? center,
  }) {
    final maxW = (doc.artboard.width * 0.56)
        .clamp(120, double.infinity)
        .toDouble();
    final maxH = (doc.artboard.height * 0.56)
        .clamp(120, double.infinity)
        .toDouble();
    final scale = [
      maxW / asset.naturalWidth,
      maxH / asset.naturalHeight,
      1.0,
    ].reduce((a, b) => a < b ? a : b);
    final width = (asset.naturalWidth * scale)
        .roundToDouble()
        .clamp(24.0, double.infinity)
        .toDouble();
    final height = (asset.naturalHeight * scale)
        .roundToDouble()
        .clamp(24.0, double.infinity)
        .toDouble();
    final cx = center?.x ?? doc.artboard.width / 2 + index * 24;
    final cy = center?.y ?? doc.artboard.height / 2 + index * 24;
    return ImageObject(
      id: uid('img'),
      name: asset.name,
      layerId: activeLayerId,
      visible: true,
      locked: false,
      src: asset.src,
      naturalWidth: asset.naturalWidth,
      naturalHeight: asset.naturalHeight,
      x: cx - width / 2,
      y: cy - height / 2,
      width: width,
      height: height,
      fitMode: ImageFitMode.cover,
      style: defaultStyle.copyWith(
        fillEnabled: false,
        fillColor: '#FFFFFF',
        fillOpacity: 1,
        strokeEnabled: false,
        strokeColor: activeStyle.strokeColor,
        strokeWidth: activeStyle.strokeWidth,
        strokeOpacity: activeStyle.strokeOpacity,
        strokeCap: activeStyle.strokeCap,
        strokeJoin: activeStyle.strokeJoin,
        strokeDash: activeStyle.strokeDash,
        opacity: 1,
        blendMode: activeStyle.blendMode,
      ),
    );
  }

  String _exportLabel(ExportFormat format) => switch (format) {
    ExportFormat.json => 'JSON',
    ExportFormat.svg => 'SVG',
    ExportFormat.png => 'PNG',
    ExportFormat.jpg => 'JPG',
    ExportFormat.html => 'HTML',
    ExportFormat.pdf => 'PDF',
  };

  String _effectiveExportLabel(ExportFormat format, ExportOptions options) {
    if (!options.batchAllPages || format == ExportFormat.json) {
      return _exportLabel(format);
    }
    return format == ExportFormat.pdf ? 'PDF' : 'ZIP';
  }

  String _exportPageCountLabel() {
    final count = doc.pages.length;
    return '$count ${count == 1 ? 'page' : 'pages'}';
  }

  /// Export-count milestones that trigger the store rating prompt.
  static const List<int> reviewPromptMilestones = [1, 10, 100, 200];

  /// Export-count milestone waiting for the UI to display a rating prompt.
  int? _pendingReviewPromptMilestone;

  /// Marks the one-time first-export milestone and returns true when this
  /// export is the first successful export.
  Future<bool> _consumeFirstExportMilestone() async {
    if (settings.firstExportSeen) return false;
    await updateSettings(settings.copyWith(firstExportSeen: true));
    return true;
  }

  /// Returns the export-count milestone the UI should show the rating prompt
  /// for now (1st, 10th, 100th, or 200th), then clears it. Returns null when no
  /// prompt is due.
  int? takeReviewPromptMilestone() {
    final milestone = _pendingReviewPromptMilestone;
    _pendingReviewPromptMilestone = null;
    return milestone;
  }

  /// Records that the user chose to rate the app; later milestones stay quiet.
  Future<void> markReviewRated() async {
    if (settings.reviewRated) return;
    await updateSettings(settings.copyWith(reviewRated: true));
  }

  Future<void> _recordSuccessfulExport() async {
    final nextCount = settings.exportCount + 1;
    final promptMilestone =
        reviewPromptMilestones.contains(nextCount) &&
            !settings.reviewRated &&
            settings.reviewPromptMilestone < nextCount
        ? nextCount
        : null;
    final nextMilestone = promptMilestone ?? settings.reviewPromptMilestone;
    await updateSettings(
      settings.copyWith(
        exportCount: nextCount,
        reviewPromptMilestone: nextMilestone,
      ),
    );
    if (!_disposed) _pendingReviewPromptMilestone = promptMilestone;
  }

  Future<bool> _saveArtwork(
    ExportFormat format, {
    double? dpi,
    ExportOptions options = const ExportOptions(),
    bool selectionOnly = false,
  }) async {
    final normalizedOptions = selectionOnly && options.batchAllPages
        ? options.copyWith(batchAllPages: false)
        : options;
    final exportDoc = selectionOnly ? _selectionExportDocument() : doc;
    if (exportDoc == null) {
      showToast('Select an object to export');
      return false;
    }
    if (normalizedOptions.usesProFeatures) {
      final unlocked = await _ensureExportProAccess(
        'Unlock Pro export options and production tools.',
      );
      if (!unlocked) return false;
    }
    final effective = _effectiveExportParams(
      dpi,
      normalizedOptions,
      docOverride: exportDoc,
    );
    final exportDpi = effective.dpi;
    final effectiveOptions = effective.options;
    final label = _effectiveExportLabel(format, normalizedOptions);
    final batch =
        effectiveOptions.batchAllPages && format != ExportFormat.json;
    final pageCount = _exportPageCountLabel();
    final bool saved;
    try {
      saved = await _files.saveDocument(
        exportDoc,
        format,
        exportDpi: exportDpi,
        options: effectiveOptions,
      );
    } catch (_) {
      showToast('Could not export $label');
      return false;
    }
    if (!saved || _disposed) return false;
    final wasFirst = await _consumeFirstExportMilestone();
    if (_disposed) return false;
    if (batch) {
      showToast('Batch export complete · $pageCount saved', celebrate: true);
    } else if (wasFirst) {
      final scope = selectionOnly ? 'selection ' : '';
      showToast('First export saved · $scope$label', celebrate: true);
    } else {
      final scope = selectionOnly ? 'selection ' : '';
      showToast('Saved $scope$label to device');
    }
    return true;
  }

  /// Free: print the current page via the system print dialog (physical-unit
  /// PDFs capped at [kFreeMaxExportDpi]; px/dp PDFs capped at
  /// [kFreeMaxPixelOutputSide] longest side). Pro: print-ready options / all
  /// pages as one PDF.
  Future<bool> printArtwork({
    double? dpi,
    ExportOptions options = const ExportOptions(),
    bool selectionOnly = false,
  }) async {
    if (_disposed) return false;
    final normalizedOptions = selectionOnly && options.batchAllPages
        ? options.copyWith(batchAllPages: false)
        : options;
    final exportDoc = selectionOnly ? _selectionExportDocument() : doc;
    if (exportDoc == null) {
      showToast('Select an object to export');
      return false;
    }
    if (normalizedOptions.usesProFeatures) {
      final unlocked = await _ensureExportProAccess(
        'Unlock print-ready PDF, batch printing and other Pro production tools.',
      );
      if (!unlocked || _disposed) return false;
    }
    if (!_printService.isAvailable) {
      showToast('Printing is available in the Android and iOS apps');
      return false;
    }
    final effective = _effectiveExportParams(
      dpi,
      normalizedOptions,
      docOverride: exportDoc,
    );
    final exportDpi = effective.dpi;
    final batch = effective.options.batchAllPages;
    final ExportPayload payload;
    try {
      payload = await _files.buildExportPayload(
        exportDoc,
        ExportFormat.pdf,
        exportDpi: exportDpi,
        options: effective.options,
      );
    } catch (_) {
      showToast('Could not prepare PDF for printing');
      return false;
    }
    if (_disposed) return false;
    final String preparingMessage;
    if (selectionOnly) {
      preparingMessage = options.printReadyPdf
          ? 'Preparing print-ready selection…'
          : 'Preparing selection for print…';
    } else if (batch) {
      preparingMessage = 'Preparing all pages for print…';
    } else {
      preparingMessage = options.printReadyPdf
          ? 'Preparing print-ready page…'
          : 'Preparing page for print…';
    }
    showToast(preparingMessage);
    final result = await _printService.printPdf(
      filename: payload.filename,
      bytes: payload.bytes,
      jobName: exportDoc.name,
    );
    if (_disposed) return false;
    switch (result.status) {
      case PrintStatus.printed:
        final pageLabel = selectionOnly
            ? 'selection'
            : batch
            ? '${doc.pages.length} ${doc.pages.length == 1 ? 'page' : 'pages'}'
            : 'page';
        showToast(
          options.printReadyPdf
              ? 'Sent print-ready $pageLabel to print'
              : 'Sent $pageLabel to print',
        );
        return true;
      case PrintStatus.cancelled:
        return false;
      case PrintStatus.unavailable:
      case PrintStatus.failed:
        showToast(result.message ?? 'Could not print this document');
        return false;
    }
  }

  Future<bool> exportArtworkToGoogleDrive(
    ExportFormat format, {
    double? dpi,
    ExportOptions options = const ExportOptions(),
    bool selectionOnly = false,
  }) async {
    if (_disposed) return false;
    final normalizedOptions = selectionOnly && options.batchAllPages
        ? options.copyWith(batchAllPages: false)
        : options;
    final exportDoc = selectionOnly ? _selectionExportDocument() : doc;
    if (exportDoc == null) {
      showToast('Select an object to export');
      return false;
    }
    if (normalizedOptions.usesProFeatures) {
      final unlocked = await _ensureExportProAccess(
        'Unlock batch export to Google Drive and other Pro production tools.',
      );
      if (!unlocked || _disposed) return false;
    }
    if (!_googleDrive.isAvailable) {
      showToast('Google Drive is available in the Android and iOS apps');
      return false;
    }
    final effective = _effectiveExportParams(
      dpi,
      normalizedOptions,
      docOverride: exportDoc,
    );
    final exportDpi = effective.dpi;
    final label = _effectiveExportLabel(format, normalizedOptions);
    final batch =
        effective.options.batchAllPages && format != ExportFormat.json;
    final pageCount = _exportPageCountLabel();
    final ExportPayload payload;
    try {
      payload = await _files.buildExportPayload(
        exportDoc,
        format,
        exportDpi: exportDpi,
        options: effective.options,
      );
    } catch (_) {
      showToast('Could not export $label');
      return false;
    }
    try {
      showToast('Saving $label to Google Drive…');
      await _googleDrive.uploadFile(
        filename: payload.filename,
        bytes: payload.bytes,
        mimeType: payload.mimeType,
      );
    } catch (error) {
      _showGoogleDriveError(
        error,
        fallback: 'Could not save $label to Google Drive',
      );
      return false;
    }
    if (_disposed) return false;
    final wasFirst = await _consumeFirstExportMilestone();
    if (_disposed) return false;
    if (batch) {
      showToast(
        'Batch export complete · $pageCount saved to Google Drive',
        celebrate: true,
      );
    } else if (wasFirst) {
      final scope = selectionOnly ? 'selection ' : '';
      showToast(
        'First export saved · $scope$label to Google Drive',
        celebrate: true,
      );
    } else {
      final scope = selectionOnly ? 'selection ' : '';
      showToast('Saved $scope$label to Google Drive');
    }
    return true;
  }

  /// Applies the Free-tier export limits:
  /// - Physical units (cm/mm/in): export/print DPI is capped at
  ///   [kFreeMaxExportDpi].
  /// - Pixel units (px/dp): DPI is ignored; the output pixel dimensions are
  ///   capped so the longest side is at most [kFreeMaxPixelOutputSide]
  ///   (3200 px).
  /// Pro keeps the requested DPI and output dimensions (within app caps).
  ({double? dpi, ExportOptions options}) _effectiveExportParams(
    double? dpi,
    ExportOptions options, {
    VectorDocument? docOverride,
  }) {
    final targetDoc = docOverride ?? doc;
    if (brushBundleUnlocked) return (dpi: dpi, options: options);
    final artboard = targetDoc.artboard;
    final requested = sanitizeDpi(dpi ?? artboard.dpi);
    if (!isPixelBasedUnit(artboard.unit)) {
      final capped = requested <= kFreeMaxExportDpi
          ? requested
          : kFreeMaxExportDpi;
      return (dpi: capped, options: options);
    }
    final dims = resolveExportPixelDimensions(
      artboard,
      requested,
      outputWidth: options.outputWidth,
      outputHeight: options.outputHeight,
    );
    final longest = math.max(dims.width, dims.height);
    if (longest <= kFreeMaxPixelOutputSide) {
      return (dpi: requested, options: options);
    }
    final scale = kFreeMaxPixelOutputSide / longest;
    final cappedWidth = math.max(1, (dims.width * scale).round());
    final cappedHeight = math.max(1, (dims.height * scale).round());
    return (
      dpi: sanitizeDpi(requested * scale),
      options: options.copyWith(
        outputWidth: cappedWidth,
        outputHeight: cappedHeight,
      ),
    );
  }

  Future<bool> shareArtwork(
    ExportFormat format, {
    double? dpi,
    ExportOptions options = const ExportOptions(),
    bool selectionOnly = false,
  }) async {
    final normalizedOptions = selectionOnly && options.batchAllPages
        ? options.copyWith(batchAllPages: false)
        : options;
    final exportDoc = selectionOnly ? _selectionExportDocument() : doc;
    if (exportDoc == null) {
      showToast('Select an object to export');
      return false;
    }
    if (normalizedOptions.usesProFeatures) {
      final unlocked = await _ensureExportProAccess(
        'Unlock Pro export options and production tools.',
      );
      if (!unlocked) return false;
    }
    final effective = _effectiveExportParams(
      dpi,
      normalizedOptions,
      docOverride: exportDoc,
    );
    final exportDpi = effective.dpi;
    final label = _effectiveExportLabel(format, normalizedOptions);
    final batch =
        effective.options.batchAllPages && format != ExportFormat.json;
    final pageCount = _exportPageCountLabel();
    try {
      await _files.shareDocument(
        exportDoc,
        format,
        exportDpi: exportDpi,
        options: effective.options,
      );
    } catch (_) {
      showToast('Could not share $label');
      return false;
    }
    if (_disposed) return false;
    if (batch) {
      await _consumeFirstExportMilestone();
      if (_disposed) return false;
      showToast('Batch export complete · $pageCount shared', celebrate: true);
      return true;
    }
    if (settings.firstExportSeen) return true;
    final wasFirst = await _consumeFirstExportMilestone();
    if (wasFirst && !_disposed) {
      final scope = selectionOnly ? 'selection ' : '';
      showToast('First export shared · $scope$label', celebrate: true);
    }
    return true;
  }

  Future<bool> exportJson() => _saveArtwork(ExportFormat.json);

  Future<bool> exportSvg({
    double? dpi,
    ExportOptions options = const ExportOptions(),
  }) => _saveArtwork(ExportFormat.svg, dpi: dpi, options: options);

  Future<bool> exportPng({
    double? dpi,
    ExportOptions options = const ExportOptions(),
  }) => _saveArtwork(ExportFormat.png, dpi: dpi, options: options);

  Future<bool> exportJpg({
    double? dpi,
    ExportOptions options = const ExportOptions(),
  }) => _saveArtwork(ExportFormat.jpg, dpi: dpi, options: options);

  Future<bool> exportHtml({
    double? dpi,
    ExportOptions options = const ExportOptions(),
  }) => _saveArtwork(ExportFormat.html, dpi: dpi, options: options);

  Future<bool> exportPdf({
    double? dpi,
    ExportOptions options = const ExportOptions(),
  }) => _saveArtwork(ExportFormat.pdf, dpi: dpi, options: options);

  Future<bool> exportArtwork(
    ExportFormat format, {
    double? dpi,
    ExportAction action = ExportAction.save,
    ExportOptions options = const ExportOptions(),
    bool selectionOnly = false,
  }) async {
    final bool succeeded;
    if (action == ExportAction.drive) {
      succeeded = await exportArtworkToGoogleDrive(
        format,
        dpi: dpi,
        options: options,
        selectionOnly: selectionOnly,
      );
    } else if (action == ExportAction.print) {
      succeeded = await printArtwork(
        dpi: dpi,
        options: options,
        selectionOnly: selectionOnly,
      );
    } else if (action == ExportAction.share) {
      succeeded = await shareArtwork(
        format,
        dpi: dpi,
        options: options,
        selectionOnly: selectionOnly,
      );
    } else {
      succeeded = await _saveArtwork(
        format,
        dpi: dpi,
        options: options,
        selectionOnly: selectionOnly,
      );
    }
    if (succeeded && !_disposed) {
      await _recordSuccessfulExport();
    }
    return succeeded;
  }

  // Viewport and tools ----------------------------------------------------------------

  void setViewport(ViewportState next) {
    if ((next.zoom - viewport.zoom).abs() < 1e-6 &&
        (next.panX - viewport.panX).abs() < 1e-4 &&
        (next.panY - viewport.panY).abs() < 1e-4 &&
        (next.rotation - viewport.rotation).abs() < 1e-6) {
      return;
    }
    final zoomChanged = (next.zoom - viewport.zoom).abs() >= 1e-6;
    final rotationChanged = (next.rotation - viewport.rotation).abs() >= 1e-6;
    viewport = next;
    if (zoomChanged) zoomNotifier.value = next.zoom;
    if (rotationChanged) rotationNotifier.value = next.rotation;
    _requestDocumentRepaint();
    _requestCanvasRepaint();
  }

  void fitToScreen([VectorDocument? target]) {
    final targetDoc = target ?? doc;
    final rect = canvasSize;
    const pad = 48.0;
    final availW = (rect.width - pad * 2).clamp(200, double.infinity);
    final availH = (rect.height - pad * 2).clamp(200, double.infinity);
    final rotation = viewport.rotation;
    final cos = math.cos(rotation);
    final sin = math.sin(rotation);
    final absCos = cos.abs();
    final absSin = sin.abs();
    // Bounding box of the rotated artboard in view space.
    final rotatedW =
        targetDoc.artboard.width * absCos + targetDoc.artboard.height * absSin;
    final rotatedH =
        targetDoc.artboard.width * absSin + targetDoc.artboard.height * absCos;
    final zoom =
        ((availW / math.max(1.0, rotatedW))
                .clamp(0.0, availH / math.max(1.0, rotatedH))
                .toDouble())
            .clamp(minViewportZoom, 1.5)
            .toDouble();
    final sx = targetDoc.artboard.width / 2 * zoom;
    final sy = targetDoc.artboard.height / 2 * zoom;
    final panX = rect.width / 2 - (sx * cos - sy * sin);
    final panY = rect.height / 2 - (sx * sin + sy * cos);
    setViewport(
      ViewportState(
        panX: panX,
        panY: panY,
        zoom: zoom,
        rotation: rotation,
      ),
    );
  }

  /// Resets the view rotation to upright while keeping the document point at
  /// the canvas center fixed and preserving zoom.
  void resetViewRotation() {
    if (!viewport.hasRotation) return;
    final cx = canvasSize.width / 2;
    final cy = canvasSize.height / 2;
    final worldCenter = viewport.screenToWorld(Point(cx, cy));
    final zoom = viewport.zoom;
    setViewport(
      ViewportState(
        panX: cx - worldCenter.x * zoom,
        panY: cy - worldCenter.y * zoom,
        zoom: zoom,
      ),
    );
  }

  void setCanvasSize(Size size) {
    if ((size.width - canvasSize.width).abs() < 1 &&
        (size.height - canvasSize.height).abs() < 1) {
      return;
    }
    canvasSize = size;
    // Do not notify here: this is called during layout.
  }

  void zoomBy(double factor) {
    final cx = canvasSize.width / 2;
    final cy = canvasSize.height / 2;
    final nextZoom = (viewport.zoom * factor).clamp(
      minViewportZoom,
      maxViewportZoom,
    );
    final worldCenter = viewport.screenToWorld(Point(cx, cy));
    final rotated = viewport
        .copyWith(zoom: nextZoom, panX: 0, panY: 0)
        .worldToScreen(worldCenter);
    setViewport(
      viewport.copyWith(
        zoom: nextZoom,
        panX: cx - rotated.x,
        panY: cy - rotated.y,
      ),
    );
  }

  void setTool(ToolId tool) {
    if (editingTextId != null) finishEditingText();
    if (activeTool == ToolId.pen && tool != ToolId.pen && penDraft != null) {
      if (penDraft!.nodes.length >= 2) {
        finishPen(false);
      } else {
        penDraft = null;
      }
    }
    activeTool = tool;
    if (tool != ToolId.node) selectedNodeId = null;
    notifyListeners();
  }

  void openContextMenu(
    Offset screenPosition,
    Point worldPoint,
    VectorObject? hitObject,
  ) {
    if (_batchSnapshot != null) {
      doc = _batchSnapshot!;
      _batchSnapshot = null;
      _requestDocumentRepaint();
      _requestCanvasRepaint();
    }
    if (hitObject != null) {
      if (!selectedObjectIds.contains(hitObject.id)) {
        selectedObjectIds = [hitObject.id];
        selectedNodeId = null;
      }
      contextMenu = CanvasContextMenuState(
        screenPosition: screenPosition,
        worldPoint: worldPoint,
      );
      notifyListeners();
    } else if (clipboardObjects.isNotEmpty) {
      contextMenu = CanvasContextMenuState(
        screenPosition: screenPosition,
        worldPoint: worldPoint,
      );
      notifyListeners();
    }
  }

  void closeContextMenu() {
    if (contextMenu == null) return;
    contextMenu = null;
    notifyListeners();
  }

  void selectObjects(List<String> ids, {bool additive = false}) {
    if (additive) {
      final next = [...selectedObjectIds];
      for (final id in ids) {
        if (next.contains(id)) {
          next.remove(id);
        } else {
          next.add(id);
        }
      }
      selectedObjectIds = next;
    } else {
      selectedObjectIds = List<String>.from(ids);
    }
    selectedNodeId = null;
    notifyListeners();
  }

  void selectNode(String? id) {
    selectedNodeId = id;
    notifyListeners();
  }

  void clearSelection() {
    selectedObjectIds = [];
    selectedNodeId = null;
    notifyListeners();
  }

  void toggleMultiSelect() {
    multiSelectMode = !multiSelectMode;
    if (multiSelectMode) activeTool = ToolId.select;
    showToast(
      multiSelectMode
          ? 'Tap objects to add/remove from selection'
          : 'Multi-select off',
    );
  }

  void setActiveLayer(String layerId) {
    activeLayerId = layerId;
    notifyListeners();
  }

  void setShowGrid(bool value) {
    if (showGrid == value) return;
    showGrid = value;
    _requestDocumentRepaint();
    notifyListeners();
  }

  void setShowRulers(bool value) {
    showRulers = value;
    notifyListeners();
  }

  void addGuide({required bool vertical, required double position}) {
    final guide = Guide(
      id: uid('guide'),
      position: position,
      vertical: vertical,
    );
    _setDoc(doc.copyWith(guides: [...doc.guides, guide]));
    showToast(vertical ? 'Vertical guide added' : 'Horizontal guide added');
  }

  void removeGuide(String guideId) {
    if (!doc.guides.any((g) => g.id == guideId)) return;
    _setDoc(
      doc.copyWith(guides: doc.guides.where((g) => g.id != guideId).toList()),
    );
  }

  Future<bool> addPalette(ColorPalette palette) async {
    if (doc.palettes.length >= kFreeMaxPalettes &&
        !await ensureProFeatureUnlocked(
          'Free projects include up to $kFreeMaxPalettes custom palettes. '
          'Unlock unlimited palettes with Arsiran Draw Pro.',
        )) {
      return false;
    }
    commitDoc(doc.copyWith(palettes: [...doc.palettes, palette]));
    showToast('Palette created');
    return true;
  }

  void updatePalette(ColorPalette palette) {
    if (!doc.palettes.any((p) => p.id == palette.id)) return;
    commitDoc(
      doc.copyWith(
        palettes: doc.palettes
            .map((p) => p.id == palette.id ? palette : p)
            .toList(),
      ),
    );
  }

  void deletePalette(String paletteId) {
    if (!doc.palettes.any((p) => p.id == paletteId)) return;
    commitDoc(
      doc.copyWith(
        palettes: doc.palettes.where((p) => p.id != paletteId).toList(),
      ),
    );
    showToast('Palette deleted');
  }

  void applyPaletteColor(String color) {
    updateActiveStyle(
      fillEnabled: true,
      fillType: FillType.solid,
      fillColor: color,
      clearGradient: true,
    );
    showToast('Applied $color');
  }

  void updateGuide(String guideId, {required double position}) {
    if (!doc.guides.any((g) => g.id == guideId)) return;
    _setDoc(
      doc.copyWith(
        guides: doc.guides
            .map((g) => g.id == guideId ? g.copyWith(position: position) : g)
            .toList(),
      ),
    );
  }

  void setSnapEnabled(bool value) {
    snapEnabled = value;
    notifyListeners();
  }

  void setConstrainMode(bool value) {
    constrainMode = value;
    notifyListeners();
  }

  void setKeepAspectRatio(bool value) {
    keepAspectRatio = value;
    notifyListeners();
  }

  Future<void> setPalmRejection(bool enabled) =>
      updateSettings(settings.copyWith(palmRejection: enabled));

  void setPencilSmoothing(double value) {
    pencilSmoothing = value;
    notifyListeners();
  }

  void setActiveBrush(BrushType brush) {
    activeProBrushId = null;
    activeBrush = brush;
    notifyListeners();
  }

  /// Selects an artist-grade Pro brush. Locked presets open the Pro paywall
  /// first and only activate after entitlement is confirmed.
  Future<bool> selectProBrush(String presetId) async {
    final preset = proBrushPresetById(presetId);
    if (preset == null) return false;
    if (!brushBundleUnlocked) {
      final unlocked = await ensureBrushBundleUnlocked(
        reason: 'Unlock "${preset.name}" and all Pro brushes.',
      );
      if (!unlocked || _disposed) return false;
    }
    activeProBrushId = preset.id;
    showToast('${preset.name} brush');
    notifyListeners();
    return true;
  }

  void setBrushSmoothing(double value) {
    brushSmoothing = value;
    notifyListeners();
  }

  void setCustomBrushSpacing(double value) {
    customBrushSpacing = value.clamp(0.05, 1.5);
    notifyListeners();
  }

  void setCustomBrushFollowStroke(bool value) {
    customBrushFollowStroke = value;
    notifyListeners();
  }

  Future<void> createCustomBrushFromImage() async {
    try {
      final assets = await _files.pickImages();
      if (assets.isEmpty) {
        showToast('Please select a valid image for the brush');
        return;
      }
      _applyCustomBrush(
        src: assets.first.src,
        naturalWidth: assets.first.naturalWidth,
        naturalHeight: assets.first.naturalHeight,
        name: assets.first.name,
      );
    } catch (_) {
      showToast('Could not read brush image');
    }
  }

  void createCustomBrushFromSelectedImage() {
    final obj = selectedObject;
    if (obj is! ImageObject) {
      showToast('Select an image to use as a brush');
      return;
    }
    _applyCustomBrush(
      src: obj.src,
      naturalWidth: obj.naturalWidth,
      naturalHeight: obj.naturalHeight,
      name: obj.name,
    );
  }

  void _applyCustomBrush({
    required String src,
    required double naturalWidth,
    required double naturalHeight,
    required String name,
  }) {
    customBrushSrc = src;
    customBrushNaturalWidth = naturalWidth > 0 ? naturalWidth : 1;
    customBrushNaturalHeight = naturalHeight > 0 ? naturalHeight : 1;
    customBrushName = name;
    activeProBrushId = null;
    activeBrush = BrushType.custom;
    if (activeStyle.strokeWidth < 8) {
      activeStyle = activeStyle.copyWith(strokeEnabled: true, strokeWidth: 48);
    } else {
      activeStyle = activeStyle.copyWith(strokeEnabled: true);
    }
    showToast('Custom brush created from $name');
    notifyListeners();
  }

  Future<void> importFillImage() async {
    try {
      final assets = await _files.pickImages();
      if (assets.isEmpty) {
        showToast('Please select a valid image for the fill');
        return;
      }
      _applyFillImage(
        src: assets.first.src,
        naturalWidth: assets.first.naturalWidth,
        naturalHeight: assets.first.naturalHeight,
        name: assets.first.name,
      );
    } catch (_) {
      showToast('Could not read fill image');
    }
  }

  void useSelectedImageAsFill() {
    final obj = selectedObject;
    if (obj is! ImageObject) {
      showToast('Select an image to use as a fill');
      return;
    }
    _applyFillImage(
      src: obj.src,
      naturalWidth: obj.naturalWidth,
      naturalHeight: obj.naturalHeight,
      name: obj.name,
    );
  }

  void _applyFillImage({
    required String src,
    required double naturalWidth,
    required double naturalHeight,
    required String name,
  }) {
    activeStyle = activeStyle.copyWith(
      fillEnabled: true,
      fillType: FillType.image,
      fillImageSrc: src,
      fillImageNaturalWidth: naturalWidth > 0 ? naturalWidth : 1,
      fillImageNaturalHeight: naturalHeight > 0 ? naturalHeight : 1,
      fillImageScale: 1,
      fillImageRotation: 0,
      fillImageMode: ImageFillMode.tile,
      clearGradient: true,
    );
    if (selectedObjectIds.isNotEmpty) {
      final idSet = selectedObjectIds.toSet();
      final nextObjects = doc.objects.map((o) {
        if (!idSet.contains(o.id) || o is GroupObject || o is ImageObject) {
          return o;
        }
        return o.copyBase(
          style: o.style.copyWith(
            fillEnabled: true,
            fillType: FillType.image,
            fillImageSrc: src,
            fillImageNaturalWidth: naturalWidth > 0 ? naturalWidth : 1,
            fillImageNaturalHeight: naturalHeight > 0 ? naturalHeight : 1,
            fillImageScale: 1,
            fillImageRotation: 0,
            fillImageMode: ImageFillMode.tile,
            clearGradient: true,
          ),
        );
      }).toList();
      _setDoc(doc.copyWith(objects: nextObjects));
    } else {
      notifyListeners();
    }
    showToast('Custom fill created from $name');
  }

  /// Applies a premium vector pattern fill. Locked patterns present the Pro
  /// paywall first and only apply the pattern once entitlement is active.
  Future<bool> selectPatternFill(String patternId) async {
    if (!brushBundleUnlocked) {
      final pattern = vectorPatternPresets
          .where((p) => p.id == patternId)
          .firstOrNull;
      final unlocked = await ensureBrushBundleUnlocked(
        reason: pattern == null
            ? 'Unlock Pro pattern fills.'
            : 'Unlock "${pattern.name}" and all Pro pattern fills.',
      );
      if (!unlocked || _disposed) return false;
    }
    updateActiveStyle(
      fillEnabled: true,
      fillType: FillType.pattern,
      fillPatternId: patternId,
      clearGradient: true,
      clearFillImage: true,
    );
    return true;
  }

  void setPolygonSides(int value) {
    polygonSides = value.clamp(3, 12);
    notifyListeners();
  }

  void setStarInnerRatio(double value) {
    starInnerRatio = value.clamp(0.15, 0.9);
    notifyListeners();
  }

  void setSpiralTurns(double value) {
    spiralTurns = value.clamp(0.25, 24.0);
    notifyListeners();
  }

  void setSpiralInnerRatio(double value) {
    spiralInnerRatio = value.clamp(0.0, 0.95);
    notifyListeners();
  }

  void setSpiralLayers(int value) {
    spiralLayers = value.clamp(1, 8);
    notifyListeners();
  }

  void setSpiralLayerDistance(double value) {
    spiralLayerDistance = value.clamp(1.0, 80.0);
    notifyListeners();
  }

  void setSpiralClockwise(bool value) {
    spiralClockwise = value;
    notifyListeners();
  }

  void setDefaultTextMode(TextMode mode) {
    defaultTextMode = mode;
    notifyListeners();
  }

  void sampleStyle(ObjectStyle style, {String? sourceName}) {
    activeStyle = style;
    if (selectedObjectIds.isEmpty) {
      showToast('Sampled style');
      notifyListeners();
      return;
    }

    // Eyedropper samples the paint of the clicked element and applies it to the
    // selected element(s) as a fill, preserving their stroke and effects.
    final sampled = style.fillEnabled
        ? style
        : (style.strokeEnabled
              ? style.copyWith(
                  fillEnabled: true,
                  fillType: FillType.solid,
                  fillColor: style.strokeColor,
                  fillOpacity: style.strokeOpacity,
                  clearGradient: true,
                  clearFillImage: true,
                )
              : style.copyWith(fillEnabled: true, fillType: FillType.solid));
    final usesGradient =
        sampled.fillType == FillType.linear ||
        sampled.fillType == FillType.radial ||
        sampled.fillType == FillType.reflect;
    final usesImage =
        sampled.fillType == FillType.image && sampled.fillImageSrc != null;
    final gradient = usesGradient && sampled.fillGradient != null
        ? cloneGradient(sampled.fillGradient!)
        : null;

    ObjectStyle applyFill(ObjectStyle target) => target.copyWith(
      fillEnabled: true,
      fillType: sampled.fillType,
      fillColor: sampled.fillColor,
      fillOpacity: sampled.fillOpacity,
      fillGradient: gradient,
      clearGradient: gradient == null,
      fillImageSrc: usesImage ? sampled.fillImageSrc : null,
      fillImageNaturalWidth: sampled.fillImageNaturalWidth,
      fillImageNaturalHeight: sampled.fillImageNaturalHeight,
      fillImageScale: sampled.fillImageScale,
      fillImageRotation: sampled.fillImageRotation,
      fillImageMode: sampled.fillImageMode,
      clearFillImage: !usesImage,
      fillPatternId: sampled.fillPatternId,
      fillPatternScale: sampled.fillPatternScale,
      fillPatternRotation: sampled.fillPatternRotation,
    );

    final idSet = selectedObjectIds.toSet();
    final childIds = <String>{};
    for (final obj in selectedObjects) {
      if (obj is GroupObject) {
        for (final member in getGroupMembers(doc.objects, obj.id)) {
          if (member is! GroupObject) childIds.add(member.id);
        }
      }
    }
    final nextObjects = doc.objects.map((o) {
      if ((idSet.contains(o.id) || childIds.contains(o.id)) &&
          o is! GroupObject) {
        return o.copyBase(style: applyFill(o.style));
      }
      return o;
    }).toList();
    _setDoc(doc.copyWith(objects: nextObjects));
    final label = (sourceName ?? '').trim();
    showToast(
      label.isEmpty ? 'Sampled fill from element' : 'Sampled fill from $label',
    );
  }

  /// Distinct opaque colors used by visible elements on the active page.
  List<String> get elementColors {
    final ordered = <String>[];
    final seen = <String>{};
    void addColor(String? raw) {
      if (raw == null) return;
      final color = raw.trim();
      if (color.isEmpty) return;
      final normalized = color.toUpperCase();
      if (seen.add(normalized)) ordered.add(normalized);
    }

    const gradientTypes = {FillType.linear, FillType.radial, FillType.reflect};
    for (final obj in doc.objects) {
      if (!obj.visible) continue;
      final style = obj.style;
      if (style.fillEnabled) {
        if (gradientTypes.contains(style.fillType)) {
          final gradient = style.fillGradient;
          if (gradient != null) {
            for (final stop in gradient.stops) {
              addColor(stop.color);
            }
          }
        } else if (style.fillType != FillType.image) {
          addColor(style.fillColor);
        }
      }
      if (style.strokeEnabled) addColor(style.strokeColor);
      if (style.shadowEnabled) addColor(style.shadowColor);
      for (final effect in style.effects) {
        if (!effect.isBlur) addColor(effect.color);
      }
      if (obj is TextObject) {
        if (obj.frameFillEnabled) addColor(obj.frameFillColor);
        if (obj.frameStrokeEnabled) addColor(obj.frameStrokeColor);
      } else if (obj is ButtonObject) {
        addColor(obj.textColor);
      }
    }
    return ordered;
  }

  void applyFillToObject(String objectId) {
    final target = doc.objects.where((o) => o.id == objectId).firstOrNull;
    if (target == null ||
        target.locked ||
        target is GroupObject ||
        target is ImageObject) {
      return;
    }
    final updated = target.copyBase(
      style: target.style.copyWith(
        fillEnabled: true,
        fillType: activeStyle.fillType,
        fillColor: activeStyle.fillColor,
        fillOpacity: activeStyle.fillOpacity,
        fillGradient: activeStyle.fillGradient == null
            ? null
            : cloneGradient(activeStyle.fillGradient!),
        clearGradient: activeStyle.fillGradient == null,
        fillImageSrc: activeStyle.fillImageSrc,
        fillImageNaturalWidth: activeStyle.fillImageNaturalWidth,
        fillImageNaturalHeight: activeStyle.fillImageNaturalHeight,
        fillImageScale: activeStyle.fillImageScale,
        fillImageRotation: activeStyle.fillImageRotation,
        fillImageMode: activeStyle.fillImageMode,
        clearFillImage: activeStyle.fillImageSrc == null,
        fillPatternId: activeStyle.fillPatternId,
        fillPatternScale: activeStyle.fillPatternScale,
        fillPatternRotation: activeStyle.fillPatternRotation,
      ),
    );
    commitObjectChange(updated);
    showToast('Filled ${target.name}');
  }

  void updateActiveStyle({
    bool? fillEnabled,
    FillType? fillType,
    String? fillColor,
    double? fillOpacity,
    GradientConfig? fillGradient,
    bool clearGradient = false,
    String? fillImageSrc,
    double? fillImageNaturalWidth,
    double? fillImageNaturalHeight,
    double? fillImageScale,
    double? fillImageRotation,
    ImageFillMode? fillImageMode,
    bool clearFillImage = false,
    String? fillPatternId,
    double? fillPatternScale,
    double? fillPatternRotation,
    bool? strokeEnabled,
    String? strokeColor,
    double? strokeWidth,
    double? strokeOpacity,
    StrokeCapType? strokeCap,
    StrokeJoinType? strokeJoin,
    StrokeDashType? strokeDash,
    double? opacity,
    BlendModeType? blendMode,
    bool? shadowEnabled,
    String? shadowColor,
    double? shadowOpacity,
    double? shadowBlur,
    double? shadowOffsetX,
    double? shadowOffsetY,
    List<ObjectEffect>? effects,
  }) {
    final patch = activeStyle.copyWith(
      fillEnabled: fillEnabled,
      fillType: fillType,
      fillColor: fillColor,
      fillOpacity: fillOpacity,
      fillGradient: fillGradient == null ? null : cloneGradient(fillGradient),
      clearGradient: clearGradient,
      fillImageSrc: fillImageSrc,
      fillImageNaturalWidth: fillImageNaturalWidth,
      fillImageNaturalHeight: fillImageNaturalHeight,
      fillImageScale: fillImageScale,
      fillImageRotation: fillImageRotation,
      fillImageMode: fillImageMode,
      clearFillImage: clearFillImage,
      fillPatternId: fillPatternId,
      fillPatternScale: fillPatternScale,
      fillPatternRotation: fillPatternRotation,
      strokeEnabled: strokeEnabled,
      strokeColor: strokeColor,
      strokeWidth: strokeWidth,
      strokeOpacity: strokeOpacity,
      strokeCap: strokeCap,
      strokeJoin: strokeJoin,
      strokeDash: strokeDash,
      opacity: opacity,
      blendMode: blendMode,
      shadowEnabled: shadowEnabled,
      shadowColor: shadowColor,
      shadowOpacity: shadowOpacity,
      shadowBlur: shadowBlur,
      shadowOffsetX: shadowOffsetX,
      shadowOffsetY: shadowOffsetY,
      effects: effects,
    );
    activeStyle = patch;
    if (selectedObjectIds.isEmpty) {
      notifyListeners();
      return;
    }

    final idSet = selectedObjectIds.toSet();
    final childIds = <String>{};
    for (final obj in selectedObjects) {
      if (obj is GroupObject) {
        for (final m in getGroupMembers(doc.objects, obj.id)) {
          if (m is! GroupObject) childIds.add(m.id);
        }
      }
    }
    ObjectStyle applyStyle(ObjectStyle base, {required bool isGroup}) {
      if (isGroup) {
        return base.copyWith(
          opacity: opacity ?? base.opacity,
          blendMode: blendMode ?? base.blendMode,
        );
      }
      return base.copyWith(
        fillEnabled: fillEnabled,
        fillType: fillType,
        fillColor: fillColor,
        fillOpacity: fillOpacity,
        fillGradient: fillGradient == null ? null : cloneGradient(fillGradient),
        clearGradient: clearGradient,
        fillImageSrc: fillImageSrc,
        fillImageNaturalWidth: fillImageNaturalWidth,
        fillImageNaturalHeight: fillImageNaturalHeight,
        fillImageScale: fillImageScale,
        fillImageRotation: fillImageRotation,
        fillImageMode: fillImageMode,
        clearFillImage: clearFillImage,
        fillPatternId: fillPatternId,
        fillPatternScale: fillPatternScale,
        fillPatternRotation: fillPatternRotation,
        strokeEnabled: strokeEnabled,
        strokeColor: strokeColor,
        strokeWidth: strokeWidth,
        strokeOpacity: strokeOpacity,
        strokeCap: strokeCap,
        strokeJoin: strokeJoin,
        strokeDash: strokeDash,
        opacity: opacity,
        blendMode: blendMode,
        shadowEnabled: shadowEnabled,
        shadowColor: shadowColor,
        shadowOpacity: shadowOpacity,
        shadowBlur: shadowBlur,
        shadowOffsetX: shadowOffsetX,
        shadowOffsetY: shadowOffsetY,
        effects: effects,
      );
    }

    final nextObjects = doc.objects.map((o) {
      if (idSet.contains(o.id)) {
        return o.copyBase(
          style: applyStyle(o.style, isGroup: o is GroupObject),
        );
      }
      if (childIds.contains(o.id)) {
        final contentOnly = ObjectStyle(
          fillEnabled: fillEnabled ?? o.style.fillEnabled,
          fillType: fillType ?? o.style.fillType,
          fillColor: fillColor ?? o.style.fillColor,
          fillOpacity: fillOpacity ?? o.style.fillOpacity,
          fillGradient: fillGradient == null
              ? o.style.fillGradient
              : cloneGradient(fillGradient),
          fillImageSrc: clearFillImage
              ? null
              : (fillImageSrc ?? o.style.fillImageSrc),
          fillImageNaturalWidth:
              fillImageNaturalWidth ?? o.style.fillImageNaturalWidth,
          fillImageNaturalHeight:
              fillImageNaturalHeight ?? o.style.fillImageNaturalHeight,
          fillImageScale: fillImageScale ?? o.style.fillImageScale,
          fillImageRotation: fillImageRotation ?? o.style.fillImageRotation,
          fillImageMode: fillImageMode ?? o.style.fillImageMode,
          fillPatternId: fillPatternId ?? o.style.fillPatternId,
          fillPatternScale: fillPatternScale ?? o.style.fillPatternScale,
          fillPatternRotation:
              fillPatternRotation ?? o.style.fillPatternRotation,
          strokeEnabled: strokeEnabled ?? o.style.strokeEnabled,
          strokeColor: strokeColor ?? o.style.strokeColor,
          strokeWidth: strokeWidth ?? o.style.strokeWidth,
          strokeOpacity: strokeOpacity ?? o.style.strokeOpacity,
          strokeCap: strokeCap ?? o.style.strokeCap,
          strokeJoin: strokeJoin ?? o.style.strokeJoin,
          strokeDash: strokeDash ?? o.style.strokeDash,
          opacity: o.style.opacity,
          blendMode: o.style.blendMode,
          shadowEnabled: shadowEnabled ?? o.style.shadowEnabled,
          shadowColor: shadowColor ?? o.style.shadowColor,
          shadowOpacity: shadowOpacity ?? o.style.shadowOpacity,
          shadowBlur: shadowBlur ?? o.style.shadowBlur,
          shadowOffsetX: shadowOffsetX ?? o.style.shadowOffsetX,
          shadowOffsetY: shadowOffsetY ?? o.style.shadowOffsetY,
          effects: effects ?? o.style.effects,
        );
        return o.copyBase(style: contentOnly);
      }
      return o;
    }).toList();
    _setDoc(doc.copyWith(objects: nextObjects));
  }

  // Objects ---------------------------------------------------------------------------

  void addObject(VectorObject obj, {bool select = true}) {
    _setDoc(doc.copyWith(objects: [...doc.objects, obj]));
    if (select) {
      selectedObjectIds = [obj.id];
      selectedNodeId = null;
    }
    notifyListeners();
  }

  ButtonObject insertButton({
    String? label,
    double? x,
    double? y,
    double? width,
    double? height,
  }) {
    final artboard = doc.artboard;
    final w = (width ?? math.min(180.0, artboard.width * 0.6))
        .clamp(40.0, artboard.width)
        .toDouble();
    final h = (height ?? math.min(64.0, artboard.height * 0.4))
        .clamp(24.0, artboard.height)
        .toDouble();
    final cx = x ?? artboard.width / 2;
    final cy = y ?? artboard.height / 2;
    final text = label?.trim();
    final button = createButtonObject(
      id: uid('button'),
      layerId: activeLayerId,
      x: cx - w / 2,
      y: cy - h / 2,
      width: w,
      height: h,
      content: text == null || text.isEmpty ? 'Button' : text,
    );
    addObject(button);
    return button;
  }

  ConnectorObject insertConnector({
    ConnectorRoute route = ConnectorRoute.straight,
    ConnectorDirection direction = ConnectorDirection.end,
    ConnectorTip tip = ConnectorTip.arrow,
    double? x1,
    double? y1,
    double? x2,
    double? y2,
    double tipSize = 16,
    double cornerRadius = 18,
  }) {
    final artboard = doc.artboard;
    final span = (math.min(
      240.0,
      artboard.width * 0.55,
    )).clamp(40.0, artboard.width).toDouble();
    final cx = artboard.width / 2;
    final cy = artboard.height / 2;
    final baseStyle = activeStyle;
    final connector = createConnectorObject(
      id: uid('connector'),
      layerId: activeLayerId,
      x1: x1 ?? cx - span / 2,
      y1: y1 ?? cy,
      x2: x2 ?? cx + span / 2,
      y2: y2 ?? cy,
      route: route,
      direction: direction,
      tip: tip,
      tipSize: tipSize,
      cornerRadius: cornerRadius,
      style: baseStyle.copyWith(
        fillEnabled: false,
        fillOpacity: 0,
        strokeEnabled: true,
        strokeWidth: math.max(1, baseStyle.strokeWidth),
        opacity: 1,
        blendMode: BlendModeType.normal,
        effects: const [],
      ),
    );
    addObject(connector);
    return connector;
  }

  void addObjects(
    List<VectorObject> objects, {
    String? groupName,
    bool select = true,
  }) {
    if (objects.isEmpty) return;
    if (objects.length == 1) {
      addObject(objects.first, select: select);
      return;
    }
    final groupId = uid('grp');
    final group = GroupObject(
      id: groupId,
      name: groupName ?? 'Brush Stroke',
      layerId: activeLayerId,
      visible: true,
      locked: false,
      style: defaultStyle.copyWith(
        fillEnabled: false,
        strokeEnabled: false,
        opacity: 1,
        blendMode: BlendModeType.normal,
      ),
    );
    final members = objects
        .map((o) => o.copyBase(layerId: activeLayerId, groupParentId: groupId))
        .toList();
    _setDoc(doc.copyWith(objects: [...doc.objects, ...members, group]));
    if (select) {
      selectedObjectIds = [group.id];
      selectedNodeId = null;
    }
    notifyListeners();
  }

  List<VectorObject> _collectWithDescendants(Iterable<String> rootIds) {
    final ids = <String>{...rootIds};
    final roots = doc.objects.where((o) => ids.contains(o.id)).toList();
    for (final o in roots) {
      for (final desc in getGroupAndClipDescendants(doc.objects, o.id)) {
        ids.add(desc.id);
      }
    }
    return doc.objects.where((o) => ids.contains(o.id)).toList();
  }

  List<VectorObject> _pruneEmptyGroups(List<VectorObject> objects) {
    var current = objects;
    var changed = true;
    while (changed) {
      changed = false;
      final next = <VectorObject>[];
      for (final obj in current) {
        if (obj is GroupObject) {
          final hasMember = current.any((o) => o.groupParentId == obj.id);
          if (!hasMember) {
            changed = true;
            continue;
          }
        }
        next.add(obj);
      }
      if (changed) {
        final ids = next.map((o) => o.id).toSet();
        current = next
            .map(
              (o) =>
                  (o.groupParentId != null && !ids.contains(o.groupParentId)) ||
                      (o.clipParentId != null && !ids.contains(o.clipParentId))
                  ? o.copyBase(clearGroupParent: true, clearClipParent: true)
                  : o,
            )
            .toList();
      }
    }
    return current;
  }

  void deleteSelected() {
    if (selectedObjectIds.isEmpty) return;
    final removedIds = _collectWithDescendants(selectedObjectIds)
        .map((o) => o.id)
        .toSet();
    final remaining = doc.objects.where((o) => !removedIds.contains(o.id)).map((
      o,
    ) {
      var next = o;
      if (next.clipParentId != null && removedIds.contains(next.clipParentId)) {
        next = next.copyBase(clearClipParent: true);
      }
      if (next.groupParentId != null &&
          removedIds.contains(next.groupParentId)) {
        next = next.copyBase(clearGroupParent: true);
      }
      return next;
    }).toList();
    _setDoc(doc.copyWith(objects: _pruneEmptyGroups(remaining)));
    selectedObjectIds = [];
    selectedNodeId = null;
    notifyListeners();
  }

  void copySelected() {
    if (selectedObjects.isEmpty) return;
    clipboardObjects = _collectWithDescendants(selectedObjects.map((o) => o.id))
        .map(
          (o) => VectorObject.fromJson(Map<String, dynamic>.from(o.toJson())),
        )
        .toList();
    showToast(
      'Copied ${selectedObjects.length} item${selectedObjects.length == 1 ? '' : 's'}',
    );
  }

  void paste({Point? atWorldPoint}) {
    if (clipboardObjects.isEmpty) return;
    var dx = 24.0;
    var dy = 24.0;
    if (atWorldPoint != null) {
      var minX = double.infinity;
      var minY = double.infinity;
      var maxX = -double.infinity;
      var maxY = -double.infinity;
      for (final o in clipboardObjects.where((o) => o is! GroupObject)) {
        final b = getEffectiveObjectBounds(o, clipboardObjects);
        if (b.x < minX) minX = b.x;
        if (b.y < minY) minY = b.y;
        if (b.right > maxX) maxX = b.right;
        if (b.bottom > maxY) maxY = b.bottom;
      }
      if (minX.isFinite) {
        dx = atWorldPoint.x - (minX + maxX) / 2;
        dy = atWorldPoint.y - (minY + maxY) / 2;
      }
    }
    final idMap = {
      for (final o in clipboardObjects)
        o.id: uid(o is GroupObject ? 'grp' : 'obj'),
    };
    final pasted = clipboardObjects.map((o) {
      final moved = translateObject(o, dx, dy);
      return moved.copyBase(
        id: idMap[o.id],
        layerId: activeLayerId,
        locked: false,
        clipParentId: o.clipParentId == null ? null : idMap[o.clipParentId],
        groupParentId: o.groupParentId == null ? null : idMap[o.groupParentId],
        clearClipParent:
            o.clipParentId == null || !idMap.containsKey(o.clipParentId),
        clearGroupParent:
            o.groupParentId == null || !idMap.containsKey(o.groupParentId),
      );
    }).toList();
    final roots = pasted
        .where((o) => o.groupParentId == null && o.clipParentId == null)
        .toList();
    final nextSelected = (roots.isNotEmpty ? roots : pasted)
        .map((o) => o.id)
        .toList();
    _setDoc(doc.copyWith(objects: [...doc.objects, ...pasted]));
    selectedObjectIds = nextSelected;
    selectedNodeId = null;
    showToast(
      'Pasted ${nextSelected.length} item${nextSelected.length == 1 ? '' : 's'}',
    );
  }

  void duplicateSelected() {
    if (selectedObjects.isEmpty) return;
    final sources = _collectWithDescendants(selectedObjects.map((o) => o.id));
    final idMap = {
      for (final s in sources) s.id: uid(s is GroupObject ? 'grp' : 'obj'),
    };
    final sourceIds = sources.map((o) => o.id).toSet();
    final duplicates = sources.map((o) {
      final cloned = translateObject(o, 24, 24);
      final mappedClip = o.clipParentId == null ? null : idMap[o.clipParentId];
      final mappedGroup = o.groupParentId == null
          ? null
          : idMap[o.groupParentId];
      return cloned.copyBase(
        id: idMap[o.id],
        name: selectedObjectIds.contains(o.id) ? '${o.name} Copy' : o.name,
        clipParentId:
            mappedClip ??
            (o.clipParentId != null && !sourceIds.contains(o.clipParentId)
                ? o.clipParentId
                : null),
        groupParentId:
            mappedGroup ??
            (o.groupParentId != null && !sourceIds.contains(o.groupParentId)
                ? o.groupParentId
                : null),
        clearClipParent:
            mappedClip == null &&
            (o.clipParentId == null || sourceIds.contains(o.clipParentId)),
        clearGroupParent:
            mappedGroup == null &&
            (o.groupParentId == null || sourceIds.contains(o.groupParentId)),
      );
    }).toList();
    _setDoc(doc.copyWith(objects: [...doc.objects, ...duplicates]));
    selectedObjectIds = selectedObjects
        .map((o) => idMap[o.id])
        .whereType<String>()
        .toList();
    selectedNodeId = null;
  }

  void moveSelectedOrder(String direction) {
    if (selectedObjectIds.isEmpty) return;
    final ids = selectedObjectIds.toSet();
    for (final id in List<String>.from(ids)) {
      for (final desc in getGroupAndClipDescendants(doc.objects, id)) {
        ids.add(desc.id);
      }
    }
    final objects = [...doc.objects];
    var moved = false;
    final byLayer = <String, List<int>>{};
    for (var i = 0; i < objects.length; i++) {
      byLayer.putIfAbsent(objects[i].layerId, () => []).add(i);
    }
    for (final indices in byLayer.values) {
      if (direction == 'front' || direction == 'back') {
        final selected = indices
            .where((i) => ids.contains(objects[i].id))
            .map((i) => objects[i])
            .toList();
        if (selected.isEmpty || selected.length == indices.length) continue;
        final unselected = indices
            .where((i) => !ids.contains(objects[i].id))
            .map((i) => objects[i])
            .toList();
        final reordered = direction == 'front'
            ? [...unselected, ...selected]
            : [...selected, ...unselected];
        for (var pos = 0; pos < indices.length; pos++) {
          if (objects[indices[pos]] != reordered[pos]) {
            objects[indices[pos]] = reordered[pos];
            moved = true;
          }
        }
      } else if (direction == 'up') {
        for (var i = indices.length - 2; i >= 0; i--) {
          final a = indices[i];
          final b = indices[i + 1];
          if (ids.contains(objects[a].id) && !ids.contains(objects[b].id)) {
            final tmp = objects[a];
            objects[a] = objects[b];
            objects[b] = tmp;
            moved = true;
          }
        }
      } else {
        for (var i = 1; i < indices.length; i++) {
          final a = indices[i];
          final b = indices[i - 1];
          if (ids.contains(objects[a].id) && !ids.contains(objects[b].id)) {
            final tmp = objects[a];
            objects[a] = objects[b];
            objects[b] = tmp;
            moved = true;
          }
        }
      }
    }
    if (moved) _setDoc(doc.copyWith(objects: objects));
  }

  void toggleLockSelected() {
    if (selectedObjects.isEmpty) return;
    final allLocked = selectedObjects.every((o) => o.locked);
    final ids = _collectWithDescendants(selectedObjectIds)
        .map((o) => o.id)
        .toSet();
    _setDoc(
      doc.copyWith(
        objects: doc.objects
            .map((o) => ids.contains(o.id) ? o.copyBase(locked: !allLocked) : o)
            .toList(),
      ),
    );
    showToast(allLocked ? 'Unlocked' : 'Locked');
  }

  void flipSelected(bool horizontal) {
    if (selectedObjects.isEmpty) return;
    final bounds = _combinedBounds(selectedObjects);
    final center = bounds.center;
    final ids = _collectWithDescendants(selectedObjectIds)
        .map((o) => o.id)
        .toSet();
    var updatedList = doc.objects
        .where((o) => ids.contains(o.id) && o is! GroupObject)
        .map(
          (o) => flipObject(o, horizontal: horizontal, centerOverride: center),
        )
        .toList();
    final byId = {for (final o in updatedList) o.id: o};
    _setDoc(
      doc.copyWith(objects: doc.objects.map((o) => byId[o.id] ?? o).toList()),
    );
  }

  BoundingBox _combinedBounds(List<VectorObject> objects) {
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = -double.infinity;
    var maxY = -double.infinity;
    for (final obj in objects) {
      final b = getEffectiveObjectBounds(obj, doc.objects);
      if (b.x < minX) minX = b.x;
      if (b.y < minY) minY = b.y;
      if (b.right > maxX) maxX = b.right;
      if (b.bottom > maxY) maxY = b.bottom;
    }
    if (!minX.isFinite) return const BoundingBox(0, 0, 1, 1);
    return BoundingBox(minX, minY, maxX - minX, maxY - minY);
  }

  void convertSelectedToCurve() {
    final obj = selectedObject;
    if (obj == null || obj is PathObject || obj is GroupObject) return;
    final converted = shapeToPathObject(obj);
    commitObjectChange(converted);
    activeTool = ToolId.node;
    notifyListeners();
  }

  bool get canCreateTextOnPath {
    final selected = selectedObjects;
    if (selected.length != 2) return false;
    final texts = selected.whereType<TextObject>().toList();
    if (texts.length != 1) return false;
    final text = texts.single;
    final target = selected.firstWhere((o) => o.id != text.id);
    if (text.locked || target.locked) return false;
    return target is RectObject ||
        target is EllipseObject ||
        target is PolygonObject ||
        target is PathObject ||
        target is LineObject;
  }

  void createTextOnPath() {
    if (!canCreateTextOnPath) {
      showToast('Select one text and one shape or path');
      return;
    }
    final selected = selectedObjects;
    final text = selected.whereType<TextObject>().single;
    final target = selected.firstWhere((o) => o.id != text.id);
    final updated = text.copyWith(
      followPathId: target.id,
      followPathOffset: 0,
      rotation: 0,
      shear: 0,
      flipX: false,
      flipY: false,
      frameFillEnabled: false,
      frameStrokeEnabled: false,
    );
    selectedObjectIds = [text.id];
    selectedNodeId = null;
    commitObjectChange(updated);
    showToast('Text follows ${target.name}');
  }

  void detachTextFromPath() {
    final obj = selectedObject;
    if (obj is! TextObject || obj.followPathId == null) return;
    commitObjectChange(obj.copyWith(clearFollowPath: true));
    showToast('Text detached from path');
  }

  void updateSelectedSpiral({
    double? turns,
    double? innerRatio,
    int? layers,
    double? layerDistance,
    double? radius,
    bool? clockwise,
  }) {
    final obj = selectedObject;
    if (obj is! PathObject || obj.spiral == null || obj.locked) return;
    final current = obj.spiral!;
    final next = current.copyWith(
      turns: turns?.clamp(0.25, 24.0),
      innerRatio: innerRatio?.clamp(0.0, 0.95),
      layers: layers?.clamp(1, 8),
      layerDistance: layerDistance?.clamp(1.0, 80.0),
      radius: radius?.clamp(2.0, 4000.0),
      clockwise: clockwise,
    );
    final data = buildSpiralPathData(
      center: Point(next.centerX, next.centerY),
      radius: next.radius,
      layers: next.layers,
      layerDistance: next.layerDistance,
      innerRatio: next.innerRatio,
      turns: next.turns,
      startAngle: next.startAngle,
      clockwise: next.clockwise,
    );
    final meta = next.copyWith(layers: data.layerCount);
    final baseName = obj.name.startsWith('Spiral') ? 'Spiral' : obj.name;
    final nextName = data.layerCount > 1
        ? '$baseName (${data.layerCount} layers)'
        : baseName;
    selectedNodeId = null;
    commitObjectChange(
      obj.copyWith(
        name: nextName,
        nodes: data.nodes,
        closed: false,
        subpaths: data.subpaths,
        spiral: meta,
      ),
    );
  }

  Future<void> convertSelectedTextToCurve() async {
    final obj = selectedObject;
    if (obj is! TextObject || obj.locked) {
      showToast('Select an unlocked text object');
      return;
    }
    try {
      showToast('Converting text to curve…');
      final traced = await traceTextToCurves(obj);
      if (traced.isEmpty) {
        showToast('Could not convert text to curve');
        return;
      }
      final first = traced.first;
      final replacement = PathObject(
        id: obj.id,
        name: '${obj.name} (Curve)',
        layerId: obj.layerId,
        visible: obj.visible,
        locked: obj.locked,
        clipParentId: obj.clipParentId,
        groupParentId: obj.groupParentId,
        style: first.style,
        nodes: first.nodes,
        closed: first.closed,
        subpaths: first.subpaths,
        fillRule: first.fillRule,
      );
      _setDoc(
        doc.copyWith(
          objects: doc.objects
              .map((o) => o.id == obj.id ? replacement : o)
              .toList(),
        ),
      );
      selectedObjectIds = [obj.id];
      selectedNodeId = null;
      showToast('Text converted to curve');
    } catch (_) {
      showToast('Could not convert text to curve');
    }
  }

  Future<void> expandSelectedStrokeToCurve() async {
    final obj = selectedObject;
    if (obj == null || obj.locked || obj is GroupObject) {
      showToast('Select an unlocked stroked object');
      return;
    }
    if (!obj.style.strokeEnabled || obj.style.strokeWidth <= 0) {
      showToast('Enable a stroke before converting');
      return;
    }
    try {
      showToast('Converting stroke to curve…');
      final traced = await traceStrokeToCurves(obj);
      if (traced.isEmpty) {
        showToast('Could not convert stroke to curve');
        return;
      }
      final first = traced.first;
      final replacement = PathObject(
        id: obj.id,
        name: '${obj.name} (Stroke Curve)',
        layerId: obj.layerId,
        visible: obj.visible,
        locked: obj.locked,
        clipParentId: obj.clipParentId,
        groupParentId: obj.groupParentId,
        style: first.style,
        nodes: first.nodes,
        closed: first.closed,
        subpaths: first.subpaths,
        fillRule: first.fillRule,
      );
      _setDoc(
        doc.copyWith(
          objects: doc.objects
              .map((o) => o.id == obj.id ? replacement : o)
              .toList(),
        ),
      );
      selectedObjectIds = [obj.id];
      selectedNodeId = null;
      showToast('Stroke converted to curve');
    } catch (_) {
      showToast('Could not convert stroke to curve');
    }
  }

  Future<bool> traceSelectedImage(TraceSettings settings) async {
    final obj = selectedObject;
    if (obj is! ImageObject || obj.locked) {
      showToast('Select an unlocked image to trace');
      return false;
    }
    try {
      final src = obj.src;
      if (!src.startsWith('data:')) {
        showToast('Only embedded images can be traced');
        return false;
      }
      final comma = src.indexOf(',');
      if (comma < 0) {
        showToast('Could not read image data');
        return false;
      }
      final meta = src.substring(0, comma);
      final data = src.substring(comma + 1);
      final bytes = meta.contains(';base64')
          ? base64Decode(data)
          : Uint8List.fromList(utf8.encode(Uri.decodeComponent(data)));
      final decoded = img.decodeImage(bytes);
      if (decoded == null) {
        showToast('Could not decode image');
        return false;
      }
      showToast('Tracing image…');
      final traced = traceImageToPaths(
        decoded,
        layerId: obj.layerId,
        name: '${obj.name} Trace',
        baseStyle: activeStyle.copyWith(
          fillEnabled: true,
          fillType: FillType.solid,
          fillOpacity: 1,
          fillGradient: null,
          clearGradient: true,
          strokeEnabled: false,
          opacity: 1,
          blendMode: BlendModeType.normal,
          shadowEnabled: false,
        ),
        x: obj.x,
        y: obj.y,
        width: obj.width,
        height: obj.height,
        settings: settings,
        useAverageColor: true,
      );
      if (traced.isEmpty) {
        showToast('No traceable areas found');
        return false;
      }
      final center = Point(obj.x + obj.width / 2, obj.y + obj.height / 2);
      final paths = obj.rotation == 0
          ? traced
          : traced
                .map(
                  (p) => rotateObjectBy(p, center, obj.rotation) as PathObject,
                )
                .toList();
      VectorObject replacementRoot;
      List<VectorObject> replacements;
      if (paths.length == 1) {
        final path = paths.first.copyWith(
          id: obj.id,
          name: '${obj.name} (Trace)',
          layerId: obj.layerId,
          clipParentId: obj.clipParentId,
          groupParentId: obj.groupParentId,
        );
        replacementRoot = path;
        replacements = [path];
      } else {
        final groupId = uid('grp');
        final group = GroupObject(
          id: groupId,
          name: '${obj.name} Trace',
          layerId: obj.layerId,
          visible: obj.visible,
          locked: false,
          clipParentId: obj.clipParentId,
          groupParentId: obj.groupParentId,
          style: defaultStyle.copyWith(
            fillEnabled: false,
            strokeEnabled: false,
            opacity: 1,
            blendMode: BlendModeType.normal,
          ),
        );
        final members = paths
            .map(
              (p) => p.copyBase(
                layerId: obj.layerId,
                groupParentId: groupId,
                clearClipParent: true,
              ),
            )
            .toList();
        replacementRoot = group;
        replacements = [...members, group];
      }
      final nextObjects = <VectorObject>[];
      for (final o in doc.objects) {
        if (o.id == obj.id) {
          nextObjects.addAll(replacements);
        } else {
          nextObjects.add(o);
        }
      }
      _setDoc(doc.copyWith(objects: nextObjects));
      selectedObjectIds = [replacementRoot.id];
      selectedNodeId = null;
      showToast(
        'Traced image to ${paths.length} vector path${paths.length == 1 ? '' : 's'}',
      );
      return true;
    } catch (_) {
      showToast('Could not trace image');
      return false;
    }
  }

  void groupSelected() {
    if (!canGroupObjects(selectedObjects)) {
      showToast('Select 2+ components in the same layer to group');
      return;
    }
    final selectedIdSet = selectedObjects.map((o) => o.id).toSet();
    final roots = selectedObjects.where((o) {
      String? curr = o.groupParentId;
      final seen = <String>{};
      while (curr != null && !seen.contains(curr)) {
        seen.add(curr);
        if (selectedIdSet.contains(curr)) return false;
        curr = doc.objects
            .where((x) => x.id == curr)
            .firstOrNull
            ?.groupParentId;
      }
      return true;
    }).toList();
    final layerId = roots.first.layerId;
    final firstGroupParent = roots.first.groupParentId;
    final commonGroupParentId =
        firstGroupParent != null &&
            roots.every((r) => r.groupParentId == firstGroupParent) &&
            doc.objects.any(
              (o) =>
                  o.id == firstGroupParent &&
                  o is GroupObject &&
                  o.layerId == layerId,
            )
        ? firstGroupParent
        : null;
    final rootIds = roots.map((r) => r.id).toSet();
    final blockIds = {...rootIds};
    for (final root in roots) {
      for (final desc in getGroupAndClipDescendants(doc.objects, root.id)) {
        blockIds.add(desc.id);
      }
    }
    final groupNum = doc.objects.whereType<GroupObject>().length + 1;
    final newGroup = GroupObject(
      id: uid('grp'),
      name: 'Group $groupNum',
      layerId: layerId,
      visible: true,
      locked: false,
      groupParentId: commonGroupParentId,
      style: defaultStyle.copyWith(
        fillEnabled: false,
        strokeEnabled: false,
        opacity: 1,
        blendMode: BlendModeType.normal,
      ),
    );
    var lastBlockIdx = -1;
    for (var i = 0; i < doc.objects.length; i++) {
      if (blockIds.contains(doc.objects[i].id)) lastBlockIdx = i;
    }
    final before = <VectorObject>[];
    final block = <VectorObject>[];
    final after = <VectorObject>[];
    for (var i = 0; i < doc.objects.length; i++) {
      final o = doc.objects[i];
      if (blockIds.contains(o.id)) {
        block.add(
          rootIds.contains(o.id) ? o.copyBase(groupParentId: newGroup.id) : o,
        );
      } else if (i < lastBlockIdx) {
        before.add(o);
      } else {
        after.add(o);
      }
    }
    _setDoc(doc.copyWith(objects: [...before, ...block, newGroup, ...after]));
    selectedObjectIds = [newGroup.id];
    selectedNodeId = null;
    multiSelectMode = false;
    showToast('Grouped ${roots.length} components');
  }

  void ungroupSelected() {
    final groups = selectedObjects
        .where((o) => o is GroupObject && !o.locked)
        .cast<GroupObject>()
        .toList();
    if (groups.isEmpty) return;
    final groupMap = {for (final g in groups) g.id: g};
    final releasedIds = <String>[];
    final nextObjects = <VectorObject>[];
    for (final o in doc.objects) {
      if (groupMap.containsKey(o.id)) continue;
      if (o.groupParentId != null && groupMap.containsKey(o.groupParentId)) {
        releasedIds.add(o.id);
        final parent = groupMap[o.groupParentId]!;
        nextObjects.add(
          parent.groupParentId == null
              ? o.copyBase(clearGroupParent: true)
              : o.copyBase(groupParentId: parent.groupParentId),
        );
      } else {
        nextObjects.add(o);
      }
    }
    _setDoc(doc.copyWith(objects: nextObjects));
    selectedObjectIds = [
      ...selectedObjectIds.where((id) => !groupMap.containsKey(id)),
      ...releasedIds,
    ];
    selectedNodeId = null;
    showToast('Ungrouped components');
  }

  void breakApartSelectedCurves() {
    final selectedIds = selectedObjectIds.toSet();
    if (selectedIds.isEmpty) return;
    final nextObjects = <VectorObject>[];
    final nextSelected = <String>[];
    var splitCount = 0;
    var pieceCount = 0;
    for (final obj in doc.objects) {
      if (!selectedIds.contains(obj.id)) {
        nextObjects.add(obj);
        continue;
      }
      if (obj is PathObject && _canBreakApartPath(obj)) {
        final pieces = breakApartPathObject(obj);
        if (pieces.length > 1) {
          nextObjects.addAll(pieces);
          nextSelected.addAll(pieces.map((p) => p.id));
          splitCount++;
          pieceCount += pieces.length;
          continue;
        }
      }
      nextObjects.add(obj);
      nextSelected.add(obj.id);
    }
    if (splitCount == 0) {
      showToast('No whitespace to break apart');
      return;
    }
    _setDoc(doc.copyWith(objects: nextObjects));
    selectedObjectIds = nextSelected;
    selectedNodeId = null;
    showToast(
      splitCount == 1
          ? 'Broke apart curve into $pieceCount curves'
          : 'Broke apart $splitCount curves',
    );
  }

  void booleanOp(BooleanOpType op) {
    if (selectedObjectIds.length < 2) return;
    final idSet = selectedObjectIds.toSet();
    final ordered = doc.objects.where((o) => idSet.contains(o.id)).toList();
    final result = performBooleanOperation(ordered, op);
    if (result.object == null) {
      showToast(result.emptyReason ?? 'Cannot apply boolean operation');
      return;
    }
    final resultObj = result.object!;
    final insertAnchorId = op == BooleanOpType.subtract
        ? ordered.first.id
        : ordered.last.id;
    final nextObjects = <VectorObject>[];
    for (final obj in doc.objects) {
      if (obj.id == insertAnchorId) nextObjects.add(resultObj);
      if (!idSet.contains(obj.id)) nextObjects.add(obj);
    }
    _setDoc(doc.copyWith(objects: nextObjects));
    selectedObjectIds = [resultObj.id];
    selectedNodeId = null;
    multiSelectMode = false;
    const labels = {
      BooleanOpType.union: 'Combined with Union',
      BooleanOpType.subtract: 'Subtracted selection',
      BooleanOpType.intersect: 'Intersected selection',
      BooleanOpType.exclude: 'Excluded overlap',
    };
    showToast(labels[op]!);
  }

  // Node editing ----------------------------------------------------------------------

  void changeSelectedNodeMode(NodeHandleMode mode) {
    final obj = selectedObject;
    final nodeId = selectedNodeId;
    if (obj is! PathObject || nodeId == null) return;
    final nextNodes = obj.nodes.map((n) {
      if (n.id != nodeId) return n;
      if (mode == NodeHandleMode.corner) {
        return n.copyWith(mode: mode);
      }
      var outH = n.outHandle;
      var inH = n.inHandle;
      if (outH == null && inH == null) {
        outH = const Point(28, 0);
        inH = const Point(-28, 0);
      } else if (outH != null && inH == null) {
        inH = Point(-outH.x, -outH.y);
      } else if (inH != null && outH == null) {
        outH = Point(-inH.x, -inH.y);
      } else if (outH != null && inH != null) {
        final outLen = outH.distanceTo(const Point(0, 0));
        final safeOut = outLen == 0 ? 24.0 : outLen;
        final inLen = mode == NodeHandleMode.symmetric
            ? outLen
            : inH.distanceTo(const Point(0, 0));
        final safeIn = inLen == 0 ? 24.0 : inLen;
        inH = Point(-outH.x / safeOut * safeIn, -outH.y / safeOut * safeIn);
      }
      return n.copyWith(mode: mode, inHandle: inH, outHandle: outH);
    }).toList();
    commitObjectChange(obj.copyWith(nodes: nextNodes));
  }

  void toggleSelectedPathClosed() {
    final obj = selectedObject;
    if (obj is! PathObject) return;
    commitObjectChange(obj.copyWith(closed: !obj.closed));
  }

  void deleteSelectedNode() {
    final obj = selectedObject;
    final nodeId = selectedNodeId;
    if (obj is! PathObject || nodeId == null || obj.nodes.length <= 2) return;
    final nextNodes = obj.nodes.where((n) => n.id != nodeId).toList();
    commitObjectChange(obj.copyWith(nodes: nextNodes));
    selectedNodeId = nextNodes.firstOrNull?.id;
    notifyListeners();
  }

  void insertNodeAtPoint(Point worldPt) {
    final obj = selectedObject;
    if (obj is! PathObject) return;
    final closest = closestPointOnPath(obj.nodes, obj.closed, worldPt);
    if (closest == null || closest.distance > 18 / viewport.zoom) return;
    final result = insertNodeOnPath(
      obj.nodes,
      obj.closed,
      closest.segIndex,
      closest.t,
    );
    commitObjectChange(obj.copyWith(nodes: result.nodes));
    selectedNodeId = result.insertedId;
    notifyListeners();
  }

  // Text editing ----------------------------------------------------------------------

  void startEditingText(String id) {
    editingTextId = id;
    notifyListeners();
  }

  void finishEditingText() {
    editingTextId = null;
    notifyListeners();
  }

  void updateTextContent(String id, String content) {
    final obj = doc.objects.where((o) => o.id == id).firstOrNull;
    if (obj is TextObject) {
      final next = syncTextObjectDimensions(obj.copyWith(content: content));
      final updated = doc.copyWith(
        objects: doc.objects.map((o) => o.id == id ? next : o).toList(),
      );
      _setDoc(updated, recordHistory: false);
    } else if (obj is ButtonObject) {
      final next = obj.copyWith(content: content);
      final updated = doc.copyWith(
        objects: doc.objects.map((o) => o.id == id ? next : o).toList(),
      );
      _setDoc(updated, recordHistory: false);
    }
  }

  // Pen -------------------------------------------------------------------------------

  void setPenDraft(PenDraft? draft) {
    penDraft = draft;
    notifyListeners();
  }

  void updatePenHover(Point? hover, bool closingHover) {
    if (penDraft == null) return;
    penDraft = penDraft!.copyWith(
      hoverPoint: hover,
      closingHover: closingHover,
    );
    // High-frequency cursor/drag preview: repaint only the canvas overlay
    // instead of rebuilding the whole editor shell on every pointer move.
    _requestCanvasRepaint();
  }

  void addPenPoint(Point pt, {Point? outHandle}) {
    final draft = penDraft ?? const PenDraft(nodes: []);
    final node = AnchorNode(
      id: uid('node'),
      x: pt.x,
      y: pt.y,
      outHandle: outHandle,
    );
    penDraft = draft.copyWith(nodes: [...draft.nodes, node]);
    notifyListeners();
  }

  void updatePenLastOutHandle(Point delta) {
    if (penDraft == null || penDraft!.nodes.isEmpty) return;
    final nodes = [...penDraft!.nodes];
    final last = nodes.last;
    nodes[nodes.length - 1] = last.copyWith(
      outHandle: delta.x.abs() + delta.y.abs() < 2 ? null : delta,
      clearOutHandle: delta.x.abs() + delta.y.abs() < 2,
    );
    penDraft = penDraft!.copyWith(nodes: nodes);
    // High-frequency handle drag preview: repaint only the canvas overlay.
    _requestCanvasRepaint();
  }

  void undoPenPoint() {
    if (penDraft == null) return;
    if (penDraft!.nodes.length <= 1) {
      penDraft = null;
    } else {
      penDraft = penDraft!.copyWith(
        nodes: penDraft!.nodes.sublist(0, penDraft!.nodes.length - 1),
      );
    }
    notifyListeners();
  }

  void finishPen(bool closed) {
    final draft = penDraft;
    if (draft == null || draft.nodes.length < 2) {
      penDraft = null;
      notifyListeners();
      return;
    }
    final newPath = PathObject(
      id: uid('path'),
      name: 'Bezier Path',
      layerId: activeLayerId,
      visible: true,
      locked: false,
      nodes: draft.nodes,
      closed: closed,
      style: activeStyle.copyWith(
        fillEnabled: closed ? activeStyle.fillEnabled : false,
        fillGradient: activeStyle.fillGradient == null
            ? null
            : cloneGradient(activeStyle.fillGradient!),
      ),
    );
    penDraft = null;
    addObject(newPath);
  }

  // Layers ----------------------------------------------------------------------------

  void addLayer() {
    final layer = Layer(
      id: uid('layer'),
      name: 'Layer ${doc.layers.length + 1}',
    );
    _setDoc(doc.copyWith(layers: [...doc.layers, layer]));
    activeLayerId = layer.id;
    notifyListeners();
  }

  void updateLayer(String layerId, Layer Function(Layer) update) {
    _setDoc(
      doc.copyWith(
        layers: doc.layers.map((l) => l.id == layerId ? update(l) : l).toList(),
      ),
    );
  }

  void moveLayer(String layerId, String direction) {
    final idx = doc.layers.indexWhere((l) => l.id == layerId);
    if (idx == -1) return;
    final swapIdx = direction == 'up' ? idx + 1 : idx - 1;
    if (swapIdx < 0 || swapIdx >= doc.layers.length) return;
    final layers = [...doc.layers];
    final tmp = layers[idx];
    layers[idx] = layers[swapIdx];
    layers[swapIdx] = tmp;
    _setDoc(doc.copyWith(layers: layers));
  }

  void duplicateLayer(String layerId) {
    final source = doc.layers.where((l) => l.id == layerId).firstOrNull;
    if (source == null) return;
    final newLayerId = uid('layer');
    final newLayer = source.copyWith(
      id: newLayerId,
      name: '${source.name} Copy',
    );
    final sourceObjs = doc.objects.where((o) => o.layerId == layerId).toList();
    final idMap = {
      for (final o in sourceObjs) o.id: uid(o is GroupObject ? 'grp' : 'obj'),
    };
    final cloned = sourceObjs.map((o) {
      return o.copyBase(
        id: idMap[o.id],
        layerId: newLayerId,
        clipParentId: o.clipParentId == null ? null : idMap[o.clipParentId],
        groupParentId: o.groupParentId == null ? null : idMap[o.groupParentId],
        clearClipParent: o.clipParentId == null,
        clearGroupParent: o.groupParentId == null,
      );
    }).toList();
    final idx = doc.layers.indexWhere((l) => l.id == layerId);
    final layers = [...doc.layers]..insert(idx + 1, newLayer);
    _setDoc(doc.copyWith(layers: layers, objects: [...doc.objects, ...cloned]));
    activeLayerId = newLayerId;
    notifyListeners();
  }

  void deleteLayer(String layerId) {
    if (doc.layers.length <= 1) return;
    final nextLayers = doc.layers.where((l) => l.id != layerId).toList();
    final nextObjects = doc.objects.where((o) => o.layerId != layerId).toList();
    _setDoc(doc.copyWith(layers: nextLayers, objects: nextObjects));
    if (activeLayerId == layerId && nextLayers.isNotEmpty) {
      activeLayerId = nextLayers.last.id;
    }
    final ids = nextObjects.map((o) => o.id).toSet();
    selectedObjectIds = selectedObjectIds.where(ids.contains).toList();
    notifyListeners();
  }

  void moveObjectToLayer(String objId, String targetLayerId) {
    final obj = doc.objects.where((o) => o.id == objId).firstOrNull;
    final target = doc.layers.where((l) => l.id == targetLayerId).firstOrNull;
    if (obj == null || target == null || obj.layerId == targetLayerId) return;
    final movingIds = <String>{objId};
    for (final desc in getGroupAndClipDescendants(doc.objects, objId)) {
      movingIds.add(desc.id);
    }
    final staying = doc.objects
        .where((o) => !movingIds.contains(o.id))
        .toList();
    final moved = doc.objects.where((o) => movingIds.contains(o.id)).map((o) {
      return o.copyBase(
        layerId: targetLayerId,
        clearClipParent: o.id == objId,
        clearGroupParent: o.id == objId,
      );
    }).toList();
    _setDoc(doc.copyWith(objects: _pruneEmptyGroups([...staying, ...moved])));
    activeLayerId = targetLayerId;
    selectedObjectIds = [objId];
    selectedNodeId = null;
    showToast('Moved to ${target.name}');
  }

  /// Reorders [objectId] among its siblings (same layer and group/mask parent)
  /// so it appears just above or below [targetObjectId] in the layers panel.
  /// Returns true when the order changed.
  bool reorderObjectWithinLayer(
    String objectId,
    String targetObjectId, {
    required bool above,
  }) {
    if (objectId == targetObjectId) return false;
    final objects = [...doc.objects];
    final source = objects.where((o) => o.id == objectId).firstOrNull;
    final target = objects.where((o) => o.id == targetObjectId).firstOrNull;
    if (source == null || target == null) return false;
    if (source.layerId != target.layerId) return false;
    final layerObjs = objects
        .where((o) => o.layerId == source.layerId)
        .toList();
    final sourceParent = getHierarchyParent(layerObjs, source)?.id;
    final targetParent = getHierarchyParent(layerObjs, target)?.id;
    if (sourceParent != targetParent) return false;
    final before = objects.map((o) => o.id).toList();
    objects.removeWhere((o) => o.id == objectId);
    var insertIndex = objects.indexWhere((o) => o.id == targetObjectId);
    if (insertIndex < 0) return false;
    // The layers panel lists front-most items first while doc.objects paints
    // back-to-front, so "above" inserts after the target in storage order.
    if (above) insertIndex += 1;
    objects.insert(insertIndex, source);
    final after = objects.map((o) => o.id).toList();
    var changed = false;
    for (var i = 0; i < before.length; i++) {
      if (before[i] != after[i]) {
        changed = true;
        break;
      }
    }
    if (!changed) return false;
    _setDoc(doc.copyWith(objects: objects));
    return true;
  }

  void clipObjectToTarget(String childId, String targetParentId) {
    if (childId == targetParentId) return;
    final child = doc.objects.where((o) => o.id == childId).firstOrNull;
    final target = doc.objects.where((o) => o.id == targetParentId).firstOrNull;
    if (child == null || target == null) return;
    if (child.layerId != target.layerId) {
      showToast('Mask and component must be in the same layer');
      return;
    }
    if (!canActAsClipMask(target)) {
      showToast('Images cannot be used as a clipping mask');
      return;
    }
    if (wouldCreateClipCycle(doc.objects, childId, targetParentId)) {
      showToast('Cannot nest a mask inside its own child');
      return;
    }
    _setDoc(
      doc.copyWith(
        objects: doc.objects
            .map(
              (o) => o.id == childId
                  ? o.copyBase(clipParentId: targetParentId)
                  : o,
            )
            .toList(),
      ),
    );
    selectedObjectIds = [childId];
    selectedNodeId = null;
    showToast('Clipped inside ${target.name}');
  }

  void releaseSelectedClips() {
    final selectedIds = selectedObjectIds.toSet();
    bool shouldRelease(VectorObject o) {
      if (o.clipParentId == null) return false;
      return selectedIds.contains(o.id) || selectedIds.contains(o.clipParentId);
    }

    if (!doc.objects.any(shouldRelease)) return;
    _setDoc(
      doc.copyWith(
        objects: doc.objects
            .map(
              (o) => shouldRelease(o) ? o.copyBase(clearClipParent: true) : o,
            )
            .toList(),
      ),
    );
    showToast('Released from clipping mask');
  }

  @override
  void dispose() {
    _disposed = true;
    FontManager.instance.clearProUnlocked(this);
    _toastTimer?.cancel();
    _autosaveTimer?.cancel();
    _packs.removeListener(_handlePacksChanged);
    _packs.dispose();
    _pushRetryTimer?.cancel();
    _pushRetryTimer = null;
    _push.dispose();
    _billing.removeListener(_handleBillingChanged);
    _billing.dispose();
    settingsNotifier.dispose();
    canvasRepaint.dispose();
    documentRepaint.dispose();
    zoomNotifier.dispose();
    rotationNotifier.dispose();
    super.dispose();
  }
}
