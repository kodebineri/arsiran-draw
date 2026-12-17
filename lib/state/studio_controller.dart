import 'dart:async';
import 'dart:ui' show Offset, Size;

import 'package:flutter/foundation.dart';

import '../core/boolean_ops.dart';
import '../core/file_service.dart';
import '../core/geometry.dart';
import '../core/group_mask.dart';
import '../core/ids.dart';
import '../core/project_store.dart';
import '../core/renderer.dart' show cloneGradient;
import '../core/sample_document.dart';
import '../core/templates.dart';
import '../core/text_layout.dart';
import '../core/units.dart';
import '../models/vector.dart';

const int maxHistory = 60;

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
  }) =>
      PenDraft(
        nodes: nodes ?? this.nodes,
        hoverPoint: clearHover ? null : (hoverPoint ?? this.hoverPoint),
        closingHover: closingHover ?? this.closingHover,
      );
}

class StudioController extends ChangeNotifier {
  StudioController({
    ProjectStore? store,
    ProjectFileService? fileService,
  })  : _store = store ?? ProjectStore(),
        _files = fileService ?? ProjectFileService();

  final ProjectStore _store;
  final ProjectFileService _files;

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
  bool snapEnabled = true;
  double gridSize = 20;
  bool constrainMode = false;
  bool keepAspectRatio = false;
  bool stylusOnlyDraw = false;
  double pencilSmoothing = 4;
  int polygonSides = 5;
  double starInnerRatio = 0.42;
  TextMode defaultTextMode = TextMode.point;
  String? editingTextId;
  PenDraft? penDraft;
  CanvasContextMenuState? contextMenu;
  Size canvasSize = const Size(1000, 800);
  String? toast;
  Timer? _toastTimer;
  Timer? _autosaveTimer;

  List<VectorObject> get selectedObjects =>
      doc.objects.where((o) => selectedObjectIds.contains(o.id)).toList();

  VectorObject? get selectedObject =>
      selectedObjects.length == 1 ? selectedObjects.first : null;

  bool get canReleaseSelectedClips {
    final selectedIds = selectedObjectIds.toSet();
    return doc.objects.any((o) =>
        (selectedIds.contains(o.id) && o.clipParentId != null) ||
        (o.clipParentId != null && selectedIds.contains(o.clipParentId)));
  }

  int get selectedNodeIndex {
    final obj = selectedObject;
    if (obj is! PathObject || selectedNodeId == null) return -1;
    return obj.nodes.indexWhere((n) => n.id == selectedNodeId);
  }

  Future<void> init() async {
    projects = await _store.loadSavedProjects();
    doc = projects.isNotEmpty ? projects.first.doc : createBlankDocument();
    activeLayerId = doc.layers.isNotEmpty ? doc.layers.last.id : '';
    initialized = true;
    notifyListeners();
  }

  void showToast(String message) {
    toast = message;
    _toastTimer?.cancel();
    _toastTimer = Timer(const Duration(milliseconds: 1800), () {
      toast = null;
      notifyListeners();
    });
    notifyListeners();
  }

  void _scheduleAutosave() {
    if (!hasActiveCanvas) return;
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(const Duration(milliseconds: 220), () {
      projects = upsertSavedProject(projects, doc);
      unawaited(_store.persistSavedProjects(projects));
      notifyListeners();
    });
  }

  Future<void> _saveProjectsNow() async {
    _autosaveTimer?.cancel();
    projects = upsertSavedProject(projects, doc);
    await _store.persistSavedProjects(projects);
    notifyListeners();
  }

  void _setDoc(VectorDocument next, {bool recordHistory = true, bool autosave = true}) {
    if (recordHistory) {
      historyPast = [...historyPast, doc];
      if (historyPast.length > maxHistory) {
        historyPast = historyPast.sublist(historyPast.length - maxHistory);
      }
      historyFuture = [];
    }
    doc = next;
    _ensureActiveLayer();
    if (autosave) _scheduleAutosave();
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
      objects: doc.objects.map((o) => o.id == updated.id ? updated : o).toList(),
    );
    _scheduleAutosave();
    notifyListeners();
  }

  void previewObjects(List<VectorObject> updatedList) {
    final byId = {for (final o in updatedList) o.id: o};
    _batchSnapshot ??= doc;
    doc = doc.copyWith(
      objects: doc.objects.map((o) => byId[o.id] ?? o).toList(),
    );
    _scheduleAutosave();
    notifyListeners();
  }

  void finishHistoryBatch() {
    if (_batchSnapshot == null) return;
    historyPast = [...historyPast, _batchSnapshot!];
    if (historyPast.length > maxHistory) {
      historyPast = historyPast.sublist(historyPast.length - maxHistory);
    }
    historyFuture = [];
    _batchSnapshot = null;
    notifyListeners();
  }

  void cancelHistoryBatch() {
    if (_batchSnapshot == null) return;
    doc = _batchSnapshot!;
    _batchSnapshot = null;
    _scheduleAutosave();
    notifyListeners();
  }

  void commitObjectChange(VectorObject updated, {bool recordHistory = true}) {
    _setDoc(
      doc.copyWith(
        objects: doc.objects.map((o) => o.id == updated.id ? updated : o).toList(),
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
    historyPast = [];
    historyFuture = [];
    _batchSnapshot = null;
    activeLayerId = normalized.layers.isNotEmpty ? normalized.layers.last.id : '';
    selectedObjectIds = [];
    selectedNodeId = null;
    multiSelectMode = false;
    editingTextId = null;
    penDraft = null;
    contextMenu = null;
    activeTool = ToolId.select;
    hasActiveCanvas = true;
    showWelcome = false;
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

  Future<void> createCustomProject({
    required String name,
    required double width,
    required double height,
    required String backgroundColor,
    required bool transparentBackground,
    LengthUnit unit = LengthUnit.px,
    double dpi = 300,
  }) {
    final base = createBlankDocument(width, height);
    final fresh = base.copyWith(
      name: name.trim().isEmpty ? 'Untitled Artwork' : name.trim(),
      artboard: base.artboard.copyWith(
        backgroundColor: backgroundColor,
        transparentBackground: transparentBackground,
        unit: unit,
        dpi: sanitizeDpi(dpi),
      ),
    );
    return openDocument(fresh);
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
      final id = imported.id.isNotEmpty && !projects.any((p) => p.id == imported.id)
          ? imported.id
          : uid('doc');
      await openDocument(imported.copyWith(id: id));
    } catch (e) {
      showToast('Could not read project JSON file');
    }
  }

  Future<void> importImages() async {
    final assets = await _files.pickImages();
    if (assets.isEmpty) {
      showToast('Please select a valid image file');
      return;
    }
    final added = <VectorObject>[];
    for (var i = 0; i < assets.length; i++) {
      added.add(_createImageObject(assets[i], index: i));
    }
    _setDoc(doc.copyWith(objects: [...doc.objects, ...added]));
    selectedObjectIds = added.map((o) => o.id).toList();
    showToast('Inserted ${added.length} image${added.length == 1 ? '' : 's'}');
  }

  ImageObject _createImageObject(LoadedImageAsset asset, {int index = 0}) {
    final maxW = (doc.artboard.width * 0.56).clamp(120, double.infinity).toDouble();
    final maxH = (doc.artboard.height * 0.56).clamp(120, double.infinity).toDouble();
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
    final cx = doc.artboard.width / 2 + index * 24;
    final cy = doc.artboard.height / 2 + index * 24;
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

  Future<void> exportJson() async {
    try {
      await _files.exportDocumentAsJson(doc);
    } catch (_) {
      showToast('Could not export project');
    }
  }

  Future<void> exportSvg({double? dpi}) async {
    try {
      await _files.exportDocumentAsSvg(doc, exportDpi: dpi);
    } catch (_) {
      showToast('Could not export SVG');
    }
  }

  Future<void> exportPng({double? dpi}) async {
    try {
      await _files.exportDocumentAsPng(doc, exportDpi: dpi);
    } catch (_) {
      showToast('Could not export PNG');
    }
  }

  Future<void> exportJpg({double? dpi}) async {
    try {
      await _files.exportDocumentAsJpg(doc, exportDpi: dpi);
    } catch (_) {
      showToast('Could not export JPG');
    }
  }

  Future<void> exportPdf({double? dpi}) async {
    try {
      await _files.exportDocumentAsPdf(doc, exportDpi: dpi);
    } catch (_) {
      showToast('Could not export PDF');
    }
  }

  Future<void> exportArtwork(ExportFormat format, {double? dpi}) async {
    switch (format) {
      case ExportFormat.json:
        await exportJson();
        break;
      case ExportFormat.svg:
        await exportSvg(dpi: dpi);
        break;
      case ExportFormat.png:
        await exportPng(dpi: dpi);
        break;
      case ExportFormat.jpg:
        await exportJpg(dpi: dpi);
        break;
      case ExportFormat.pdf:
        await exportPdf(dpi: dpi);
        break;
    }
  }

  // Viewport and tools ----------------------------------------------------------------

  void setViewport(ViewportState next) {
    viewport = next;
    notifyListeners();
  }

  void fitToScreen([VectorDocument? target]) {
    final targetDoc = target ?? doc;
    final rect = canvasSize;
    const pad = 48.0;
    final availW = (rect.width - pad * 2).clamp(200, double.infinity);
    final availH = (rect.height - pad * 2).clamp(200, double.infinity);
    final zoom = ((availW / targetDoc.artboard.width)
            .clamp(0.0, availH / targetDoc.artboard.height)
            .toDouble())
        .clamp(0.2, 1.5)
        .toDouble();
    final panX = (rect.width - targetDoc.artboard.width * zoom) / 2;
    final panY = (rect.height - targetDoc.artboard.height * zoom) / 2;
    viewport = ViewportState(panX: panX, panY: panY, zoom: zoom);
    notifyListeners();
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
    final nextZoom = (viewport.zoom * factor).clamp(0.15, 6.0);
    final ratio = nextZoom / viewport.zoom;
    setViewport(
      ViewportState(
        zoom: nextZoom,
        panX: cx - (cx - viewport.panX) * ratio,
        panY: cy - (cy - viewport.panY) * ratio,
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

  void openContextMenu(Offset screenPosition, Point worldPoint, VectorObject? hitObject) {
    if (_batchSnapshot != null) {
      doc = _batchSnapshot!;
      _batchSnapshot = null;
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
    showToast(multiSelectMode
        ? 'Tap objects to add/remove from selection'
        : 'Multi-select off');
  }

  void setActiveLayer(String layerId) {
    activeLayerId = layerId;
    notifyListeners();
  }

  void setShowGrid(bool value) {
    showGrid = value;
    notifyListeners();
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

  void setStylusOnlyDraw(bool value) {
    stylusOnlyDraw = value;
    notifyListeners();
  }

  void setPencilSmoothing(double value) {
    pencilSmoothing = value;
    notifyListeners();
  }

  void setPolygonSides(int value) {
    polygonSides = value.clamp(3, 12);
    notifyListeners();
  }

  void setStarInnerRatio(double value) {
    starInnerRatio = value.clamp(0.15, 0.9);
    notifyListeners();
  }

  void setDefaultTextMode(TextMode mode) {
    defaultTextMode = mode;
    notifyListeners();
  }

  void sampleStyle(ObjectStyle style) {
    activeStyle = style;
    showToast('Sampled style');
  }

  void applyFillToObject(String objectId) {
    final target = doc.objects.where((o) => o.id == objectId).firstOrNull;
    if (target == null || target.locked || target is GroupObject || target is ImageObject) {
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
    bool? strokeEnabled,
    String? strokeColor,
    double? strokeWidth,
    double? strokeOpacity,
    StrokeCapType? strokeCap,
    StrokeJoinType? strokeJoin,
    StrokeDashType? strokeDash,
    double? opacity,
    BlendModeType? blendMode,
  }) {
    final patch = activeStyle.copyWith(
      fillEnabled: fillEnabled,
      fillType: fillType,
      fillColor: fillColor,
      fillOpacity: fillOpacity,
      fillGradient: fillGradient == null ? null : cloneGradient(fillGradient),
      clearGradient: clearGradient,
      strokeEnabled: strokeEnabled,
      strokeColor: strokeColor,
      strokeWidth: strokeWidth,
      strokeOpacity: strokeOpacity,
      strokeCap: strokeCap,
      strokeJoin: strokeJoin,
      strokeDash: strokeDash,
      opacity: opacity,
      blendMode: blendMode,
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
        fillGradient:
            fillGradient == null ? null : cloneGradient(fillGradient),
        clearGradient: clearGradient,
        strokeEnabled: strokeEnabled,
        strokeColor: strokeColor,
        strokeWidth: strokeWidth,
        strokeOpacity: strokeOpacity,
        strokeCap: strokeCap,
        strokeJoin: strokeJoin,
        strokeDash: strokeDash,
        opacity: opacity,
        blendMode: blendMode,
      );
    }

    final nextObjects = doc.objects.map((o) {
      if (idSet.contains(o.id)) {
        return o.copyBase(style: applyStyle(o.style, isGroup: o is GroupObject));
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
          strokeEnabled: strokeEnabled ?? o.style.strokeEnabled,
          strokeColor: strokeColor ?? o.style.strokeColor,
          strokeWidth: strokeWidth ?? o.style.strokeWidth,
          strokeOpacity: strokeOpacity ?? o.style.strokeOpacity,
          strokeCap: strokeCap ?? o.style.strokeCap,
          strokeJoin: strokeJoin ?? o.style.strokeJoin,
          strokeDash: strokeDash ?? o.style.strokeDash,
          opacity: o.style.opacity,
          blendMode: o.style.blendMode,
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
            .map((o) =>
                (o.groupParentId != null && !ids.contains(o.groupParentId)) ||
                        (o.clipParentId != null && !ids.contains(o.clipParentId))
                    ? o.copyBase(clearGroupParent: true, clearClipParent: true)
                    : o)
            .toList();
      }
    }
    return current;
  }

  void deleteSelected() {
    if (selectedObjectIds.isEmpty) return;
    final removedIds = _collectWithDescendants(selectedObjectIds).map((o) => o.id).toSet();
    final remaining = doc.objects.where((o) => !removedIds.contains(o.id)).map((o) {
      var next = o;
      if (next.clipParentId != null && removedIds.contains(next.clipParentId)) {
        next = next.copyBase(clearClipParent: true);
      }
      if (next.groupParentId != null && removedIds.contains(next.groupParentId)) {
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
        .map((o) => VectorObject.fromJson(Map<String, dynamic>.from(o.toJson())))
        .toList();
    showToast('Copied ${selectedObjects.length} item${selectedObjects.length == 1 ? '' : 's'}');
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
        clearClipParent: o.clipParentId == null || !idMap.containsKey(o.clipParentId),
        clearGroupParent: o.groupParentId == null || !idMap.containsKey(o.groupParentId),
      );
    }).toList();
    final roots = pasted
        .where((o) => o.groupParentId == null && o.clipParentId == null)
        .toList();
    final nextSelected = (roots.isNotEmpty ? roots : pasted).map((o) => o.id).toList();
    _setDoc(doc.copyWith(objects: [...doc.objects, ...pasted]));
    selectedObjectIds = nextSelected;
    selectedNodeId = null;
    showToast('Pasted ${nextSelected.length} item${nextSelected.length == 1 ? '' : 's'}');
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
      final mappedGroup = o.groupParentId == null ? null : idMap[o.groupParentId];
      return cloned.copyBase(
        id: idMap[o.id],
        name: selectedObjectIds.contains(o.id) ? '${o.name} Copy' : o.name,
        clipParentId: mappedClip ??
            (o.clipParentId != null && !sourceIds.contains(o.clipParentId)
                ? o.clipParentId
                : null),
        groupParentId: mappedGroup ??
            (o.groupParentId != null && !sourceIds.contains(o.groupParentId)
                ? o.groupParentId
                : null),
        clearClipParent: mappedClip == null &&
            (o.clipParentId == null || sourceIds.contains(o.clipParentId)),
        clearGroupParent: mappedGroup == null &&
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
        final selected = indices.where((i) => ids.contains(objects[i].id)).map((i) => objects[i]).toList();
        if (selected.isEmpty || selected.length == indices.length) continue;
        final unselected = indices.where((i) => !ids.contains(objects[i].id)).map((i) => objects[i]).toList();
        final reordered =
            direction == 'front' ? [...unselected, ...selected] : [...selected, ...unselected];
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
    final ids = _collectWithDescendants(selectedObjectIds).map((o) => o.id).toSet();
    _setDoc(doc.copyWith(
      objects: doc.objects
          .map((o) => ids.contains(o.id) ? o.copyBase(locked: !allLocked) : o)
          .toList(),
    ));
    showToast(allLocked ? 'Unlocked' : 'Locked');
  }

  void flipSelected(bool horizontal) {
    if (selectedObjects.isEmpty) return;
    final bounds = _combinedBounds(selectedObjects);
    final center = bounds.center;
    final ids = _collectWithDescendants(selectedObjectIds).map((o) => o.id).toSet();
    var updatedList = doc.objects
        .where((o) => ids.contains(o.id) && o is! GroupObject)
        .map((o) => flipObject(o, horizontal: horizontal, centerOverride: center))
        .toList();
    final byId = {for (final o in updatedList) o.id: o};
    _setDoc(doc.copyWith(
      objects: doc.objects.map((o) => byId[o.id] ?? o).toList(),
    ));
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
        curr = doc.objects.where((x) => x.id == curr).firstOrNull?.groupParentId;
      }
      return true;
    }).toList();
    final layerId = roots.first.layerId;
    final firstGroupParent = roots.first.groupParentId;
    final commonGroupParentId = firstGroupParent != null &&
            roots.every((r) => r.groupParentId == firstGroupParent) &&
            doc.objects.any((o) =>
                o.id == firstGroupParent && o is GroupObject && o.layerId == layerId)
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
        block.add(rootIds.contains(o.id)
            ? o.copyBase(groupParentId: newGroup.id)
            : o);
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
        nextObjects.add(parent.groupParentId == null
            ? o.copyBase(clearGroupParent: true)
            : o.copyBase(groupParentId: parent.groupParentId));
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
    final insertAnchorId =
        op == BooleanOpType.subtract ? ordered.first.id : ordered.last.id;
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
    }
  }

  // Pen -------------------------------------------------------------------------------

  void setPenDraft(PenDraft? draft) {
    penDraft = draft;
    notifyListeners();
  }

  void updatePenHover(Point? hover, bool closingHover) {
    if (penDraft == null) return;
    penDraft = penDraft!.copyWith(hoverPoint: hover, closingHover: closingHover);
    notifyListeners();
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
    notifyListeners();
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
    _setDoc(doc.copyWith(
      layers: doc.layers.map((l) => l.id == layerId ? update(l) : l).toList(),
    ));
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
    final newLayer = source.copyWith(id: newLayerId, name: '${source.name} Copy');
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
    final staying = doc.objects.where((o) => !movingIds.contains(o.id)).toList();
    final moved = doc.objects.where((o) => movingIds.contains(o.id)).map((o) {
      return o.copyBase(
        layerId: targetLayerId,
        clearClipParent: o.id == objId,
        clearGroupParent: o.id == objId,
      );
    }).toList();
    _setDoc(doc.copyWith(
      objects: _pruneEmptyGroups([...staying, ...moved]),
    ));
    activeLayerId = targetLayerId;
    selectedObjectIds = [objId];
    selectedNodeId = null;
    showToast('Moved to ${target.name}');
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
    _setDoc(doc.copyWith(
      objects: doc.objects
          .map((o) => o.id == childId ? o.copyBase(clipParentId: targetParentId) : o)
          .toList(),
    ));
    selectedObjectIds = [childId];
    selectedNodeId = null;
    showToast('Clipped inside ${target.name}');
  }

  void releaseSelectedClips() {
    final selectedIds = selectedObjectIds.toSet();
    bool shouldRelease(VectorObject o) {
      if (o.clipParentId == null) return false;
      return selectedIds.contains(o.id) ||
          selectedIds.contains(o.clipParentId);
    }

    if (!doc.objects.any(shouldRelease)) return;
    _setDoc(doc.copyWith(
      objects: doc.objects
          .map((o) => shouldRelease(o) ? o.copyBase(clearClipParent: true) : o)
          .toList(),
    ));
    showToast('Released from clipping mask');
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _autosaveTimer?.cancel();
    super.dispose();
  }
}
