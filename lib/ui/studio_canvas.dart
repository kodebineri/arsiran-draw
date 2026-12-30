import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui show Picture, PictureRecorder;

import 'package:flutter/gestures.dart'
    show
        PointerDeviceKind,
        PointerSignalEvent,
        PointerScrollEvent,
        kSecondaryMouseButton;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'app_palette.dart';

import '../core/brush_engine.dart';
import '../core/geometry.dart';
import '../core/group_mask.dart';
import '../core/ids.dart';
import '../core/renderer.dart';
import '../core/snapping.dart';
import '../core/text_layout.dart';
import '../models/vector.dart';
import '../state/studio_controller.dart';
import 'text_edit_dialog.dart';
import 'phone_sheet.dart';
import 'touch_pulse.dart';
import 'visual_effects.dart';

/// Height of the horizontal ruler strip on portrait phones.
const double kPhoneRulerTopThickness = 36;

/// Visible width of the vertical ruler strip on portrait phones. The strip is
/// flush with the screen edge; only its inner band (see [kPhoneRulerDragBand])
/// handles guide drags so Android's edge-back gesture does not steal them.
const double kPhoneRulerLeftThickness = 56;

/// Minimum gap from the left screen edge where vertical-ruler drags start.
/// Android's edge-swipe back gesture starts at the screen edge.
const double kPhoneRulerEdgeGuard = 28;

/// Width of the touchable inner band of the vertical phone ruler, outside the
/// system gesture zone.
const double kPhoneRulerDragBand = 28;

/// Geometry of the on-canvas ruler strips for the current layout.
class CanvasRulerMetrics {
  const CanvasRulerMetrics({
    required this.leftThickness,
    required this.topThickness,
    required this.leftTouchInset,
  });

  final double leftThickness;
  final double topThickness;
  final double leftTouchInset;
}

CanvasRulerMetrics canvasRulerMetrics(BuildContext context) {
  if (!isPhonePortrait(context)) {
    return const CanvasRulerMetrics(
      leftThickness: 22,
      topThickness: 22,
      leftTouchInset: 0,
    );
  }
  final systemGestureLeft =
      MediaQuery.maybeOf(context)?.systemGestureInsets.left ?? 0;
  final guard = math.max(kPhoneRulerEdgeGuard, systemGestureLeft + 6);
  return CanvasRulerMetrics(
    leftThickness: math.max(
      kPhoneRulerLeftThickness,
      guard + kPhoneRulerDragBand,
    ),
    topThickness: kPhoneRulerTopThickness,
    leftTouchInset: guard,
  );
}

enum _DragKind {
  none,
  pan,
  move,
  transform,
  perspective,
  node,
  handle,
  connectorEnd,
  penPull,
  drawShape,
  drawText,
  pencil,
  brush,
  guide,
  marquee,
}

enum _HandleType { nw, n, ne, e, se, s, sw, w, rotate }

class _PointerInfo {
  _PointerInfo(this.position, this.startPosition, this.downTime, this.kind);

  Offset position;
  final Offset startPosition;
  final DateTime downTime;
  final PointerDeviceKind kind;
}

class StudioCanvas extends StatefulWidget {
  const StudioCanvas({
    super.key,
    required this.controller,
    this.guideTopInset = 0,
  });

  final StudioController controller;

  /// Top edge reserved by overlaid chrome (e.g. the phone page bar). Guide
  /// remove buttons are kept below this inset so they stay tappable.
  final double guideTopInset;

  @override
  State<StudioCanvas> createState() => _StudioCanvasState();
}

class _StudioCanvasState extends State<StudioCanvas> {
  final FocusNode _focusNode = FocusNode();
  final GlobalKey _canvasKey = GlobalKey();
  final _DocumentContentCache _documentContentCache = _DocumentContentCache();
  Size _canvasSize = Size.zero;

  Timer? _longPressTimer;
  Timer? _pulseTimer;
  Offset _longPressStartLocal = Offset.zero;
  Offset? _pulseLocal;

  final Map<int, _PointerInfo> _pointers = {};
  final Set<int> _activeStylusPointers = {};
  final Set<int> _suppressedTouchPointers = {};
  bool _backdropSuspendedForGesture = false;
  _DragKind _dragKind = _DragKind.none;
  int? _activePointer;
  Offset _startScreen = Offset.zero;
  Point _startWorld = Point(0, 0);
  late ViewportState _startViewport;
  List<VectorObject> _initialObjects = [];
  BoundingBox _initialBounds = BoundingBox(0, 0, 1, 1);
  String? _activeObjId;
  String? _activeNodeId;
  bool _handleIn = false;
  bool _connectorStart = false;
  int? _activeCornerIndex;
  bool _moved = false;
  bool _suppressPointerUntilAllUp = false;
  bool _dragLongPressMenu = false;
  bool _pinching = false;
  double _pinchStartDist = 1;
  double _pinchStartAngle = 0;
  Offset _pinchWorldMid = Offset.zero;
  ViewportState? _pinchStartViewport;
  bool _spacePressed = false;
  bool _guideVertical = false;
  double? _guidePreview;
  String? _draggingGuideId;
  ToolId? _shapeTool;

  VectorObject? _shapePreview;
  List<SnapGuide> _guides = [];
  Rect? _marquee;
  List<Point> _pencilPoints = [];
  List<double> _pencilPressures = [];
  List<double> _pencilSpeeds = [];
  Path? _pencilPreviewPath;
  int _pencilPreviewVersion = 0;
  Offset? _pencilLastLocal;
  Duration? _pencilLastTime;
  PointerMoveEvent? _pendingMove;
  final List<PointerMoveEvent> _pendingPencilMoves = [];
  int? _moveFlushCallbackId;

  int _lastTapTime = 0;
  Offset _lastTapLocal = Offset.zero;
  bool _didInitialFit = false;

  StudioController get c => widget.controller;

  double _pointerPressure(PointerEvent e) {
    if (e.kind == PointerDeviceKind.stylus) {
      final range = e.pressureMax - e.pressureMin;
      final raw = range.abs() > 0.0001
          ? (e.pressure - e.pressureMin) / range
          : e.pressure;
      return raw.clamp(0.08, 1.0).toDouble();
    }
    // Mouse and finger input has no useful pressure axis; keep a steady
    // mid-pressure so speed response still feels natural.
    return 0.62;
  }

  void _resetPencilStroke() {
    _pencilPoints = [];
    _pencilPressures = [];
    _pencilSpeeds = [];
    _pencilPreviewPath = null;
    _pencilPreviewVersion = 0;
    _pencilLastLocal = null;
    _pencilLastTime = null;
  }

  @override
  void initState() {
    super.initState();
    StudioImageCache.instance.addListener(_onImageReady);
    _focusNode.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _longPressTimer?.cancel();
    _pulseTimer?.cancel();
    _cancelPendingMoveFlush();
    _pendingMove = null;
    _pendingPencilMoves.clear();
    _setBackdropSuspended(false);
    _documentContentCache.dispose();
    StudioImageCache.instance.removeListener(_onImageReady);
    _focusNode.dispose();
    super.dispose();
  }

  void _setBackdropSuspended(bool suspended) {
    if (_backdropSuspendedForGesture == suspended) return;
    _backdropSuspendedForGesture = suspended;
    ArsiranVisualEffects.setBackdropSuspended(suspended);
  }

  void _clearLongPress() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
    _cancelTouchPulse();
  }

  void _cancelTouchPulse() {
    _pulseTimer?.cancel();
    _pulseTimer = null;
    if (_pulseLocal != null) {
      _pulseLocal = null;
      if (mounted) setState(() {});
    }
  }

  void _armTouchPulse(Offset local) {
    _pulseTimer?.cancel();
    _pulseTimer = Timer(Duration(milliseconds: 140), () {
      _pulseTimer = null;
      if (!mounted) return;
      if (_pointers.length != 1) return;
      setState(() => _pulseLocal = local);
    });
  }

  Offset _globalPositionFor(Offset local) {
    final box = _canvasKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return local;
    return box.localToGlobal(local);
  }

  void _openContextMenuAt(Offset localPosition) {
    final world = _screenToWorld(localPosition);
    final hit = _findObjectAt(world, includeLocked: true);
    c.openContextMenu(_globalPositionFor(localPosition), world, hit);
  }

  void _triggerLongPressMenu(Offset localPosition) {
    _clearLongPress();
    final drag = _dragKind;
    final keepDrag =
        drag == _DragKind.move ||
        drag == _DragKind.transform ||
        drag == _DragKind.perspective ||
        drag == _DragKind.node ||
        drag == _DragKind.handle ||
        drag == _DragKind.connectorEnd;
    if (drag == _DragKind.penPull) {
      c.undoPenPoint();
    }
    if (keepDrag) {
      // Keep the drag alive so a held finger can continue manipulating the
      // selection. Moving past the threshold closes the menu and resumes the
      // gesture; releasing without moving leaves the menu open.
      _dragLongPressMenu = true;
      if (_moved) _guides = [];
      if (mounted) setState(() {});
      _openContextMenuAt(localPosition);
      return;
    }
    c.cancelHistoryBatch();
    _dragKind = _DragKind.none;
    _shapePreview = null;
    _resetPencilStroke();
    _marquee = null;
    _guides = [];
    _activePointer = null;
    _activeObjId = null;
    _activeNodeId = null;
    if (mounted) setState(() {});
    _openContextMenuAt(localPosition);
  }

  void _onImageReady() {
    _documentContentCache.clear();
    if (mounted) setState(() {});
  }

  Point _screenToWorld(Offset local) =>
      c.viewport.screenToWorld(Point(local.dx, local.dy));

  Offset _worldToScreen(Point world) {
    final p = c.viewport.worldToScreen(world);
    return Offset(p.x, p.y);
  }

  double _distanceToProjectedAxis(
    Offset local, {
    required bool vertical,
    required double position,
  }) {
    final a = _worldToScreen(
      vertical ? Point(position, 0) : Point(0, position),
    );
    final b = _worldToScreen(
      vertical ? Point(position, 1) : Point(1, position),
    );
    final dx = b.dx - a.dx;
    final dy = b.dy - a.dy;
    final length = math.sqrt(dx * dx + dy * dy);
    if (length < 1e-9) return double.infinity;
    return ((local.dx - a.dx) * dy - (local.dy - a.dy) * dx).abs() / length;
  }

  /// Clips the infinite screen line through [a] and [b] to [rect], returning
  /// its visible endpoints, or null when it misses the rectangle.
  (Offset, Offset)? _clipInfiniteLineToRect(Offset a, Offset b, Rect rect) {
    final dx = b.dx - a.dx;
    final dy = b.dy - a.dy;
    var tMin = double.negativeInfinity;
    var tMax = double.infinity;
    bool clipAxis(double origin, double direction, double min, double max) {
      if (direction.abs() < 1e-9) {
        return origin >= min && origin <= max;
      }
      var t1 = (min - origin) / direction;
      var t2 = (max - origin) / direction;
      if (t1 > t2) {
        final tmp = t1;
        t1 = t2;
        t2 = tmp;
      }
      if (t1 > tMin) tMin = t1;
      if (t2 < tMax) tMax = t2;
      return tMin <= tMax;
    }

    if (!clipAxis(a.dx, dx, rect.left, rect.right)) return null;
    if (!clipAxis(a.dy, dy, rect.top, rect.bottom)) return null;
    if (!tMin.isFinite || !tMax.isFinite || tMin > tMax) return null;
    return (
      Offset(a.dx + dx * tMin, a.dy + dy * tMin),
      Offset(a.dx + dx * tMax, a.dy + dy * tMax),
    );
  }

  double _wrapViewportRotation(double angle) {
    const twoPi = math.pi * 2;
    var wrapped = angle % twoPi;
    if (wrapped > math.pi) wrapped -= twoPi;
    return wrapped;
  }

  BoundingBox? _selectionBounds(List<VectorObject> objects) {
    if (objects.isEmpty) return null;
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = -double.infinity;
    var maxY = -double.infinity;
    for (final obj in objects) {
      final b = getEffectiveObjectBounds(obj, c.doc.objects);
      if (b.x < minX) minX = b.x;
      if (b.y < minY) minY = b.y;
      if (b.right > maxX) maxX = b.right;
      if (b.bottom > maxY) maxY = b.bottom;
    }
    if (!minX.isFinite) return null;
    return BoundingBox(minX, minY, maxX - minX, maxY - minY);
  }

  VectorObject? _findSamplingTargetAt(Point worldPt) {
    final doc = c.doc;
    final tol = math.max(8.0, 14 / c.viewport.zoom);
    for (var li = doc.layers.length - 1; li >= 0; li--) {
      final layer = doc.layers[li];
      if (!layer.visible) continue;
      final layerObjs = doc.objects
          .where((o) => o.layerId == layer.id)
          .toList();
      for (var i = layerObjs.length - 1; i >= 0; i--) {
        final obj = layerObjs[i];
        if (obj is GroupObject || !obj.visible) continue;
        if (!hitTestEffectiveObject(obj, layerObjs, worldPt, tol)) continue;
        if (!isPointInsideClipAncestors(layerObjs, obj, worldPt)) continue;
        var hidden = false;
        VectorObject? parent = getHierarchyParent(layerObjs, obj);
        while (parent != null) {
          if (!parent.visible) {
            hidden = true;
            break;
          }
          parent = getHierarchyParent(layerObjs, parent);
        }
        if (hidden) continue;
        return obj;
      }
    }
    return null;
  }

  VectorObject? _findObjectAt(Point worldPt, {bool includeLocked = false}) {
    final doc = c.doc;
    final tol = math.max(8.0, 14 / c.viewport.zoom);
    final selectedSet = c.selectedObjectIds.toSet();
    for (var li = doc.layers.length - 1; li >= 0; li--) {
      final layer = doc.layers[li];
      if (!layer.visible || (!includeLocked && layer.locked)) continue;
      final layerObjs = doc.objects
          .where((o) => o.layerId == layer.id)
          .toList();
      for (var i = layerObjs.length - 1; i >= 0; i--) {
        final obj = layerObjs[i];
        if (!selectedSet.contains(obj.id)) continue;
        if (!obj.visible || (!includeLocked && obj.locked)) continue;
        if (getHierarchyParent(layerObjs, obj) == null) continue;
        if (hitTestEffectiveObject(obj, layerObjs, worldPt, tol) &&
            isPointInsideClipAncestors(layerObjs, obj, worldPt)) {
          return obj;
        }
      }
      for (var i = layerObjs.length - 1; i >= 0; i--) {
        final obj = layerObjs[i];
        if (!obj.visible || (!includeLocked && obj.locked)) continue;
        if (getHierarchyParent(layerObjs, obj) != null) continue;
        if (hitTestEffectiveObject(obj, layerObjs, worldPt, tol)) return obj;
      }
    }
    return null;
  }

  VectorObject? _findFillTargetAt(Point worldPt) {
    final doc = c.doc;
    final tol = math.max(8.0, 14 / c.viewport.zoom);
    for (var li = doc.layers.length - 1; li >= 0; li--) {
      final layer = doc.layers[li];
      if (!layer.visible || layer.locked) continue;
      final layerObjs = doc.objects
          .where((o) => o.layerId == layer.id)
          .toList();
      for (var i = layerObjs.length - 1; i >= 0; i--) {
        final obj = layerObjs[i];
        if (!obj.visible || obj.locked) continue;
        if (obj is GroupObject || obj is ImageObject) continue;
        if (hitTestFillRegion(obj, worldPt, hitTolerance: tol) &&
            isPointInsideClipAncestors(layerObjs, obj, worldPt)) {
          return obj;
        }
      }
    }
    return null;
  }

  List<VectorObject> _withDescendants(List<VectorObject> roots) {
    final ids = roots.map((o) => o.id).toSet();
    final all = <VectorObject>[];
    for (final o in roots) {
      all.add(o);
      for (final d in getGroupAndClipDescendants(c.doc.objects, o.id)) {
        if (ids.add(d.id)) all.add(d);
      }
    }
    return c.doc.objects.where((o) => ids.contains(o.id)).toList();
  }

  List<(Point, _HandleType)> _handlePositions(BoundingBox b) {
    final invZ = 1 / c.viewport.zoom;
    return [
      (Point(b.x, b.y), _HandleType.nw),
      (Point(b.centerX, b.y), _HandleType.n),
      (Point(b.right, b.y), _HandleType.ne),
      (Point(b.right, b.centerY), _HandleType.e),
      (Point(b.right, b.bottom), _HandleType.se),
      (Point(b.centerX, b.bottom), _HandleType.s),
      (Point(b.x, b.bottom), _HandleType.sw),
      (Point(b.x, b.centerY), _HandleType.w),
      (Point(b.centerX, b.y - 28 * invZ), _HandleType.rotate),
    ];
  }

  _HandleType? _hitHandle(Point worldPt) {
    if (c.activeTool != ToolId.select) return null;
    final bounds = _selectionBounds(c.selectedObjects);
    if (bounds == null) return null;
    final tol = 14 / c.viewport.zoom;
    for (final (pos, handle) in _handlePositions(bounds)) {
      if (dist(pos, worldPt) <= tol) return handle;
    }
    return null;
  }

  SnapTargets _snapTargetsFor(List<VectorObject> excluding) {
    return buildSnapTargets(
      c.doc,
      excludeObjectIds: excluding.map((o) => o.id).toSet(),
    );
  }

  Point _snapPoint(Point pt, {Set<String>? excludeIds}) {
    if (!c.snapEnabled) return pt;
    final targets = buildSnapTargets(c.doc, excludeObjectIds: excludeIds);
    final result = snapPointToTargets(
      pt,
      targets,
      c.doc.artboard,
      10 / c.viewport.zoom,
      snapToGrid: c.showGrid,
      gridSize: c.gridSize,
    );
    return result.point;
  }

  double _snapGuideAxis(double value, {required bool vertical}) {
    if (!c.snapEnabled) {
      _guides = [];
      return value;
    }
    final exclude = <String>{?_draggingGuideId};
    final targets = buildSnapTargets(c.doc, excludeGuideIds: exclude);
    final list = vertical ? targets.xTargets : targets.yTargets;
    final threshold = 10 / c.viewport.zoom;
    SnapLineTarget? best;
    var bestDist = double.infinity;
    for (final target in list) {
      final d = (value - target.value).abs();
      if (d <= threshold && d < bestDist) {
        bestDist = d;
        best = target;
      }
    }
    if (best != null) {
      final snapped = best.value;
      final isPage =
          best.kind == SnapTargetKind.pageEdge ||
          best.kind == SnapTargetKind.pageCenter;
      final double spanStart;
      final double spanEnd;
      if (isPage) {
        spanStart = 0;
        spanEnd = vertical ? c.doc.artboard.height : c.doc.artboard.width;
      } else {
        spanStart = best.spanStart - 14;
        spanEnd = best.spanEnd + 14;
      }
      _guides = [
        SnapGuide(
          id: 'guide-snap',
          axis: vertical ? 'x' : 'y',
          value: snapped,
          kind: best.kind,
          x1: vertical ? snapped : spanStart,
          y1: vertical ? spanStart : snapped,
          x2: vertical ? snapped : spanEnd,
          y2: vertical ? spanEnd : snapped,
          anchorPoints: [],
          label: 'Guide',
        ),
      ];
      return snapped;
    }
    _guides = [];
    if (c.showGrid && c.gridSize > 0) {
      return (value / c.gridSize).round() * c.gridSize;
    }
    return value;
  }

  // Pointer lifecycle ------------------------------------------------------------------

  bool _isStylusKind(PointerDeviceKind kind) =>
      kind == PointerDeviceKind.stylus ||
      kind == PointerDeviceKind.invertedStylus;

  /// Palm rejection: when a stylus goes down while touch pointers are active,
  /// cancel the touch gesture and ignore those same touch pointers until they
  /// lift so a resting palm cannot pan/zoom or cancel the stylus stroke.
  void _dismissTouchPointersForStylus() {
    final touchIds = _pointers.entries
        .where((entry) => entry.value.kind == PointerDeviceKind.touch)
        .map((entry) => entry.key)
        .toList(growable: false);
    if (touchIds.isEmpty) return;
    for (final id in touchIds) {
      _pointers.remove(id);
      _suppressedTouchPointers.add(id);
    }
    final activeWasTouch =
        _activePointer != null && touchIds.contains(_activePointer);
    _clearLongPress();
    _cancelPendingMoveFlush();
    _pendingMove = null;
    _pendingPencilMoves.clear();
    _pinching = false;
    _pinchStartViewport = null;
    _pinchStartAngle = 0;
    _suppressPointerUntilAllUp = false;
    if (activeWasTouch || _dragKind == _DragKind.pan) {
      _cancelActiveDrag();
    }
  }

  void _onPointerDown(PointerDownEvent e) {
    _focusNode.requestFocus();
    // Guide remove buttons live inside the canvas overlay. Let their
    // GestureDetector handle the tap without the canvas starting a guide drag
    // or pan under the finger.
    if (_touchesGuideRemoveButton(e.localPosition)) return;
    if (c.palmRejection) {
      if (e.kind == PointerDeviceKind.touch) {
        if (_activeStylusPointers.isNotEmpty) {
          _suppressedTouchPointers.add(e.pointer);
          return;
        }
        _pointers[e.pointer] = _PointerInfo(
          e.localPosition,
          e.localPosition,
          DateTime.now(),
          e.kind,
        );
        if (_suppressPointerUntilAllUp) return;
        _clearLongPress();
        _cancelPendingMoveFlush();
        _pendingMove = null;
        _pendingPencilMoves.clear();
        if (_pointers.length >= 2) {
          _cancelActiveDrag();
          _beginPinch();
          return;
        }
        // No stylus is active: touch only pans/zooms in palm-rejection mode.
        _activePointer = e.pointer;
        _startScreen = e.localPosition;
        _startWorld = _screenToWorld(e.localPosition);
        _startViewport = c.viewport;
        _moved = false;
        _dragLongPressMenu = false;
        _guides = [];
        _dragKind = _DragKind.pan;
        return;
      }
      if (_isStylusKind(e.kind)) {
        _dismissTouchPointersForStylus();
        _activeStylusPointers.add(e.pointer);
      }
    }
    _pointers[e.pointer] = _PointerInfo(
      e.localPosition,
      e.localPosition,
      DateTime.now(),
      e.kind,
    );

    if (_suppressPointerUntilAllUp) return;

    if (_pointers.length >= 2) {
      _clearLongPress();
      _cancelActiveDrag();
      _beginPinch();
      return;
    }

    if ((e.buttons & kSecondaryMouseButton) != 0) {
      _clearLongPress();
      c.cancelHistoryBatch();
      _dragKind = _DragKind.none;
      _shapePreview = null;
      _resetPencilStroke();
      _marquee = null;
      _guides = [];
      _activePointer = null;
      _suppressPointerUntilAllUp = true;
      _openContextMenuAt(e.localPosition);
      if (mounted) setState(() {});
      return;
    }

    if (c.showRulers) {
      final ruler = canvasRulerMetrics(context);
      final leftThickness = ruler.leftThickness;
      final topThickness = ruler.topThickness;
      final rulerLocal = e.localPosition;
      final fromTop =
          rulerLocal.dy <= topThickness && rulerLocal.dx > leftThickness;
      final fromLeft =
          rulerLocal.dx >= ruler.leftTouchInset &&
          rulerLocal.dx <= leftThickness &&
          rulerLocal.dy > topThickness;
      if (fromTop || fromLeft) {
        _clearLongPress();
        _activePointer = e.pointer;
        _startScreen = rulerLocal;
        _startWorld = _screenToWorld(rulerLocal);
        _startViewport = c.viewport;
        _moved = false;
        _dragLongPressMenu = false;
        _dragKind = _DragKind.guide;
        _guideVertical = fromLeft;
        _guidePreview = fromLeft ? _startWorld.x : _startWorld.y;
        setState(() {});
        return;
      }
    }

    if (c.doc.guides.isNotEmpty) {
      final local = e.localPosition;
      final vp = c.viewport;
      String? hitGuideId;
      var hitVertical = false;
      var bestDist = 7.0;
      for (final guide in c.doc.guides) {
        final d = _distanceToProjectedAxis(
          local,
          vertical: guide.vertical,
          position: guide.position,
        );
        if (d <= bestDist) {
          bestDist = d;
          hitGuideId = guide.id;
          hitVertical = guide.vertical;
        }
      }
      if (hitGuideId != null) {
        final guide = c.doc.guides.firstWhere((g) => g.id == hitGuideId);
        _clearLongPress();
        _activePointer = e.pointer;
        _startScreen = local;
        _startWorld = _screenToWorld(local);
        _startViewport = vp;
        _moved = false;
        _dragLongPressMenu = false;
        _dragKind = _DragKind.guide;
        _draggingGuideId = guide.id;
        _guideVertical = hitVertical;
        _guidePreview = guide.position;
        _guides = [];
        setState(() {});
        return;
      }
    }

    _clearLongPress();
    _longPressStartLocal = e.localPosition;
    final pressPointer = e.pointer;
    final pressLocal = e.localPosition;
    _longPressTimer = Timer(Duration(milliseconds: 460), () {
      _longPressTimer = null;
      if (!mounted) return;
      if (!_pointers.containsKey(pressPointer) || _pointers.length != 1) return;
      _triggerLongPressMenu(pressLocal);
    });
    _armTouchPulse(pressLocal);

    if (c.editingTextId != null) c.finishEditingText();
    final local = e.localPosition;
    final world = _screenToWorld(local);
    _startScreen = local;
    _startWorld = world;
    _startViewport = c.viewport;
    _activePointer = e.pointer;
    _moved = false;
    _dragLongPressMenu = false;
    _guides = [];

    if (_spacePressed) {
      _dragKind = _DragKind.pan;
      return;
    }

    final tool = c.activeTool;

    if (tool == ToolId.pan) {
      _dragKind = _DragKind.pan;
      setState(() {});
      return;
    }

    if (tool == ToolId.select) {
      final selected = c.selectedObjects;
      if (selected.length == 1 && selected.first is ConnectorObject) {
        final conn = selected.first as ConnectorObject;
        if (!conn.locked) {
          final tol = 14 / c.viewport.zoom;
          final dStart = dist(Point(conn.x1, conn.y1), world);
          final dEnd = dist(Point(conn.x2, conn.y2), world);
          if (dStart <= tol || dEnd <= tol) {
            _connectorStart = dStart <= dEnd;
            _initialObjects = [conn];
            _dragKind = _DragKind.connectorEnd;
            setState(() {});
            return;
          }
        }
      }
      final transformHandle = _hitHandle(world);
      if (transformHandle != null) {
        final selected = c.selectedObjects;
        _initialObjects = _withDescendants(selected);
        final bounds = _selectionBounds(_initialObjects);
        if (bounds != null) {
          _initialBounds = bounds;
          _activeObjId = transformHandle.name;
          _dragKind = _DragKind.transform;
          setState(() {});
          return;
        }
      }
      final hit = _findObjectAt(world);
      if (hit != null) {
        if (c.multiSelectMode) {
          c.selectObjects([hit.id], additive: true);
          _dragKind = _DragKind.none;
          return;
        }
        if (!c.selectedObjectIds.contains(hit.id)) {
          c.selectObjects([hit.id]);
        }
        _beginMoveDrag(world, e.pointer);
        return;
      }
      if (c.selectedObjectIds.isNotEmpty) c.clearSelection();
      _dragKind = _DragKind.marquee;
      _marquee = Rect.fromPoints(
        Offset(world.x, world.y),
        Offset(world.x, world.y),
      );
      setState(() {});
      return;
    }

    if (tool == ToolId.perspective) {
      final selected = c.selectedObjects;
      final selectedObj = selected.length == 1 ? selected.first : null;
      if (selectedObj != null &&
          selectedObj is! GroupObject &&
          !selectedObj.locked) {
        final quad = perspectiveQuadFor(selectedObj);
        final tol = 14 / c.viewport.zoom;
        var bestIndex = -1;
        var bestDist = tol;
        for (var i = 0; i < quad.length; i++) {
          final d = dist(quad[i], world);
          if (d <= bestDist) {
            bestDist = d;
            bestIndex = i;
          }
        }
        if (bestIndex >= 0) {
          _activeObjId = selectedObj.id;
          _activeCornerIndex = bestIndex;
          _initialObjects = [selectedObj];
          _dragKind = _DragKind.perspective;
          setState(() {});
          return;
        }
      }
      final hit = _findObjectAt(world);
      if (hit != null && hit is! GroupObject && !hit.locked) {
        c.selectObjects([hit.id]);
      } else if (c.selectedObjectIds.isNotEmpty) {
        c.clearSelection();
      }
      _dragKind = _DragKind.none;
      setState(() {});
      return;
    }

    if (tool == ToolId.node) {
      final obj = c.selectedObject;
      if (obj is PathObject) {
        final tol = 12 / c.viewport.zoom;
        final nodeIndex = obj.nodes.indexWhere(
          (n) => dist(n.point, world) <= tol * 1.1,
        );
        if (nodeIndex >= 0) {
          final node = obj.nodes[nodeIndex];
          c.selectNode(node.id);
          _activeObjId = obj.id;
          _activeNodeId = node.id;
          _initialObjects = [obj];
          if (node.id == c.selectedNodeId) {
            if (node.outHandle != null &&
                dist(
                      Point(
                        node.x + node.outHandle!.x,
                        node.y + node.outHandle!.y,
                      ),
                      world,
                    ) <=
                    tol) {
              _handleIn = false;
              _dragKind = _DragKind.handle;
            } else if (node.inHandle != null &&
                dist(
                      Point(
                        node.x + node.inHandle!.x,
                        node.y + node.inHandle!.y,
                      ),
                      world,
                    ) <=
                    tol) {
              _handleIn = true;
              _dragKind = _DragKind.handle;
            }
          }
          if (_dragKind == _DragKind.none) {
            _dragKind = _DragKind.node;
          }
          _initialObjects = [obj];
          setState(() {});
          return;
        }
        if (c.selectedNodeId != null) {
          final selectedNode = obj.nodes
              .where((n) => n.id == c.selectedNodeId)
              .firstOrNull;
          if (selectedNode != null) {
            if (selectedNode.outHandle != null &&
                dist(
                      Point(
                        selectedNode.x + selectedNode.outHandle!.x,
                        selectedNode.y + selectedNode.outHandle!.y,
                      ),
                      world,
                    ) <=
                    tol) {
              _handleIn = false;
              _activeObjId = obj.id;
              _activeNodeId = selectedNode.id;
              _initialObjects = [obj];
              _dragKind = _DragKind.handle;
              setState(() {});
              return;
            }
            if (selectedNode.inHandle != null &&
                dist(
                      Point(
                        selectedNode.x + selectedNode.inHandle!.x,
                        selectedNode.y + selectedNode.inHandle!.y,
                      ),
                      world,
                    ) <=
                    tol) {
              _handleIn = true;
              _activeObjId = obj.id;
              _activeNodeId = selectedNode.id;
              _initialObjects = [obj];
              _dragKind = _DragKind.handle;
              setState(() {});
              return;
            }
          }
        }
      }
      final hit = _findObjectAt(world);
      if (hit != null) {
        if (hit is PathObject) {
          c.selectObjects([hit.id]);
        } else {
          c.selectObjects([hit.id]);
        }
      } else {
        c.clearSelection();
      }
      _dragKind = _DragKind.none;
      setState(() {});
      return;
    }

    if (tool == ToolId.pen) {
      final draft = c.penDraft;
      if (draft != null && draft.nodes.length >= 2) {
        final first = draft.nodes.first;
        if (dist(Point(first.x, first.y), world) <= 12 / c.viewport.zoom) {
          c.finishPen(true);
          _dragKind = _DragKind.none;
          return;
        }
      }
      final snapped = _snapPoint(
        world,
        excludeIds: c.selectedObjectIds.toSet(),
      );
      c.addPenPoint(snapped);
      _dragKind = _DragKind.penPull;
      setState(() {});
      return;
    }

    if (tool == ToolId.pencil || tool == ToolId.brush) {
      _resetPencilStroke();
      _pencilPoints = [world];
      _pencilPressures = [_pointerPressure(e)];
      _pencilSpeeds = [0.18];
      _pencilPreviewPath = Path()..moveTo(world.x, world.y);
      _pencilPreviewVersion = 1;
      _pencilLastLocal = e.localPosition;
      _pencilLastTime = e.timeStamp;
      _dragKind = tool == ToolId.brush ? _DragKind.brush : _DragKind.pencil;
      setState(() {});
      return;
    }

    if (tool == ToolId.rect ||
        tool == ToolId.ellipse ||
        tool == ToolId.polygon ||
        tool == ToolId.star ||
        tool == ToolId.spiral ||
        tool == ToolId.line) {
      _shapeTool = tool;
      final snapped = _snapPoint(world);
      _startWorld = snapped;
      _shapePreview = _buildShape(tool, snapped, snapped);
      _dragKind = _DragKind.drawShape;
      setState(() {});
      return;
    }

    if (tool == ToolId.text) {
      _dragKind = _DragKind.drawText;
      _shapePreview = null;
      setState(() {});
      return;
    }

    if (tool == ToolId.fill) {
      final hit = _findFillTargetAt(world);
      if (hit != null) {
        c.applyFillToObject(hit.id);
      } else {
        c.showToast('No enclosed area to fill');
      }
      _dragKind = _DragKind.none;
      return;
    }

    if (tool == ToolId.eyedropper) {
      final hit = _findSamplingTargetAt(world);
      if (hit != null) {
        c.sampleStyle(hit.style, sourceName: hit.name);
      } else {
        c.showToast('No element to sample');
      }
      _dragKind = _DragKind.none;
      return;
    }
  }

  void _beginMoveDrag(Point world, int pointer) {
    _initialObjects = _withDescendants(c.selectedObjects);
    final bounds = _selectionBounds(_initialObjects);
    if (bounds == null) return;
    _initialBounds = bounds;
    _dragKind = _DragKind.move;
    _activePointer = pointer;
    _startWorld = world;
    _activeObjId = null;
    setState(() {});
  }

  void _beginPinch() {
    final infos = _pointers.values.toList();
    if (infos.length < 2) return;
    final a = infos[0].position;
    final b = infos[1].position;
    _pinching = true;
    _suppressPointerUntilAllUp = true;
    _pinchStartDist = (a - b).distance.clamp(1, double.infinity).toDouble();
    final mid = (a + b) / 2;
    _pinchStartAngle = math.atan2(b.dy - a.dy, b.dx - a.dx);
    _pinchStartViewport = c.viewport;
    final midWorld = c.viewport.screenToWorld(
      Point(mid.dx, mid.dy),
    );
    _pinchWorldMid = Offset(midWorld.x, midWorld.y);
  }

  void _cancelActiveDrag({bool restore = true}) {
    if (restore && _initialObjects.isNotEmpty) {
      if (_dragKind == _DragKind.move ||
          _dragKind == _DragKind.transform ||
          _dragKind == _DragKind.perspective ||
          _dragKind == _DragKind.node ||
          _dragKind == _DragKind.handle ||
          _dragKind == _DragKind.connectorEnd) {
        c.previewObjects(_initialObjects);
        c.finishHistoryBatch();
      }
    }
    _dragKind = _DragKind.none;
    _shapePreview = null;
    _resetPencilStroke();
    _marquee = null;
    _guides = [];
    _activePointer = null;
    _activeObjId = null;
    _activeNodeId = null;
    _activeCornerIndex = null;
    _connectorStart = false;
    _guidePreview = null;
    _draggingGuideId = null;
    if (mounted) setState(() {});
  }

  void _cancelPendingMoveFlush() {
    final callbackId = _moveFlushCallbackId;
    if (callbackId != null) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(callbackId);
      _moveFlushCallbackId = null;
    }
  }

  void _scheduleMoveFlush() {
    if (_moveFlushCallbackId != null) return;
    final binding = WidgetsBinding.instance;
    _moveFlushCallbackId = binding.scheduleFrameCallback((_) {
      _moveFlushCallbackId = null;
      _flushPendingMoves();
    });
    binding.scheduleFrame();
  }

  void _flushPendingMoves() {
    _cancelPendingMoveFlush();
    if (!mounted) {
      _pendingMove = null;
      _pendingPencilMoves.clear();
      return;
    }
    final move = _pendingMove;
    _pendingMove = null;
    final pencilMoves = _pendingPencilMoves.isEmpty
        ? const <PointerMoveEvent>[]
        : List<PointerMoveEvent>.of(_pendingPencilMoves);
    _pendingPencilMoves.clear();
    if (move != null) {
      _processPointerMove(move);
    }
    if (pencilMoves.isNotEmpty) {
      var changed = false;
      for (final pencilEvent in pencilMoves) {
        if (_appendPencilMove(pencilEvent)) changed = true;
      }
      if (changed) setState(() {});
    }
  }

  /// Pointer move events are coalesced to at most one preview update per frame.
  /// This keeps fast pen/cursor movement responsive even when the input device
  /// reports at 120-240 Hz.
  void _onPointerMove(PointerMoveEvent e) {
    if (_suppressedTouchPointers.isNotEmpty &&
        _suppressedTouchPointers.contains(e.pointer)) {
      return;
    }
    final info = _pointers[e.pointer];
    if (info == null) return;
    _setBackdropSuspended(true);
    info.position = e.localPosition;
    if (_longPressTimer != null &&
        (e.localPosition - _longPressStartLocal).distance > 8) {
      _clearLongPress();
    }
    if (_dragLongPressMenu &&
        (e.localPosition - _longPressStartLocal).distance > 8) {
      _dragLongPressMenu = false;
      c.closeContextMenu();
    }
    if (_pinching) {
      _pendingMove = e;
      _scheduleMoveFlush();
      return;
    }
    if (_activePointer != e.pointer) {
      if (c.activeTool == ToolId.pen && c.penDraft != null) {
        final draft = c.penDraft!;
        final world = _screenToWorld(e.localPosition);
        final closing =
            draft.nodes.length >= 2 &&
            dist(Point(draft.nodes.first.x, draft.nodes.first.y), world) <=
                12 / c.viewport.zoom;
        c.updatePenHover(_snapPoint(world), closing);
      }
      return;
    }
    if (_dragKind == _DragKind.none) return;
    if (_dragKind == _DragKind.pencil || _dragKind == _DragKind.brush) {
      _pendingPencilMoves.add(e);
    } else {
      _pendingMove = e;
    }
    _scheduleMoveFlush();
  }

  /// Appends one freehand sample without triggering a rebuild. The caller
  /// batches all samples from a frame into a single setState.
  bool _appendPencilMove(PointerMoveEvent e) {
    final local = e.localPosition;
    final world = _screenToWorld(local);
    if (_pencilPoints.isEmpty ||
        dist(_pencilPoints.last, world) * c.viewport.zoom <= 2) {
      return false;
    }
    final lastLocal = _pencilLastLocal;
    final screenDistance = lastLocal == null
        ? 0.0
        : (local - lastLocal).distance;
    final elapsedUs = _pencilLastTime == null
        ? 0
        : (e.timeStamp - _pencilLastTime!).inMicroseconds;
    final elapsedMs = math.max(8.0, elapsedUs / 1000.0);
    final speed = (screenDistance / elapsedMs / 2.4).clamp(0.0, 1.0).toDouble();
    final pressure = _pointerPressure(e);
    final previewPath = _pencilPreviewPath;
    _pencilPoints.add(world);
    _pencilPressures.add(pressure);
    _pencilSpeeds.add(speed);
    previewPath?.lineTo(world.x, world.y);
    _pencilPreviewVersion++;
    _pencilLastLocal = local;
    _pencilLastTime = e.timeStamp;
    return true;
  }

  void _processPointerMove(PointerMoveEvent e) {
    final info = _pointers[e.pointer];
    if (info == null) return;
    info.position = e.localPosition;

    if (_longPressTimer != null &&
        (e.localPosition - _longPressStartLocal).distance > 8) {
      _clearLongPress();
    }
    if (_dragLongPressMenu &&
        (e.localPosition - _longPressStartLocal).distance > 8) {
      _dragLongPressMenu = false;
      c.closeContextMenu();
    }

    if (_pinching && _pointers.length >= 2) {
      final infos = _pointers.values.toList();
      final a = infos[0].position;
      final b = infos[1].position;
      final startVp = _pinchStartViewport ?? c.viewport;
      final currentDist = (a - b).distance;
      final scale = _pinchStartDist == 0 ? 1.0 : currentDist / _pinchStartDist;
      final newZoom = (startVp.zoom * scale)
          .clamp(minViewportZoom, maxViewportZoom)
          .toDouble();
      final angle = math.atan2(b.dy - a.dy, b.dx - a.dx);
      var deltaAngle = angle - _pinchStartAngle;
      if (deltaAngle > math.pi) deltaAngle -= math.pi * 2;
      if (deltaAngle < -math.pi) deltaAngle += math.pi * 2;
      final newRotation = _wrapViewportRotation(
        startVp.rotation + deltaAngle,
      );
      final mid = (a + b) / 2;
      final cos = math.cos(newRotation);
      final sin = math.sin(newRotation);
      final wx = _pinchWorldMid.dx * newZoom;
      final wy = _pinchWorldMid.dy * newZoom;
      c.setViewport(
        ViewportState(
          zoom: newZoom,
          rotation: newRotation,
          panX: mid.dx - (wx * cos - wy * sin),
          panY: mid.dy - (wx * sin + wy * cos),
        ),
      );
      return;
    }

    if (_activePointer != e.pointer) {
      if (c.activeTool == ToolId.pen && c.penDraft != null) {
        final draft = c.penDraft!;
        final world = _screenToWorld(e.localPosition);
        final closing =
            draft.nodes.length >= 2 &&
            dist(Point(draft.nodes.first.x, draft.nodes.first.y), world) <=
                12 / c.viewport.zoom;
        c.updatePenHover(_snapPoint(world), closing);
      }
      return;
    }

    final local = e.localPosition;
    final world = _screenToWorld(local);
    if (_dragKind == _DragKind.none) return;

    if (_dragKind == _DragKind.guide) {
      final raw = _guideVertical ? world.x : world.y;
      _guidePreview = _snapGuideAxis(raw, vertical: _guideVertical);
      _moved = true;
      setState(() {});
      return;
    }

    if (_dragKind == _DragKind.pan) {
      final delta = local - _startScreen;
      c.setViewport(
        _startViewport.copyWith(
          panX: _startViewport.panX + delta.dx,
          panY: _startViewport.panY + delta.dy,
        ),
      );
      return;
    }

    if (_dragKind == _DragKind.move) {
      var dx = world.x - _startWorld.x;
      var dy = world.y - _startWorld.y;
      if ((local - _startScreen).distance > 2) _moved = true;
      final proposed = BoundingBox(
        _initialBounds.x + dx,
        _initialBounds.y + dy,
        _initialBounds.width,
        _initialBounds.height,
      );
      if (c.snapEnabled) {
        final snapped = snapBoundsMove(
          proposed,
          _snapTargetsFor(_initialObjects),
          c.doc.artboard,
          10 / c.viewport.zoom,
          snapToGrid: c.showGrid,
          gridSize: c.gridSize,
        );
        dx += snapped.dx;
        dy += snapped.dy;
        _guides = snapped.guides;
      } else {
        _guides = [];
      }
      if (_moved) {
        c.previewObjects(
          _initialObjects.map((o) => translateObject(o, dx, dy)).toList(),
        );
      }
      setState(() {});
      return;
    }

    if (_dragKind == _DragKind.transform) {
      _moved = true;
      final handleName = _activeObjId;
      final handle = _HandleType.values.firstWhere(
        (h) => h.name == handleName,
        orElse: () => _HandleType.se,
      );
      final anchorPoint = c.anchorPointForBounds(_initialBounds);
      if (handle == _HandleType.rotate) {
        _guides = [];
        final startAngle = math.atan2(
          _startWorld.y - anchorPoint.y,
          _startWorld.x - anchorPoint.x,
        );
        final currentAngle = math.atan2(
          world.y - anchorPoint.y,
          world.x - anchorPoint.x,
        );
        var deltaDeg = (currentAngle - startAngle) * 180 / math.pi;
        if (c.constrainMode) {
          deltaDeg = (deltaDeg / 15).round() * 15.0;
        }
        c.previewObjects(
          _initialObjects
              .where((o) => o is! GroupObject)
              .map((o) => rotateObjectBy(o, anchorPoint, deltaDeg))
              .toList(),
        );
      } else {
        final dx = world.x - _startWorld.x;
        final dy = world.y - _startWorld.y;
        final keepRatio =
            c.keepAspectRatio ||
            (c.selectedObject is ImageObject &&
                (c.selectedObject as ImageObject).aspectLocked);
        final isCorner =
            handle == _HandleType.nw ||
            handle == _HandleType.ne ||
            handle == _HandleType.se ||
            handle == _HandleType.sw;
        final affectsX = handle != _HandleType.n && handle != _HandleType.s;
        final affectsY = handle != _HandleType.e && handle != _HandleType.w;
        final anchored = c.transformAnchor != TransformAnchor.center;
        final ax = anchorFractionX(c.transformAnchor);
        final ay = anchorFractionY(c.transformAnchor);
        var width = _initialBounds.width;
        var height = _initialBounds.height;
        if (affectsX) {
          final west =
              handle == _HandleType.nw ||
              handle == _HandleType.w ||
              handle == _HandleType.sw;
          width = math.max(2.0, _initialBounds.width + (west ? -dx : dx));
        }
        if (affectsY) {
          final north =
              handle == _HandleType.nw ||
              handle == _HandleType.n ||
              handle == _HandleType.ne;
          height = math.max(2.0, _initialBounds.height + (north ? -dy : dy));
        }
        if (keepRatio &&
            _initialBounds.width > 0 &&
            _initialBounds.height > 0 &&
            (isCorner || c.constrainMode)) {
          final ratio = _initialBounds.width / _initialBounds.height;
          if (width / math.max(1, height) > ratio) {
            height = width / ratio;
          } else {
            width = height * ratio;
          }
        }
        double left;
        double top;
        double right;
        double bottom;
        if (anchored) {
          left = anchorPoint.x - width * ax;
          top = anchorPoint.y - height * ay;
          right = left + width;
          bottom = top + height;
        } else {
          left = _initialBounds.x;
          top = _initialBounds.y;
          right = _initialBounds.right;
          bottom = _initialBounds.bottom;
          if (handle == _HandleType.nw ||
              handle == _HandleType.w ||
              handle == _HandleType.sw) {
            left = right - width;
          } else if (handle == _HandleType.ne ||
              handle == _HandleType.e ||
              handle == _HandleType.se) {
            right = left + width;
          }
          if (handle == _HandleType.nw ||
              handle == _HandleType.n ||
              handle == _HandleType.ne) {
            top = bottom - height;
          } else if (handle == _HandleType.sw ||
              handle == _HandleType.s ||
              handle == _HandleType.se) {
            bottom = top + height;
          }
        }
        var nextBounds = BoundingBox(left, top, right - left, bottom - top);
        if (c.snapEnabled) {
          final snapped = snapBoundsResize(
            _initialBounds,
            nextBounds,
            _snapTargetsFor(_initialObjects),
            c.doc.artboard,
            10 / c.viewport.zoom,
            moveLeft: anchored
                ? affectsX && ax > 0.001
                : handle == _HandleType.nw ||
                      handle == _HandleType.w ||
                      handle == _HandleType.sw,
            moveRight: anchored
                ? affectsX && ax < 0.999
                : handle == _HandleType.ne ||
                      handle == _HandleType.e ||
                      handle == _HandleType.se,
            moveTop: anchored
                ? affectsY && ay > 0.001
                : handle == _HandleType.nw ||
                      handle == _HandleType.n ||
                      handle == _HandleType.ne,
            moveBottom: anchored
                ? affectsY && ay < 0.999
                : handle == _HandleType.sw ||
                      handle == _HandleType.s ||
                      handle == _HandleType.se,
            preserveRatio: keepRatio && (isCorner || c.constrainMode),
            snapToGrid: c.showGrid,
            gridSize: c.gridSize,
          );
          if (anchored) {
            final snappedWidth = math.max(2.0, snapped.bounds.width);
            final snappedHeight = math.max(2.0, snapped.bounds.height);
            nextBounds = BoundingBox(
              anchorPoint.x - snappedWidth * ax,
              anchorPoint.y - snappedHeight * ay,
              snappedWidth,
              snappedHeight,
            );
            _guides = [];
          } else {
            nextBounds = snapped.bounds;
            _guides = snapped.guides;
          }
        } else {
          _guides = [];
        }
        c.previewObjects(
          _initialObjects
              .where((o) => o is! GroupObject)
              .map((o) => scaleObjectInBounds(o, _initialBounds, nextBounds))
              .toList(),
        );
      }
      setState(() {});
      return;
    }

    if (_dragKind == _DragKind.perspective) {
      final initial = _initialObjects.firstOrNull;
      final cornerIndex = _activeCornerIndex;
      if (initial == null || cornerIndex == null) return;
      _moved = true;
      final target = _snapPoint(world, excludeIds: {initial.id});
      final corners = List<Point>.from(perspectiveQuadFor(initial));
      if (cornerIndex < 0 || cornerIndex >= corners.length) return;
      corners[cornerIndex] = target;
      c.previewObject(
        initial.copyBase(
          style: initial.style.copyWith(perspectiveCorners: corners),
        ),
      );
      setState(() {});
      return;
    }

    if (_dragKind == _DragKind.connectorEnd) {
      final initial = _initialObjects.firstOrNull;
      if (initial is! ConnectorObject) return;
      _moved = true;
      final target = _snapPoint(world, excludeIds: {initial.id});
      c.previewObject(
        _connectorStart
            ? initial.copyWith(x1: target.x, y1: target.y)
            : initial.copyWith(x2: target.x, y2: target.y),
      );
      setState(() {});
      return;
    }

    if (_dragKind == _DragKind.node) {
      final initial = _initialObjects.firstOrNull;
      if (initial is! PathObject || _activeNodeId == null) return;
      _moved = true;
      final dx = world.x - _startWorld.x;
      final dy = world.y - _startWorld.y;
      final nodes = initial.nodes.map((n) {
        if (n.id != _activeNodeId) return n;
        return n.copyWith(x: n.x + dx, y: n.y + dy);
      }).toList();
      c.previewObject(initial.copyWith(nodes: nodes));
      setState(() {});
      return;
    }

    if (_dragKind == _DragKind.handle) {
      final initial = _initialObjects.firstOrNull;
      if (initial is! PathObject || _activeNodeId == null) return;
      _moved = true;
      final node = initial.nodes
          .where((n) => n.id == _activeNodeId)
          .firstOrNull;
      if (node == null) return;
      var vec = Point(world.x - node.x, world.y - node.y);
      final nodes = initial.nodes.map((n) {
        if (n.id != _activeNodeId) return n;
        if (n.mode == NodeHandleMode.symmetric) {
          final inH = _handleIn ? vec : Point(-vec.x, -vec.y);
          final outH = _handleIn ? Point(-vec.x, -vec.y) : vec;
          return n.copyWith(
            inHandle: inH,
            outHandle: outH,
            clearInHandle: false,
            clearOutHandle: false,
          );
        }
        if (n.mode == NodeHandleMode.smooth) {
          final existing = _handleIn ? n.outHandle : n.inHandle;
          if (existing != null) {
            final existingLen = existing.distanceTo(Point(0, 0));
            final len = vec.distanceTo(Point(0, 0));
            final safeLen = len == 0 ? 1.0 : len;
            final adjusted = Point(
              -vec.x / safeLen * existingLen,
              -vec.y / safeLen * existingLen,
            );
            return _handleIn
                ? n.copyWith(inHandle: vec, outHandle: adjusted)
                : n.copyWith(outHandle: vec, inHandle: adjusted);
          }
        }
        return _handleIn
            ? n.copyWith(
                inHandle: vec,
                clearInHandle: vec.x.abs() + vec.y.abs() < 1,
              )
            : n.copyWith(
                outHandle: vec,
                clearOutHandle: vec.x.abs() + vec.y.abs() < 1,
              );
      }).toList();
      c.previewObject(initial.copyWith(nodes: nodes));
      setState(() {});
      return;
    }

    if (_dragKind == _DragKind.penPull) {
      final dx = world.x - _startWorld.x;
      final dy = world.y - _startWorld.y;
      c.updatePenLastOutHandle(Point(dx, dy));
      return;
    }

    if (_dragKind == _DragKind.drawShape && _shapeTool != null) {
      var current = _snapPoint(world);
      final keepRatioShape =
          c.keepAspectRatio &&
          (_shapeTool == ToolId.rect || _shapeTool == ToolId.ellipse);
      if (c.constrainMode || keepRatioShape) {
        if (_shapeTool == ToolId.line && c.constrainMode) {
          final angle = math.atan2(
            current.y - _startWorld.y,
            current.x - _startWorld.x,
          );
          final snappedAngle = (angle / (math.pi / 4)).round() * math.pi / 4;
          final len = dist(_startWorld, current);
          current = Point(
            _startWorld.x + math.cos(snappedAngle) * len,
            _startWorld.y + math.sin(snappedAngle) * len,
          );
        } else {
          final w = current.x - _startWorld.x;
          final h = current.y - _startWorld.y;
          final size = math.max(w.abs(), h.abs());
          current = Point(
            _startWorld.x + (w < 0 ? -size : size),
            _startWorld.y + (h < 0 ? -size : size),
          );
        }
      }
      setState(() {
        _shapePreview = _buildShape(_shapeTool!, _startWorld, current);
      });
      return;
    }

    if (_dragKind == _DragKind.drawText) {
      if ((local - _startScreen).distance > 4) {
        final current = _screenToWorld(local);
        setState(() {
          _shapePreview = _buildTextFrame(_startWorld, current);
        });
      }
      return;
    }

    if (_dragKind == _DragKind.pencil || _dragKind == _DragKind.brush) {
      if (_appendPencilMove(e)) setState(() {});
      return;
    }

    if (_dragKind == _DragKind.marquee) {
      setState(() {
        _marquee = Rect.fromPoints(
          Offset(_startWorld.x, _startWorld.y),
          Offset(world.x, world.y),
        );
      });
      return;
    }
  }

  void _resumeBackdropIfIdle() {
    if (_pointers.isEmpty && _activeStylusPointers.isEmpty) {
      _setBackdropSuspended(false);
    }
  }

  void _onPointerUp(PointerUpEvent e) {
    if (_suppressedTouchPointers.remove(e.pointer)) {
      _resumeBackdropIfIdle();
      return;
    }
    _activeStylusPointers.remove(e.pointer);
    _flushPendingMoves();
    _clearLongPress();
    _dragLongPressMenu = false;
    final info = _pointers.remove(e.pointer);
    _resumeBackdropIfIdle();
    if (_pinching) {
      if (_pointers.length < 2) {
        _pinching = false;
        _pinchStartViewport = null;
        _pinchStartAngle = 0;
      }
      if (_pointers.isEmpty) _suppressPointerUntilAllUp = false;
      return;
    }
    if (_suppressPointerUntilAllUp) {
      if (_pointers.isEmpty) _suppressPointerUntilAllUp = false;
      return;
    }
    if (_activePointer != e.pointer) return;

    final local = e.localPosition;
    final world = _screenToWorld(local);
    final drag = _dragKind;
    final moved = _moved;
    _dragKind = _DragKind.none;
    _activePointer = null;

    if (drag == _DragKind.guide) {
      final position = _guidePreview;
      final vertical = _guideVertical;
      final guideId = _draggingGuideId;
      _guidePreview = null;
      _guideVertical = false;
      _draggingGuideId = null;
      if (position != null) {
        if (guideId != null) {
          c.updateGuide(guideId, position: position);
        } else {
          c.addGuide(vertical: vertical, position: position);
        }
      }
    } else if (drag == _DragKind.move || drag == _DragKind.transform) {
      if (moved) c.finishHistoryBatch();
    } else if (drag == _DragKind.node ||
        drag == _DragKind.handle ||
        drag == _DragKind.perspective ||
        drag == _DragKind.connectorEnd) {
      if (moved) c.finishHistoryBatch();
    } else if (drag == _DragKind.drawShape) {
      final preview = _shapePreview;
      _shapePreview = null;
      if (preview != null) {
        final b = getObjectBounds(preview);
        final size = math.max(b.width, b.height);
        if (size >= 2 / c.viewport.zoom ||
            preview is LineObject &&
                dist(_startWorld, world) > 2 / c.viewport.zoom) {
          final committed = preview.copyBase(id: uid('obj'));
          c.addObject(committed);
        }
      }
    } else if (drag == _DragKind.drawText) {
      final preview = _shapePreview;
      _shapePreview = null;
      final dragged = preview is TextObject;
      late final TextObject textObj;
      if (dragged) {
        textObj = createTextObject(
          id: uid('text'),
          layerId: c.activeLayerId,
          textMode: TextMode.frame,
          x: preview.x,
          y: preview.y,
          width: preview.width,
          height: preview.height,
          content: '',
          fillColor: c.activeStyle.fillColor,
          fillOpacity: c.activeStyle.fillOpacity,
          fillType: c.activeStyle.fillType,
          fillGradient: c.activeStyle.fillGradient,
          fillImageSrc: c.activeStyle.fillImageSrc,
          fillImageNaturalWidth: c.activeStyle.fillImageNaturalWidth,
          fillImageNaturalHeight: c.activeStyle.fillImageNaturalHeight,
          fillImageScale: c.activeStyle.fillImageScale,
          fillImageRotation: c.activeStyle.fillImageRotation,
          fillImageMode: c.activeStyle.fillImageMode,
          fillPatternId: c.activeStyle.fillPatternId,
          fillPatternScale: c.activeStyle.fillPatternScale,
          fillPatternRotation: c.activeStyle.fillPatternRotation,
          opacity: c.activeStyle.opacity,
          blendMode: c.activeStyle.blendMode,
        );
      } else {
        textObj = createTextObject(
          id: uid('text'),
          layerId: c.activeLayerId,
          textMode: c.defaultTextMode,
          x: _startWorld.x,
          y: _startWorld.y,
          content: '',
          fillColor: c.activeStyle.fillColor,
          fillOpacity: c.activeStyle.fillOpacity,
          fillType: c.activeStyle.fillType,
          fillGradient: c.activeStyle.fillGradient,
          fillImageSrc: c.activeStyle.fillImageSrc,
          fillImageNaturalWidth: c.activeStyle.fillImageNaturalWidth,
          fillImageNaturalHeight: c.activeStyle.fillImageNaturalHeight,
          fillImageScale: c.activeStyle.fillImageScale,
          fillImageRotation: c.activeStyle.fillImageRotation,
          fillImageMode: c.activeStyle.fillImageMode,
          fillPatternId: c.activeStyle.fillPatternId,
          fillPatternScale: c.activeStyle.fillPatternScale,
          fillPatternRotation: c.activeStyle.fillPatternRotation,
          opacity: c.activeStyle.opacity,
          blendMode: c.activeStyle.blendMode,
        );
      }
      final synced = syncTextObjectDimensions(textObj);
      c.addObject(synced);
      _openTextEditor(synced);
    } else if (drag == _DragKind.pencil || drag == _DragKind.brush) {
      final points = _pencilPoints;
      final pressures = _pencilPressures;
      final speeds = _pencilSpeeds;
      _resetPencilStroke();
      if (points.length >= 2) {
        if (drag == _DragKind.brush) {
          final proPreset = c.activeProBrush;
          final objects = proPreset != null
              ? buildProBrushStroke(
                  points: points,
                  brush: proPreset,
                  smoothing: c.brushSmoothing,
                  style: c.activeStyle,
                  layerId: c.activeLayerId,
                  pressures: pressures,
                  speeds: speeds,
                )
              : buildBrushStroke(
                  points: points,
                  brush: c.activeBrush,
                  smoothing: c.brushSmoothing,
                  style: c.activeStyle,
                  layerId: c.activeLayerId,
                  customImageSrc: c.customBrushSrc,
                  customImageWidth: c.customBrushNaturalWidth,
                  customImageHeight: c.customBrushNaturalHeight,
                  customSpacing: c.customBrushSpacing,
                  customFollowStroke: c.customBrushFollowStroke,
                );
          if (objects.isNotEmpty) {
            c.addObjects(
              objects,
              groupName: proPreset != null
                  ? '${proPreset.name} Stroke'
                  : '${brushTypeLabel(c.activeBrush)} Brush Stroke',
            );
          }
        } else {
          final nodes = fitFreehandStroke(points, c.pencilSmoothing, false);
          if (nodes.length >= 2) {
            final path = PathObject(
              id: uid('path'),
              name: 'Pencil Stroke',
              layerId: c.activeLayerId,
              visible: true,
              locked: false,
              nodes: nodes,
              closed: false,
              style: c.activeStyle.copyWith(
                fillEnabled: false,
                strokeEnabled: true,
                fillGradient: c.activeStyle.fillGradient == null
                    ? null
                    : cloneGradient(c.activeStyle.fillGradient!),
              ),
            );
            c.addObject(path);
          }
        }
      }
    } else if (drag == _DragKind.marquee) {
      final rect = _marquee;
      _marquee = null;
      if (rect != null && rect.width * rect.height > 9) {
        final bounds = BoundingBox(
          rect.left,
          rect.top,
          rect.width,
          rect.height,
        );
        final hits = <VectorObject>[];
        final doc = c.doc;
        for (final layer in doc.layers) {
          if (!layer.visible || layer.locked) continue;
          final layerObjs = doc.objects
              .where((o) => o.layerId == layer.id)
              .toList();
          for (final obj in layerObjs) {
            if (!obj.visible || obj.locked) continue;
            if (getHierarchyParent(layerObjs, obj) != null) continue;
            final b = getEffectiveObjectBounds(obj, layerObjs);
            final intersects =
                b.x <= bounds.right &&
                b.right >= bounds.x &&
                b.y <= bounds.bottom &&
                b.bottom >= bounds.y;
            if (intersects) hits.add(obj);
          }
        }
        if (hits.isNotEmpty) {
          c.selectObjects(hits.map((o) => o.id).toList());
        }
      }
    }
    _guides = [];
    _initialObjects = [];
    _activeObjId = null;
    _activeNodeId = null;
    _activeCornerIndex = null;
    _connectorStart = false;

    // Double-tap detection.
    final now = DateTime.now().millisecondsSinceEpoch;
    if (info != null &&
        !(c.palmRejection && info.kind == PointerDeviceKind.touch) &&
        now - info.downTime.millisecondsSinceEpoch < 300 &&
        (local - info.startPosition).distance < 10) {
      if (now - _lastTapTime < 360 && (local - _lastTapLocal).distance < 28) {
        _lastTapTime = 0;
        _handleDoubleTap(local);
      } else {
        _lastTapTime = now;
        _lastTapLocal = local;
      }
    } else {
      _lastTapTime = 0;
    }
    if (mounted) setState(() {});
  }

  void _handleDoubleTap(Offset local) {
    final world = _screenToWorld(local);
    final tool = c.activeTool;
    if (tool == ToolId.select || tool == ToolId.text) {
      final hit = _findObjectAt(world);
      if (hit is TextObject) {
        c.selectObjects([hit.id]);
        _openTextEditor(hit);
      } else if (hit is ButtonObject) {
        c.selectObjects([hit.id]);
        editButtonLabelDialog(context, c, hit);
      }
    } else if (tool == ToolId.node) {
      var obj = c.selectedObject;
      if (obj is! PathObject) {
        final hit = _findObjectAt(world);
        if (hit is PathObject) {
          c.selectObjects([hit.id]);
          obj = hit;
        }
      }
      if (obj is PathObject) {
        c.insertNodeAtPoint(world);
      }
    } else if (tool == ToolId.pen) {
      c.finishPen(false);
    }
  }

  double get _guideDeleteHitSize => isPhonePortrait(context) ? 36.0 : 28.0;

  Offset? _guideRemoveButtonTopLeft(Guide guide, Size size, double buttonSize) {
    final vp = c.viewport;
    final ruler = canvasRulerMetrics(context);
    final topThickness = c.showRulers ? ruler.topThickness : 0.0;
    final leftThickness = c.showRulers ? ruler.leftThickness : 0.0;
    final verticalTop = math.max(topThickness + 4, widget.guideTopInset);
    final horizontalMinTop = math.max(2.0, widget.guideTopInset);
    if (vp.hasRotation) {
      final clipRect = Rect.fromLTRB(
        leftThickness,
        math.max(topThickness, widget.guideTopInset),
        size.width,
        size.height,
      );
      final a = _worldToScreen(
        guide.vertical ? Point(guide.position, 0) : Point(0, guide.position),
      );
      final b = _worldToScreen(
        guide.vertical ? Point(guide.position, 1) : Point(1, guide.position),
      );
      final segment = _clipInfiniteLineToRect(a, b, clipRect);
      if (segment == null) return null;
      final (p1, p2) = segment;
      final endpoint = guide.vertical
          ? (p1.dy <= p2.dy ? p1 : p2)
          : (p1.dx <= p2.dx ? p1 : p2);
      final left = (endpoint.dx - buttonSize / 2)
          .clamp(2.0, math.max(2.0, size.width - buttonSize - 2))
          .toDouble();
      final top = (guide.vertical ? endpoint.dy : endpoint.dy - buttonSize / 2)
          .clamp(
            horizontalMinTop,
            math.max(horizontalMinTop, size.height - buttonSize),
          )
          .toDouble();
      return Offset(left, top);
    }
    final raw = guide.vertical
        ? vp.panX + guide.position * vp.zoom
        : vp.panY + guide.position * vp.zoom;
    if (!raw.isFinite) return null;
    if (guide.vertical) {
      if (raw < -12 || raw > size.width + 12) return null;
      final left = (raw - buttonSize / 2)
          .clamp(2.0, math.max(2.0, size.width - buttonSize - 2))
          .toDouble();
      final top = verticalTop
          .clamp(2.0, math.max(2.0, size.height - buttonSize))
          .toDouble();
      return Offset(left, top);
    }
    if (raw < -12 || raw > size.height + 12) return null;
    final left = (leftThickness + 4)
        .clamp(2.0, math.max(2.0, size.width - buttonSize - 2))
        .toDouble();
    final top = (raw - buttonSize / 2)
        .clamp(
          horizontalMinTop,
          math.max(horizontalMinTop, size.height - buttonSize),
        )
        .toDouble();
    return Offset(left, top);
  }

  bool _touchesGuideRemoveButton(Offset local) {
    if (c.doc.guides.isEmpty || _canvasSize.isEmpty) return false;
    final buttonSize = _guideDeleteHitSize;
    for (final guide in c.doc.guides) {
      if (guide.id == _draggingGuideId) continue;
      final topLeft = _guideRemoveButtonTopLeft(guide, _canvasSize, buttonSize);
      if (topLeft == null) continue;
      if (Rect.fromLTWH(
        topLeft.dx,
        topLeft.dy,
        buttonSize,
        buttonSize,
      ).contains(local)) {
        return true;
      }
    }
    return false;
  }

  List<Widget> _guideRemoveButtons(Size size) {
    final widgets = <Widget>[];
    final buttonSize = _guideDeleteHitSize;
    for (final guide in c.doc.guides) {
      if (guide.id == _draggingGuideId) continue;
      final topLeft = _guideRemoveButtonTopLeft(guide, size, buttonSize);
      if (topLeft == null) continue;
      widgets.add(
        Positioned(
          left: topLeft.dx,
          top: topLeft.dy,
          child: _GuideDeleteButton(
            key: ValueKey('remove-guide-${guide.id}'),
            tooltip: guide.vertical
                ? 'Remove vertical guide'
                : 'Remove horizontal guide',
            size: buttonSize,
            onTap: () => c.removeGuide(guide.id),
          ),
        ),
      );
    }
    return widgets;
  }

  Future<void> _openTextEditor(TextObject obj) =>
      editTextObjectDialog(context, c, obj);

  VectorObject _buildShape(ToolId tool, Point start, Point current) {
    final style = c.activeStyle.copyWith(
      fillGradient: c.activeStyle.fillGradient == null
          ? null
          : cloneGradient(c.activeStyle.fillGradient!),
    );
    final x = math.min(start.x, current.x);
    final y = math.min(start.y, current.y);
    final w = (current.x - start.x).abs();
    final h = (current.y - start.y).abs();
    final cx = start.x + (current.x - start.x) / 2;
    final cy = start.y + (current.y - start.y) / 2;
    final id = uid('preview');

    if (tool == ToolId.rect) {
      return RectObject(
        id: id,
        name: 'Rectangle',
        layerId: c.activeLayerId,
        visible: true,
        locked: false,
        style: style,
        x: x,
        y: y,
        width: w,
        height: h,
      );
    }
    if (tool == ToolId.ellipse) {
      return EllipseObject(
        id: id,
        name: 'Ellipse',
        layerId: c.activeLayerId,
        visible: true,
        locked: false,
        style: style,
        cx: cx,
        cy: cy,
        rx: w / 2,
        ry: h / 2,
      );
    }
    if (tool == ToolId.line) {
      return LineObject(
        id: id,
        name: 'Line',
        layerId: c.activeLayerId,
        visible: true,
        locked: false,
        style: style.copyWith(fillEnabled: false, strokeEnabled: true),
        x1: start.x,
        y1: start.y,
        x2: current.x,
        y2: current.y,
      );
    }
    if (tool == ToolId.spiral) {
      final radius = math.max(dist(start, current), 2.0);
      final startAngle = math.atan2(current.y - start.y, current.x - start.x);
      final data = buildSpiralPathData(
        center: start,
        radius: radius,
        layers: c.spiralLayers.clamp(1, 8),
        layerDistance: c.spiralLayerDistance,
        innerRatio: c.spiralInnerRatio,
        turns: c.spiralTurns,
        startAngle: startAngle,
        clockwise: c.spiralClockwise,
      );
      final meta = SpiralMeta(
        centerX: start.x,
        centerY: start.y,
        radius: radius,
        startAngle: startAngle,
        turns: c.spiralTurns.clamp(0.25, 24.0),
        innerRatio: c.spiralInnerRatio.clamp(0.0, 0.95),
        layers: data.layerCount,
        layerDistance: c.spiralLayerDistance.clamp(1.0, 80.0),
        clockwise: c.spiralClockwise,
      );
      return PathObject(
        id: id,
        name: data.layerCount > 1
            ? 'Spiral (${data.layerCount} layers)'
            : 'Spiral',
        layerId: c.activeLayerId,
        visible: true,
        locked: false,
        nodes: data.nodes,
        closed: false,
        subpaths: data.subpaths,
        spiral: meta,
        style: style.copyWith(
          fillEnabled: false,
          strokeEnabled: true,
          strokeCap: StrokeCapType.round,
          strokeJoin: StrokeJoinType.round,
          clearGradient: true,
        ),
      );
    }
    final isStar = tool == ToolId.star;
    final radius = math.max(dist(start, current), 2.0);
    return PolygonObject(
      id: id,
      name: isStar ? 'Star' : 'Polygon',
      layerId: c.activeLayerId,
      visible: true,
      locked: false,
      style: style,
      cx: start.x,
      cy: start.y,
      radius: radius,
      innerRadius: radius * c.starInnerRatio,
      sides: c.polygonSides,
      isStar: isStar,
      rotation:
          math.atan2(current.y - start.y, current.x - start.x) * 180 / math.pi +
          90,
    );
  }

  TextObject _buildTextFrame(Point start, Point current) {
    final x = math.min(start.x, current.x);
    final y = math.min(start.y, current.y);
    final w = math.max(80.0, (current.x - start.x).abs());
    final h = math.max(44.0, (current.y - start.y).abs());
    return createTextObject(
      id: uid('text-preview'),
      layerId: c.activeLayerId,
      textMode: TextMode.frame,
      x: x,
      y: y,
      width: w,
      height: h,
      content: 'Text',
      fillColor: c.activeStyle.fillColor,
      fillOpacity: c.activeStyle.fillOpacity,
      fillType: c.activeStyle.fillType,
      fillGradient: c.activeStyle.fillGradient,
      opacity: c.activeStyle.opacity,
      blendMode: c.activeStyle.blendMode,
    );
  }

  void _onPointerSignal(PointerSignalEvent e) {
    if (e is PointerScrollEvent) {
      final factor = math.exp(-e.scrollDelta.dy * 0.0015);
      final local = e.localPosition;
      final vp = c.viewport;
      final worldBefore = vp.screenToWorld(Point(local.dx, local.dy));
      final nextZoom = (vp.zoom * factor)
          .clamp(minViewportZoom, maxViewportZoom)
          .toDouble();
      final mapped = vp
          .copyWith(zoom: nextZoom, panX: 0, panY: 0)
          .worldToScreen(worldBefore);
      c.setViewport(
        vp.copyWith(
          zoom: nextZoom,
          panX: local.dx - mapped.x,
          panY: local.dy - mapped.y,
        ),
      );
    }
  }

  void _onPointerCancel(PointerCancelEvent e) {
    if (_suppressedTouchPointers.remove(e.pointer)) {
      _resumeBackdropIfIdle();
      return;
    }
    _activeStylusPointers.remove(e.pointer);
    _cancelPendingMoveFlush();
    _pendingMove = null;
    _pendingPencilMoves.clear();
    _clearLongPress();
    _dragLongPressMenu = false;
    _pointers.remove(e.pointer);
    _resumeBackdropIfIdle();
    if (_pointers.isEmpty) {
      _cancelActiveDrag();
      _pinching = false;
      _pinchStartAngle = 0;
      _suppressPointerUntilAllUp = false;
    }
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.space) {
      _spacePressed = event is KeyDownEvent;
      return KeyEventResult.handled;
    }
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    final ctrl = keyboard.isControlPressed || keyboard.isMetaPressed;
    final shift = keyboard.isShiftPressed;
    final k = key.keyLabel.toLowerCase();
    if (ctrl && k == 'z') {
      if (shift) {
        c.redo();
      } else {
        c.undo();
      }
      return KeyEventResult.handled;
    }
    if (ctrl && k == 'y') {
      c.redo();
      return KeyEventResult.handled;
    }
    if (ctrl && k == 'c') {
      c.copySelected();
      return KeyEventResult.handled;
    }
    if (ctrl && k == 'v') {
      c.paste();
      return KeyEventResult.handled;
    }
    if (ctrl && k == 'd') {
      c.duplicateSelected();
      return KeyEventResult.handled;
    }
    if (ctrl && k == 'g') {
      if (shift) {
        c.ungroupSelected();
      } else {
        c.groupSelected();
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.delete ||
        key == LogicalKeyboardKey.backspace) {
      if (c.activeTool == ToolId.node && c.selectedNodeId != null) {
        c.deleteSelectedNode();
      } else {
        c.deleteSelected();
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter && c.activeTool == ToolId.pen) {
      c.finishPen(false);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      if (c.activeTool == ToolId.pen && c.penDraft != null) {
        c.setPenDraft(null);
      } else if (c.multiSelectMode) {
        c.toggleMultiSelect();
      } else {
        c.clearSelection();
      }
      return KeyEventResult.handled;
    }
    if (!ctrl) {
      final map = {
        'v': ToolId.select,
        'a': ToolId.node,
        'p': ToolId.pen,
        'n': ToolId.pencil,
        'b': ToolId.brush,
        'r': ToolId.rect,
        'o': ToolId.ellipse,
        's': ToolId.star,
        'q': ToolId.spiral,
        'l': ToolId.line,
        't': ToolId.text,
        'g': ToolId.fill,
        'i': ToolId.eyedropper,
        'h': ToolId.pan,
      };
      final tool = map[k];
      if (tool != null) {
        c.setTool(tool);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final rulerMetrics = canvasRulerMetrics(context);
        _canvasSize = size;
        c.setCanvasSize(size);
        if (!_didInitialFit && size.width > 1 && size.height > 1) {
          _didInitialFit = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) c.fitToScreen();
          });
        }
        return Focus(
          focusNode: _focusNode,
          onKeyEvent: _onKeyEvent,
          child: Listener(
            key: _canvasKey,
            behavior: HitTestBehavior.opaque,
            onPointerDown: _onPointerDown,
            onPointerMove: _onPointerMove,
            onPointerUp: _onPointerUp,
            onPointerCancel: _onPointerCancel,
            onPointerSignal: _onPointerSignal,
            onPointerHover: (e) {
              if (c.activeTool == ToolId.pen && c.penDraft != null) {
                final world = _screenToWorld(e.localPosition);
                final snapped = _snapPoint(world);
                final draft = c.penDraft!;
                final closing =
                    draft.nodes.length >= 2 &&
                    dist(
                          Point(draft.nodes.first.x, draft.nodes.first.y),
                          snapped,
                        ) <=
                        12 / c.viewport.zoom;
                c.updatePenHover(snapped, closing);
              }
            },
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    child: CustomPaint(
                      key: const ValueKey('canvas-content-layer'),
                      painter: _CanvasContentPainter(
                        controller: c,
                        contentCache: _documentContentCache,
                        brightness: Theme.of(context).brightness,
                        cacheRevision: _documentContentCache.revision,
                      ),
                    ),
                  ),
                  CustomPaint(
                    key: const ValueKey('canvas-overlay-layer'),
                    painter: _CanvasOverlayPainter(
                      controller: c,
                      shapePreview: _shapePreview,
                      guides: _guides,
                      marquee: _marquee,
                      pencilPoints: _pencilPoints,
                      pencilPressures: _pencilPressures,
                      pencilSpeeds: _pencilSpeeds,
                      pencilPath: _pencilPoints.length >= 2
                          ? _pencilPreviewPath
                          : null,
                      pencilPreviewVersion: _pencilPreviewVersion,
                    ),
                  ),
                  if (c.showRulers ||
                      c.doc.guides.isNotEmpty ||
                      _guidePreview != null)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          key: ValueKey('ruler-guides-overlay'),
                          painter: _RulerGuidesPainter(
                            controller: c,
                            guideVertical: _guideVertical,
                            guidePreview: _guidePreview,
                            draggingGuideId: _draggingGuideId,
                            leftThickness: rulerMetrics.leftThickness,
                            topThickness: rulerMetrics.topThickness,
                          ),
                        ),
                      ),
                    ),
                  if (c.doc.guides.isNotEmpty)
                    Positioned.fill(
                      child: ValueListenableBuilder<int>(
                        valueListenable: c.canvasRepaint,
                        builder: (context, _, _) =>
                            Stack(children: _guideRemoveButtons(size)),
                      ),
                    ),
                  if (_pulseLocal != null)
                    Positioned(
                      left: _pulseLocal!.dx - kTouchPulseDiameter / 2,
                      top: _pulseLocal!.dy - kTouchPulseDiameter / 2,
                      child: TouchPulseIndicator(),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Keeps the rendered artboard in a [ui.Picture] so panning and zooming only
/// replay a cached vector display list instead of rebuilding every path,
/// text layout and image draw command on every gesture frame.
class _DocumentContentCache {
  VectorDocument? _doc;
  ui.Picture? _picture;
  int revision = 0;

  ui.Picture pictureFor(VectorDocument doc) {
    final existing = _picture;
    if (existing != null && identical(doc, _doc)) return existing;
    existing?.dispose();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    drawArtboardBackground(canvas, doc.artboard);
    drawDocumentContent(canvas, doc);
    _doc = doc;
    _picture = recorder.endRecording();
    return _picture!;
  }

  void clear() {
    _picture?.dispose();
    _picture = null;
    _doc = null;
    revision++;
  }

  void dispose() => clear();
}

class _CanvasContentPainter extends CustomPainter {
  _CanvasContentPainter({
    required this.controller,
    required this.contentCache,
    required this.brightness,
    required this.cacheRevision,
  }) : super(repaint: controller.documentRepaint);

  final StudioController controller;
  final _DocumentContentCache contentCache;
  final Brightness brightness;
  final int cacheRevision;

  @override
  void paint(Canvas canvas, Size size) {
    final vp = controller.viewport;
    final invZ = 1 / vp.zoom;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = ArsiranPalette.adapt(Color(0xFF111317)),
    );

    canvas.save();
    canvas.translate(vp.panX, vp.panY);
    canvas.rotate(vp.rotation);
    canvas.scale(vp.zoom);

    final artboard = controller.doc.artboard;
    // Drop shadow
    canvas.drawRect(
      Rect.fromLTWH(6 * invZ, 10 * invZ, artboard.width, artboard.height),
      Paint()
        ..color = ArsiranPalette.adapt(Color(0x73000000))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 8 * invZ),
    );
    canvas.drawPicture(contentCache.pictureFor(controller.doc));

    if (controller.showGrid) {
      final paint = Paint()
        ..color = ArsiranPalette.adapt(Color(0x33A8B4C8))
        ..strokeWidth = 1 * invZ;
      for (var x = 0.0; x <= artboard.width; x += controller.gridSize) {
        canvas.drawLine(Offset(x, 0), Offset(x, artboard.height), paint);
      }
      for (var y = 0.0; y <= artboard.height; y += controller.gridSize) {
        canvas.drawLine(Offset(0, y), Offset(artboard.width, y), paint);
      }
    }

    canvas.drawRect(
      Rect.fromLTWH(0, 0, artboard.width, artboard.height),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 * invZ
        ..color = ArsiranPalette.adapt(Color(0x29FFFFFF)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CanvasContentPainter oldDelegate) =>
      oldDelegate.controller != controller ||
      oldDelegate.contentCache != contentCache ||
      oldDelegate.brightness != brightness ||
      oldDelegate.cacheRevision != cacheRevision;
}

class _CanvasOverlayPainter extends CustomPainter {
  _CanvasOverlayPainter({
    required this.controller,
    required this.shapePreview,
    required this.guides,
    required this.marquee,
    required this.pencilPoints,
    required this.pencilPressures,
    required this.pencilSpeeds,
    required this.pencilPath,
    required this.pencilPreviewVersion,
  }) : super(repaint: Listenable.merge([controller, controller.canvasRepaint]));

  final StudioController controller;
  final VectorObject? shapePreview;
  final List<SnapGuide> guides;
  final Rect? marquee;
  final List<Point> pencilPoints;
  final List<double> pencilPressures;
  final List<double> pencilSpeeds;
  final Path? pencilPath;
  final int pencilPreviewVersion;

  BoundingBox? _selectionBounds() {
    final objects = controller.selectedObjects;
    if (objects.isEmpty) return null;
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = -double.infinity;
    var maxY = -double.infinity;
    for (final obj in objects) {
      final b = getEffectiveObjectBounds(obj, controller.doc.objects);
      if (b.x < minX) minX = b.x;
      if (b.y < minY) minY = b.y;
      if (b.right > maxX) maxX = b.right;
      if (b.bottom > maxY) maxY = b.bottom;
    }
    if (!minX.isFinite) return null;
    return BoundingBox(minX, minY, maxX - minX, maxY - minY);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final vp = controller.viewport;
    final invZ = 1 / vp.zoom;
    canvas.save();
    canvas.translate(vp.panX, vp.panY);
    canvas.rotate(vp.rotation);
    canvas.scale(vp.zoom);
    // Pen draft
    final penDraft = controller.penDraft;
    if (penDraft != null && penDraft.nodes.isNotEmpty) {
      final draftPath = pathFromNodes(penDraft.nodes, false);
      if (penDraft.hoverPoint != null) {
        final last = penDraft.nodes.last;
        final p = Path()
          ..moveTo(last.x, last.y)
          ..cubicTo(
            last.x + (last.outHandle?.x ?? 0),
            last.y + (last.outHandle?.y ?? 0),
            penDraft.hoverPoint!.x,
            penDraft.hoverPoint!.y,
            penDraft.hoverPoint!.x,
            penDraft.hoverPoint!.y,
          );
        canvas.drawPath(
          draftPath,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 * invZ
            ..color = parseColor(controller.activeStyle.strokeColor),
        );
        canvas.drawPath(
          p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5 * invZ
            ..color = ArsiranPalette.adapt(Color(0xFF7DA2FF)),
        );
        final first = penDraft.nodes.first;
        if (penDraft.closingHover) {
          canvas.drawCircle(
            Offset(first.x, first.y),
            7 * invZ,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2 * invZ
              ..color = ArsiranPalette.adapt(Color(0xFF38BDF8)),
          );
        }
      } else {
        canvas.drawPath(
          draftPath,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 * invZ
            ..color = parseColor(controller.activeStyle.strokeColor),
        );
      }
      for (final node in penDraft.nodes) {
        final r = 4 * invZ;
        canvas.drawCircle(
          Offset(node.x, node.y),
          r,
          Paint()..color = ArsiranPalette.onAccent,
        );
        canvas.drawCircle(
          Offset(node.x, node.y),
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5 * invZ
            ..color = ArsiranPalette.adapt(Color(0xFF4F7DF3)),
        );
      }
    }

    if (shapePreview != null) {
      paintVectorObject(canvas, shapePreview!);
    }

    if (pencilPath != null && pencilPoints.length >= 2) {
      final isBrush = controller.activeTool == ToolId.brush;
      final proPreset = controller.activeProBrush;
      final spec = brushPreviewSpec(controller.activeBrush);
      final style = controller.activeStyle;
      final cap = proPreset == null
          ? switch (spec.cap) {
              StrokeCapType.round => StrokeCap.round,
              StrokeCapType.square => StrokeCap.square,
              StrokeCapType.butt => StrokeCap.butt,
            }
          : StrokeCap.round;
      final averagePressure = pencilPressures.isEmpty
          ? 0.65
          : pencilPressures.reduce((a, b) => a + b) / pencilPressures.length;
      final widthFactor = proPreset != null
          ? proPreset.widthScale * (0.62 + 0.38 * averagePressure)
          : isBrush
          ? spec.widthFactor
          : 1.0;
      final opacityFactor = proPreset != null
          ? proPreset.opacityScale * (0.68 + 0.32 * averagePressure)
          : isBrush
          ? spec.opacityFactor
          : 1.0;
      canvas.drawPath(
        pencilPath!,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = cap
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = math.max(2.0, style.strokeWidth * widthFactor) * invZ
          ..color = parseColor(style.strokeColor).withValues(
            alpha: (style.strokeOpacity * opacityFactor).clamp(0.0, 1.0),
          ),
      );
    }

    // Selection overlays
    final bounds = _selectionBounds();
    if (bounds != null) {
      final outline = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25 * invZ
        ..color = ArsiranPalette.adapt(Color(0xFF4F7DF3));
      if (controller.activeTool != ToolId.perspective) {
        canvas.drawRect(
          Rect.fromLTWH(bounds.x, bounds.y, bounds.width, bounds.height),
          outline,
        );
      }

      final selectedConnector =
          controller.selectedObjects.length == 1 &&
              controller.selectedObjects.first is ConnectorObject
          ? controller.selectedObjects.first as ConnectorObject
          : null;
      if (controller.activeTool == ToolId.select && selectedConnector == null) {
        if (controller.transformAnchor != TransformAnchor.center &&
            controller.selectedObjects.isNotEmpty) {
          final anchor = controller.anchorPointForBounds(bounds);
          final anchorPaint = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5 * invZ
            ..color = ArsiranPalette.adapt(Color(0xFFFBBF24));
          final arm = 6 * invZ;
          canvas.drawLine(
            Offset(anchor.x - arm, anchor.y),
            Offset(anchor.x + arm, anchor.y),
            anchorPaint,
          );
          canvas.drawLine(
            Offset(anchor.x, anchor.y - arm),
            Offset(anchor.x, anchor.y + arm),
            anchorPaint,
          );
          canvas.drawCircle(Offset(anchor.x, anchor.y), 4 * invZ, anchorPaint);
        }
        final handleSize = 9 * invZ;
        final hs = handleSize / 2;
        final handles = <(Point, _HandleType)>[
          (Point(bounds.x, bounds.y), _HandleType.nw),
          (Point(bounds.centerX, bounds.y), _HandleType.n),
          (Point(bounds.right, bounds.y), _HandleType.ne),
          (Point(bounds.right, bounds.centerY), _HandleType.e),
          (Point(bounds.right, bounds.bottom), _HandleType.se),
          (Point(bounds.centerX, bounds.bottom), _HandleType.s),
          (Point(bounds.x, bounds.bottom), _HandleType.sw),
          (Point(bounds.x, bounds.centerY), _HandleType.w),
        ];
        for (final (pos, _) in handles) {
          final rect = Rect.fromLTWH(
            pos.x - hs,
            pos.y - hs,
            handleSize,
            handleSize,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, Radius.circular(2 * invZ)),
            Paint()..color = ArsiranPalette.onAccent,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, Radius.circular(2 * invZ)),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5 * invZ
              ..color = ArsiranPalette.adapt(Color(0xFF4F7DF3)),
          );
        }
        final rotatePos = Point(bounds.centerX, bounds.y - 28 * invZ);
        canvas.drawLine(
          Offset(bounds.centerX, bounds.y),
          Offset(rotatePos.x, rotatePos.y),
          outline,
        );
        canvas.drawCircle(
          Offset(rotatePos.x, rotatePos.y),
          5 * invZ,
          Paint()..color = ArsiranPalette.adapt(Color(0xFF4F7DF3)),
        );
      }
      if (controller.activeTool == ToolId.select && selectedConnector != null) {
        final endpointFill = Paint()..color = ArsiranPalette.onAccent;
        final endpointStroke = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * invZ
          ..color = ArsiranPalette.adapt(Color(0xFF4F7DF3));
        final endpointDot = Paint()
          ..color = ArsiranPalette.adapt(Color(0xFF4F7DF3));
        for (final point in [
          Point(selectedConnector.x1, selectedConnector.y1),
          Point(selectedConnector.x2, selectedConnector.y2),
        ]) {
          final center = Offset(point.x, point.y);
          canvas.drawCircle(center, 6 * invZ, endpointFill);
          canvas.drawCircle(center, 6 * invZ, endpointStroke);
          canvas.drawCircle(center, 2 * invZ, endpointDot);
        }
      }
      if (controller.activeTool == ToolId.perspective &&
          controller.selectedObjects.length == 1 &&
          controller.selectedObjects.first is! GroupObject) {
        final perspectiveObj = controller.selectedObjects.first;
        final quad = perspectiveQuadFor(perspectiveObj);
        final accent = ArsiranPalette.adapt(Color(0xFF4F7DF3));
        final edgePaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5 * invZ
          ..color = accent;
        for (var i = 0; i < quad.length; i++) {
          final a = quad[i];
          final b = quad[(i + 1) % quad.length];
          canvas.drawLine(Offset(a.x, a.y), Offset(b.x, b.y), edgePaint);
        }
        final fillPaint = Paint()..color = ArsiranPalette.onAccent;
        final strokePaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * invZ
          ..color = accent;
        final dotPaint = Paint()..color = accent;
        for (final point in quad) {
          final center = Offset(point.x, point.y);
          canvas.drawCircle(center, 6.5 * invZ, fillPaint);
          canvas.drawCircle(center, 6.5 * invZ, strokePaint);
          canvas.drawCircle(center, 2 * invZ, dotPaint);
        }
      }
    }

    final selectedObj = controller.selectedObject;
    if (controller.activeTool == ToolId.node && selectedObj is PathObject) {
      for (final node in selectedObj.nodes) {
        final isSelected = node.id == controller.selectedNodeId;
        if (node.inHandle != null) {
          final h = Point(node.x + node.inHandle!.x, node.y + node.inHandle!.y);
          canvas.drawLine(
            Offset(node.x, node.y),
            Offset(h.x, h.y),
            Paint()
              ..color = ArsiranPalette.adapt(Color(0x99FFFFFF))
              ..strokeWidth = 1 * invZ,
          );
          canvas.drawCircle(
            Offset(h.x, h.y),
            4.5 * invZ,
            Paint()
              ..color = isSelected
                  ? ArsiranPalette.adapt(Color(0xFF7DA2FF))
                  : ArsiranPalette.adapt(Color(0xCCFFFFFF)),
          );
        }
        if (node.outHandle != null) {
          final h = Point(
            node.x + node.outHandle!.x,
            node.y + node.outHandle!.y,
          );
          canvas.drawLine(
            Offset(node.x, node.y),
            Offset(h.x, h.y),
            Paint()
              ..color = ArsiranPalette.adapt(Color(0x99FFFFFF))
              ..strokeWidth = 1 * invZ,
          );
          canvas.drawCircle(
            Offset(h.x, h.y),
            4.5 * invZ,
            Paint()
              ..color = isSelected
                  ? ArsiranPalette.adapt(Color(0xFF7DA2FF))
                  : ArsiranPalette.adapt(Color(0xCCFFFFFF)),
          );
        }
        canvas.drawCircle(
          Offset(node.x, node.y),
          4.5 * invZ,
          Paint()
            ..color = isSelected
                ? ArsiranPalette.adapt(Color(0xFF4F7DF3))
                : ArsiranPalette.onAccent,
        );
        canvas.drawCircle(
          Offset(node.x, node.y),
          4.5 * invZ,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5 * invZ
            ..color = ArsiranPalette.adapt(Color(0xFF0F172A)),
        );
      }
    }

    // Snap guides
    for (final guide in guides) {
      final paint = Paint()
        ..color = guide.kind == SnapTargetKind.pageCenter
            ? ArsiranPalette.adapt(Color(0xFFF472B6))
            : ArsiranPalette.adapt(Color(0xFF38BDF8))
        ..strokeWidth = 1.25 * invZ;
      canvas.drawLine(
        Offset(guide.x1, guide.y1),
        Offset(guide.x2, guide.y2),
        paint,
      );
      for (final anchor in guide.anchorPoints) {
        canvas.drawCircle(Offset(anchor.x, anchor.y), 3 * invZ, paint);
      }
    }

    if (marquee != null) {
      canvas.drawRect(
        marquee!,
        Paint()..color = ArsiranPalette.adapt(Color(0x224F7DF3)),
      );
      canvas.drawRect(
        marquee!,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.25 * invZ
          ..color = ArsiranPalette.adapt(Color(0xFF4F7DF3)),
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CanvasOverlayPainter oldDelegate) =>
      oldDelegate.shapePreview != shapePreview ||
      oldDelegate.guides != guides ||
      oldDelegate.marquee != marquee ||
      oldDelegate.pencilPoints != pencilPoints ||
      oldDelegate.pencilPressures != pencilPressures ||
      oldDelegate.pencilSpeeds != pencilSpeeds ||
      oldDelegate.pencilPath != pencilPath ||
      oldDelegate.pencilPreviewVersion != pencilPreviewVersion ||
      oldDelegate.controller != controller;
}

class _RulerGuidesPainter extends CustomPainter {
  _RulerGuidesPainter({
    required this.controller,
    required this.guideVertical,
    required this.guidePreview,
    this.draggingGuideId,
    required this.leftThickness,
    required this.topThickness,
  }) : super(repaint: Listenable.merge([controller, controller.canvasRepaint]));

  final StudioController controller;
  final bool guideVertical;
  final double? guidePreview;
  final String? draggingGuideId;
  final double leftThickness;
  final double topThickness;

  double _niceStep(double zoom) {
    final steps = [1, 2, 5, 10, 20, 50, 100, 200, 500, 1000, 2000, 5000, 10000];
    for (final step in steps) {
      if (step * zoom >= 52) return step.toDouble();
    }
    return 10000;
  }

  void _drawLabel(
    Canvas canvas,
    String text,
    Offset pos, {
    double? maxWidth,
    double fontSize = 8,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
          fontFamily: 'JetBrains Mono',
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: maxWidth ?? 60);
    painter.paint(canvas, pos);
    painter.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = controller;
    final vp = c.viewport;
    final l = leftThickness;
    final t = topThickness;
    final phoneRuler = l > 22 || t > 22;

    if (c.showRulers) {
      final panelPaint = Paint()
        ..color = ArsiranPalette.adapt(Color(0xF2191C23));
      canvas.drawRect(Rect.fromLTWH(0, 0, size.width, t), panelPaint);
      canvas.drawRect(Rect.fromLTWH(0, 0, l, size.height), panelPaint);
      final borderPaint = Paint()
        ..color = ArsiranPalette.adapt(Color(0x33FFFFFF))
        ..strokeWidth = 1;
      canvas.drawLine(Offset(l, 0), Offset(l, size.height), borderPaint);
      canvas.drawLine(Offset(0, t), Offset(size.width, t), borderPaint);

      final step = _niceStep(vp.zoom);
      final tickPaint = Paint()
        ..color = ArsiranPalette.adapt(Color(0x66FFFFFF))
        ..strokeWidth = 1;
      final tickLength = phoneRuler ? 10.0 : 7.0;
      final labelSize = phoneRuler ? 9.5 : 8.0;
      final corners = [
        vp.screenToWorld(const Point(0, 0)),
        vp.screenToWorld(Point(size.width, 0)),
        vp.screenToWorld(Point(0, size.height)),
        vp.screenToWorld(Point(size.width, size.height)),
      ];
      var minWX = double.infinity;
      var maxWX = double.negativeInfinity;
      var minWY = double.infinity;
      var maxWY = double.negativeInfinity;
      for (final corner in corners) {
        if (corner.x < minWX) minWX = corner.x;
        if (corner.x > maxWX) maxWX = corner.x;
        if (corner.y < minWY) minWY = corner.y;
        if (corner.y > maxWY) maxWY = corner.y;
      }
      final cos = math.cos(vp.rotation);
      final sin = math.sin(vp.rotation);
      // World vertical grid lines (x = wx) projected onto the top ruler.
      final dirYx = -sin * vp.zoom;
      final dirYy = cos * vp.zoom;
      if (dirYy.abs() > 1e-6) {
        final startWX = (minWX / step).floor() * step;
        for (var wx = startWX; wx <= maxWX + step; wx += step) {
          final p0 = vp.worldToScreen(Point(wx, 0));
          final s = (t - p0.y) / dirYy;
          final x = p0.x + dirYx * s;
          if (x < l || x > size.width) continue;
          canvas.drawLine(Offset(x, t - tickLength), Offset(x, t), tickPaint);
          _drawLabel(
            canvas,
            wx.round().toString(),
            Offset(x + 2, phoneRuler ? 4 : 2),
            fontSize: labelSize,
          );
        }
      }
      // World horizontal grid lines (y = wy) projected onto the left ruler.
      final dirXx = cos * vp.zoom;
      final dirXy = sin * vp.zoom;
      if (dirXx.abs() > 1e-6) {
        final startWY = (minWY / step).floor() * step;
        for (var wy = startWY; wy <= maxWY + step; wy += step) {
          final p0 = vp.worldToScreen(Point(0, wy));
          final s = (l - p0.x) / dirXx;
          final y = p0.y + dirXy * s;
          if (y < t || y > size.height) continue;
          canvas.drawLine(
            Offset(l - tickLength, y),
            Offset(l, y),
            tickPaint,
          );
          _drawLabel(
            canvas,
            wy.round().toString(),
            Offset(2, y + 2),
            maxWidth: l - 4,
            fontSize: labelSize,
          );
        }
      }
      canvas.drawRect(
        Rect.fromLTWH(0, 0, l, t),
        Paint()..color = ArsiranPalette.adapt(Color(0xFF4F7DF3)),
      );
    }

    final guidePaint = Paint()
      ..color = ArsiranPalette.adapt(Color(0xFF22D3EE))
      ..strokeWidth = 1.2;
    final guideTop = c.showRulers ? t : 0.0;
    final guideLeft = c.showRulers ? l : 0.0;
    if (c.doc.guides.isEmpty && guidePreview == null) return;
    final corners = [
      vp.screenToWorld(const Point(0, 0)),
      vp.screenToWorld(Point(size.width, 0)),
      vp.screenToWorld(Point(0, size.height)),
      vp.screenToWorld(Point(size.width, size.height)),
    ];
    var minWX = double.infinity;
    var maxWX = double.negativeInfinity;
    var minWY = double.infinity;
    var maxWY = double.negativeInfinity;
    for (final corner in corners) {
      if (corner.x < minWX) minWX = corner.x;
      if (corner.x > maxWX) maxWX = corner.x;
      if (corner.y < minWY) minWY = corner.y;
      if (corner.y > maxWY) maxWY = corner.y;
    }
    void drawGuideLine(bool vertical, double position, Paint paint) {
      final a = vp.worldToScreen(
        vertical ? Point(position, minWY) : Point(minWX, position),
      );
      final b = vp.worldToScreen(
        vertical ? Point(position, maxWY) : Point(maxWX, position),
      );
      canvas.drawLine(Offset(a.x, a.y), Offset(b.x, b.y), paint);
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTRB(guideLeft, guideTop, size.width, size.height));
    for (final guide in c.doc.guides) {
      if (guide.id == draggingGuideId) continue;
      drawGuideLine(guide.vertical, guide.position, guidePaint);
    }
    if (guidePreview != null) {
      final previewPaint = Paint()
        ..color = ArsiranPalette.adapt(Color(0xFF7DA2FF))
        ..strokeWidth = 1.5;
      drawGuideLine(guideVertical, guidePreview!, previewPaint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RulerGuidesPainter oldDelegate) =>
      oldDelegate.guidePreview != guidePreview ||
      oldDelegate.guideVertical != guideVertical ||
      oldDelegate.draggingGuideId != draggingGuideId ||
      oldDelegate.leftThickness != leftThickness ||
      oldDelegate.topThickness != topThickness ||
      oldDelegate.controller != controller;
}

class _GuideDeleteButton extends StatelessWidget {
  const _GuideDeleteButton({
    super.key,
    required this.tooltip,
    required this.onTap,
    this.size = 28,
  });

  final String tooltip;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Center(
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: ArsiranPalette.adapt(Color(0xF2191C23)),
                shape: BoxShape.circle,
                border: Border.all(
                  color: ArsiranPalette.adapt(Color(0xFF22D3EE)),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: ArsiranPalette.adapt(Color(0x66000000)),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                LucideIcons.x,
                size: 12,
                color: ArsiranPalette.adapt(Color(0xFF67E8F9)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
