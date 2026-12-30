import 'dart:async';
import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'app_palette.dart';

import '../core/boolean_ops.dart';
import '../core/brush_engine.dart';
import '../pro_bridge/pro_api.dart';
import '../core/font_manager.dart';
import '../core/group_mask.dart';
import '../core/renderer.dart' show resolvedGradient, parseColor;
import '../core/text_layout.dart';
import '../core/units.dart';
import '../models/vector.dart';
import '../state/studio_controller.dart';
import 'boolean_icon.dart';
import 'font_catalog_dialog.dart';
import 'image_fill_controls.dart';
import 'glass_surface.dart';
import 'palette_panel.dart';
import 'phone_sheet.dart';
import 'rename_dialog.dart';
import 'slider_batch_scope.dart';
import 'spiral_icon.dart';
import 'missing_fonts_dialog.dart';
import 'text_edit_dialog.dart';
import 'touch_pulse.dart';
import 'trace_image_dialog.dart';
import 'transform_panel.dart';

Color get _panel => ArsiranPalette.adapt(Color(0xFF191C23));
Color get _accent => ArsiranPalette.adapt(Color(0xFF4F7DF3));
Color get _accentSoft => ArsiranPalette.adapt(Color(0xFF7DA2FF));
Color get _muted => ArsiranPalette.adapt(Color(0xFF94A3B8));
Color get _slate300 => ArsiranPalette.adapt(Color(0xFFCBD5E1));
Color get _slate400 => ArsiranPalette.adapt(Color(0xFF94A3B8));
final _swatches = [
  '#0F172A',
  '#FFFFFF',
  '#EF4444',
  '#F97316',
  '#F59E0B',
  '#10B981',
  '#06B6D4',
  '#3B82F6',
  '#6366F1',
  '#EC4899',
];

final _blendModes = [
  (BlendModeType.normal, 'Normal'),
  (BlendModeType.multiply, 'Multiply'),
  (BlendModeType.screen, 'Screen'),
  (BlendModeType.overlay, 'Overlay'),
];

final _gradientPresets = <({
  String name,
  double angle,
  List<(double, String)> stops,
})>[
  (name: 'Cobalt Dusk', angle: 135, stops: [(0.0, '#4F7DF3'), (1.0, '#7C3AED')]),
  (
    name: 'Solar Amber',
    angle: 135,
    stops: [(0.0, '#FDE047'), (0.55, '#F97316'), (1.0, '#EF4444')]
  ),
  (name: 'Lagoon Mint', angle: 120, stops: [(0.0, '#10B981'), (1.0, '#06B6D4')]),
  (name: 'Rose Quartz', angle: 135, stops: [(0.0, '#EC4899'), (1.0, '#F59E0B')]),
  (name: 'Midnight Slate', angle: 180, stops: [(0.0, '#334155'), (1.0, '#0F172A')]),
  (
    name: 'Iridescent',
    angle: 90,
    stops: [(0.0, '#06B6D4'), (0.5, '#6366F1'), (1.0, '#EC4899')]
  ),
];

Future<String?> showColorPickerDialog(
  BuildContext context,
  String initial, {
  StudioController? controller,
}) {
  if (isPhonePortrait(context)) {
    return showPhoneSheet<String>(
      context: context,
      fitContent: true,
      heightFactor: 0.92,
      maxHeight: 680,
      builder: (_) => _ColorPickerDialog(
        initial: initial,
        sheet: true,
        controller: controller,
      ),
    );
  }
  return showDialog<String>(
    context: context,
    builder: (_) =>
        _ColorPickerDialog(initial: initial, controller: controller),
  );
}

String _hexFromColor(Color color) {
  final rgb = color.toARGB32() & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

class _ColorPickerDialog extends StatefulWidget {
  const _ColorPickerDialog({
    required this.initial,
    this.sheet = false,
    this.controller,
  });

  final String initial;

  /// Renders inside [PhoneSheetScaffold] instead of an [AlertDialog].
  final bool sheet;

  /// When provided, the dialog offers a picker grid of colors used by visible
  /// elements on the active document page.
  final StudioController? controller;

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  static final double _wheelSize = 236;
  late final TextEditingController _controller;
  late HSVColor _hsv;

  @override
  void initState() {
    super.initState();
    final initialColor = parseColor(widget.initial);
    _hsv = HSVColor.fromColor(initialColor);
    _controller = TextEditingController(text: _hexFromColor(initialColor));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setHsv(HSVColor next) {
    setState(() {
      _hsv = next;
      _controller.text = _hexFromColor(next.toColor());
    });
  }

  void _setColor(Color color) {
    setState(() {
      _hsv = HSVColor.fromColor(color);
      _controller.text = _hexFromColor(color);
    });
  }

  void _handleHexChanged(String value) {
    final cleaned = value.trim();
    if (!RegExp(r'^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$').hasMatch(cleaned)) {
      return;
    }
    final parsed = parseColor(cleaned);
    setState(() {
      _hsv = HSVColor.fromColor(parsed);
    });
  }

  void _updateFromWheel(Offset local) {
    final center = Offset(_wheelSize / 2, _wheelSize / 2);
    final radius = _wheelSize / 2 - 4;
    final dx = local.dx - center.dx;
    final dy = local.dy - center.dy;
    final distance = math.sqrt(dx * dx + dy * dy);
    final saturation = (distance / radius).clamp(0.0, 1.0).toDouble();
    var hue = math.atan2(dy, dx) * 180 / math.pi;
    if (hue < 0) hue += 360;
    _setHsv(HSVColor.fromAHSV(1, hue % 360, saturation, _hsv.value));
  }

  @override
  Widget build(BuildContext context) {
    final selectedColor = _hsv.toColor();
    final selectedHex = _hexFromColor(selectedColor);
    final elementColors =
        widget.controller?.elementColors ?? const <String>[];
    final fullBrightness = HSVColor.fromAHSV(
      1,
      _hsv.hue,
      _hsv.saturation,
      1,
    ).toColor();

    final form = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: SizedBox(
            width: _wheelSize,
            height: _wheelSize,
            child: Listener(
              key: ValueKey('color-wheel'),
              behavior: HitTestBehavior.opaque,
              onPointerDown: (e) => _updateFromWheel(e.localPosition),
              onPointerMove: (e) => _updateFromWheel(e.localPosition),
              child: CustomPaint(
                painter: _ColorWheelPainter(hsv: _hsv),
                size: Size.square(_wheelSize),
              ),
            ),
          ),
        ),
        SizedBox(height: 16),
        Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(painter: _CheckerPainter()),
                    ColoredBox(color: selectedColor),
                  ],
                ),
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _controller,
                onChanged: _handleHexChanged,
                style: TextStyle(
                  color: ArsiranPalette.white,
                  fontFamily: 'JetBrains Mono',
                  fontSize: 13,
                ),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: ArsiranPalette.adapt(Color(0x4D000000)),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: ArsiranPalette.adapt(Color(0x1FFFFFFF))),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: _accent),
                  ),
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 12),
        Row(
          children: [
            SizedBox(
              width: 78,
              child: Text(
                'Brightness',
                style: TextStyle(
                  fontSize: 12,
                  color: _slate400,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ),
            Expanded(
              child: SizedBox(
                height: widget.sheet ? 36 : 30,
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 4,
                    activeTrackColor: fullBrightness,
                    inactiveTrackColor: ArsiranPalette.adapt(Color(0x40000000)),
                    thumbColor: ArsiranPalette.white,
                    thumbShape: RoundSliderThumbShape(enabledThumbRadius: 7),
                    overlayShape: RoundSliderOverlayShape(overlayRadius: 14),
                  ),
                  child: Slider(
                    value: _hsv.value.clamp(0, 1),
                    min: 0,
                    max: 1,
                    onChanged: (v) => _setHsv(_hsv.withValue(v)),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 38,
              child: Text(
                '${(_hsv.value * 100).round()}%',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 11,
                  color: _slate300,
                  fontFamily: 'JetBrains Mono',
                ),
              ),
            ),
          ],
        ),
        if (widget.controller != null) ...[
          SizedBox(height: 10),
          Row(
            children: [
              Icon(LucideIcons.pipette, size: 14, color: _accentSoft),
              SizedBox(width: 6),
              Text(
                'Pick from elements',
                style: TextStyle(
                  fontSize: 11,
                  color: _slate400,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ],
          ),
          SizedBox(height: 6),
          if (elementColors.isEmpty)
            Text(
              'No element colors on this page yet.',
              style: TextStyle(
                fontSize: 11,
                color: _muted,
                fontFamily: 'Plus Jakarta Sans',
              ),
            )
          else
            _SwatchGrid(
              key: const ValueKey('color-picker-element-colors'),
              colors: elementColors,
              selected: selectedHex,
              itemHeight: widget.sheet ? 32 : 26,
              onTap: (hex) => _setColor(parseColor(hex)),
            ),
        ],
        SizedBox(height: 10),
        Text(
          'Presets',
          style: TextStyle(
            fontSize: 11,
            color: _slate400,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
        SizedBox(height: 6),
        _SwatchGrid(
          colors: _swatches,
          selected: selectedHex,
          itemHeight: widget.sheet ? 32 : 26,
          onTap: (hex) => _setColor(parseColor(hex)),
        ),
      ],
    );

    if (widget.sheet) {
      return PhoneSheetScaffold(
        key: const ValueKey('color-picker-sheet'),
        title: 'Color Picker',
        closeKey: const ValueKey('color-picker-close'),
        onClose: () => Navigator.of(context).pop(),
        fitContent: true,
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: form,
        ),
        footer: Row(
          children: [
            Expanded(
              child: SizedBox(height: 44, child: _cancelButton(context)),
            ),
            SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: SizedBox(height: 44, child: _applyButton(selectedHex)),
            ),
          ],
        ),
      );
    }

    return AlertDialog(
      backgroundColor: ArsiranPalette.dialogSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: ArsiranPalette.adapt(Color(0x1FFFFFFF))),
      ),
      title: Text(
        'Color Picker',
        style: TextStyle(
          color: ArsiranPalette.white,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          fontFamily: 'Plus Jakarta Sans',
        ),
      ),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(child: form),
      ),
      actions: [
        _cancelButton(context),
        _applyButton(selectedHex),
      ],
    );
  }

  Widget _cancelButton(BuildContext context) {
    return TextButton(
      onPressed: () => Navigator.of(context).pop(),
      style: TextButton.styleFrom(
        foregroundColor: _muted,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      child: Text('Cancel'),
    );
  }

  Widget _applyButton(String selectedHex) {
    return FilledButton(
      onPressed: () => Navigator.of(context).pop(selectedHex),
      style: FilledButton.styleFrom(
        backgroundColor: _accent,
        foregroundColor: ArsiranPalette.onAccent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      child: Text('Apply'),
    );
  }
}

class _ColorWheelPainter extends CustomPainter {
  _ColorWheelPainter({required this.hsv});

  final HSVColor hsv;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 4;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final circle = Path()..addOval(rect);

    canvas.save();
    canvas.clipPath(circle);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = SweepGradient(
          colors: [
            ArsiranPalette.adapt(Color(0xFFFF0000)),
            ArsiranPalette.adapt(Color(0xFFFFFF00)),
            ArsiranPalette.adapt(Color(0xFF00FF00)),
            ArsiranPalette.adapt(Color(0xFF00FFFF)),
            ArsiranPalette.adapt(Color(0xFF0000FF)),
            ArsiranPalette.adapt(Color(0xFFFF00FF)),
            ArsiranPalette.adapt(Color(0xFFFF0000)),
          ],
          stops: [0.0, 1 / 6, 2 / 6, 3 / 6, 4 / 6, 5 / 6, 1.0],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.white, Colors.white.withValues(alpha: 0)],
          stops: [0.0, 1.0],
        ).createShader(rect),
    );
    if (hsv.value < 1) {
      canvas.drawRect(
        rect,
        Paint()..color = Colors.black.withValues(alpha: 1 - hsv.value),
      );
    }
    canvas.restore();

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = ArsiranPalette.adapt(Color(0x33FFFFFF)),
    );

    final angle = hsv.hue * math.pi / 180;
    final marker = Offset(
      center.dx + math.cos(angle) * radius * hsv.saturation,
      center.dy + math.sin(angle) * radius * hsv.saturation,
    );
    canvas.drawCircle(marker, 10.5, Paint()..color = ArsiranPalette.adapt(Color(0x66000000)));
    canvas.drawCircle(
      marker,
      9,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.white,
    );
    canvas.drawCircle(
      marker,
      9,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = ArsiranPalette.adapt(Color(0x99000000)),
    );
  }

  @override
  bool shouldRepaint(covariant _ColorWheelPainter oldDelegate) =>
      oldDelegate.hsv != hsv;
}
class InspectorPanel extends StatefulWidget {
  const InspectorPanel({
    super.key,
    required this.controller,
    required this.tab,
    this.popup = false,
  });

  final StudioController controller;
  final String tab;

  /// When true the content is rendered without its docked glass surface so a
  /// floating popup card can provide its own rounded background.
  final bool popup;

  @override
  State<InspectorPanel> createState() => _InspectorPanelState();
}

class _LayerDragPayload {
  _LayerDragPayload({required this.objectId, required this.layerId});

  final String objectId;
  final String layerId;
}

class _InspectorPanelState extends State<InspectorPanel> {
  String? _selectedStopId;
  ProBrushCategory? _brushCategory;
  final Set<String> _collapsedLayers = {};
  final Set<String> _collapsedContainers = {};
  final GlobalKey _panelStackKey = GlobalKey();
  final Map<String, GlobalKey> _layerRowKeys = {};
  static const Offset _layerDragAnchor = Offset(12, 16);
  String? _layerDropTargetId;
  bool _layerDropAbove = false;
  bool _layerDropIsMask = false;
  Timer? _layerPulseTimer;
  int? _layerPulsePointer;
  Offset? _layerPulseStartGlobal;
  Offset? _layerPulseLocal;

  StudioController get c => widget.controller;

  @override
  void dispose() {
    _layerPulseTimer?.cancel();
    super.dispose();
  }

  Offset _panelLocalFor(Offset global) {
    final box =
        _panelStackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return global;
    return box.globalToLocal(global);
  }

  void _clearLayerPulse() {
    _layerPulseTimer?.cancel();
    _layerPulseTimer = null;
    _layerPulsePointer = null;
    _layerPulseStartGlobal = null;
    if (_layerPulseLocal != null) {
      _layerPulseLocal = null;
      if (mounted) setState(() {});
    }
  }

  GlobalKey _layerRowKey(String objectId) => _layerRowKeys.putIfAbsent(
    objectId,
    () => GlobalKey(debugLabel: 'layer-row-$objectId'),
  );

  ({bool mask, bool above}) _layerDropZoneFor(
    String rowObjectId,
    Offset feedbackOffset,
  ) {
    final pointerGlobal = feedbackOffset + _layerDragAnchor;
    final box =
        _layerRowKeys[rowObjectId]?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || box.size.height <= 0) {
      return (mask: true, above: false);
    }
    final local = box.globalToLocal(pointerGlobal);
    final ratio = (local.dy / box.size.height).clamp(0.0, 1.0);
    if (ratio <= 0.28) return (mask: false, above: true);
    if (ratio >= 0.72) return (mask: false, above: false);
    return (mask: true, above: false);
  }

  ({bool mask, bool above, bool reorder}) _layerRowDropPlan(
    _LayerDragPayload payload,
    VectorObject target,
    List<VectorObject> layerObjs,
    Offset feedbackOffset,
  ) {
    final source = layerObjs
        .where((o) => o.id == payload.objectId)
        .firstOrNull;
    final sameParent =
        source != null &&
        getHierarchyParent(layerObjs, source)?.id ==
            getHierarchyParent(layerObjs, target)?.id;
    final zone = _layerDropZoneFor(target.id, feedbackOffset);
    final canClip =
        canActAsClipMask(target) &&
        !wouldCreateClipCycle(c.doc.objects, payload.objectId, target.id);
    if (sameParent) {
      if (!zone.mask) {
        return (mask: false, above: zone.above, reorder: true);
      }
      if (canClip) return (mask: true, above: false, reorder: false);
      return (mask: false, above: false, reorder: true);
    }
    if (canClip) return (mask: true, above: false, reorder: false);
    return (mask: false, above: false, reorder: false);
  }

  void _updateLayerDropHint(
    String rowObjectId, {
    required bool mask,
    required bool above,
  }) {
    if (_layerDropTargetId == rowObjectId &&
        _layerDropIsMask == mask &&
        _layerDropAbove == above) {
      return;
    }
    setState(() {
      _layerDropTargetId = rowObjectId;
      _layerDropIsMask = mask;
      _layerDropAbove = above;
    });
  }

  void _clearLayerDropHint(String rowObjectId) {
    if (_layerDropTargetId != rowObjectId) return;
    if (!mounted) return;
    setState(() {
      _layerDropTargetId = null;
      _layerDropIsMask = false;
      _layerDropAbove = false;
    });
  }

  void _onLayerRowPointerDown(PointerDownEvent e) {
    if (_layerPulsePointer != null) return;
    _layerPulsePointer = e.pointer;
    _layerPulseStartGlobal = e.position;
    _layerPulseTimer?.cancel();
    final pointer = e.pointer;
    _layerPulseTimer = Timer(Duration(milliseconds: 140), () {
      _layerPulseTimer = null;
      if (!mounted || _layerPulsePointer != pointer) return;
      setState(() => _layerPulseLocal = _panelLocalFor(e.position));
    });
  }

  void _onLayerRowPointerMove(PointerMoveEvent e) {
    if (_layerPulsePointer != e.pointer) return;
    final start = _layerPulseStartGlobal;
    if (start != null && (e.position - start).distance > 8) {
      _clearLayerPulse();
    }
  }

  void _onLayerRowPointerUp(PointerUpEvent e) {
    if (_layerPulsePointer == e.pointer) _clearLayerPulse();
  }

  void _onLayerRowPointerCancel(PointerCancelEvent e) {
    if (_layerPulsePointer == e.pointer) _clearLayerPulse();
  }

  Widget _buildLayerDragFeedback(VectorObject obj) {
    return Material(
      color: Colors.transparent,
      child: Container(
        constraints: BoxConstraints(maxWidth: 210),
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: ArsiranPalette.adapt(Color(0xF2191C23)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: ArsiranPalette.adapt(Color(0x804F7DF3))),
          boxShadow: [
            BoxShadow(
              color: ArsiranPalette.adapt(Color(0x99000000)),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _objectPreview(obj),
            SizedBox(width: 8),
            Flexible(
              child: Text(
                obj.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _slate300,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _renameObject(VectorObject obj) async {
    final nextName = await showRenameDialog(
      context,
      title: obj is GroupObject ? 'Rename Group' : 'Rename Component',
      initialValue: obj.name,
    );
    if (!mounted || nextName == null || nextName == obj.name) return;
    final current = c.doc.objects.where((o) => o.id == obj.id).firstOrNull;
    if (current == null) return;
    c.commitObjectChange(current.copyBase(name: nextName));
  }

  Future<void> _renameLayer(Layer layer) async {
    final nextName = await showRenameDialog(
      context,
      title: 'Rename Layer',
      initialValue: layer.name,
    );
    if (!mounted || nextName == null || nextName == layer.name) return;
    c.updateLayer(layer.id, (l) => l.copyWith(name: nextName));
  }

  ObjectStyle _displayStyle() {
    final single = c.selectedObject;
    if (single != null) return single.style;
    if (c.selectedObjects.isNotEmpty) return c.selectedObjects.last.style;
    return c.activeStyle;
  }

  String _lengthText(double pixels) {
    final artboard = c.doc.artboard;
    return formatLengthInUnit(
      pixels,
      artboard.unit,
      dpi: artboard.dpi,
    );
  }

  String _angleText(double degrees) {
    return formatAngleInUnit(degrees, c.doc.artboard.rotationUnit);
  }

  double? _parseLengthInput(String raw) {
    final artboard = c.doc.artboard;
    return parseLengthInput(
      raw,
      defaultUnit: artboard.unit,
      dpi: artboard.dpi,
    );
  }

  double? _parseAngleInput(String raw) {
    return parseAngleInput(
      raw,
      defaultUnit: c.doc.artboard.rotationUnit,
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = switch (widget.tab) {
      'layers' => _buildLayersTab(),
      'palette' => PaletteManagerPanel(controller: c),
      _ => _buildStyleTab(),
    };
    return Stack(
      key: _panelStackKey,
      children: [
        if (widget.popup)
          Positioned.fill(child: content)
        else
          GlassSurface(
            color: _panel,
            borderRadius: BorderRadius.zero,
            border: Border(
              left: BorderSide(
                color: ArsiranPalette.adapt(
                  ArsiranPalette.isLiquid
                      ? Color(0x24FFFFFF)
                      : Color(0x1AFFFFFF),
                ),
              ),
            ),
            blurSigma: 24,
            child: content,
          ),
        if (_layerPulseLocal != null)
          Positioned(
            left: _layerPulseLocal!.dx - kTouchPulseDiameter / 2,
            top: _layerPulseLocal!.dy - kTouchPulseDiameter / 2,
            child: TouchPulseIndicator(),
          ),
      ],
    );
  }

  // Style tab ------------------------------------------------------------------------

  Widget _buildStyleTab() {
    final selected = c.selectedObjects;
    final single = c.selectedObject;
    final style = _displayStyle();
    final fillType = style.fillType;
    final grad = resolvedGradient(style);
    final sortedStops = [...grad.stops]..sort((a, b) => a.offset.compareTo(b.offset));
    final activeStop = sortedStops.where((s) => s.id == _selectedStopId).firstOrNull ??
        sortedStops.firstOrNull;

    void updateGradient(GradientConfig Function(GradientConfig) updater) {
      final next = updater(
        GradientConfig(
          angle: grad.angle,
          cx: grad.cx,
          cy: grad.cy,
          r: grad.r,
          stops: grad.stops
              .map((s) => GradientStop(
                    id: s.id,
                    offset: s.offset,
                    color: s.color,
                    opacity: s.opacity,
                  ))
              .toList(),
        ),
      );
      c.updateActiveStyle(
        fillType: fillType == FillType.solid ? FillType.linear : fillType,
        fillGradient: next,
        fillColor: next.stops.isNotEmpty ? next.stops.first.color : style.fillColor,
      );
    }

    return ListView(
      key: ValueKey('inspector-style-list'),
      padding: EdgeInsets.all(16),
      children: [
        // Context header
        _DividedSection(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selected.length > 1
                          ? 'Multi Selection'
                          : single != null
                              ? 'Selected Object'
                              : 'Default Drawing Style',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: _slate400,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                    SizedBox(height: 2),
                    if (single != null)
                      InkWell(
                        onTap: () => _renameObject(single),
                        borderRadius: BorderRadius.circular(6),
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 1),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  single.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: ArsiranPalette.white,
                                    fontFamily: 'Plus Jakarta Sans',
                                  ),
                                ),
                              ),
                              SizedBox(width: 5),
                              Icon(
                                LucideIcons.pencil,
                                size: 11,
                                color: _slate400,
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      Text(
                        selected.length > 1
                            ? '${selected.length} Objects'
                            : 'New Paths & Shapes',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: ArsiranPalette.white,
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                  ],
                ),
              ),
              if (single is TextObject)
                _TintedAction(
                  icon: LucideIcons.type,
                  label: 'Edit Text',
                  onTap: () => editTextObjectDialog(context, c, single),
                ),
              if (single is ButtonObject)
                _TintedAction(
                  icon: LucideIcons.type,
                  label: 'Edit Button Label',
                  onTap: () => editButtonLabelDialog(context, c, single),
                ),
              if (single is ImageObject)
                _TintedAction(
                  icon: LucideIcons.image,
                  label: 'Replace',
                  onTap: () => c.importImages(
                    fontResolver: (missing) async =>
                        resolveMissingFontsWithDialog(context, missing),
                  ),
                ),
              if (single is GroupObject)
                _VioletAction(
                  icon: LucideIcons.ungroup,
                  label: 'Ungroup',
                  onTap: c.ungroupSelected,
                ),
              if (single != null &&
                  single is! PathObject &&
                  single is! TextObject &&
                  single is! ButtonObject &&
                  single is! ImageObject &&
                  single is! GroupObject)
                _TintedAction(
                  icon: LucideIcons.spline,
                  label: 'To Curve',
                  onTap: c.convertSelectedToCurve,
                ),
            ],
          ),
        ),

        if (selected.length >= 2) _buildGroupBooleanSection(selected),
        if (c.activeTool == ToolId.text && single is! TextObject)
          _buildTextToolDefaults(),
        if (c.activeTool == ToolId.pencil) _buildPencilOptions(),
        if (c.activeTool == ToolId.brush) _buildBrushOptions(),
        if ((c.activeTool == ToolId.polygon || c.activeTool == ToolId.star) &&
            single == null)
          _buildPolygonToolDefaults(),
        if (c.activeTool == ToolId.spiral && single == null)
          _buildSpiralToolDefaults(),
        if (single is ImageObject) _buildImageProperties(single),
        if (single is RectObject) _buildRectProperties(single),
        if (single is PolygonObject) _buildPolygonProperties(single),
        if (single is PathObject) _buildPathProperties(single),
        if (single is TextObject) _buildTextProperties(single),
        if (single is ButtonObject) _buildButtonProperties(single),
        if (single is ConnectorObject) _buildConnectorProperties(single),
        if (single != null &&
            single is! GroupObject &&
            (c.activeTool == ToolId.perspective ||
                single.style.perspectiveCorners != null))
          _buildPerspectiveProperties(single),

        // Master opacity & blend mode
        _DividedSection(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ValueSlider(
                label: 'Master Opacity',
                value: style.opacity.clamp(0, 1),
                min: 0,
                max: 1,
                display: '${(style.opacity * 100).round()}%',
                emphasized: true,
                onChanged: (v) => c.updateActiveStyle(opacity: v),
              ),
              SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Blend Mode',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _slate300,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 152,
                    child: _SegmentedGrid(
                      columns: 2,
                      selectedLabelStyle: true,
                      items: [
                        for (final (mode, label) in _blendModes)
                          (
                            label,
                            style.blendMode == mode,
                            () => c.updateActiveStyle(blendMode: mode),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Fill
        if (single is! ImageObject)
          _DividedSection(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Fill',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _slate300,
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    ),
                    _EnabledButton(
                      key: ValueKey('fill-enabled'),
                      enabled: style.fillEnabled,
                      onTap: () => c.updateActiveStyle(
                        fillEnabled: !style.fillEnabled,
                      ),
                    ),
                  ],
                ),
                if (style.fillEnabled) ...[
                  SizedBox(height: 12),
                  _SegmentedGrid(
                    columns: 3,
                    selectedLabelStyle: true,
                    items: [
                      (
                        'Solid',
                        fillType == FillType.solid,
                        () => c.updateActiveStyle(fillType: FillType.solid),
                      ),
                      (
                        'Linear',
                        fillType == FillType.linear,
                        () => c.updateActiveStyle(
                          fillType: FillType.linear,
                          fillGradient: grad,
                          clearFillImage: true,
                        ),
                      ),
                      (
                        'Radial',
                        fillType == FillType.radial,
                        () => c.updateActiveStyle(
                          fillType: FillType.radial,
                          fillGradient: grad,
                          clearFillImage: true,
                        ),
                      ),
                      (
                        'Reflect',
                        fillType == FillType.reflect,
                        () => c.updateActiveStyle(
                          fillType: FillType.reflect,
                          fillGradient: grad,
                          clearFillImage: true,
                        ),
                      ),
                      (
                        'Image',
                        fillType == FillType.image,
                        () => c.updateActiveStyle(
                          fillType: FillType.image,
                          fillEnabled: true,
                          clearGradient: true,
                        ),
                      ),
                      if (vectorPatternPresets.isNotEmpty)
                        (
                          'Pattern',
                          fillType == FillType.pattern,
                          () {
                            c.selectPatternFill(c.activeStyle.fillPatternId);
                          },
                        ),
                    ],
                    trailingIconFor: (label) => label == 'Pattern'
                        ? LucideIcons.crown
                        : null,
                    lockedFor: (label) =>
                        label == 'Pattern' && !c.brushBundleUnlocked,
                  ),
                  SizedBox(height: 12),
                  if (fillType == FillType.solid)
                    Row(
                      children: [
                        _ColorPreviewSquare(
                          controller: c,
                          color: style.fillColor,
                          opacity: style.fillOpacity,
                          onChanged: (hex) =>
                              c.updateActiveStyle(fillColor: hex),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: _SwatchGrid(
                            colors: _swatches,
                            selected: style.fillColor.toUpperCase(),
                            itemHeight: 28,
                            onTap: (hex) => c.updateActiveStyle(fillColor: hex),
                          ),
                        ),
                      ],
                    )
                  else if (fillType == FillType.pattern) ...[
                    PatternFillControls(
                      key: ValueKey('inspector-pattern-fill-controls'),
                      controller: c,
                    ),
                    SizedBox(height: 10),
                    Row(
                      children: [
                        _ColorPreviewSquare(
                          controller: c,
                          color: style.fillColor,
                          opacity: style.fillOpacity,
                          onChanged: (hex) =>
                              c.updateActiveStyle(fillColor: hex),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: _SwatchGrid(
                            colors: _swatches,
                            selected: style.fillColor.toUpperCase(),
                            itemHeight: 28,
                            onTap: (hex) => c.updateActiveStyle(fillColor: hex),
                          ),
                        ),
                      ],
                    ),
                  ] else if (fillType == FillType.image)
                    ImageFillControls(
                      key: ValueKey('inspector-image-fill-controls'),
                      controller: c,
                      showUseSelected: true,
                    )
                  else ...[
                    _GradientStrip(
                      stops: sortedStops,
                      activeStopId: activeStop?.id,
                      onSelectStop: (id) => setState(() => _selectedStopId = id),
                      onStopDragStart: (id) {
                        if (_selectedStopId != id) {
                          setState(() => _selectedStopId = id);
                        }
                        c.beginHistoryBatch();
                      },
                      onStopDragUpdate: (id, offset) {
                        updateGradient((g) => g.copyWith(
                              stops: g.stops
                                  .map((s) => s.id == id
                                      ? s.copyWith(offset: offset)
                                      : s)
                                  .toList(),
                            ));
                      },
                      onStopDragEnd: (id, offset) {
                        updateGradient((g) => g.copyWith(
                              stops: g.stops
                                  .map((s) => s.id == id
                                      ? s.copyWith(offset: offset)
                                      : s)
                                  .toList(),
                            ));
                        c.finishHistoryBatch();
                        setState(() {});
                      },
                      onStopDragCancel: (_) {
                        c.cancelHistoryBatch();
                      },
                    ),
                    SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Stops (${sortedStops.length})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: _slate400,
                              fontFamily: 'Plus Jakarta Sans',
                            ),
                          ),
                        ),
                        SizedBox(width: 5),
                        _SmallPillButton(
                          icon: LucideIcons.plus,
                          label: 'Add',
                          onTap: () {
                            final midOffset = sortedStops.length >= 2
                                ? double.parse(
                                    ((sortedStops.first.offset +
                                                sortedStops.last.offset) /
                                            2)
                                        .toStringAsFixed(2),
                                  )
                                : 0.5;
                            final newId =
                                'stop_${DateTime.now().microsecondsSinceEpoch}';
                            updateGradient((g) => g.copyWith(
                                  stops: [
                                    ...g.stops,
                                    GradientStop(
                                      id: newId,
                                      offset: midOffset == activeStop?.offset
                                          ? 0.5
                                          : midOffset,
                                      color: activeStop?.color ?? '#38BDF8',
                                      opacity: 1,
                                    ),
                                  ],
                                ));
                            setState(() => _selectedStopId = newId);
                          },
                        ),
                        SizedBox(width: 5),
                        _SmallPillButton(
                          icon: LucideIcons.minus,
                          label: 'Remove',
                          danger: true,
                          disabled: sortedStops.length <= 2 || activeStop == null,
                          onTap: () {
                            if (activeStop == null || sortedStops.length <= 2) {
                              return;
                            }
                            final remaining = sortedStops
                                .where((s) => s.id != activeStop.id)
                                .toList();
                            updateGradient(
                              (g) => g.copyWith(
                                stops: g.stops
                                    .where((s) => s.id != activeStop.id)
                                    .toList(),
                              ),
                            );
                            setState(() => _selectedStopId =
                                remaining.firstOrNull?.id);
                          },
                        ),
                      ],
                    ),
                    if (activeStop != null) ...[
                      SizedBox(height: 8),
                      Container(
                        padding: EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: ArsiranPalette.adapt(Color(0x40000000)),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: ArsiranPalette.adapt(Color(0x14FFFFFF))),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                _ColorPreviewSquare(
                                  controller: c,
                                  size: 40,
                                  color: activeStop.color,
                                  opacity: activeStop.opacity,
                                  onChanged: (hex) {
                                    updateGradient((g) => g.copyWith(
                                          stops: g.stops
                                              .map((s) => s.id == activeStop.id
                                                  ? s.copyWith(color: hex)
                                                  : s)
                                              .toList(),
                                        ));
                                  },
                                ),
                                SizedBox(width: 10),
                                Expanded(
                                  child: _SwatchGrid(
                                    colors: _swatches,
                                    selected: activeStop.color.toUpperCase(),
                                    itemHeight: 24,
                                    onTap: (hex) {
                                      updateGradient((g) => g.copyWith(
                                            stops: g.stops
                                                .map((s) => s.id == activeStop.id
                                                    ? s.copyWith(color: hex)
                                                    : s)
                                                .toList(),
                                          ));
                                    },
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: _ValueSlider(
                                    label: 'Position',
                                    small: true,
                                    value: activeStop.offset.clamp(0, 1),
                                    min: 0,
                                    max: 1,
                                    display:
                                        '${(activeStop.offset * 100).round()}%',
                                    onChanged: (v) => updateGradient(
                                      (g) => g.copyWith(
                                        stops: g.stops
                                            .map((s) => s.id == activeStop.id
                                                ? s.copyWith(offset: v)
                                                : s)
                                            .toList(),
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(width: 10),
                                Expanded(
                                  child: _ValueSlider(
                                    label: 'Stop Alpha',
                                    small: true,
                                    value: activeStop.opacity.clamp(0, 1),
                                    min: 0,
                                    max: 1,
                                    display:
                                        '${(activeStop.opacity * 100).round()}%',
                                    onChanged: (v) => updateGradient(
                                      (g) => g.copyWith(
                                        stops: g.stops
                                            .map((s) => s.id == activeStop.id
                                                ? s.copyWith(opacity: v)
                                                : s)
                                            .toList(),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                    SizedBox(height: 12),
                    if (fillType == FillType.radial) ...[
                      Row(
                        children: [
                          Expanded(
                            child: _ValueSlider(
                              label: 'Center X',
                              small: true,
                              value: grad.cx.clamp(0, 1),
                              min: 0,
                              max: 1,
                              display: '${(grad.cx * 100).round()}%',
                              onChanged: (v) => updateGradient(
                                (g) => g.copyWith(cx: v),
                              ),
                            ),
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: _ValueSlider(
                              label: 'Center Y',
                              small: true,
                              value: grad.cy.clamp(0, 1),
                              min: 0,
                              max: 1,
                              display: '${(grad.cy * 100).round()}%',
                              onChanged: (v) => updateGradient(
                                (g) => g.copyWith(cy: v),
                              ),
                            ),
                          ),
                        ],
                      ),
                      _ValueSlider(
                        label: 'Radial Radius',
                        small: true,
                        value: grad.r.clamp(0.15, 1.4),
                        min: 0.15,
                        max: 1.4,
                        display: '${(grad.r * 100).round()}%',
                        onChanged: (v) =>
                            updateGradient((g) => g.copyWith(r: v)),
                      ),
                    ] else ...[
                      _ValueSlider(
                        label: 'Gradient Angle',
                        value: grad.angle.clamp(0, 360),
                        min: 0,
                        max: 360,
                        display: _angleText(grad.angle),
                        displayBuilder: _angleText,
                        parseInput: _parseAngleInput,
                        onChanged: (v) =>
                            updateGradient((g) => g.copyWith(angle: v)),
                      ),
                      SizedBox(height: 4),
                      Row(
                        children: [
                          for (final deg in [0.0, 45.0, 90.0, 135.0]) ...[
                            Expanded(
                              child: InkWell(
                                onTap: () => updateGradient(
                                  (g) => g.copyWith(angle: deg),
                                ),
                                borderRadius: BorderRadius.circular(6),
                                child: Container(
                                  height: 30,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: grad.angle.round() == deg
                                        ? ArsiranPalette.adapt(Color(0x404F7DF3))
                                        : ArsiranPalette.adapt(Color(0x0FFFFFFF)),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    _angleText(deg),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontFamily: 'JetBrains Mono',
                                      color: grad.angle.round() == deg
                                          ? _accentSoft
                                          : _slate400,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (deg != 135) SizedBox(width: 4),
                          ],
                        ],
                      ),
                    ],
                    SizedBox(height: 12),
                    Text(
                      'Gradient Presets',
                      style: TextStyle(
                        fontSize: 11,
                        color: _slate400,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                    SizedBox(height: 6),
                    Row(
                      children: [
                        for (var i = 0; i < _gradientPresets.length; i++) ...[
                          Expanded(
                            child: Tooltip(
                              message: _gradientPresets[i].name,
                              child: InkWell(
                                onTap: () {
                                  final nextStops = _gradientPresets[i]
                                      .stops
                                      .map((s) => GradientStop(
                                            id:
                                                'stop_${DateTime.now().microsecondsSinceEpoch}_${s.$1}',
                                            offset: s.$1,
                                            color: s.$2,
                                            opacity: 1,
                                          ))
                                      .toList();
                                  updateGradient((g) => g.copyWith(
                                        angle: _gradientPresets[i].angle,
                                        stops: nextStops,
                                      ));
                                  setState(() => _selectedStopId =
                                      nextStops.firstOrNull?.id);
                                },
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  height: 32,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: ArsiranPalette.adapt(Color(0x33FFFFFF)),
                                    ),
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: _gradientPresets[i]
                                          .stops
                                          .map((s) => parseColor(s.$2))
                                          .toList(),
                                      stops: _gradientPresets[i]
                                          .stops
                                          .map((s) => s.$1)
                                          .toList(),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (i < _gradientPresets.length - 1)
                            SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ],
                  SizedBox(height: 12),
                  _ValueSlider(
                    label: 'Fill Transparency',
                    value: style.fillOpacity.clamp(0, 1),
                    min: 0,
                    max: 1,
                    display: '${(style.fillOpacity * 100).round()}%',
                    onChanged: (v) => c.updateActiveStyle(fillOpacity: v),
                  ),
                ],
              ],
            ),
          ),

        // Stroke
        _DividedSection(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Stroke',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _slate300,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ),
                  _EnabledButton(
                    key: ValueKey('stroke-enabled'),
                    enabled: style.strokeEnabled,
                    onTap: () => c.updateActiveStyle(
                      strokeEnabled: !style.strokeEnabled,
                    ),
                  ),
                ],
              ),
              if (style.strokeEnabled) ...[
                SizedBox(height: 12),
                Row(
                  children: [
                    _ColorPreviewSquare(
                      controller: c,
                      color: style.strokeColor,
                      opacity: style.strokeOpacity,
                      onChanged: (hex) =>
                          c.updateActiveStyle(strokeColor: hex),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: _SwatchGrid(
                        colors: _swatches,
                        selected: style.strokeColor.toUpperCase(),
                        itemHeight: 28,
                        onTap: (hex) =>
                            c.updateActiveStyle(strokeColor: hex),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12),
                _ValueSlider(
                  label: 'Stroke Width',
                  value: style.strokeWidth.clamp(0.5, 48),
                  min: 0.5,
                  max: 48,
                  display: _lengthText(style.strokeWidth),
                  displayBuilder: _lengthText,
                  parseInput: _parseLengthInput,
                  onChanged: (v) => c.updateActiveStyle(strokeWidth: v),
                ),
                _ValueSlider(
                  label: 'Stroke Transparency',
                  value: style.strokeOpacity.clamp(0, 1),
                  min: 0,
                  max: 1,
                  display: '${(style.strokeOpacity * 100).round()}%',
                  onChanged: (v) => c.updateActiveStyle(strokeOpacity: v),
                ),
                SizedBox(height: 6),
                _SegmentedGrid(
                  columns: 3,
                  items: [
                    for (final dash in [
                      StrokeDashType.solid,
                      StrokeDashType.dashed,
                      StrokeDashType.dotted,
                    ])
                      (
                        dash.name,
                        style.strokeDash == dash,
                        () => c.updateActiveStyle(strokeDash: dash),
                      ),
                  ],
                ),
                SizedBox(height: 8),
                _SegmentedGrid(
                  columns: 3,
                  neutralSelected: true,
                  items: [
                    for (final cap in [
                      StrokeCapType.round,
                      StrokeCapType.butt,
                      StrokeCapType.square,
                    ])
                      (
                        cap.name,
                        style.strokeCap == cap,
                        () => c.updateActiveStyle(strokeCap: cap),
                      ),
                  ],
                ),
                SizedBox(height: 8),
                _SegmentedGrid(
                  columns: 3,
                  neutralSelected: true,
                  items: [
                    for (final join in [
                      StrokeJoinType.round,
                      StrokeJoinType.miter,
                      StrokeJoinType.bevel,
                    ])
                      (
                        join.name,
                        style.strokeJoin == join,
                        () => c.updateActiveStyle(strokeJoin: join),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),

        _buildEffectsSection(style),

        if (single != null && single is! GroupObject)
          _DividedSection(
            child: _SectionActionButton(
              key: ValueKey('stroke-to-curve'),
              icon: LucideIcons.spline,
              label: 'Stroke to Curve',
              disabled: !single.style.strokeEnabled ||
                  single.style.strokeWidth <= 0,
              onTap: c.expandSelectedStrokeToCurve,
            ),
          ),

        if (single != null) _buildArrangeSection(single),
      ],
    );
  }

  String _effectLabel(EffectKind kind) => switch (kind) {
        EffectKind.glowOuter => 'Outer Glow',
        EffectKind.glowInner => 'Inner Glow',
        EffectKind.shadowOuter => 'Outer Shadow',
        EffectKind.shadowInner => 'Inner Shadow',
        EffectKind.blurGaussian => 'Gaussian Blur',
        EffectKind.blurMotion => 'Motion Blur',
      };

  Widget _buildEffectsSection(ObjectStyle style) {
    void updateEffect(
      int index,
      ObjectEffect Function(ObjectEffect current) updater,
    ) {
      final next = [...style.effects];
      next[index] = updater(next[index]);
      c.updateActiveStyle(effects: next);
    }

    void addEffect(EffectKind kind) {
      final isGlow = kind == EffectKind.glowOuter ||
          kind == EffectKind.glowInner;
      final isShadow = kind == EffectKind.shadowOuter ||
          kind == EffectKind.shadowInner;
      final isBlur =
          kind == EffectKind.blurGaussian || kind == EffectKind.blurMotion;
      final effect = ObjectEffect(
        id: 'fx_${DateTime.now().microsecondsSinceEpoch}',
        kind: kind,
        color: isGlow
            ? '#7DA2FF'
            : isShadow
                ? '#000000'
                : '#FFFFFF',
        opacity: isBlur
            ? 0.8
            : isGlow
                ? 0.65
                : 0.45,
        radius: isBlur ? 8 : 14,
        offsetX: isShadow ? 4 : 0,
        offsetY: isShadow ? 6 : 0,
        angle: 0,
      );
      c.updateActiveStyle(effects: [...style.effects, effect]);
    }

    final addRows = <List<EffectKind>>[
      [EffectKind.glowOuter, EffectKind.glowInner],
      [EffectKind.shadowOuter, EffectKind.shadowInner],
      [EffectKind.blurGaussian, EffectKind.blurMotion],
    ];

    return _DividedSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(LucideIcons.sparkles, size: 15, color: _accentSoft),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Effects',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _slate300,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          for (var r = 0; r < addRows.length; r++) ...[
            Row(
              children: [
                for (var i = 0; i < addRows[r].length; i++) ...[
                  Expanded(
                    child: InkWell(
                      key: ValueKey(
                        'effect-add-${addRows[r][i].name}',
                      ),
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => addEffect(addRows[r][i]),
                      child: Container(
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: ArsiranPalette.adapt(Color(0x14FFFFFF)),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: ArsiranPalette.adapt(Color(0x1AFFFFFF))),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              LucideIcons.plus,
                              size: 12,
                              color: _accentSoft,
                            ),
                            SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                _effectLabel(addRows[r][i]),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: _slate300,
                                  fontFamily: 'Plus Jakarta Sans',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (i < addRows[r].length - 1) SizedBox(width: 6),
                ],
              ],
            ),
            if (r < addRows.length - 1) SizedBox(height: 6),
          ],
          if (style.effects.isEmpty) ...[
            SizedBox(height: 10),
            Text(
              'Add glow, inner/outer shadow, or blur effects to this object.',
              style: TextStyle(
                fontSize: 10.5,
                color: _slate400,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ] else ...[
            SizedBox(height: 10),
            for (var index = 0; index < style.effects.length; index++) ...[
              Builder(
                builder: (context) {
                  final effect = style.effects[index];
                  final showOffset = !effect.isBlur;
                  return Container(
                    padding: EdgeInsets.all(9),
                    margin: EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: ArsiranPalette.adapt(Color(0x33000000)),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: ArsiranPalette.adapt(Color(0x14FFFFFF))),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _effectLabel(effect.kind),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _slate300,
                                  fontFamily: 'Plus Jakarta Sans',
                                ),
                              ),
                            ),
                            _ObjectRowButton(
                              key: ValueKey('effect-remove-${effect.id}'),
                              icon: LucideIcons.x,
                              color: _slate400,
                              tooltip: 'Remove effect',
                              onTap: () {
                                final next = [...style.effects]
                                  ..removeAt(index);
                                c.updateActiveStyle(effects: next);
                              },
                            ),
                          ],
                        ),
                        if (!effect.isBlur) ...[
                          SizedBox(height: 4),
                          Row(
                            children: [
                              _ColorPreviewSquare(
                                controller: c,
                                color: effect.color,
                                opacity: effect.opacity,
                                size: 32,
                                onChanged: (hex) => updateEffect(
                                  index,
                                  (e) => e.copyWith(color: hex),
                                ),
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: _SwatchGrid(
                                  colors: _swatches,
                                  selected: effect.color.toUpperCase(),
                                  itemHeight: 26,
                                  onTap: (hex) => updateEffect(
                                    index,
                                    (e) => e.copyWith(color: hex),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        SizedBox(height: 6),
                        _ValueSlider(
                          label:
                              effect.isBlur ? 'Blur Amount' : 'Effect Radius',
                          small: true,
                          value: effect.radius.clamp(0, 64),
                          min: 0,
                          max: 64,
                          display: _lengthText(effect.radius),
                          displayBuilder: _lengthText,
                          parseInput: _parseLengthInput,
                          onChanged: (v) => updateEffect(
                            index,
                            (e) => e.copyWith(radius: v),
                          ),
                        ),
                        _ValueSlider(
                          label: 'Effect Opacity',
                          small: true,
                          value: effect.opacity.clamp(0, 1),
                          min: 0,
                          max: 1,
                          display: '${(effect.opacity * 100).round()}%',
                          onChanged: (v) => updateEffect(
                            index,
                            (e) => e.copyWith(opacity: v),
                          ),
                        ),
                        if (showOffset)
                          Row(
                            children: [
                              Expanded(
                                child: _ValueSlider(
                                  label: 'Offset X',
                                  small: true,
                                  value: effect.offsetX.clamp(-64, 64),
                                  min: -64,
                                  max: 64,
                                  display: _lengthText(effect.offsetX),
                                  displayBuilder: _lengthText,
                                  parseInput: _parseLengthInput,
                                  onChanged: (v) => updateEffect(
                                    index,
                                    (e) => e.copyWith(offsetX: v),
                                  ),
                                ),
                              ),
                              SizedBox(width: 10),
                              Expanded(
                                child: _ValueSlider(
                                  label: 'Offset Y',
                                  small: true,
                                  value: effect.offsetY.clamp(-64, 64),
                                  min: -64,
                                  max: 64,
                                  display: _lengthText(effect.offsetY),
                                  displayBuilder: _lengthText,
                                  parseInput: _parseLengthInput,
                                  onChanged: (v) => updateEffect(
                                    index,
                                    (e) => e.copyWith(offsetY: v),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        if (effect.kind == EffectKind.blurMotion)
                          _ValueSlider(
                            label: 'Motion Angle',
                            small: true,
                            value: effect.angle.clamp(0, 360),
                            min: 0,
                            max: 360,
                            display: _angleText(effect.angle),
                            displayBuilder: _angleText,
                            parseInput: _parseAngleInput,
                            onChanged: (v) => updateEffect(
                              index,
                              (e) => e.copyWith(angle: v),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildGroupBooleanSection(List<VectorObject> selected) {
    final canGroup = canGroupObjects(selected);
    final canUngroup = canUngroupObjects(selected);
    final booleanReady = canApplyBoolean(selected);
    return _DividedSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Group & Boolean',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _slate300,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
              Text(
                '${selected.length} selected',
                style: TextStyle(
                  fontSize: 11,
                  color: _slate400,
                  fontFamily: 'JetBrains Mono',
                ),
              ),
            ],
          ),
          SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _SectionActionButton(
                  icon: LucideIcons.folder,
                  label: 'Group',
                  violet: true,
                  disabled: !canGroup,
                  onTap: c.groupSelected,
                ),
              ),
              if (canUngroup) ...[
                SizedBox(width: 6),
                Expanded(
                  child: _SectionActionButton(
                    icon: LucideIcons.ungroup,
                    label: 'Ungroup',
                    onTap: c.ungroupSelected,
                  ),
                ),
              ],
            ],
          ),
          if (c.canCreateTextOnPath) ...[
            SizedBox(height: 8),
            _SectionActionButton(
              key: ValueKey('text-follow-shape'),
              icon: LucideIcons.type,
              label: 'Text Follow Shape Path',
              onTap: c.createTextOnPath,
            ),
          ],
          if (!canGroup) ...[
            SizedBox(height: 8),
            Text(
              'Select 2 or more unlocked components in the same layer to group.',
              style: TextStyle(
                fontSize: 11,
                color: ArsiranPalette.adapt(Color(0xCCFCD34D)),
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ],
          SizedBox(height: 8),
          Column(
            children: [
              for (var i = 0; i < BooleanOpType.values.length; i += 2) ...[
                Row(
                  children: [
                    Expanded(
                      child: _BooleanSectionButton(
                        op: BooleanOpType.values[i],
                        disabled: !booleanReady,
                        onTap: () => c.booleanOp(BooleanOpType.values[i]),
                      ),
                    ),
                    SizedBox(width: 6),
                    if (i + 1 < BooleanOpType.values.length)
                      Expanded(
                        child: _BooleanSectionButton(
                          op: BooleanOpType.values[i + 1],
                          disabled: !booleanReady,
                          onTap: () =>
                              c.booleanOp(BooleanOpType.values[i + 1]),
                        ),
                      )
                    else
                      Spacer(),
                  ],
                ),
                if (i + 2 < BooleanOpType.values.length)
                  SizedBox(height: 6),
              ],
            ],
          ),
          if (!booleanReady) ...[
            SizedBox(height: 8),
            Text(
              'Select 2 or more unlocked shapes or paths (not text, lines, or images) to combine.',
              style: TextStyle(
                fontSize: 11,
                color: ArsiranPalette.adapt(Color(0xCCFCD34D)),
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTextToolDefaults() {
    return _DividedSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Text Insertion Mode',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _slate300,
              fontFamily: 'Plus Jakarta Sans',
            ),
          ),
          SizedBox(height: 10),
          _SegmentedGrid(
            columns: 2,
            selectedLabelStyle: true,
            items: [
              (
                'Non-Framed',
                c.defaultTextMode == TextMode.point,
                () => c.setDefaultTextMode(TextMode.point),
              ),
              (
                'Framed Box',
                c.defaultTextMode == TextMode.frame,
                () => c.setDefaultTextMode(TextMode.frame),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSpiralToolDefaults() {
    return _DividedSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SpiralIcon(size: 15, color: _accentSoft),
              SizedBox(width: 8),
              Text(
                'Spiral Options',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _slate300,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ],
          ),
          SizedBox(height: 10),
          _ValueSlider(
            label: 'Turns',
            value: c.spiralTurns.clamp(0.25, 24),
            min: 0.25,
            max: 24,
            display: c.spiralTurns.toStringAsFixed(
              c.spiralTurns % 1 == 0 ? 0 : 1,
            ),
            displayBuilder: (v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 1),
            emphasized: true,
            onChanged: c.setSpiralTurns,
          ),
          _ValueSlider(
            label: 'Inner Radius',
            value: c.spiralInnerRatio.clamp(0, 0.95),
            min: 0,
            max: 0.95,
            display: '${(c.spiralInnerRatio * 100).round()}%',
            onChanged: c.setSpiralInnerRatio,
          ),
          _ValueSlider(
            label: 'Number of Spiral Layers',
            value: c.spiralLayers.toDouble().clamp(1, 8),
            min: 1,
            max: 8,
            display: '${c.spiralLayers}',
            emphasized: true,
            onChanged: (v) => c.setSpiralLayers(v.round()),
          ),
          _ValueSlider(
            label: 'Distance Between Layers',
            value: c.spiralLayerDistance.clamp(1, 80),
            min: 1,
            max: 80,
            display: _lengthText(c.spiralLayerDistance),
            displayBuilder: _lengthText,
            parseInput: _parseLengthInput,
            onChanged: c.setSpiralLayerDistance,
          ),
          SizedBox(height: 4),
          _SegmentedGrid(
            columns: 2,
            selectedLabelStyle: true,
            items: [
              (
                'Clockwise',
                c.spiralClockwise,
                () => c.setSpiralClockwise(true),
              ),
              (
                'Counter-clockwise',
                !c.spiralClockwise,
                () => c.setSpiralClockwise(false),
              ),
            ],
          ),
          SizedBox(height: 6),
          Text(
            'Drag on canvas from center outward to draw the spiral.',
            style: TextStyle(
              fontSize: 10.5,
              color: _slate400,
              fontFamily: 'Plus Jakarta Sans',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPencilOptions() {
    return _DividedSection(
      child: _ValueSlider(
        label: 'Pencil Smoothing',
        value: c.pencilSmoothing.clamp(1, 14),
        min: 1,
        max: 14,
        display: _lengthText(c.pencilSmoothing),
        displayBuilder: _lengthText,
        parseInput: _parseLengthInput,
        emphasized: true,
        onChanged: c.setPencilSmoothing,
      ),
    );
  }

  Widget _buildBrushOptions() {
    final icons = <BrushType, IconData>{
      BrushType.ink: LucideIcons.penLine,
      BrushType.marker: LucideIcons.paintbrush,
      BrushType.highlighter: LucideIcons.highlighter,
      BrushType.calligraphy: LucideIcons.feather,
      BrushType.taper: LucideIcons.penTool,
      BrushType.chalk: LucideIcons.pencil,
      BrushType.watercolor: LucideIcons.droplets,
      BrushType.dotted: LucideIcons.ellipsis,
      BrushType.custom: LucideIcons.image,
    };
    final style = c.activeStyle;
    final proPreset = c.activeProBrush;
    final isCustom = proPreset == null &&
        c.activeBrush == BrushType.custom &&
        c.customBrushSrc != null;
    final visiblePresets = _brushCategory == null
        ? proBrushPresets
        : proBrushPresets
            .where((p) => p.category == _brushCategory)
            .toList();
    return _DividedSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(LucideIcons.brush, size: 15, color: _accentSoft),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Brush Library',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _slate300,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
              Text(
                proPreset?.name ??
                    (c.activeBrush == BrushType.custom
                        ? c.customBrushName
                        : brushTypeLabel(c.activeBrush)),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: proPreset != null ? _accentSoft : _slate400,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ],
          ),
          SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 0.92,
            children: [
              for (final type in BrushType.values.where(
                (t) => t != BrushType.custom || c.customBrushSrc != null,
              ))
                InkWell(
                  key: ValueKey('brush-option-${type.name}'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    c.setActiveBrush(type);
                    c.showToast('${brushTypeLabel(type)} brush');
                  },
                  child: Container(
                    padding: EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: proPreset == null && c.activeBrush == type
                          ? ArsiranPalette.adapt(Color(0x334F7DF3))
                          : ArsiranPalette.adapt(Color(0x0DFFFFFF)),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: proPreset == null && c.activeBrush == type
                            ? ArsiranPalette.adapt(Color(0xFF7DA2FF))
                            : ArsiranPalette.adapt(Color(0x14FFFFFF)),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          icons[type] ?? LucideIcons.brush,
                          size: 18,
                          color: proPreset == null && c.activeBrush == type
                              ? ArsiranPalette.white
                              : _slate300,
                        ),
                        SizedBox(height: 4),
                        Text(
                          brushTypeLabel(type),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: proPreset == null && c.activeBrush == type
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: proPreset == null && c.activeBrush == type
                                ? ArsiranPalette.white
                                : _slate400,
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          if (proBrushPresets.isNotEmpty) ...[
          SizedBox(height: 12),
          Row(
            children: [
              Icon(LucideIcons.sparkles, size: 13, color: _accentSoft),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Pro Brushes',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: _slate300,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
              Text(
                '${proBrushPresets.length} presets',
                style: TextStyle(
                  fontSize: 9.5,
                  color: _slate400,
                  fontFamily: 'JetBrains Mono',
                ),
              ),
            ],
          ),
          SizedBox(height: 6),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              _ProBrushCategoryChip(
                key: ValueKey('pro-brush-category-all'),
                label: 'All',
                active: _brushCategory == null,
                onTap: () => setState(() => _brushCategory = null),
              ),
              for (final category in ProBrushCategory.values)
                _ProBrushCategoryChip(
                  key: ValueKey('pro-brush-category-${category.name}'),
                  label: category.label,
                  active: _brushCategory == category,
                  onTap: () => setState(() => _brushCategory = category),
                ),
            ],
          ),
          SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = (constraints.maxWidth - 6) / 2;
              return Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final preset in visiblePresets)
                    SizedBox(
                      width: cardWidth,
                      child: _ProBrushPresetCard(
                        key: ValueKey('pro-brush-${preset.id}'),
                        preset: preset,
                        selected: proPreset?.id == preset.id,
                        locked: !c.brushBundleUnlocked,
                        onTap: () async {
                          await c.selectProBrush(preset.id);
                        },
                      ),
                    ),
                ],
              );
            },
          ),
          ],
          SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _SectionActionButton(
                  key: ValueKey('brush-import-image'),
                  icon: LucideIcons.imagePlus,
                  label: c.customBrushSrc == null
                      ? 'Import Image Brush'
                      : 'Replace Brush Image',
                  onTap: c.createCustomBrushFromImage,
                ),
              ),
              if (c.selectedObject is ImageObject) ...[
                SizedBox(width: 6),
                Expanded(
                  child: _SectionActionButton(
                    key: ValueKey('brush-use-selected-image'),
                    icon: LucideIcons.image,
                    label: 'Use Selected Image',
                    onTap: c.createCustomBrushFromSelectedImage,
                  ),
                ),
              ],
            ],
          ),
          if (isCustom) ...[
            SizedBox(height: 10),
            _ValueSlider(
              label: 'Brush Spacing',
              small: true,
              value: c.customBrushSpacing.clamp(0.05, 1.5),
              min: 0.05,
              max: 1.5,
              display: '${(c.customBrushSpacing * 100).round()}%',
              onChanged: c.setCustomBrushSpacing,
            ),
            SizedBox(height: 4),
            _SegmentedGrid(
              columns: 2,
              items: [
                (
                  'Rotate with Stroke',
                  c.customBrushFollowStroke,
                  () => c.setCustomBrushFollowStroke(true),
                ),
                (
                  'Fixed Angle',
                  !c.customBrushFollowStroke,
                  () => c.setCustomBrushFollowStroke(false),
                ),
              ],
            ),
            SizedBox(height: 6),
            Text(
              '${c.customBrushName} uses its original image colors',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                color: _slate400,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ],
          if (!isCustom) ...[
            SizedBox(height: 12),
            Row(
              children: [
                _ColorPreviewSquare(
                  controller: c,
                  color: style.strokeColor,
                  opacity: style.strokeOpacity,
                  onChanged: (hex) => c.updateActiveStyle(strokeColor: hex),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: _SwatchGrid(
                    colors: _swatches,
                    selected: style.strokeColor.toUpperCase(),
                    itemHeight: 28,
                    onTap: (hex) => c.updateActiveStyle(strokeColor: hex),
                  ),
                ),
              ],
            ),
          ],
          SizedBox(height: 10),
          _ValueSlider(
            label: 'Brush Size',
            value: style.strokeWidth.clamp(1, 64),
            min: 1,
            max: 64,
            display: _lengthText(style.strokeWidth),
            displayBuilder: _lengthText,
            parseInput: _parseLengthInput,
            emphasized: true,
            onChanged: (v) => c.updateActiveStyle(strokeWidth: v),
          ),
          _ValueSlider(
            label: 'Brush Opacity',
            value: style.strokeOpacity.clamp(0, 1),
            min: 0,
            max: 1,
            display: '${(style.strokeOpacity * 100).round()}%',
            onChanged: (v) => c.updateActiveStyle(strokeOpacity: v),
          ),
          _ValueSlider(
            label: 'Brush Smoothing',
            value: c.brushSmoothing.clamp(1, 14),
            min: 1,
            max: 14,
            display: _lengthText(c.brushSmoothing),
            displayBuilder: _lengthText,
            parseInput: _parseLengthInput,
            onChanged: c.setBrushSmoothing,
          ),
        ],
      ),
    );
  }

  Widget _buildPolygonToolDefaults() {
    return _DividedSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ValueSlider(
            label: 'Sides / Points',
            value: c.polygonSides.toDouble().clamp(3, 12),
            min: 3,
            max: 12,
            display: '${c.polygonSides}',
            emphasized: true,
            onChanged: (v) => c.setPolygonSides(v.round()),
          ),
          if (c.activeTool == ToolId.star) ...[
            SizedBox(height: 8),
            _ValueSlider(
              label: 'Inner Depth',
              value: c.starInnerRatio.clamp(0.15, 0.85),
              min: 0.15,
              max: 0.85,
              display: '${(c.starInnerRatio * 100).round()}%',
              emphasized: true,
              onChanged: c.setStarInnerRatio,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildImageProperties(ImageObject obj) {
    return _DividedSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Image Properties',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _slate300,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
              Text(
                '${_lengthText(obj.width)} x ${_lengthText(obj.height)}',
                style: TextStyle(
                  fontSize: 11,
                  color: _slate400,
                  fontFamily: 'JetBrains Mono',
                ),
              ),
            ],
          ),
          SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _SectionActionButton(
                  icon: obj.aspectLocked
                      ? LucideIcons.lock
                      : LucideIcons.unlock,
                  label: obj.aspectLocked ? 'Ratio Locked' : 'Unconstrained',
                  active: obj.aspectLocked,
                  onTap: () => c.commitObjectChange(
                    obj.copyWith(aspectLocked: !obj.aspectLocked),
                  ),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _SectionActionButton(
                  icon: LucideIcons.refreshCw,
                  label: 'Reset Ratio',
                  onTap: () {
                    final ratio = obj.naturalHeight / (obj.naturalWidth < 1 ? 1 : obj.naturalWidth);
                    c.commitObjectChange(
                      obj.copyWith(
                        height: (obj.width * ratio).roundToDouble().clamp(16, double.infinity).toDouble(),
                        aspectLocked: true,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          SizedBox(height: 10),
          _SectionActionButton(
            key: ValueKey('trace-image'),
            icon: LucideIcons.spline,
            label: 'Trace Image to Vector',
            onTap: () async {
              final settings = await showTraceImageDialog(
                context,
                image: obj,
              );
              if (settings == null) return;
              await c.traceSelectedImage(settings);
            },
          ),
          SizedBox(height: 10),
          Text(
            'Crop & Fit',
            style: TextStyle(
              fontSize: 12,
              color: _slate400,
              fontFamily: 'Plus Jakarta Sans',
            ),
          ),
          SizedBox(height: 6),
          _SegmentedGrid(
            columns: 3,
            selectedLabelStyle: true,
            items: [
              (
                'Cover',
                obj.fitMode == ImageFitMode.cover,
                () => c.commitObjectChange(obj.copyWith(fitMode: ImageFitMode.cover)),
              ),
              (
                'Contain',
                obj.fitMode == ImageFitMode.contain,
                () => c.commitObjectChange(obj.copyWith(fitMode: ImageFitMode.contain)),
              ),
              (
                'Stretch',
                obj.fitMode == ImageFitMode.fill,
                () => c.commitObjectChange(obj.copyWith(fitMode: ImageFitMode.fill)),
              ),
            ],
          ),
          SizedBox(height: 10),
          _ValueSlider(
            label: 'Corner Radius',
            value: obj.cornerRadius
                .clamp(0, (obj.width < obj.height ? obj.width : obj.height) / 2),
            min: 0,
            max: (obj.width < obj.height ? obj.width : obj.height) / 2,
            display: _lengthText(obj.cornerRadius),
            displayBuilder: _lengthText,
            parseInput: _parseLengthInput,
            small: true,
            onChanged: (v) => c.commitObjectChange(
              obj.copyWith(cornerRadius: v.roundToDouble()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPerspectiveProperties(VectorObject obj) {
    final hasPerspective = obj.style.perspectiveCorners != null;
    return _DividedSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(LucideIcons.scale3d, size: 15, color: _accentSoft),
              const SizedBox(width: 8),
              Text(
                'Perspective Tool',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _slate300,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            hasPerspective
                ? 'Drag the four corner handles on canvas to keep reshaping the distortion.'
                : 'Drag any of the four corner handles on canvas to distort the selected object in perspective.',
            style: TextStyle(
              fontSize: 11,
              height: 1.35,
              color: _slate400,
              fontFamily: 'Plus Jakarta Sans',
            ),
          ),
          if (hasPerspective) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: _SmallPillButton(
                key: const ValueKey('reset-perspective-button'),
                label: 'Reset Perspective',
                icon: LucideIcons.refreshCcw,
                onTap: c.resetSelectedPerspective,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildConnectorProperties(ConnectorObject obj) {
    void update(ConnectorObject Function(ConnectorObject) updater) {
      final current = c.doc.objects.where((o) => o.id == obj.id).firstOrNull;
      if (current is ConnectorObject && !current.locked) {
        c.commitObjectChange(updater(current));
      }
    }

    Widget label(String text) => Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 6),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12,
              color: _slate400,
              fontFamily: 'Plus Jakarta Sans',
            ),
          ),
        );

    return _DividedSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.arrowRight,
                size: 15,
                color: _accentSoft,
              ),
              const SizedBox(width: 8),
              Text(
                'Connector Arrow',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _slate300,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ],
          ),
          label('Route'),
          _SegmentedGrid(
            columns: 3,
            selectedLabelStyle: true,
            items: [
              (
                'Straight',
                obj.route == ConnectorRoute.straight,
                () => update(
                  (conn) => conn.copyWith(route: ConnectorRoute.straight),
                ),
              ),
              (
                'Elbow',
                obj.route == ConnectorRoute.elbow,
                () => update((conn) => conn.copyWith(route: ConnectorRoute.elbow)),
              ),
              (
                'Curved',
                obj.route == ConnectorRoute.curved,
                () =>
                    update((conn) => conn.copyWith(route: ConnectorRoute.curved)),
              ),
            ],
          ),
          label('Direction'),
          _SegmentedGrid(
            columns: 4,
            selectedLabelStyle: true,
            items: [
              (
                'End',
                obj.direction == ConnectorDirection.end,
                () => update((conn) => conn.copyWith(direction: ConnectorDirection.end)),
              ),
              (
                'Start',
                obj.direction == ConnectorDirection.start,
                () => update(
                  (conn) => conn.copyWith(direction: ConnectorDirection.start),
                ),
              ),
              (
                'Both',
                obj.direction == ConnectorDirection.both,
                () => update((conn) => conn.copyWith(direction: ConnectorDirection.both)),
              ),
              (
                'None',
                obj.direction == ConnectorDirection.none,
                () => update((conn) => conn.copyWith(direction: ConnectorDirection.none)),
              ),
            ],
          ),
          label('Tip Style'),
          _SegmentedGrid(
            columns: 3,
            selectedLabelStyle: true,
            items: [
              (
                'Arrow',
                obj.tip == ConnectorTip.arrow,
                () => update((conn) => conn.copyWith(tip: ConnectorTip.arrow)),
              ),
              (
                'Triangle',
                obj.tip == ConnectorTip.triangle,
                () => update((conn) => conn.copyWith(tip: ConnectorTip.triangle)),
              ),
              (
                'Circle',
                obj.tip == ConnectorTip.circle,
                () => update((conn) => conn.copyWith(tip: ConnectorTip.circle)),
              ),
              (
                'Diamond',
                obj.tip == ConnectorTip.diamond,
                () => update((conn) => conn.copyWith(tip: ConnectorTip.diamond)),
              ),
              (
                'None',
                obj.tip == ConnectorTip.none,
                () => update((conn) => conn.copyWith(tip: ConnectorTip.none)),
              ),
            ],
          ),
          _ValueSlider(
            label: 'Tip Size',
            small: true,
            value: obj.tipSize.clamp(4, 72),
            min: 4,
            max: 72,
            display: _lengthText(obj.tipSize),
            displayBuilder: _lengthText,
            parseInput: _parseLengthInput,
            onChanged: (v) => update((conn) => conn.copyWith(tipSize: v)),
          ),
          const SizedBox(height: 8),
          _ValueSlider(
            label: 'Corner Radius',
            small: true,
            value: obj.cornerRadius.clamp(0, 96),
            min: 0,
            max: 96,
            display: _lengthText(obj.cornerRadius),
            displayBuilder: _lengthText,
            parseInput: _parseLengthInput,
            onChanged: (v) => update((conn) => conn.copyWith(cornerRadius: v)),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Drag the endpoint handles on canvas to reshape. Corner radius applies to Elbow routes.',
              style: TextStyle(
                fontSize: 10.5,
                color: _slate400,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRectProperties(RectObject obj) {
    final maxR = (obj.width < obj.height ? obj.width : obj.height) / 2;
    return _DividedSection(
      child: _ValueSlider(
        label: 'Corner Radius',
        value: obj.rx.clamp(0, maxR < 1 ? 1 : maxR),
        min: 0,
        max: maxR < 1 ? 1 : maxR,
        display: _lengthText(obj.rx),
        displayBuilder: _lengthText,
        parseInput: _parseLengthInput,
        emphasized: true,
        onChanged: (v) =>
            c.commitObjectChange(obj.copyWith(rx: v.roundToDouble())),
      ),
    );
  }

  Widget _buildPolygonProperties(PolygonObject obj) {
    return _DividedSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ValueSlider(
            label: 'Sides / Points',
            value: obj.sides.toDouble().clamp(3, 12),
            min: 3,
            max: 12,
            display: '${obj.sides}',
            emphasized: true,
            onChanged: (v) => c.commitObjectChange(
              obj.copyWith(sides: v.round().clamp(3, 12)),
            ),
          ),
          if (obj.isStar) ...[
            SizedBox(height: 8),
            _ValueSlider(
              label: 'Inner Radius',
              value: (obj.innerRadius / (obj.radius < 1 ? 1 : obj.radius)).clamp(0.15, 0.85),
              min: 0.15,
              max: 0.85,
              display:
                  '${((obj.innerRadius / (obj.radius < 1 ? 1 : obj.radius)) * 100).round()}%',
              emphasized: true,
              onChanged: (v) => c.commitObjectChange(
                obj.copyWith(innerRadius: obj.radius * v),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPathProperties(PathObject obj) {
    final spiral = obj.spiral;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: EdgeInsets.only(bottom: 16),
          margin: EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: ArsiranPalette.adapt(Color(0x1AFFFFFF)))),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  spiral != null
                      ? 'Spiral (${obj.nodes.length} nodes, ${obj.subpaths.length + 1} layers)'
                      : 'Path (${obj.nodes.length} nodes)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _slate300,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
              _SmallPillButton(
                label: obj.closed ? 'Open Path' : 'Close Path',
                onTap: () =>
                    c.commitObjectChange(obj.copyWith(closed: !obj.closed)),
              ),
            ],
          ),
        ),
        if (c.canBreakApartSelectedCurves)
          _DividedSection(
            child: _SectionActionButton(
              key: const ValueKey('break-apart-path'),
              icon: LucideIcons.scissors,
              label: 'Break Apart',
              onTap: c.breakApartSelectedCurves,
            ),
          ),
        if (spiral != null) _buildSpiralEditSection(spiral),
      ],
    );
  }

  Widget _buildSpiralEditSection(SpiralMeta spiral) {
    return _DividedSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SpiralIcon(size: 15, color: _accentSoft),
              SizedBox(width: 8),
              Text(
                'Edit Spiral',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _slate300,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ],
          ),
          SizedBox(height: 10),
          _ValueSlider(
            label: 'Turns',
            value: spiral.turns.clamp(0.25, 24),
            min: 0.25,
            max: 24,
            display: spiral.turns.toStringAsFixed(
              spiral.turns % 1 == 0 ? 0 : 1,
            ),
            displayBuilder: (v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 1),
            emphasized: true,
            onChanged: (v) => c.updateSelectedSpiral(turns: v),
          ),
          _ValueSlider(
            label: 'Inner Radius',
            value: spiral.innerRatio.clamp(0, 0.95),
            min: 0,
            max: 0.95,
            display: '${(spiral.innerRatio * 100).round()}%',
            onChanged: (v) => c.updateSelectedSpiral(innerRatio: v),
          ),
          _ValueSlider(
            label: 'Number of Spiral Layers',
            value: spiral.layers.toDouble().clamp(1, 8),
            min: 1,
            max: 8,
            display: '${spiral.layers}',
            emphasized: true,
            onChanged: (v) => c.updateSelectedSpiral(layers: v.round()),
          ),
          _ValueSlider(
            label: 'Distance Between Layers',
            value: spiral.layerDistance.clamp(1, 80),
            min: 1,
            max: 80,
            display: _lengthText(spiral.layerDistance),
            displayBuilder: _lengthText,
            parseInput: _parseLengthInput,
            onChanged: (v) => c.updateSelectedSpiral(layerDistance: v),
          ),
          _ValueSlider(
            label: 'Outer Radius',
            value: spiral.radius.clamp(4, 2000),
            min: 4,
            max: 2000,
            display: _lengthText(spiral.radius),
            displayBuilder: _lengthText,
            parseInput: _parseLengthInput,
            onChanged: (v) => c.updateSelectedSpiral(radius: v),
          ),
          SizedBox(height: 4),
          _SegmentedGrid(
            columns: 2,
            selectedLabelStyle: true,
            items: [
              (
                'Clockwise',
                spiral.clockwise,
                () => c.updateSelectedSpiral(clockwise: true),
              ),
              (
                'Counter-clockwise',
                !spiral.clockwise,
                () => c.updateSelectedSpiral(clockwise: false),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildButtonProperties(ButtonObject obj) {
    void update(ButtonObject Function(ButtonObject) updater) {
      final current = c.doc.objects.where((o) => o.id == obj.id).firstOrNull;
      if (current is ButtonObject && !current.locked) {
        c.commitObjectChange(updater(current));
      }
    }

    final maxRadius = math.max(0.0, math.min(obj.width, obj.height) / 2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DividedSection(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    LucideIcons.mousePointerClick,
                    size: 15,
                    color: _accentSoft,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Button Element',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _slate300,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                ],
              ),
              SizedBox(height: 10),
              Text(
                'Label',
                style: TextStyle(
                  fontSize: 12,
                  color: _slate400,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              SizedBox(height: 6),
              _ButtonContentEditor(controller: c, obj: obj),
              SizedBox(height: 10),
              Text(
                'Text Color',
                style: TextStyle(
                  fontSize: 12,
                  color: _slate400,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              SizedBox(height: 6),
              Row(
                children: [
                  _ColorPreviewSquare(
                    controller: c,
                    color: obj.textColor,
                    opacity: 1,
                    size: 40,
                    onChanged: (hex) =>
                        update((b) => b.copyWith(textColor: hex)),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: _SwatchGrid(
                      colors: _swatches,
                      selected: obj.textColor.toUpperCase(),
                      itemHeight: 28,
                      onTap: (hex) =>
                          update((b) => b.copyWith(textColor: hex)),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 10),
              Text(
                'Font Family',
                style: TextStyle(
                  fontSize: 12,
                  color: _slate400,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              SizedBox(height: 6),
              _FontFamilyPickerButton(
                controller: c,
                currentFamily: obj.fontFamily,
                onSelected: (family) =>
                    update((b) => b.copyWith(fontFamily: family)),
              ),
              SizedBox(height: 10),
              _ValueSlider(
                label: 'Font Size',
                small: true,
                value: obj.fontSize.clamp(8, 200),
                min: 8,
                max: 200,
                display: _lengthText(obj.fontSize),
                displayBuilder: _lengthText,
                parseInput: _parseLengthInput,
                onChanged: (v) => update((b) => b.copyWith(fontSize: v)),
              ),
              SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: _SegmentedGrid(
                      columns: 4,
                      items: [
                        for (final (w, label) in [
                          ('400', 'Reg'),
                          ('500', 'Med'),
                          ('600', 'Semi'),
                          ('700', 'Bold'),
                        ])
                          (
                            label,
                            obj.fontWeight == w,
                            () => update((b) => b.copyWith(fontWeight: w)),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(width: 6),
                  InkWell(
                    onTap: () => update(
                      (b) => b.copyWith(
                        fontStyle: b.fontStyle == TextFontStyle.italic
                            ? TextFontStyle.normal
                            : TextFontStyle.italic,
                      ),
                    ),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: obj.fontStyle == TextFontStyle.italic
                            ? _accent
                            : ArsiranPalette.adapt(Color(0x40000000)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        LucideIcons.italic,
                        size: 17,
                        color: obj.fontStyle == TextFontStyle.italic
                            ? ArsiranPalette.onAccent
                            : _slate400,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 10),
              Text(
                'Text Alignment',
                style: TextStyle(
                  fontSize: 12,
                  color: _slate400,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              SizedBox(height: 6),
              _SegmentedGrid(
                columns: 3,
                neutralSelected: true,
                items: [
                  (
                    'left',
                    obj.textAlign == TextAlignType.left,
                    () => update(
                      (b) => b.copyWith(textAlign: TextAlignType.left),
                    ),
                  ),
                  (
                    'center',
                    obj.textAlign == TextAlignType.center,
                    () => update(
                      (b) => b.copyWith(textAlign: TextAlignType.center),
                    ),
                  ),
                  (
                    'right',
                    obj.textAlign == TextAlignType.right,
                    () => update(
                      (b) => b.copyWith(textAlign: TextAlignType.right),
                    ),
                  ),
                ],
                iconFor: (label) => switch (label) {
                  'center' => LucideIcons.alignCenter,
                  'right' => LucideIcons.alignRight,
                  _ => LucideIcons.alignLeft,
                },
              ),
              SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _ValueSlider(
                      label: 'Line Height',
                      small: true,
                      value: obj.lineHeight.clamp(0.8, 2.5),
                      min: 0.8,
                      max: 2.5,
                      display: obj.lineHeight.toStringAsFixed(2),
                      onChanged: (v) =>
                          update((b) => b.copyWith(lineHeight: v)),
                    ),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: _ValueSlider(
                      label: 'Tracking',
                      small: true,
                      value: obj.letterSpacing.clamp(-4, 20),
                      min: -4,
                      max: 20,
                      display: _lengthText(obj.letterSpacing),
                      displayBuilder: _lengthText,
                      parseInput: _parseLengthInput,
                      onChanged: (v) =>
                          update((b) => b.copyWith(letterSpacing: v)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        _DividedSection(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Button Shape',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _slate300,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              SizedBox(height: 8),
              _ValueSlider(
                sliderKey: const ValueKey('button-padding-slider'),
                label: 'Padding',
                value: obj.padding.clamp(0, 96),
                min: 0,
                max: 96,
                display: _lengthText(obj.padding),
                displayBuilder: _lengthText,
                parseInput: _parseLengthInput,
                onChanged: (v) =>
                    update((b) => applyButtonPadding(b, v)),
              ),
              SizedBox(height: 8),
              _ValueSlider(
                label: 'Corner Radius',
                value: obj.cornerRadius.clamp(0, maxRadius),
                min: 0,
                max: maxRadius <= 0.01 ? 0.01 : maxRadius,
                display: _lengthText(obj.cornerRadius.clamp(0, maxRadius)),
                displayBuilder: _lengthText,
                parseInput: _parseLengthInput,
                onChanged: (v) =>
                    update((b) => b.copyWith(cornerRadius: v)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTextProperties(TextObject obj) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DividedSection(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Text Type',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _slate300,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ),
                  Text(
                    obj.textMode == TextMode.frame ? 'Wrapped Box' : 'Free Point',
                    style: TextStyle(
                      fontSize: 12,
                      color: _slate400,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                ],
              ),
              SizedBox(height: 10),
              _SegmentedGrid(
                columns: 2,
                selectedLabelStyle: true,
                items: [
                  (
                    'Non-Framed',
                    obj.textMode == TextMode.point,
                    () => c.commitObjectChange(
                      switchTextObjectMode(obj, TextMode.point),
                    ),
                  ),
                  (
                    'Framed',
                    obj.textMode == TextMode.frame,
                    () => c.commitObjectChange(
                      switchTextObjectMode(obj, TextMode.frame),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 10),
              TextContentEditor(controller: c, obj: obj),
              SizedBox(height: 10),
              Text(
                'Font Family',
                style: TextStyle(
                  fontSize: 12,
                  color: _slate400,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              SizedBox(height: 6),
              _FontFamilyPickerButton(
                controller: c,
                currentFamily: obj.fontFamily,
                onSelected: (family) {
                  final current = c.doc.objects
                      .where((o) => o.id == obj.id)
                      .firstOrNull;
                  if (current is TextObject) {
                    c.commitObjectChange(
                      syncTextObjectDimensions(
                        current.copyWith(fontFamily: family),
                      ),
                    );
                  }
                },
              ),
              SizedBox(height: 10),
              _ValueSlider(
                label: 'Font Size',
                small: true,
                value: obj.fontSize.clamp(10, 180),
                min: 10,
                max: 180,
                display: _lengthText(obj.fontSize),
                displayBuilder: _lengthText,
                parseInput: _parseLengthInput,
                onChanged: (v) => c.commitObjectChange(
                  syncTextObjectDimensions(obj.copyWith(fontSize: v)),
                ),
              ),
              SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: _SegmentedGrid(
                      columns: 4,
                      items: [
                        for (final (w, label) in [
                          ('400', 'Reg'),
                          ('500', 'Med'),
                          ('600', 'Semi'),
                          ('700', 'Bold'),
                        ])
                          (
                            label,
                            obj.fontWeight == w,
                            () => c.commitObjectChange(
                              syncTextObjectDimensions(obj.copyWith(fontWeight: w)),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(width: 6),
                  InkWell(
                    onTap: () => c.commitObjectChange(
                      syncTextObjectDimensions(
                        obj.copyWith(
                          fontStyle: obj.fontStyle == TextFontStyle.italic
                              ? TextFontStyle.normal
                              : TextFontStyle.italic,
                        ),
                      ),
                    ),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: obj.fontStyle == TextFontStyle.italic
                            ? _accent
                            : ArsiranPalette.adapt(Color(0x40000000)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        LucideIcons.italic,
                        size: 17,
                        color: obj.fontStyle == TextFontStyle.italic
                            ? ArsiranPalette.onAccent
                            : _slate400,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 10),
              _SegmentedGrid(
                columns: 3,
                neutralSelected: true,
                items: [
                  (
                    'left',
                    obj.textAlign == TextAlignType.left,
                    () => c.commitObjectChange(
                      syncTextObjectDimensions(
                        obj.copyWith(textAlign: TextAlignType.left),
                      ),
                    ),
                  ),
                  (
                    'center',
                    obj.textAlign == TextAlignType.center,
                    () => c.commitObjectChange(
                      syncTextObjectDimensions(
                        obj.copyWith(textAlign: TextAlignType.center),
                      ),
                    ),
                  ),
                  (
                    'right',
                    obj.textAlign == TextAlignType.right,
                    () => c.commitObjectChange(
                      syncTextObjectDimensions(
                        obj.copyWith(textAlign: TextAlignType.right),
                      ),
                    ),
                  ),
                ],
                iconFor: (label) => switch (label) {
                  'center' => LucideIcons.alignCenter,
                  'right' => LucideIcons.alignRight,
                  _ => LucideIcons.alignLeft,
                },
              ),
              SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _ValueSlider(
                      label: 'Line Height',
                      small: true,
                      value: obj.lineHeight.clamp(0.9, 2.2),
                      min: 0.9,
                      max: 2.2,
                      display: obj.lineHeight.toStringAsFixed(2),
                      onChanged: (v) => c.commitObjectChange(
                        syncTextObjectDimensions(obj.copyWith(lineHeight: v)),
                      ),
                    ),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: _ValueSlider(
                      label: 'Tracking',
                      small: true,
                      value: obj.letterSpacing.clamp(-4, 20),
                      min: -4,
                      max: 20,
                      display: _lengthText(obj.letterSpacing),
                      displayBuilder: _lengthText,
                      parseInput: _parseLengthInput,
                      onChanged: (v) => c.commitObjectChange(
                        syncTextObjectDimensions(
                          obj.copyWith(letterSpacing: v),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        _DividedSection(
          child: _SectionActionButton(
            key: ValueKey('text-to-curve'),
            icon: LucideIcons.spline,
            label: 'Convert Text to Curve',
            onTap: c.convertSelectedTextToCurve,
          ),
        ),
        if (obj.followPathId != null)
          _DividedSection(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Text Follows Shape Path',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _slate300,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
                SizedBox(height: 8),
                _ValueSlider(
                  label: 'Path Offset',
                  small: true,
                  value: obj.followPathOffset.clamp(0, 1),
                  min: 0,
                  max: 1,
                  display: '${(obj.followPathOffset.clamp(0, 1) * 100).round()}%',
                  onChanged: (v) => c.commitObjectChange(
                    obj.copyWith(followPathOffset: v),
                  ),
                ),
                SizedBox(height: 6),
                _SectionActionButton(
                  key: ValueKey('detach-text-path'),
                  icon: LucideIcons.link2Off,
                  label: 'Detach from Path',
                  onTap: c.detachTextFromPath,
                ),
              ],
            ),
          ),
        if (obj.textMode == TextMode.frame)
          _DividedSection(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Frame Container',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _slate300,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
                SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Frame Fill',
                        style: TextStyle(
                          fontSize: 12,
                          color: _slate400,
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    ),
                    _EnabledButton(
                      enabled: obj.frameFillEnabled,
                      onTap: () => c.commitObjectChange(
                        obj.copyWith(
                          frameFillEnabled: !obj.frameFillEnabled,
                        ),
                      ),
                    ),
                  ],
                ),
                if (obj.frameFillEnabled) ...[
                  SizedBox(height: 8),
                  Row(
                    children: [
                      _ColorPreviewSquare(
                        controller: c,
                        size: 40,
                        color: obj.frameFillColor,
                        opacity: obj.frameFillOpacity,
                        onChanged: (hex) => c.commitObjectChange(
                          obj.copyWith(frameFillColor: hex),
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: _ValueSlider(
                          label: 'Bg Opacity',
                          small: true,
                          value: obj.frameFillOpacity.clamp(0, 1),
                          min: 0,
                          max: 1,
                          display:
                              '${(obj.frameFillOpacity * 100).round()}%',
                          onChanged: (v) => c.commitObjectChange(
                            obj.copyWith(frameFillOpacity: v),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Frame Border',
                        style: TextStyle(
                          fontSize: 12,
                          color: _slate400,
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    ),
                    _EnabledButton(
                      enabled: obj.frameStrokeEnabled,
                      onTap: () => c.commitObjectChange(
                        obj.copyWith(
                          frameStrokeEnabled: !obj.frameStrokeEnabled,
                        ),
                      ),
                    ),
                  ],
                ),
                if (obj.frameStrokeEnabled) ...[
                  SizedBox(height: 8),
                  Row(
                    children: [
                      _ColorPreviewSquare(
                        controller: c,
                        size: 40,
                        color: obj.frameStrokeColor,
                        opacity: 1,
                        onChanged: (hex) => c.commitObjectChange(
                          obj.copyWith(frameStrokeColor: hex),
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: _ValueSlider(
                          label: 'Border Width',
                          small: true,
                          value: obj.frameStrokeWidth.clamp(0.5, 16),
                          min: 0.5,
                          max: 16,
                          display: _lengthText(obj.frameStrokeWidth),
                          displayBuilder: _lengthText,
                          parseInput: _parseLengthInput,
                          onChanged: (v) => c.commitObjectChange(
                            obj.copyWith(frameStrokeWidth: v),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _ValueSlider(
                        sliderKey: const ValueKey('text-frame-padding-slider'),
                        label: 'Padding',
                        small: true,
                        value: obj.padding.clamp(0, 48),
                        min: 0,
                        max: 48,
                        display: _lengthText(obj.padding),
                        displayBuilder: _lengthText,
                        parseInput: _parseLengthInput,
                        onChanged: (v) => c.commitObjectChange(
                          applyTextPadding(obj, v.roundToDouble()),
                        ),
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: _ValueSlider(
                        label: 'Corner',
                        small: true,
                        value: obj.frameRadius.clamp(0, 48),
                        min: 0,
                        max: 48,
                        display: _lengthText(obj.frameRadius),
                        displayBuilder: _lengthText,
                        parseInput: _parseLengthInput,
                        onChanged: (v) => c.commitObjectChange(
                          obj.copyWith(frameRadius: v.roundToDouble()),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildArrangeSection(VectorObject obj) {
    final keepRatio =
        obj is ImageObject ? obj.aspectLocked : c.keepAspectRatio;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Arrange & Transform',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: _slate300,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
        SizedBox(height: 10),
        PreciseTransformPanel(controller: c),
        SizedBox(height: 14),
        Text(
          'Resize Aspect Ratio',
          style: TextStyle(
            fontSize: 11,
            color: _slate400,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
        SizedBox(height: 5),
        _SegmentedGrid(
          columns: 2,
          outerRadius: 12,
          items: [
            (
              'Keep Ratio',
              keepRatio,
              () {
                if (obj is ImageObject) {
                  c.commitObjectChange(obj.copyWith(aspectLocked: true));
                } else {
                  c.setKeepAspectRatio(true);
                }
              },
            ),
            (
              'Unconstrained',
              !keepRatio,
              () {
                if (obj is ImageObject) {
                  c.commitObjectChange(obj.copyWith(aspectLocked: false));
                } else {
                  c.setKeepAspectRatio(false);
                }
              },
            ),
          ],
        ),
        SizedBox(height: 10),
        Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _ArrangeButton(
                    icon: LucideIcons.arrowUp,
                    label: 'Front',
                    onTap: () => c.moveSelectedOrder('front'),
                  ),
                ),
                SizedBox(width: 6),
                Expanded(
                  child: _ArrangeButton(
                    icon: LucideIcons.arrowDown,
                    label: 'Back',
                    onTap: () => c.moveSelectedOrder('back'),
                  ),
                ),
                SizedBox(width: 6),
                Expanded(
                  child: _ArrangeButton(
                    icon: LucideIcons.copy,
                    label: 'Clone',
                    onTap: c.duplicateSelected,
                  ),
                ),
              ],
            ),
            SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: _ArrangeButton(
                    icon: LucideIcons.flipVertical2,
                    label: 'Flip H',
                    onTap: () => c.flipSelected(true),
                  ),
                ),
                SizedBox(width: 6),
                Expanded(
                  child: _ArrangeButton(
                    icon: LucideIcons.flipHorizontal2,
                    label: 'Flip V',
                    onTap: () => c.flipSelected(false),
                  ),
                ),
                SizedBox(width: 6),
                Expanded(
                  child: _ArrangeButton(
                    icon: LucideIcons.trash2,
                    label: 'Delete',
                    danger: true,
                    onTap: c.deleteSelected,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  // Layers tab -----------------------------------------------------------------------

  void _selectObject(VectorObject obj) {
    c.setActiveLayer(obj.layerId);
    c.selectObjects([obj.id]);
  }

  Widget _objectPreview(VectorObject obj) {
    if (obj is GroupObject) {
      return Icon(LucideIcons.folder, size: 16, color: ArsiranPalette.adapt(Color(0xFFA78BFA)));
    }
    if (obj is ImageObject) {
      return Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          color: ArsiranPalette.adapt(Color(0x4D000000)),
          borderRadius: BorderRadius.circular(3),
          border: Border.all(color: ArsiranPalette.adapt(Color(0x40FFFFFF))),
        ),
        child: Icon(LucideIcons.image, size: 11, color: _muted),
      );
    }
    final style = obj.style;
    final fillColor = style.fillEnabled
        ? parseColor(style.fillColor)
        : Colors.transparent;
    final gradient = style.fillEnabled && style.fillType != FillType.solid
        ? buildGradientDecoration(style.fillType, resolvedGradient(style))
        : null;
    final borderColor = style.strokeEnabled
        ? parseColor(style.strokeColor)
        : ArsiranPalette.adapt(Color(0x40FFFFFF));
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: fillColor,
        gradient: gradient,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: borderColor, width: 1.2),
      ),
    );
  }

  LinearGradient? buildGradientDecoration(
    FillType type,
    GradientConfig grad,
  ) {
    final sorted = [...grad.stops]..sort((a, b) => a.offset.compareTo(b.offset));
    if (sorted.isEmpty) return null;
    final colors = sorted.map((s) => parseColor(s.color)).toList();
    final stops = sorted.map((s) => s.offset.clamp(0, 1).toDouble()).toList();
    if (type == FillType.radial) {
      return LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: colors,
        stops: stops,
      );
    }
    final rad = (grad.angle - 90) * math.pi / 180;
    return LinearGradient(
      begin: Alignment(-math.cos(rad), -math.sin(rad)),
      end: Alignment(math.cos(rad), math.sin(rad)),
      colors: colors,
      stops: stops,
    );
  }

  Widget _buildLayersTab() {
    final doc = c.doc;
    final activeLayer = doc.layers.where((l) => l.id == c.activeLayerId).firstOrNull;
    final orderedLayers = doc.layers.reversed.toList();

    return ListView(
      padding: EdgeInsets.all(16),
      children: [
        Container(
          padding: EdgeInsets.only(bottom: 12),
          margin: EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: ArsiranPalette.adapt(Color(0x1AFFFFFF)))),
          ),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.layers,
                      size: 16,
                      color: _accentSoft,
                    ),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Layers',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: ArsiranPalette.white,
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    ),
                    SizedBox(width: 6),
                    Text(
                      '(${doc.layers.length})',
                      style: TextStyle(
                        fontSize: 12,
                        color: _slate400,
                        fontFamily: 'JetBrains Mono',
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8),
              InkWell(
                onTap: c.addLayer,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  height: 40,
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: _accent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.plus, size: 16, color: ArsiranPalette.onAccent),
                      SizedBox(width: 6),
                      Text(
                        'New Layer',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: ArsiranPalette.onAccent,
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          margin: EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: ArsiranPalette.adapt(Color(0x0AFFFFFF)),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ArsiranPalette.adapt(Color(0x14FFFFFF))),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(LucideIcons.scissors, size: 14, color: ArsiranPalette.adapt(Color(0xFF22D3EE))),
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  "Drag a component's grip onto another layer to move it, above or below a sibling in the same layer to reorder it, or onto an item's center to mask it.",
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.4,
                    color: _slate400,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
            ],
          ),
        ),
        if (activeLayer != null) ...[
          Container(
            padding: EdgeInsets.all(12),
            margin: EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: ArsiranPalette.adapt(Color(0x40000000)),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ArsiranPalette.adapt(Color(0x14FFFFFF))),
            ),
            child: Column(
              children: [
                _LayerOpacityControl(
                  name: activeLayer.name,
                  opacity: activeLayer.opacity.clamp(0, 1),
                  onChanged: (v) => c.updateLayer(
                    activeLayer.id,
                    (l) => l.copyWith(opacity: v),
                  ),
                ),
                SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      'Blend',
                      style: TextStyle(
                        fontSize: 12,
                        color: _slate400,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Row(
                        children: [
                          for (var i = 0; i < _blendModes.length; i++) ...[
                            Expanded(
                              child: _TinyBlendButton(
                                label: _blendModes[i].$2,
                                active: activeLayer.blendMode == _blendModes[i].$1,
                                onTap: () => c.updateLayer(
                                  activeLayer.id,
                                  (l) => l.copyWith(blendMode: _blendModes[i].$1),
                                ),
                              ),
                            ),
                            if (i < _blendModes.length - 1)
                              SizedBox(width: 4),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        for (var i = 0; i < orderedLayers.length; i++) ...[
          _buildLayerCard(orderedLayers[i], doc),
          if (i < orderedLayers.length - 1) SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _buildLayerCard(Layer layer, VectorDocument doc) {
    final isActive = layer.id == c.activeLayerId;
    final isExpanded = !_collapsedLayers.contains(layer.id);
    final allObjs = doc.objects.where((o) => o.layerId == layer.id).toList();
    final topLevel = allObjs
        .where((o) => getHierarchyParent(allObjs, o) == null)
        .toList()
        .reversed
        .toList();

    return DragTarget<_LayerDragPayload>(
      onWillAcceptWithDetails: (details) {
        final payload = details.data;
        if (payload.layerId == layer.id) return false;
        return doc.layers.any((l) => l.id == layer.id);
      },
      onAcceptWithDetails: (details) {
        c.moveObjectToLayer(details.data.objectId, layer.id);
        if (_collapsedLayers.contains(layer.id)) {
          setState(() => _collapsedLayers.remove(layer.id));
        }
      },
      builder: (context, candidateData, rejectedData) {
        final dropHover = candidateData.isNotEmpty;
        return Container(
      decoration: BoxDecoration(
        color: dropHover
            ? ArsiranPalette.adapt(Color(0x294F7DF3))
            : isActive
                ? ArsiranPalette.adapt(Color(0x1F4F7DF3))
                : ArsiranPalette.adapt(Color(0x0AFFFFFF)),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: dropHover
              ? ArsiranPalette.adapt(Color(0xFF7DA2FF))
              : isActive
                  ? ArsiranPalette.adapt(Color(0x804F7DF3))
                  : ArsiranPalette.adapt(Color(0x14FFFFFF)),
          width: dropHover ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: () => c.setActiveLayer(layer.id),
            child: Padding(
              padding: EdgeInsets.all(6),
              child: Row(
                children: [
                  InkWell(
                    onTap: () => setState(() {
                      if (isExpanded) {
                        _collapsedLayers.add(layer.id);
                      } else {
                        _collapsedLayers.remove(layer.id);
                      }
                    }),
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 32,
                      height: 40,
                      child: Icon(
                        isExpanded
                            ? LucideIcons.chevronDown
                            : LucideIcons.chevronRight,
                        size: 18,
                        color: _slate400,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          layer.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: ArsiranPalette.white,
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                        SizedBox(height: 1),
                        Text(
                          '${allObjs.length} item${allObjs.length == 1 ? '' : 's'}  ·  ${(layer.opacity * 100).round()}%',
                          style: TextStyle(
                            fontSize: 11,
                            color: _slate400,
                            fontFamily: 'JetBrains Mono',
                          ),
                        ),
                      ],
                    ),
                  ),
                  _LayerIconButton(
                    icon: layer.visible
                        ? LucideIcons.eye
                        : LucideIcons.eyeOff,
                    color: layer.visible ? _slate300 : ArsiranPalette.adapt(Color(0xFF64748B)),
                    onTap: () => c.updateLayer(
                      layer.id,
                      (l) => l.copyWith(visible: !l.visible),
                    ),
                  ),
                  _LayerIconButton(
                    icon: layer.locked
                        ? LucideIcons.lock
                        : LucideIcons.unlock,
                    color: layer.locked ? ArsiranPalette.adapt(Color(0xFFFBBF24)) : _slate400,
                    onTap: () => c.updateLayer(
                      layer.id,
                      (l) => l.copyWith(locked: !l.locked),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (isActive)
            Container(
              padding: EdgeInsets.fromLTRB(8, 4, 8, 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: ArsiranPalette.adapt(Color(0x14FFFFFF)))),
              ),
              child: Row(
                children: [
                  _LayerActionButton(
                    icon: LucideIcons.arrowUp,
                    tooltip: 'Move Layer Up',
                    onTap: () => c.moveLayer(layer.id, 'up'),
                  ),
                  SizedBox(width: 4),
                  _LayerActionButton(
                    icon: LucideIcons.arrowDown,
                    tooltip: 'Move Layer Down',
                    onTap: () => c.moveLayer(layer.id, 'down'),
                  ),
                  SizedBox(width: 4),
                  _LayerActionButton(
                    icon: LucideIcons.copy,
                    tooltip: 'Duplicate Layer',
                    onTap: () => c.duplicateLayer(layer.id),
                  ),
                  SizedBox(width: 4),
                  _LayerActionButton(
                    key: ValueKey('rename-layer-${layer.id}'),
                    icon: LucideIcons.pencil,
                    tooltip: 'Rename Layer',
                    onTap: () => _renameLayer(layer),
                  ),
                  Spacer(),
                  _LayerActionButton(
                    icon: LucideIcons.trash2,
                    tooltip: 'Delete Layer',
                    danger: true,
                    disabled: doc.layers.length <= 1,
                    onTap: () => c.deleteLayer(layer.id),
                  ),
                ],
              ),
            ),
          if (isExpanded && topLevel.isNotEmpty)
            Container(
              decoration: BoxDecoration(
                color: ArsiranPalette.adapt(Color(0x33000000)),
                border: Border(top: BorderSide(color: ArsiranPalette.adapt(Color(0x14FFFFFF)))),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < topLevel.length; i++) ...[
                    ..._renderObjectRows(topLevel[i], allObjs, 0),
                    if (i < topLevel.length - 1)
                      Container(height: 1, color: ArsiranPalette.adapt(Color(0x0DFFFFFF))),
                  ],
                ],
              ),
            ),
        ],
      ),
        );
      },
    );
  }

  List<Widget> _renderObjectRows(
    VectorObject obj,
    List<VectorObject> layerObjs,
    int depth,
  ) {
    final directChildren = layerObjs
        .where((ch) => getHierarchyParent(layerObjs, ch)?.id == obj.id)
        .toList()
        .reversed
        .toList();
    final collapsed = _collapsedContainers.contains(obj.id);
    final isClippedChild = getValidClipParent(layerObjs, obj) != null;
    final isGroupChild = !isClippedChild && getValidGroupParent(layerObjs, obj) != null;
    final isGroup = obj is GroupObject;
    final selected = c.selectedObjectIds.contains(obj.id);

    final row = InkWell(
      key: ValueKey('layer-row-${obj.id}'),
      onTap: () => _selectObject(obj),
      child: Container(
        constraints: BoxConstraints(minHeight: 42),
        padding: EdgeInsets.only(left: 8.0 + depth * 16, right: 8),
        decoration: BoxDecoration(
          color: selected ? ArsiranPalette.adapt(Color(0x334F7DF3)) : Colors.transparent,
        ),
        child: Row(
          children: [
            Draggable<_LayerDragPayload>(
              key: ValueKey('layer-drag-grip-${obj.id}'),
              data: _LayerDragPayload(
                objectId: obj.id,
                layerId: obj.layerId,
              ),
              rootOverlay: true,
              dragAnchorStrategy: (draggable, context, position) =>
                  _layerDragAnchor,
              feedback: _buildLayerDragFeedback(obj),
              onDragStarted: _clearLayerPulse,
              childWhenDragging: Opacity(
                opacity: 0.3,
                child: SizedBox(
                  width: 24,
                  height: 32,
                  child: Icon(
                    LucideIcons.gripVertical,
                    size: 15,
                    color: ArsiranPalette.adapt(Color(0xFF64748B)),
                  ),
                ),
              ),
              child: SizedBox(
                width: 24,
                height: 32,
                child: Icon(
                  LucideIcons.gripVertical,
                  size: 15,
                  color: ArsiranPalette.adapt(Color(0xFF64748B)),
                ),
              ),
            ),
            if (isClippedChild || isGroupChild)
              Padding(
                padding: EdgeInsets.only(right: 4),
                child: Icon(
                  LucideIcons.cornerDownRight,
                  size: 14,
                  color: isClippedChild
                      ? ArsiranPalette.adapt(Color(0xFF22D3EE))
                      : ArsiranPalette.adapt(Color(0xFFA78BFA)),
                ),
              ),
            if (directChildren.isNotEmpty)
              InkWell(
                onTap: () => setState(() {
                  if (collapsed) {
                    _collapsedContainers.remove(obj.id);
                  } else {
                    _collapsedContainers.add(obj.id);
                  }
                }),
                child: SizedBox(
                  width: 20,
                  height: 32,
                  child: Icon(
                    collapsed
                        ? LucideIcons.chevronRight
                        : LucideIcons.chevronDown,
                    size: 15,
                    color: _slate400,
                  ),
                ),
              ),
            _objectPreview(obj),
            SizedBox(width: 7),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      obj.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: _slate300,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ),
                  if (isGroup) ...[
                    SizedBox(width: 6),
                    _TypeBadge(
                      text: 'Group · ${directChildren.length}',
                      color: ArsiranPalette.adapt(Color(0xFFA78BFA)),
                    ),
                  ] else if (directChildren.isNotEmpty) ...[
                    SizedBox(width: 6),
                    _TypeBadge(
                      text: 'Mask · ${directChildren.length}',
                      color: ArsiranPalette.adapt(Color(0xFF22D3EE)),
                    ),
                  ],
                ],
              ),
            ),
            _ObjectRowButton(
              icon: obj.visible
                  ? LucideIcons.eye
                  : LucideIcons.eyeOff,
              color: obj.visible ? _slate400 : ArsiranPalette.adapt(Color(0xFF64748B)),
              tooltip: 'Toggle object visibility',
              onTap: () => c.commitObjectChange(
                obj.copyBase(visible: !obj.visible),
              ),
            ),
            _ObjectRowButton(
              icon: obj.locked
                  ? LucideIcons.lock
                  : LucideIcons.unlock,
              color: obj.locked ? ArsiranPalette.adapt(Color(0xFFFBBF24)) : ArsiranPalette.adapt(Color(0xFF64748B)),
              tooltip: 'Toggle object lock',
              onTap: () => c.commitObjectChange(
                obj.copyBase(locked: !obj.locked),
              ),
            ),
            if (isClippedChild)
              _ObjectRowButton(
                key: ValueKey('release-mask-${obj.id}'),
                icon: LucideIcons.link2Off,
                color: ArsiranPalette.adapt(Color(0xFF22D3EE)),
                tooltip: 'Release from mask',
                onTap: () {
                  c.selectObjects([obj.id]);
                  c.releaseSelectedClips();
                },
              ),
            _ObjectRowButton(
              key: ValueKey('rename-object-${obj.id}'),
              icon: LucideIcons.pencil,
              color: _slate400,
              tooltip: 'Rename component',
              onTap: () => _renameObject(obj),
            ),
            _ObjectRowButton(
              icon: LucideIcons.trash2,
              color: ArsiranPalette.adapt(Color(0xFF64748B)),
              tooltip: 'Delete object',
              onTap: () {
                c.selectObjects([obj.id]);
                c.deleteSelected();
              },
            ),
          ],
        ),
      ),
    );

    final keyedRow = KeyedSubtree(
      key: _layerRowKey(obj.id),
      child: row,
    );
    final dragPayload = _LayerDragPayload(
      objectId: obj.id,
      layerId: obj.layerId,
    );
    final holdDraggable = LongPressDraggable<_LayerDragPayload>(
      data: dragPayload,
      rootOverlay: true,
      dragAnchorStrategy: (draggable, context, position) =>
          _layerDragAnchor,
      feedback: _buildLayerDragFeedback(obj),
      onDragStarted: _clearLayerPulse,
      childWhenDragging: Opacity(opacity: 0.35, child: row),
      child: Listener(
        onPointerDown: _onLayerRowPointerDown,
        onPointerMove: _onLayerRowPointerMove,
        onPointerUp: _onLayerRowPointerUp,
        onPointerCancel: _onLayerRowPointerCancel,
        child: keyedRow,
      ),
    );

    final dropRow = DragTarget<_LayerDragPayload>(
      onWillAcceptWithDetails: (details) {
        final payload = details.data;
        if (payload.objectId == obj.id) return false;
        if (payload.layerId != obj.layerId) return false;
        final plan = _layerRowDropPlan(payload, obj, layerObjs, details.offset);
        if (!plan.mask && !plan.reorder) return false;
        _updateLayerDropHint(obj.id, mask: plan.mask, above: plan.above);
        return true;
      },
      onMove: (details) {
        final plan = _layerRowDropPlan(
          details.data,
          obj,
          layerObjs,
          details.offset,
        );
        if (!plan.mask && !plan.reorder) return;
        _updateLayerDropHint(obj.id, mask: plan.mask, above: plan.above);
      },
      onLeave: (data) => _clearLayerDropHint(obj.id),
      onAcceptWithDetails: (details) {
        final plan = _layerRowDropPlan(
          details.data,
          obj,
          layerObjs,
          details.offset,
        );
        if (plan.mask) {
          c.clipObjectToTarget(details.data.objectId, obj.id);
        } else if (plan.reorder) {
          c.reorderObjectWithinLayer(
            details.data.objectId,
            obj.id,
            above: plan.above,
          );
        }
        _clearLayerDropHint(obj.id);
      },
      builder: (context, candidateData, rejectedData) {
        final hovering =
            candidateData.isNotEmpty && _layerDropTargetId == obj.id;
        if (hovering && _layerDropIsMask) {
          return DecoratedBox(
            decoration: BoxDecoration(
              color: ArsiranPalette.adapt(Color(0x2622D3EE)),
              border: Border.all(color: ArsiranPalette.adapt(Color(0xFF22D3EE))),
            ),
            child: holdDraggable,
          );
        }
        if (hovering) {
          final above = _layerDropAbove;
          return Stack(
            children: [
              holdDraggable,
              Positioned(
                left: 0,
                right: 0,
                top: above ? 0 : null,
                bottom: above ? null : 0,
                height: 3,
                child: IgnorePointer(
                  child: Container(
                    key: ValueKey(
                      'layer-reorder-indicator-${above ? 'above' : 'below'}-${obj.id}',
                    ),
                    margin: EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
            ],
          );
        }
        return holdDraggable;
      },
    );

    return [
      dropRow,
      if (!collapsed)
        for (final child in directChildren)
          ..._renderObjectRows(child, layerObjs, depth + 1),
    ];
  }
}

class _DividedSection extends StatelessWidget {
  const _DividedSection({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(bottom: 16),
      margin: EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: ArsiranPalette.adapt(Color(0x1AFFFFFF)))),
      ),
      child: child,
    );
  }
}

class _ValueSlider extends StatefulWidget {
  const _ValueSlider({
    this.sliderKey,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.display,
    required this.onChanged,
    this.displayBuilder,
    this.parseInput,
    this.small = false,
    this.emphasized = false,
  });

  final Key? sliderKey;
  final double? Function(String)? parseInput;
  final String label;
  final double value;
  final double min;
  final double max;
  final String display;
  final String Function(double value)? displayBuilder;
  final ValueChanged<double> onChanged;
  final bool small;
  final bool emphasized;

  @override
  State<_ValueSlider> createState() => _ValueSliderState();
}

class _ValueSliderState extends State<_ValueSlider> {
  double? _previewValue;

  String _displayFor(double value) {
    final builder = widget.displayBuilder;
    if (builder != null) return builder(value);
    final template = widget.display.trim();
    final match = RegExp(
      r'^\s*-?\d+(?:\.(\d+))?\s*([^\d\s]*)\s*$',
    ).firstMatch(template);
    if (match != null) {
      final decimals = match.group(1)?.length ?? 0;
      final suffix = match.group(2) ?? '';
      if (suffix == '%') return '${(value * 100).round()}%';
      if (suffix == 'px') return '${value.round()}px';
      if (decimals > 0) return '${value.toStringAsFixed(decimals)}$suffix';
      return '${value.round()}$suffix';
    }
    return widget.display;
  }

  void _handleDragValue(double? value) {
    if (!mounted) return;
    if (value == null) {
      if (_previewValue != null) setState(() => _previewValue = null);
    } else {
      setState(() => _previewValue = value);
    }
  }

  double? _parseDefaultInput(String raw) {
    var text = raw.trim();
    if (text.isEmpty) return null;
    final template = widget.display.trim();
    final match = RegExp(
      r'^\s*-?\d+(?:\.(\d+))?\s*([^\d\s]*)\s*$',
    ).firstMatch(template);
    final suffix = match?.group(2) ?? '';
    final isPercent = suffix == '%' || text.endsWith('%');
    if (text.endsWith('%')) {
      text = text.substring(0, text.length - 1).trim();
    } else if (suffix.isNotEmpty && text.toLowerCase().endsWith(suffix.toLowerCase())) {
      text = text.substring(0, text.length - suffix.length).trim();
    }
    final parsed = double.tryParse(text);
    if (parsed == null || !parsed.isFinite) return null;
    return isPercent ? parsed / 100 : parsed;
  }

  void _submitEditedValue(String raw) {
    final parsed = widget.parseInput?.call(raw) ?? _parseDefaultInput(raw);
    if (parsed == null || !parsed.isFinite) return;
    final safeMax = widget.max <= widget.min ? widget.min + 0.001 : widget.max;
    widget.onChanged(parsed.clamp(widget.min, safeMax).toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final safeMax = widget.max <= widget.min
        ? widget.min + 0.001
        : widget.max;
    final shownValue = _previewValue ?? widget.value;
    final valueStyle = TextStyle(
      fontSize: widget.small ? 11 : 12,
      color: _slate300,
      fontFamily: 'JetBrains Mono',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.label,
                style: TextStyle(
                  fontSize: widget.small ? 11 : 12,
                  fontWeight: widget.emphasized
                      ? FontWeight.w600
                      : FontWeight.w400,
                  color: widget.emphasized ? _slate300 : _slate400,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ),
            EditableValueText(
              display: _displayFor(shownValue),
              displayKey: ValueKey('slider-value-${widget.label}'),
              textStyle: valueStyle,
              onSubmitted: _submitEditedValue,
            ),
          ],
        ),
        SizedBox(height: 1),
        SizedBox(
          height: 28,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              activeTrackColor: _accent,
              inactiveTrackColor: ArsiranPalette.adapt(Color(0x33FFFFFF)),
              thumbColor: ArsiranPalette.white,
              thumbShape: RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: RoundSliderOverlayShape(overlayRadius: 14),
              trackShape: RoundedRectSliderTrackShape(),
            ),
            child: BatchedSlider(
              sliderKey: widget.sliderKey,
              value: widget.value.clamp(widget.min, safeMax),
              min: widget.min,
              max: safeMax,
              onDragValueChanged: _handleDragValue,
              onChanged: widget.onChanged,
            ),
          ),
        ),
      ],
    );
  }
}

class _LayerOpacityControl extends StatefulWidget {
  const _LayerOpacityControl({
    required this.name,
    required this.opacity,
    required this.onChanged,
  });

  final String name;
  final double opacity;
  final ValueChanged<double> onChanged;

  @override
  State<_LayerOpacityControl> createState() => _LayerOpacityControlState();
}

class _LayerOpacityControlState extends State<_LayerOpacityControl> {
  double? _preview;

  void _handleDrag(double? value) {
    if (!mounted) return;
    if (value == null) {
      if (_preview != null) setState(() => _preview = null);
    } else {
      setState(() => _preview = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final opacity = (_preview ?? widget.opacity).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${widget.name} Opacity',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: _slate300,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ),
            EditableValueText(
              display: '${(opacity * 100).round()}%',
              displayKey: ValueKey('slider-value-${widget.name} Opacity'),
              textStyle: TextStyle(
                fontSize: 12,
                color: _slate300,
                fontFamily: 'JetBrains Mono',
              ),
              onSubmitted: (raw) {
                var text = raw.trim();
                if (text.endsWith('%')) {
                  text = text.substring(0, text.length - 1).trim();
                }
                final parsed = double.tryParse(text);
                if (parsed == null || !parsed.isFinite) return;
                widget.onChanged((parsed / 100).clamp(0.0, 1.0).toDouble());
              },
            ),
          ],
        ),
        SizedBox(height: 4),
        _FlatSlider(
          value: widget.opacity.clamp(0, 1),
          min: 0,
          max: 1,
          onDragValueChanged: _handleDrag,
          onChanged: widget.onChanged,
        ),
      ],
    );
  }
}

class _FlatSlider extends StatelessWidget {
  const _FlatSlider({
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.onDragValueChanged,
  });

  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final ValueChanged<double?>? onDragValueChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 28,
      child: SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: 3,
          activeTrackColor: _accent,
          inactiveTrackColor: ArsiranPalette.adapt(Color(0x33FFFFFF)),
          thumbColor: ArsiranPalette.white,
          thumbShape: RoundSliderThumbShape(enabledThumbRadius: 7),
          overlayShape: RoundSliderOverlayShape(overlayRadius: 14),
        ),
        child: BatchedSlider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          onDragValueChanged: onDragValueChanged,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _EnabledButton extends StatelessWidget {
  const _EnabledButton({
    super.key,
    required this.enabled,
    required this.onTap,
  });

  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 36,
        padding: EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: enabled ? ArsiranPalette.adapt(Color(0x334F7DF3)) : ArsiranPalette.adapt(Color(0x0FFFFFFF)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          enabled ? 'Enabled' : 'None',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: enabled ? _accentSoft : _slate400,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
      ),
    );
  }
}

class _SegmentedGrid extends StatelessWidget {
  const _SegmentedGrid({
    required this.columns,
    required this.items,
    this.selectedLabelStyle = false,
    this.neutralSelected = false,
    this.outerRadius = 8,
    this.iconFor,
    this.trailingIconFor,
    this.lockedFor,
  });

  final int columns;
  final List<(String, bool, VoidCallback)> items;
  final bool selectedLabelStyle;
  final bool neutralSelected;
  final double outerRadius;
  final IconData? Function(String)? iconFor;
  final IconData? Function(String)? trailingIconFor;
  final bool Function(String)? lockedFor;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += columns) {
      final cells = <Widget>[];
      for (var col = 0; col < columns; col++) {
        if (i + col >= items.length) {
          cells.add(Expanded(child: SizedBox.shrink()));
          continue;
        }
        final (label, selected, onTap) = items[i + col];
        final icon = iconFor?.call(label);
        final trailingIcon = trailingIconFor?.call(label);
        final locked = lockedFor?.call(label) ?? false;
        final activeBg = neutralSelected && selected
            ? ArsiranPalette.adapt(Color(0x26FFFFFF))
            : _accent;
        final activeFg = neutralSelected && selected ? ArsiranPalette.adapt(Color(0xFFE2E8F0)) : ArsiranPalette.onAccent;
        cells.add(
          Expanded(
            child: Opacity(
              opacity: locked ? 0.55 : 1,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  constraints: BoxConstraints(minHeight: 34),
                  padding: EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? activeBg : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: icon != null
                      ? Icon(icon, size: 16, color: selected ? activeFg : _slate400)
                      : trailingIcon != null
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: selectedLabelStyle ? 12 : 12,
                                  fontWeight: selectedLabelStyle
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: selected ? activeFg : _slate400,
                                  fontFamily: 'Plus Jakarta Sans',
                                ),
                              ),
                            ),
                            SizedBox(width: 3),
                            Icon(
                              trailingIcon,
                              size: 11,
                              color: locked
                                  ? _slate400
                                  : (selected
                                        ? activeFg
                                        : ArsiranPalette.pro),
                            ),
                          ],
                        )
                      : Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: selectedLabelStyle ? 12 : 12,
                            fontWeight: selectedLabelStyle
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: selected ? activeFg : _slate400,
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                ),
              ),
            ),
          ),
        );
        if (col < columns - 1) cells.add(SizedBox(width: 4));
      }
      rows.add(Row(children: cells));
      if (i + columns < items.length) rows.add(SizedBox(height: 4));
    }
    return Container(
      padding: EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ArsiranPalette.adapt(Color(0x40000000)),
        borderRadius: BorderRadius.circular(outerRadius),
      ),
      child: Column(children: rows),
    );
  }
}

class _SwatchGrid extends StatelessWidget {
  const _SwatchGrid({
    super.key,
    required this.colors,
    required this.selected,
    required this.onTap,
    this.itemHeight = 28,
  });

  final List<String> colors;
  final String selected;
  final ValueChanged<String> onTap;
  final double itemHeight;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = (constraints.maxWidth - 6 * 4) / 5;
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final hex in colors)
              InkWell(
                onTap: () => onTap(hex),
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  width: itemWidth.clamp(16, double.infinity),
                  height: itemHeight,
                  decoration: BoxDecoration(
                    color: parseColor(hex),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: selected == hex.toUpperCase()
                          ? ArsiranPalette.white
                          : ArsiranPalette.adapt(Color(0x26FFFFFF)),
                    ),
                    boxShadow: selected == hex.toUpperCase()
                        ? [
                            BoxShadow(
                              color: _accent,
                              spreadRadius: 2,
                            ),
                          ]
                        : null,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ColorPreviewSquare extends StatelessWidget {
  const _ColorPreviewSquare({
    required this.color,
    required this.opacity,
    required this.onChanged,
    this.size = 44,
    this.controller,
  });

  final String color;
  final double opacity;
  final ValueChanged<String> onChanged;
  final double size;
  final StudioController? controller;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () async {
        final picked = await showColorPickerDialog(
          context,
          color,
          controller: controller,
        );
        if (picked != null && picked.isNotEmpty) onChanged(picked);
      },
      borderRadius: BorderRadius.circular(12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _CheckerPainter()),
              ColoredBox(
                color: parseColor(color).withValues(alpha: opacity.clamp(0, 1)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GradientStrip extends StatefulWidget {
  const _GradientStrip({
    required this.stops,
    required this.activeStopId,
    required this.onSelectStop,
    required this.onStopDragStart,
    required this.onStopDragUpdate,
    required this.onStopDragEnd,
    required this.onStopDragCancel,
  });

  final List<GradientStop> stops;
  final String? activeStopId;
  final ValueChanged<String> onSelectStop;
  final ValueChanged<String> onStopDragStart;
  final void Function(String id, double offset) onStopDragUpdate;
  final void Function(String id, double offset) onStopDragEnd;
  final ValueChanged<String> onStopDragCancel;

  @override
  State<_GradientStrip> createState() => _GradientStripState();
}

class _GradientStripState extends State<_GradientStrip> {
  String? _draggingStopId;
  double? _dragOffset;

  @override
  void didUpdateWidget(covariant _GradientStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_draggingStopId != null &&
        !widget.stops.any((s) => s.id == _draggingStopId)) {
      _draggingStopId = null;
      _dragOffset = null;
    }
  }

  void _updateDrag(String stopId, double dx, double usableWidth) {
    if (_draggingStopId != stopId) return;
    final current = _dragOffset ?? 0;
    final next = (current + dx / usableWidth).clamp(0.0, 1.0).toDouble();
    setState(() => _dragOffset = next);
    widget.onStopDragUpdate(stopId, next);
  }

  void _endDrag(String stopId, double fallbackOffset) {
    if (_draggingStopId != stopId) return;
    final finalOffset = _dragOffset ?? fallbackOffset;
    setState(() {
      _draggingStopId = null;
      _dragOffset = null;
    });
    widget.onStopDragEnd(stopId, finalOffset);
  }

  void _cancelDrag(String stopId) {
    if (_draggingStopId != stopId) return;
    setState(() {
      _draggingStopId = null;
      _dragOffset = null;
    });
    widget.onStopDragCancel(stopId);
  }

  @override
  Widget build(BuildContext context) {
    final sorted = widget.stops.isNotEmpty
        ? widget.stops
        : const <GradientStop>[];
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        const handleSize = 28.0;
        final usableWidth = math.max(1.0, width - handleSize);
        final displayStops = sorted
            .map((s) => s.id == _draggingStopId && _dragOffset != null
                ? s.copyWith(offset: _dragOffset)
                : s)
            .toList();
        final gradientStops = [...displayStops]
          ..sort((a, b) => a.offset.compareTo(b.offset));
        double pinLeft(double offset) =>
            (offset.clamp(0, 1) * usableWidth).toDouble();
        final activeId = _draggingStopId ?? widget.activeStopId;
        return SizedBox(
          height: 44,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                height: 36,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: ArsiranPalette.adapt(Color(0x26FFFFFF)),
                  ),
                  gradient: gradientStops.isEmpty
                      ? null
                      : LinearGradient(
                          colors: gradientStops
                              .map((s) => parseColor(s.color))
                              .toList(),
                          stops: gradientStops
                              .map((s) => s.offset.clamp(0, 1).toDouble())
                              .toList(),
                        ),
                ),
              ),
              for (final stop in displayStops)
                Positioned(
                  left: pinLeft(stop.offset),
                  top: 4,
                  child: GestureDetector(
                    key: ValueKey('gradient-stop-${stop.id}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => widget.onSelectStop(stop.id),
                    onHorizontalDragStart: (_) {
                      setState(() {
                        _draggingStopId = stop.id;
                        _dragOffset = stop.offset;
                      });
                      widget.onSelectStop(stop.id);
                      widget.onStopDragStart(stop.id);
                    },
                    onHorizontalDragUpdate: (details) =>
                        _updateDrag(stop.id, details.delta.dx, usableWidth),
                    onHorizontalDragEnd: (_) =>
                        _endDrag(stop.id, stop.offset),
                    onHorizontalDragCancel: () => _cancelDrag(stop.id),
                    child: Container(
                      width: handleSize,
                      height: handleSize,
                      decoration: BoxDecoration(
                        color: parseColor(stop.color),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: stop.id == activeId
                              ? ArsiranPalette.white
                              : ArsiranPalette.adapt(Color(0xFF0F172A)),
                          width: 2,
                        ),
                        boxShadow: stop.id == activeId
                            ? [
                                BoxShadow(color: _accent, spreadRadius: 2),
                              ]
                            : [
                                BoxShadow(
                                  color:
                                      ArsiranPalette.adapt(Color(0x66000000)),
                                  blurRadius: 6,
                                  offset: Offset(0, 2),
                                ),
                              ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _SmallPillButton extends StatelessWidget {
  const _SmallPillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.danger = false,
    this.disabled = false,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool danger;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: disabled ? 0.35 : 1,
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 32,
          padding: EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: danger ? ArsiranPalette.adapt(Color(0x26F43F5E)) : ArsiranPalette.adapt(Color(0x14FFFFFF)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: danger ? ArsiranPalette.adapt(Color(0xFFFDA4AF)) : _slate300,
                ),
                SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: danger ? ArsiranPalette.adapt(Color(0xFFFDA4AF)) : _slate300,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TintedAction extends StatelessWidget {
  const _TintedAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        constraints: BoxConstraints(minHeight: 40),
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: ArsiranPalette.adapt(Color(0x264F7DF3)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: _accentSoft),
            SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _accentSoft,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VioletAction extends StatelessWidget {
  const _VioletAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        constraints: BoxConstraints(minHeight: 40),
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: ArsiranPalette.adapt(Color(0x33A78BFA)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: ArsiranPalette.adapt(Color(0xFFC4B5FD))),
            SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: ArsiranPalette.adapt(Color(0xFFC4B5FD)),
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProBrushCategoryChip extends StatelessWidget {
  const _ProBrushCategoryChip({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active
              ? _accent
              : ArsiranPalette.adapt(Color(0x14FFFFFF)),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active
                ? _accent
                : ArsiranPalette.adapt(Color(0x1FFFFFFF)),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: active ? ArsiranPalette.onAccent : _slate300,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
      ),
    );
  }
}

class _ProBrushPresetCard extends StatelessWidget {
  const _ProBrushPresetCard({
    super.key,
    required this.preset,
    required this.selected,
    required this.locked,
    required this.onTap,
  });

  final ProBrushPreset preset;
  final bool selected;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final previewColor = selected
        ? _accentSoft
        : (locked ? _slate400 : _slate300);
    return Tooltip(
      message: preset.description,
      waitDuration: const Duration(milliseconds: 500),
      child: Opacity(
        opacity: locked ? 0.55 : 1,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.fromLTRB(6, 5, 6, 6),
            decoration: BoxDecoration(
              color: selected
                  ? ArsiranPalette.adapt(Color(0x334F7DF3))
                  : ArsiranPalette.adapt(Color(0x0DFFFFFF)),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected
                    ? _accentSoft
                    : ArsiranPalette.adapt(Color(0x14FFFFFF)),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 34,
                  child: ProBrushPreview(
                    preset: preset,
                    color: previewColor,
                    baseStrokeWidth: 4.1,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        preset.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                          color: selected ? ArsiranPalette.white : _slate300,
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    ),
                    if (locked) ...[
                      const SizedBox(width: 3),
                      Icon(LucideIcons.crown, size: 10, color: _slate400),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionActionButton extends StatelessWidget {
  const _SectionActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.violet = false,
    this.disabled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final bool violet;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final bg = violet
        ? ArsiranPalette.adapt(Color(0x33A78BFA))
        : active
            ? ArsiranPalette.adapt(Color(0x334F7DF3))
            : ArsiranPalette.adapt(Color(0x14FFFFFF));
    final fg = violet
        ? ArsiranPalette.adapt(Color(0xFFE9D5FF))
        : active
            ? _accentSoft
            : _slate200();
    final iconColor = violet ? ArsiranPalette.adapt(Color(0xFFC4B5FD)) : active ? _accentSoft : _slate300;
    return Opacity(
      opacity: disabled ? 0.35 : 1,
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: BoxConstraints(minHeight: 38),
          padding: EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(violet ? 12 : 10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: iconColor),
              SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: fg,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _slate200() => ArsiranPalette.adapt(Color(0xFFE2E8F0));
}

class _BooleanSectionButton extends StatelessWidget {
  const _BooleanSectionButton({
    required this.op,
    required this.disabled,
    required this.onTap,
  });

  final BooleanOpType op;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = switch (op) {
      BooleanOpType.union => 'Union',
      BooleanOpType.subtract => 'Subtract',
      BooleanOpType.intersect => 'Intersect',
      BooleanOpType.exclude => 'Exclude',
    };
    return Opacity(
      opacity: disabled ? 0.35 : 1,
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: BoxConstraints(minHeight: 42),
          padding: EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: ArsiranPalette.adapt(Color(0x14FFFFFF)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              BooleanIcon(op: op, size: 16, color: _accentSoft),
              SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: ArsiranPalette.adapt(Color(0xFFE2E8F0)),
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArrangeButton extends StatelessWidget {
  const _ArrangeButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 42,
        decoration: BoxDecoration(
          color: danger ? ArsiranPalette.adapt(Color(0x26F43F5E)) : ArsiranPalette.adapt(Color(0x0FFFFFFF)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 14,
              color: danger ? ArsiranPalette.adapt(Color(0xFFFDA4AF)) : _slate300,
            ),
            SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: danger ? ArsiranPalette.adapt(Color(0xFFFDA4AF)) : _slate300,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FontFamilyPickerButton extends StatelessWidget {
  const _FontFamilyPickerButton({
    required this.controller,
    required this.currentFamily,
    required this.onSelected,
  });

  final StudioController controller;
  final String currentFamily;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final manager = FontManager.instance;
    final displayName = manager.displayNameForStoredFamily(currentFamily);
    final previewFamily = cleanFontFamily(currentFamily);
    return InkWell(
      key: ValueKey('font-family-button'),
      onTap: () async {
        final chosen = await showFontCatalogDialog(
          context,
          currentFamily: currentFamily,
          controller: controller,
        );
        if (chosen != null && context.mounted) onSelected(chosen);
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 40,
        padding: EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: ArsiranPalette.adapt(Color(0x4D000000)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ArsiranPalette.adapt(Color(0x1FFFFFFF))),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ArsiranPalette.white,
                  fontFamily: previewFamily.isEmpty ? null : previewFamily,
                ),
              ),
            ),
            Icon(
              LucideIcons.chevronDown,
              size: 18,
              color: _muted,
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckerPainter extends CustomPainter {
  _CheckerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final cell = 8.0;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = ArsiranPalette.adapt(Color(0xFF242830)),
    );
    final light = Paint()..color = ArsiranPalette.adapt(Color(0xFF323742));
    for (var y = 0.0; y < size.height; y += cell) {
      for (var x = 0.0; x < size.width; x += cell) {
        if (((x + y) / cell).floor().isOdd) {
          canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), light);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ButtonContentEditor extends StatefulWidget {
  const _ButtonContentEditor({
    required this.controller,
    required this.obj,
  });

  final StudioController controller;
  final ButtonObject obj;

  @override
  State<_ButtonContentEditor> createState() => _ButtonContentEditorState();
}

class _ButtonContentEditorState extends State<_ButtonContentEditor> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.obj.content);
  }

  @override
  void didUpdateWidget(covariant _ButtonContentEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.obj.id != widget.obj.id) {
      _controller.text = widget.obj.content;
    } else if (_controller.text != widget.obj.content &&
        !_controller.selection.isValid) {
      _controller.text = widget.obj.content;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: const ValueKey('button-label-field'),
      controller: _controller,
      maxLines: 2,
      minLines: 1,
      style: TextStyle(
        fontSize: 12,
        color: ArsiranPalette.white,
        fontFamily: 'Plus Jakarta Sans',
      ),
      decoration: InputDecoration(
        hintText: 'Button label…',
        hintStyle: TextStyle(color: ArsiranPalette.adapt(Color(0xFF64748B))),
        filled: true,
        fillColor: ArsiranPalette.adapt(Color(0x4D000000)),
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: ArsiranPalette.adapt(Color(0x1FFFFFFF)),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _accent),
        ),
      ),
      onChanged: (value) {
        final current = widget.controller.doc.objects
            .where((o) => o.id == widget.obj.id)
            .firstOrNull;
        if (current is ButtonObject && !current.locked) {
          widget.controller.commitObjectChange(current.copyWith(content: value));
        }
      },
    );
  }
}

class TextContentEditor extends StatefulWidget {
  const TextContentEditor({
    super.key,
    required this.controller,
    required this.obj,
  });

  final StudioController controller;
  final TextObject obj;

  @override
  State<TextContentEditor> createState() => _TextContentEditorState();
}

class _TextContentEditorState extends State<TextContentEditor> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.obj.content);
  }

  @override
  void didUpdateWidget(covariant TextContentEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.obj.id != widget.obj.id) {
      _controller.text = widget.obj.content;
    } else if (_controller.text != widget.obj.content &&
        !_controller.selection.isValid) {
      _controller.text = widget.obj.content;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      maxLines: 2,
      minLines: 2,
      style: TextStyle(
        fontSize: 12,
        color: ArsiranPalette.white,
        fontFamily: 'Plus Jakarta Sans',
      ),
      decoration: InputDecoration(
        hintText: 'Enter text...',
        hintStyle: TextStyle(color: ArsiranPalette.adapt(Color(0xFF64748B))),
        filled: true,
        fillColor: ArsiranPalette.adapt(Color(0x4D000000)),
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: ArsiranPalette.adapt(Color(0x1FFFFFFF))),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _accent),
        ),
      ),
      onChanged: (value) {
        final current = widget.controller.doc.objects
            .where((o) => o.id == widget.obj.id)
            .firstOrNull;
        if (current is TextObject) {
          widget.controller.commitObjectChange(
            syncTextObjectDimensions(current.copyWith(content: value)),
          );
        }
      },
    );
  }
}

class _TinyBlendButton extends StatelessWidget {
  const _TinyBlendButton({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? _accent : ArsiranPalette.adapt(Color(0x0FFFFFFF)),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: active ? ArsiranPalette.onAccent : _slate400,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
      ),
    );
  }
}

class _LayerIconButton extends StatelessWidget {
  const _LayerIconButton({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: 38,
        height: 40,
        child: Icon(icon, size: 16, color: color),
      ),
    );
  }
}

class _LayerActionButton extends StatelessWidget {
  const _LayerActionButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.danger = false,
    this.disabled = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool danger;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: disabled ? 0.35 : 1,
        child: InkWell(
          onTap: disabled ? null : onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 38,
            height: 36,
            decoration: BoxDecoration(
              color: danger ? ArsiranPalette.adapt(Color(0x26F43F5E)) : ArsiranPalette.adapt(Color(0x0FFFFFFF)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              size: 15,
              color: danger ? ArsiranPalette.adapt(Color(0xFFFDA4AF)) : _slate300,
            ),
          ),
        ),
      ),
    );
  }
}

class _ObjectRowButton extends StatelessWidget {
  const _ObjectRowButton({
    super.key,
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: 28,
          height: 28,
          child: Icon(icon, size: 14, color: color),
        ),
      ),
    );
  }
}

class _TypeBadge extends StatelessWidget {
  const _TypeBadge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 52),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w500,
            color: color,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
      ),
    );
  }
}
