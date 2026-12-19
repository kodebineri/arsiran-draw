import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/boolean_ops.dart';
import '../core/brush_engine.dart' show brushTypeLabel;
import '../core/group_mask.dart';
import '../core/renderer.dart' show parseColor, resolvedGradient;
import '../core/units.dart';
import '../models/vector.dart';
import '../state/studio_controller.dart';
import 'artboard_limit_dialog.dart';
import 'boolean_icon.dart';
import 'context_menu.dart';
import 'export_dialog.dart';
import 'free_assets_dialogs.dart';
import 'image_fill_controls.dart';
import 'inspector_panel.dart';
import 'page_controls.dart';
import 'rename_dialog.dart';
import 'spiral_icon.dart';
import 'studio_canvas.dart';
import 'text_edit_dialog.dart';

const _bg = Color(0xFF111317);
const _panel = Color(0xFF191C23);
const _accent = Color(0xFF4F7DF3);
const _accentSoft = Color(0xFF7DA2FF);
const _muted = Color(0xFF94A3B8);

class StudioScreen extends StatefulWidget {
  const StudioScreen({super.key, required this.controller});

  final StudioController controller;

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  String? _rightTab;
  bool _rightTabInitialized = false;

  StudioController get c => widget.controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_rightTabInitialized) {
      _rightTabInitialized = true;
      _rightTab = MediaQuery.sizeOf(context).width >= 1024 ? 'style' : null;
    }
  }

  void _toggleRightTab(String tab) {
    setState(() => _rightTab = _rightTab == tab ? null : tab);
  }

  Future<void> _openDocumentModal() async {
    final result = await showDialog<_DocumentSettingsResult>(
      context: context,
      builder: (_) => _DocumentSettingsDialog(controller: c),
    );
    if (result == null) return;
    c.commitDoc(
      c.doc.copyWith(
        name: result.name,
        artboard: c.doc.artboard.copyWith(
          width: result.width,
          height: result.height,
          backgroundColor: result.backgroundColor,
          transparentBackground: result.transparent,
          unit: result.unit,
          dpi: result.dpi,
          rotationUnit: result.rotationUnit,
        ),
      ),
    );
    c.fitToScreen();
  }

  Future<void> _openExportDialog() async {
    final request = await showExportDialog(context, doc: c.doc);
    if (request == null) return;
    await c.exportArtwork(request.format, dpi: request.dpi);
  }

  Future<void> _openFreeAssetDialog() async {
    final result = await showFreeAssetDialog(context);
    if (!mounted || result == null) return;
    switch (result.kind) {
      case FreeAssetKind.icon:
        final icon = result.icon!;
        c.insertSvgIcon(icon.svg, name: icon.label);
      case FreeAssetKind.vector:
        final vector = result.vector!;
        c.insertSvgVector(vector.svg, name: vector.label);
      case FreeAssetKind.image:
        final image = result.image!;
        await c.insertImageFromUrl(image.imageUrl, image.title);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          SafeArea(
            child: Column(
              children: [
                _buildHeader(context),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 1024;
                      final panel = _rightTab == null
                          ? null
                          : InspectorPanel(controller: c, tab: _rightTab!);
                      final workspace = Row(
                        children: [
                          _ToolRail(
                            controller: c,
                            onInsertFreeAsset: _openFreeAssetDialog,
                          ),
                          Expanded(child: _buildCanvasArea()),
                          if (wide && panel != null)
                            SizedBox(width: 320, child: panel),
                        ],
                      );
                      if (wide || panel == null) return workspace;
                      return Stack(
                        children: [
                          workspace,
                          Positioned(
                            right: 0,
                            top: 0,
                            bottom: 0,
                            width: math.min(320, constraints.maxWidth * 0.86),
                            child: Material(
                              color: Colors.transparent,
                              elevation: 16,
                              shadowColor: const Color(0xCC000000),
                              child: panel,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          if (c.contextMenu != null)
            Positioned.fill(
              child: ContextMenuLayer(
                controller: c,
                onEditText: (obj) => editTextObjectDialog(context, c, obj),
                onRename: (obj) async {
                  final nextName = await showRenameDialog(
                    context,
                    title: obj is GroupObject
                        ? 'Rename Group'
                        : 'Rename Component',
                    initialValue: obj.name,
                  );
                  if (!mounted || nextName == null || nextName == obj.name) {
                    return;
                  }
                  final current = c.doc.objects
                      .where((o) => o.id == obj.id)
                      .firstOrNull;
                  if (current != null) {
                    c.commitObjectChange(current.copyBase(name: nextName));
                  }
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCanvasArea() {
    return Stack(
      children: [
        Positioned.fill(child: StudioCanvas(controller: c)),
        Positioned(
          left: 0,
          right: 0,
          bottom: 16,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: c.multiSelectMode
                  ? _MultiSelectBar(controller: c)
                  : _ContextBar(controller: c),
            ),
          ),
        ),
        if (c.activeTool == ToolId.fill)
          Positioned(
            top: 16,
            left: 16,
            child: _FillFloatingPanel(controller: c),
          ),
        Positioned(
          top: 16,
          right: 16,
          child: PageNavigator(controller: c),
        ),
      ],
    );
  }

  PreferredSizeWidget _buildHeader(BuildContext context) {
    return PreferredSize(
      preferredSize: const Size.fromHeight(56),
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: const BoxDecoration(
          color: _panel,
          border: Border(bottom: BorderSide(color: Color(0x1AFFFFFF))),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showLabels = constraints.maxWidth >= 640;
            final showBrand = constraints.maxWidth >= 900;
            return Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      _HeaderTextButton(
                        icon: LucideIcons.home,
                        label: null,
                        onTap: c.returnToWelcome,
                        tooltip: 'Saved Projects & New Project',
                      ),
                      if (showBrand) ...[
                        const SizedBox(width: 8),
                        const Text(
                          'Kromia',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: -0.3,
                            height: 1,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          '/',
                          style: TextStyle(
                            fontSize: 14,
                            color: Color(0xFF475569),
                            height: 1,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ] else
                        const SizedBox(width: 6),
                      Flexible(
                        child: _HeaderTextButton(
                          icon: LucideIcons.fileText,
                          label: c.doc.name,
                          onTap: _openDocumentModal,
                          tooltip: 'Document settings',
                          maxWidth: showBrand ? 230 : 140,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _HeaderTextButton(
                        icon: LucideIcons.download,
                        label: null,
                        onTap: _openExportDialog,
                        tooltip: 'Export artwork',
                        maxWidth: 110,
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _HeaderIconButton(
                      icon: LucideIcons.undo2,
                      tooltip: 'Undo',
                      enabled: c.historyPast.isNotEmpty,
                      onTap: c.undo,
                    ),
                    _HeaderIconButton(
                      icon: LucideIcons.redo2,
                      tooltip: 'Redo',
                      enabled: c.historyFuture.isNotEmpty,
                      onTap: c.redo,
                    ),
                    if (constraints.maxWidth >= 768) ...[
                      const SizedBox(width: 6),
                      Container(
                        width: 1,
                        height: 24,
                        color: const Color(0x1AFFFFFF),
                        margin: const EdgeInsets.only(right: 6),
                      ),
                      _HeaderIconButton(
                        key: const ValueKey('toggle-rulers'),
                        icon: LucideIcons.ruler,
                        tooltip: 'Toggle Rulers & Guides',
                        active: c.showRulers,
                        compact: true,
                        onTap: () => c.setShowRulers(!c.showRulers),
                      ),
                      _HeaderIconButton(
                        icon: LucideIcons.grid3x3,
                        tooltip: 'Toggle Grid',
                        active: c.showGrid,
                        compact: true,
                        onTap: () => c.setShowGrid(!c.showGrid),
                      ),
                      _HeaderIconButton(
                        icon: LucideIcons.magnet,
                        tooltip: 'Toggle Smart Snap',
                        active: c.snapEnabled,
                        compact: true,
                        onTap: () {
                          final next = !c.snapEnabled;
                          c.setSnapEnabled(next);
                          c.showToast(
                            next ? 'Smart Snap On' : 'Smart Snap Off',
                          );
                        },
                      ),
                      _HeaderIconButton(
                        icon: LucideIcons.zoomOut,
                        tooltip: 'Zoom Out',
                        compact: true,
                        onTap: () => c.zoomBy(0.85),
                      ),
                      InkWell(
                        onTap: () => c.fitToScreen(),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          height: 40,
                          constraints: const BoxConstraints(minWidth: 54),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          alignment: Alignment.center,
                          child: ValueListenableBuilder<int>(
                            valueListenable: c.canvasRepaint,
                            builder: (context, _, _) => Text(
                              '${(c.viewport.zoom * 100).round()}%',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFFCBD5E1),
                                fontFamily: 'JetBrains Mono',
                              ),
                            ),
                          ),
                        ),
                      ),
                      _HeaderIconButton(
                        icon: LucideIcons.zoomIn,
                        tooltip: 'Zoom In',
                        compact: true,
                        onTap: () => c.zoomBy(1.18),
                      ),
                      _HeaderIconButton(
                        icon: LucideIcons.maximize2,
                        tooltip: 'Fit to Screen',
                        compact: true,
                        onTap: () => c.fitToScreen(),
                      ),
                    ],
                  ],
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _PanelToggle(
                      key: const ValueKey('panel-toggle-style'),
                      icon: LucideIcons.slidersHorizontal,
                      label: showLabels ? 'Style' : null,
                      active: _rightTab == 'style',
                      onTap: () => _toggleRightTab('style'),
                    ),
                    const SizedBox(width: 6),
                    _PanelToggle(
                      key: const ValueKey('panel-toggle-layers'),
                      icon: LucideIcons.layers,
                      label: showLabels ? 'Layers' : null,
                      active: _rightTab == 'layers',
                      onTap: () => _toggleRightTab('layers'),
                    ),
                    const SizedBox(width: 6),
                    _PanelToggle(
                      key: const ValueKey('panel-toggle-palette'),
                      icon: LucideIcons.palette,
                      label: showLabels ? 'Palette' : null,
                      active: _rightTab == 'palette',
                      onTap: () => _toggleRightTab('palette'),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DocumentSettingsResult {
  const _DocumentSettingsResult({
    required this.name,
    required this.width,
    required this.height,
    required this.backgroundColor,
    required this.transparent,
    required this.unit,
    required this.dpi,
    required this.rotationUnit,
  });

  final String name;
  final double width;
  final double height;
  final String backgroundColor;
  final bool transparent;
  final LengthUnit unit;
  final double dpi;
  final RotationUnit rotationUnit;
}

class _DocumentSettingsDialog extends StatefulWidget {
  const _DocumentSettingsDialog({required this.controller});

  final StudioController controller;

  @override
  State<_DocumentSettingsDialog> createState() =>
      _DocumentSettingsDialogState();
}

class _DocumentSettingsDialogState extends State<_DocumentSettingsDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _widthController;
  late final TextEditingController _heightController;
  late final TextEditingController _bgController;
  late final TextEditingController _dpiController;
  late bool _transparent;
  late LengthUnit _unit;
  late RotationUnit _rotationUnit;

  @override
  void initState() {
    super.initState();
    final doc = widget.controller.doc;
    final artboard = doc.artboard;
    _unit = artboard.unit;
    _rotationUnit = artboard.rotationUnit;
    _nameController = TextEditingController(text: doc.name);
    _widthController = TextEditingController(
      text: formatDimensionValue(
        unitValueFromPxForDisplay(
          artboard.width,
          artboard.unit,
          dpi: artboard.dpi,
        ),
      ),
    );
    _heightController = TextEditingController(
      text: formatDimensionValue(
        unitValueFromPxForDisplay(
          artboard.height,
          artboard.unit,
          dpi: artboard.dpi,
        ),
      ),
    );
    _bgController = TextEditingController(
      text: artboard.backgroundColor.toUpperCase(),
    );
    _dpiController = TextEditingController(
      text: formatDimensionValue(sanitizeDpi(artboard.dpi)),
    );
    _transparent = artboard.transparentBackground;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    _bgController.dispose();
    _dpiController.dispose();
    super.dispose();
  }

  double _currentDpi() {
    final parsed = double.tryParse(_dpiController.text.trim());
    return sanitizeDpi(parsed ?? widget.controller.doc.artboard.dpi);
  }

  double? _currentPxWidth() {
    final value = double.tryParse(_widthController.text.trim());
    if (value == null || !value.isFinite || value <= 0) return null;
    return pxFromUnit(value, _unit, dpi: _currentDpi());
  }

  double? _currentPxHeight() {
    final value = double.tryParse(_heightController.text.trim());
    if (value == null || !value.isFinite || value <= 0) return null;
    return pxFromUnit(value, _unit, dpi: _currentDpi());
  }

  void _selectUnit(LengthUnit next) {
    if (next == _unit) return;
    final dpi = _currentDpi();
    final doc = widget.controller.doc;
    final widthRaw = double.tryParse(_widthController.text.trim());
    final heightRaw = double.tryParse(_heightController.text.trim());
    final pxW = widthRaw == null
        ? doc.artboard.width
        : pxFromUnit(widthRaw, _unit, dpi: dpi);
    final pxH = heightRaw == null
        ? doc.artboard.height
        : pxFromUnit(heightRaw, _unit, dpi: dpi);
    _widthController.text = formatDimensionValue(
      unitValueFromPxForDisplay(pxW, next, dpi: dpi),
    );
    _heightController.text = formatDimensionValue(
      unitValueFromPxForDisplay(pxH, next, dpi: dpi),
    );
    setState(() => _unit = next);
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    TextInputType? keyboard,
    bool mono = false,
    ValueKey<String>? fieldKey,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFFCBD5E1),
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: fieldKey,
          controller: controller,
          keyboardType: keyboard,
          onChanged: (_) => setState(() {}),
          style: TextStyle(
            fontSize: 13,
            color: Colors.white,
            fontFamily: mono ? 'JetBrains Mono' : 'Plus Jakarta Sans',
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: const Color(0x4D000000),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 11,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0x1FFFFFFF)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _accent),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _apply() async {
    final doc = widget.controller.doc;
    final dpi = _currentDpi();
    final widthRaw =
        double.tryParse(_widthController.text.trim()) ??
        unitFromPx(doc.artboard.width, _unit, dpi: dpi);
    final heightRaw =
        double.tryParse(_heightController.text.trim()) ??
        unitFromPx(doc.artboard.height, _unit, dpi: dpi);
    final widthPxRaw = pxFromUnit(widthRaw, _unit, dpi: dpi);
    final heightPxRaw = pxFromUnit(heightRaw, _unit, dpi: dpi);
    if (widthRaw <= 0 ||
        heightRaw <= 0 ||
        widthPxRaw < minArtboardPixels ||
        widthPxRaw > maxArtboardPixels ||
        heightPxRaw < minArtboardPixels ||
        heightPxRaw > maxArtboardPixels) {
      await showArtboardSizeLimitDialog(
        context,
        unit: _unit,
        dpi: dpi,
        detail:
            'The current document width or height is outside the supported canvas range.',
      );
      if (!mounted) return;
      return;
    }
    final widthPx = widthPxRaw.roundToDouble();
    final heightPx = heightPxRaw.roundToDouble();
    final bg = _bgController.text.trim();
    Navigator.of(context).pop(
      _DocumentSettingsResult(
        name: _nameController.text.trim().isEmpty
            ? doc.name
            : _nameController.text.trim(),
        width: widthPx,
        height: heightPx,
        backgroundColor: bg.isEmpty ? doc.artboard.backgroundColor : bg,
        transparent: _transparent,
        unit: _unit,
        dpi: dpi,
        rotationUnit: _rotationUnit,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pxW = _currentPxWidth();
    final pxH = _currentPxHeight();
    final dpi = _currentDpi();
    final summary = pxW == null || pxH == null
        ? 'Enter valid dimensions'
        : '≈ ${pxW.round().clamp(1, 99999)} × ${pxH.round().clamp(1, 99999)} px at ${dpi.round()} DPI';

    return AlertDialog(
      backgroundColor: _panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0x1FFFFFFF)),
      ),
      title: const Text(
        'Document Settings',
        style: TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          fontFamily: 'Plus Jakarta Sans',
        ),
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field('Project Name', _nameController),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _field(
                      'Width (${_unit.label})',
                      _widthController,
                      keyboard: TextInputType.number,
                      mono: true,
                      fieldKey: const ValueKey('document-width-field'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _field(
                      'Height (${_unit.label})',
                      _heightController,
                      keyboard: TextInputType.number,
                      mono: true,
                      fieldKey: const ValueKey('document-height-field'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Length Unit',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFCBD5E1),
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            for (final unit in LengthUnit.values) ...[
                              Expanded(
                                child: _DocumentUnitButton(
                                  key: ValueKey('document-unit-${unit.name}'),
                                  label: unit.label,
                                  selected: _unit == unit,
                                  onTap: () => _selectUnit(unit),
                                ),
                              ),
                              if (unit != LengthUnit.inch)
                                const SizedBox(width: 6),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  SizedBox(
                    width: 128,
                    child: _field(
                      'Resolution (DPI)',
                      _dpiController,
                      keyboard: TextInputType.number,
                      mono: true,
                      fieldKey: const ValueKey('document-dpi-field'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                summary,
                style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFF94A3B8),
                  fontFamily: 'JetBrains Mono',
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Max per side: ${formatArtboardLimitValue(maxArtboardPixels, _unit, dpi: dpi)} (${maxArtboardPixels.round()} px)',
                key: const ValueKey('document-max-size-hint'),
                style: const TextStyle(
                  fontSize: 10.5,
                  color: Color(0xFF94A3B8),
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              const SizedBox(height: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Rotation Unit',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFCBD5E1),
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      for (final unit in RotationUnit.values) ...[
                        Expanded(
                          child: _DocumentUnitButton(
                            key: ValueKey(
                              'document-rotation-unit-${unit.name}',
                            ),
                            label: unit.label,
                            selected: _rotationUnit == unit,
                            onTap: () => setState(() => _rotationUnit = unit),
                          ),
                        ),
                        if (unit != RotationUnit.rad) const SizedBox(width: 6),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _field('Background Hex', _bgController),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Transparent Artboard',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFFCBD5E1),
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ),
                  Switch(
                    value: _transparent,
                    activeThumbColor: Colors.white,
                    activeTrackColor: _accent,
                    inactiveThumbColor: const Color(0xFFCBD5E1),
                    inactiveTrackColor: const Color(0x33FFFFFF),
                    trackOutlineColor: const WidgetStatePropertyAll(
                      Colors.transparent,
                    ),
                    onChanged: (v) => setState(() => _transparent = v),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            foregroundColor: _muted,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('document-apply'),
          onPressed: _apply,
          style: FilledButton.styleFrom(
            backgroundColor: _accent,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text('Apply Changes'),
        ),
      ],
    );
  }
}

class _DocumentUnitButton extends StatelessWidget {
  const _DocumentUnitButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF4F7DF3) : const Color(0x40000000),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? _accent : const Color(0x1FFFFFFF),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : const Color(0xFFCBD5E1),
            fontFamily: 'JetBrains Mono',
          ),
        ),
      ),
    );
  }
}

class _HeaderTextButton extends StatelessWidget {
  const _HeaderTextButton({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.tooltip,
    this.maxWidth,
  });

  final IconData icon;
  final String? label;
  final VoidCallback onTap;
  final String tooltip;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth ?? 220),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: const Color(0x12FFFFFF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: _accentSoft),
                if (label != null) ...[
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      label!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFFE2E8F0),
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onTap,
    this.enabled = true,
    this.active = false,
    this.compact = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool enabled;
  final bool active;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 40.0 : 44.0;
    final button = Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: active ? const Color(0x334F7DF3) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            size: compact ? 17 : 20,
            color: active
                ? _accentSoft
                : (enabled ? const Color(0xFFCBD5E1) : const Color(0xFF475569)),
          ),
        ),
      ),
    );
    return Opacity(opacity: enabled ? 1 : 0.35, child: button);
  }
}

class _PanelToggle extends StatelessWidget {
  const _PanelToggle({
    super.key,
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String? label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: active ? _accent : const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(12),
          boxShadow: active
              ? const [
                  BoxShadow(
                    color: Color(0x4D4F7DF3),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: active ? Colors.white : const Color(0xFFE2E8F0),
            ),
            if (label != null) ...[
              const SizedBox(width: 6),
              Text(
                label!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: active ? Colors.white : const Color(0xFFE2E8F0),
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FillFloatingPanel extends StatelessWidget {
  const _FillFloatingPanel({required this.controller});

  final StudioController controller;

  static const _fillStyles = <(FillType, String)>[
    (FillType.solid, 'Solid'),
    (FillType.image, 'Image'),
    (FillType.linear, 'Linear'),
    (FillType.radial, 'Radial'),
    (FillType.reflect, 'Reflect'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final style = c.activeStyle;
    final fillType = style.fillType;
    final transparency = (1 - style.fillOpacity).clamp(0.0, 1.0);
    final panelWidth = math.max(
      200.0,
      math.min(268.0, MediaQuery.sizeOf(context).width - 100),
    );

    return Container(
      key: const ValueKey('fill-floating-panel'),
      width: panelWidth,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xF2191C23),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x1FFFFFFF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x73000000),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.paintBucket, size: 16, color: _accentSoft),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Fill',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
              const Flexible(
                child: Text(
                  'Tap an object to fill',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: _muted,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Tooltip(
                message: 'Close fill panel',
                child: InkWell(
                  key: const ValueKey('fill-panel-close'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => c.setTool(ToolId.select),
                  child: const SizedBox(
                    width: 26,
                    height: 26,
                    child: Icon(LucideIcons.x, size: 15, color: _muted),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Fill Color',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _muted,
              fontFamily: 'Plus Jakarta Sans',
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              InkWell(
                key: const ValueKey('fill-panel-color'),
                borderRadius: BorderRadius.circular(10),
                onTap: () async {
                  final picked = await showColorPickerDialog(
                    context,
                    style.fillColor,
                  );
                  if (picked != null && picked.isNotEmpty) {
                    c.updateActiveStyle(fillColor: picked);
                  }
                },
                child: Container(
                  width: 38,
                  height: 32,
                  decoration: BoxDecoration(
                    color: parseColor(style.fillColor)
                        .withValues(alpha: style.fillOpacity.clamp(0.0, 1.0)),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0x33FFFFFF)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  style.fillColor.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFFCBD5E1),
                    fontFamily: 'JetBrains Mono',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Fill Style',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _muted,
              fontFamily: 'Plus Jakarta Sans',
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < _fillStyles.length; i++) ...[
                Expanded(
                  child: _FillStyleChip(
                    key: ValueKey('fill-panel-style-${_fillStyles[i].$1.name}'),
                    label: _fillStyles[i].$2,
                    active: fillType == _fillStyles[i].$1,
                    onTap: () {
                      final type = _fillStyles[i].$1;
                      if (type == FillType.image) {
                        c.updateActiveStyle(
                          fillType: FillType.image,
                          fillEnabled: true,
                          clearGradient: true,
                        );
                      } else {
                        c.updateActiveStyle(
                          fillType: type,
                          fillGradient: type == FillType.solid
                              ? null
                              : resolvedGradient(style),
                          clearGradient: type == FillType.solid,
                        );
                      }
                    },
                  ),
                ),
                if (i < _fillStyles.length - 1) const SizedBox(width: 4),
              ],
            ],
          ),
          if (fillType == FillType.image) ...[
            const SizedBox(height: 10),
            ImageFillControls(
              key: const ValueKey('fill-panel-image-controls'),
              controller: c,
              showUseSelected: true,
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Fill Transparency',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _muted,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
              Text(
                '${(transparency * 100).round()}%',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFFCBD5E1),
                  fontFamily: 'JetBrains Mono',
                ),
              ),
            ],
          ),
          SizedBox(
            height: 28,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                activeTrackColor: _accent,
                inactiveTrackColor: const Color(0x33FFFFFF),
                thumbColor: Colors.white,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              ),
              child: Slider(
                key: const ValueKey('fill-panel-transparency'),
                value: transparency,
                min: 0,
                max: 1,
                onChanged: (v) => c.updateActiveStyle(fillOpacity: 1 - v),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FillStyleChip extends StatelessWidget {
  const _FillStyleChip({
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
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? _accent : const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: active ? _accent : const Color(0x1FFFFFFF)),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: active ? Colors.white : const Color(0xFFCBD5E1),
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
      ),
    );
  }
}

class _ToolRail extends StatelessWidget {
  const _ToolRail({
    required this.controller,
    this.onInsertFreeAsset,
  });

  final StudioController controller;
  final VoidCallback? onInsertFreeAsset;

  static const _tools = <(ToolId, IconData, String)>[
    (ToolId.select, LucideIcons.mousePointer2, 'Select'),
    (ToolId.node, LucideIcons.spline, 'Edit Curve'),
    (ToolId.pen, LucideIcons.penTool, 'Pen Tool'),
    (ToolId.pencil, LucideIcons.pencil, 'Pencil'),
    (ToolId.brush, LucideIcons.brush, 'Brush'),
    (ToolId.rect, LucideIcons.square, 'Rectangle'),
    (ToolId.ellipse, LucideIcons.circle, 'Ellipse'),
    (ToolId.polygon, LucideIcons.hexagon, 'Polygon'),
    (ToolId.star, LucideIcons.star, 'Star'),
    (ToolId.spiral, LucideIcons.refreshCcw, 'Spiral'),
    (ToolId.line, LucideIcons.minus, 'Line'),
    (ToolId.text, LucideIcons.type, 'Text'),
    (ToolId.fill, LucideIcons.paintBucket, 'Fill'),
    (ToolId.eyedropper, LucideIcons.pipette, 'Sample'),
    (ToolId.pan, LucideIcons.hand, 'Pan'),
  ];

  Widget _toolButton(
    ToolId tool,
    IconData icon,
    String label, {
    VoidCallback? onTap,
  }) {
    final active = onTap == null && controller.activeTool == tool;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Tooltip(
        message: label,
        waitDuration: const Duration(milliseconds: 400),
        child: InkWell(
          onTap: onTap ?? () => controller.setTool(tool),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: active ? _accent : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              boxShadow: active
                  ? const [
                      BoxShadow(
                        color: Color(0x4D4F7DF3),
                        blurRadius: 10,
                        offset: Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: tool == ToolId.spiral
                ? SpiralIcon(
                    size: 20,
                    color: active ? Colors.white : const Color(0xFFCBD5E1),
                  )
                : Icon(
                    icon,
                    size: 20,
                    color: active ? Colors.white : const Color(0xFFCBD5E1),
                  ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 60,
      decoration: const BoxDecoration(
        color: Color(0xF2191C23),
        border: Border(right: BorderSide(color: Color(0x1AFFFFFF))),
      ),
      child: Column(
        children: [
          Expanded(
            child: _ToolListScroller(
              child: Column(
                children: [
                  for (final (tool, icon, label) in _tools) ...[
                    _toolButton(tool, icon, label),
                    if (tool == ToolId.text) ...[
                      _toolButton(
                        ToolId.select,
                        LucideIcons.imagePlus,
                        'Insert Image',
                        onTap: controller.importImages,
                      ),
                      _toolButton(
                        ToolId.select,
                        LucideIcons.boxes,
                        'Insert Free Asset',
                        onTap: onInsertFreeAsset,
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0x1AFFFFFF))),
            ),
            child: Column(
              children: [
                _ModifierButton(
                  icon: LucideIcons.lock,
                  label: '1:1',
                  active: controller.constrainMode,
                  activeColor: const Color(0xFFFCD34D),
                  activeBackground: const Color(0x33F59E0B),
                  activeBorder: const Color(0x80F59E0B),
                  tooltip: 'Lock 1:1 Aspect & 45° Angles',
                  onTap: () {
                    final next = !controller.constrainMode;
                    controller.setConstrainMode(next);
                    controller.showToast(
                      next ? '1:1 & 45° Constrain On' : 'Constrain Off',
                    );
                  },
                ),
                const SizedBox(height: 6),
                _ModifierButton(
                  icon: LucideIcons.tablet,
                  label: 'Pen',
                  active: controller.stylusOnlyDraw,
                  activeColor: const Color(0xFF6EE7B7),
                  activeBackground: const Color(0x3310B981),
                  activeBorder: const Color(0x806EE7B7),
                  tooltip: controller.stylusOnlyDraw
                      ? 'Stylus-Only Draw Active (Touch pans canvas)'
                      : 'Finger + Stylus Draw Active',
                  onTap: () {
                    final next = !controller.stylusOnlyDraw;
                    controller.setStylusOnlyDraw(next);
                    controller.showToast(
                      next ? 'Stylus-Only Draw Active' : 'Touch + Stylus Draw',
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolListScroller extends StatefulWidget {
  const _ToolListScroller({required this.child});

  final Widget child;

  @override
  State<_ToolListScroller> createState() => _ToolListScrollerState();
}

class _ToolListScrollerState extends State<_ToolListScroller> {
  final ScrollController _scrollController = ScrollController();
  bool _canScrollUp = false;
  bool _canScrollDown = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_syncScrollHints);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncScrollHints());
  }

  @override
  void dispose() {
    _scrollController.removeListener(_syncScrollHints);
    _scrollController.dispose();
    super.dispose();
  }

  void _syncScrollHints() {
    if (!mounted || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    final up = position.pixels > 4;
    final down =
        position.maxScrollExtent > 4 &&
        position.pixels < position.maxScrollExtent - 4;
    if (up != _canScrollUp || down != _canScrollDown) {
      setState(() {
        _canScrollUp = up;
        _canScrollDown = down;
      });
    }
  }

  Widget _hint({required bool top}) {
    final colors = top
        ? const [Color(0xF2191C23), Color(0x00191C23)]
        : const [Color(0x00191C23), Color(0xF2191C23)];
    return Container(
      key: ValueKey(top ? 'tool-rail-scroll-up' : 'tool-rail-scroll-down'),
      height: 40,
      alignment: top ? Alignment.topCenter : Alignment.bottomCenter,
      padding: EdgeInsets.only(top: top ? 3 : 0, bottom: top ? 0 : 3),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ),
      ),
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: _accent,
          shape: BoxShape.circle,
          boxShadow: const [
            BoxShadow(
              color: Color(0x664F7DF3),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Icon(
          top ? LucideIcons.chevronUp : LucideIcons.chevronDown,
          size: 14,
          color: Colors.white,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncScrollHints());
    return Stack(
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: (_) {
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => _syncScrollHints(),
            );
            return false;
          },
          child: SingleChildScrollView(
            key: const ValueKey('tool-rail-scroll'),
            controller: _scrollController,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            child: widget.child,
          ),
        ),
        if (_canScrollUp)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(child: _hint(top: true)),
          ),
        if (_canScrollDown)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(child: _hint(top: false)),
          ),
      ],
    );
  }
}

class _ModifierButton extends StatelessWidget {
  const _ModifierButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.activeColor,
    required this.activeBackground,
    required this.activeBorder,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final Color activeColor;
  final Color activeBackground;
  final Color activeBorder;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: active ? activeBackground : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? activeBorder : Colors.transparent,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: active ? activeColor : _muted),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: label == 'Pen' ? 9.5 : 10,
                  fontWeight: FontWeight.w600,
                  color: active ? activeColor : _muted,
                  height: 1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FloatingPill extends StatelessWidget {
  const _FloatingPill({
    required this.children,
    this.accentBorder = false,
    this.groupBorder = false,
  });

  final List<Widget> children;
  final bool accentBorder;
  final bool groupBorder;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 1000),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xF2191C23),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: accentBorder
              ? const Color(0x994F7DF3)
              : groupBorder
              ? const Color(0x80A78BFA)
              : const Color(0x1FFFFFFF),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x73000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.label,
    required this.onTap,
    this.icon,
    this.customIcon,
    this.active = false,
    this.primary = false,
    this.danger = false,
    this.violet = false,
    this.disabled = false,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final Widget? customIcon;
  final bool active;
  final bool primary;
  final bool danger;
  final bool violet;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    Color background = const Color(0x14FFFFFF);
    Color foreground = const Color(0xFFE2E8F0);
    Color iconColor = _accentSoft;
    if (primary || active) {
      background = _accent;
      foreground = Colors.white;
      iconColor = Colors.white;
    } else if (danger) {
      background = const Color(0x26F43F5E);
      foreground = const Color(0xFFFDA4AF);
      iconColor = const Color(0xFFFDA4AF);
    } else if (violet) {
      background = const Color(0x33A78BFA);
      foreground = const Color(0xFFE9D5FF);
      iconColor = const Color(0xFFC4B5FD);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Opacity(
        opacity: disabled ? 0.35 : 1,
        child: InkWell(
          onTap: disabled ? null : onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (customIcon != null) ...[
                  customIcon!,
                  const SizedBox(width: 6),
                ] else if (icon != null) ...[
                  Icon(icon, size: 15, color: iconColor),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: foreground,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ContextBar extends StatelessWidget {
  const _ContextBar({required this.controller});

  final StudioController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final pen = c.penDraft;
    final selected = c.selectedObjects;
    final selectedObj = c.selectedObject;
    final tool = c.activeTool;

    if (c.multiSelectMode) return const SizedBox.shrink();

    if (pen != null && tool == ToolId.pen && pen.nodes.isNotEmpty) {
      return _FloatingPill(
        children: [
          _monoText(
            '${pen.nodes.length} pt${pen.nodes.length == 1 ? '' : 's'}',
          ),
          if (pen.nodes.length >= 2)
            _BarButton(
              label: 'Close Path',
              icon: LucideIcons.check,
              primary: true,
              onTap: () => c.finishPen(true),
            ),
          if (pen.nodes.length >= 2)
            _BarButton(label: 'Finish Open', onTap: () => c.finishPen(false)),
          _BarButton(
            label: 'Undo Pt',
            icon: LucideIcons.undo2,
            onTap: () => c.undoPenPoint(),
          ),
          _BarButton(
            label: '',
            icon: LucideIcons.x,
            danger: true,
            onTap: () => c.setPenDraft(null),
          ),
        ],
      );
    }

    if (tool == ToolId.brush) {
      return _FloatingPill(
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 6, right: 2),
            child: Icon(LucideIcons.brush, size: 15, color: _accentSoft),
          ),
          _monoText(
            c.activeBrush == BrushType.custom
                ? c.customBrushName
                : '${brushTypeLabel(c.activeBrush)} Brush',
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              'Choose brush presets, color, size & smoothing in Style',
              style: TextStyle(fontSize: 11.5, color: _muted),
            ),
          ),
        ],
      );
    }

    if (tool == ToolId.text) {
      return _FloatingPill(
        children: [
          _BarButton(
            label: 'Non-Framed',
            icon: LucideIcons.type,
            active: c.defaultTextMode == TextMode.point,
            onTap: () => c.setDefaultTextMode(TextMode.point),
          ),
          _BarButton(
            label: 'Framed Text',
            icon: LucideIcons.square,
            active: c.defaultTextMode == TextMode.frame,
            onTap: () => c.setDefaultTextMode(TextMode.frame),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              c.defaultTextMode == TextMode.point
                  ? 'Tap to type · Drag for frame'
                  : 'Tap or drag box to frame text',
              style: const TextStyle(fontSize: 11.5, color: _muted),
            ),
          ),
        ],
      );
    }

    if (tool == ToolId.node && selectedObj != null) {
      if (selectedObj is TextObject) {
        return _FloatingPill(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: const Text(
                'Text element',
                style: TextStyle(fontSize: 12, color: Color(0xFFCBD5E1)),
              ),
            ),
            _BarButton(
              label: 'Edit Text',
              icon: LucideIcons.type,
              primary: true,
              onTap: () => editTextObjectDialog(context, c, selectedObj),
            ),
          ],
        );
      }
      if (selectedObj is ImageObject) {
        return const _FloatingPill(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                'Use Select tool to resize, rotate, or clip image',
                style: TextStyle(fontSize: 12, color: Color(0xFFCBD5E1)),
              ),
            ),
          ],
        );
      }
      if (selectedObj is GroupObject) {
        return _FloatingPill(
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                'Group container',
                style: TextStyle(fontSize: 12, color: Color(0xFFCBD5E1)),
              ),
            ),
            _BarButton(
              label: 'Ungroup',
              icon: LucideIcons.ungroup,
              violet: true,
              onTap: c.ungroupSelected,
            ),
          ],
        );
      }
      if (selectedObj is! PathObject) {
        return _FloatingPill(
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                'Convert shape to Bezier nodes to edit curves',
                style: TextStyle(fontSize: 12, color: Color(0xFFCBD5E1)),
              ),
            ),
            _BarButton(
              label: 'Convert to Curve',
              icon: LucideIcons.spline,
              primary: true,
              onTap: c.convertSelectedToCurve,
            ),
          ],
        );
      }
      final pathObj = selectedObj;
      final node = pathObj.nodes
          .where((n) => n.id == c.selectedNodeId)
          .firstOrNull;
      return _FloatingPill(
        children: [
          if (node != null) ...[
            _BarButton(
              label: 'Corner',
              icon: LucideIcons.cornerDownRight,
              active: node.mode == NodeHandleMode.corner,
              onTap: () => c.changeSelectedNodeMode(NodeHandleMode.corner),
            ),
            _BarButton(
              label: 'Smooth',
              icon: LucideIcons.gitCommitHorizontal,
              active: node.mode == NodeHandleMode.smooth,
              onTap: () => c.changeSelectedNodeMode(NodeHandleMode.smooth),
            ),
            _BarButton(
              label: 'Symmetric',
              icon: LucideIcons.spline,
              active: node.mode == NodeHandleMode.symmetric,
              onTap: () => c.changeSelectedNodeMode(NodeHandleMode.symmetric),
            ),
            _BarButton(
              label: 'Delete Node',
              icon: LucideIcons.trash2,
              danger: true,
              disabled: pathObj.nodes.length <= 2,
              onTap: c.deleteSelectedNode,
            ),
          ] else
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                'Tap node or handle to edit · Tap curve to add node',
                style: TextStyle(fontSize: 12, color: Color(0xFFCBD5E1)),
              ),
            ),
          _BarButton(
            label: pathObj.closed ? 'Open Path' : 'Close Path',
            onTap: c.toggleSelectedPathClosed,
          ),
        ],
      );
    }

    if (tool == ToolId.select) {
      final canGroup = canGroupObjects(selected);
      final canUngroup = canUngroupObjects(selected);
      if (selected.length >= 2 &&
          (canGroup ||
              canUngroup ||
              canApplyBoolean(selected) ||
              c.canCreateTextOnPath)) {
        return _FloatingPill(
          accentBorder: true,
          children: [
            _monoText('${selected.length} selected'),
            if (c.canCreateTextOnPath)
              _BarButton(
                label: 'Text on Path',
                icon: LucideIcons.type,
                onTap: c.createTextOnPath,
              ),
            if (canGroup)
              _BarButton(
                label: 'Group',
                icon: LucideIcons.folder,
                violet: true,
                onTap: c.groupSelected,
              ),
            if (canUngroup)
              _BarButton(
                label: 'Ungroup',
                icon: LucideIcons.ungroup,
                onTap: c.ungroupSelected,
              ),
            if (canApplyBoolean(selected)) ...[
              _BarButton(
                label: 'Union',
                customIcon: const BooleanIcon(op: BooleanOpType.union),
                onTap: () => c.booleanOp(BooleanOpType.union),
              ),
              _BarButton(
                label: 'Subtract',
                customIcon: const BooleanIcon(op: BooleanOpType.subtract),
                onTap: () => c.booleanOp(BooleanOpType.subtract),
              ),
              _BarButton(
                label: 'Intersect',
                customIcon: const BooleanIcon(op: BooleanOpType.intersect),
                onTap: () => c.booleanOp(BooleanOpType.intersect),
              ),
              _BarButton(
                label: 'Exclude',
                customIcon: const BooleanIcon(op: BooleanOpType.exclude),
                onTap: () => c.booleanOp(BooleanOpType.exclude),
              ),
            ],
          ],
        );
      }
      final single = c.selectedObject;
      if (single != null && !single.locked) {
        final keepRatio = single is ImageObject
            ? single.aspectLocked
            : c.keepAspectRatio;
        return _FloatingPill(
          groupBorder: single is GroupObject,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 120),
              child: Padding(
                padding: const EdgeInsets.only(left: 6, right: 6),
                child: Text(
                  single.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0x4D000000),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _BarButton(
                    label: 'Keep Ratio',
                    icon: LucideIcons.lock,
                    active: keepRatio,
                    onTap: () => _setKeepRatio(single, true),
                  ),
                  _BarButton(
                    label: 'Free',
                    icon: LucideIcons.unlock,
                    active: !keepRatio,
                    onTap: () => _setKeepRatio(single, false),
                  ),
                ],
              ),
            ),
            if (single is GroupObject)
              _BarButton(
                label: 'Ungroup',
                icon: LucideIcons.ungroup,
                violet: true,
                onTap: c.ungroupSelected,
              ),
            if (c.canReleaseSelectedClips)
              _BarButton(
                label: 'Release Mask',
                icon: LucideIcons.link2Off,
                onTap: c.releaseSelectedClips,
              ),
            _BarButton(
              label: 'Duplicate',
              icon: LucideIcons.copy,
              onTap: c.duplicateSelected,
            ),
            _BarButton(
              label: 'Delete',
              icon: LucideIcons.trash2,
              danger: true,
              onTap: c.deleteSelected,
            ),
          ],
        );
      }
    }

    return const SizedBox.shrink();
  }

  void _setKeepRatio(VectorObject obj, bool keep) {
    if (obj is ImageObject) {
      if (obj.aspectLocked != keep) {
        controller.commitObjectChange(obj.copyWith(aspectLocked: keep));
        controller.showToast(keep ? 'Keep Aspect Ratio' : 'Free Resize');
      }
    } else {
      controller.setKeepAspectRatio(keep);
      controller.showToast(keep ? 'Keep Aspect Ratio' : 'Free Resize');
    }
  }

  Widget _monoText(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          color: Color(0xFFCBD5E1),
          fontFamily: 'JetBrains Mono',
        ),
      ),
    );
  }
}

class _MultiSelectBar extends StatelessWidget {
  const _MultiSelectBar({required this.controller});

  final StudioController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final selected = c.selectedObjects;
    final canGroup = canGroupObjects(selected);
    final canUngroup = canUngroupObjects(selected);
    final canBoolean = canApplyBoolean(selected);
    return _FloatingPill(
      accentBorder: true,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            '${c.selectedObjectIds.length} selected',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
        if (canGroup)
          _BarButton(
            label: 'Group',
            icon: LucideIcons.folder,
            violet: true,
            onTap: c.groupSelected,
          ),
        if (canUngroup)
          _BarButton(
            label: 'Ungroup',
            icon: LucideIcons.ungroup,
            onTap: c.ungroupSelected,
          ),
        if (canBoolean) ...[
          _BarButton(
            label: 'Union',
            customIcon: const BooleanIcon(op: BooleanOpType.union),
            onTap: () => c.booleanOp(BooleanOpType.union),
          ),
          _BarButton(
            label: 'Subtract',
            customIcon: const BooleanIcon(op: BooleanOpType.subtract),
            onTap: () => c.booleanOp(BooleanOpType.subtract),
          ),
          _BarButton(
            label: 'Intersect',
            customIcon: const BooleanIcon(op: BooleanOpType.intersect),
            onTap: () => c.booleanOp(BooleanOpType.intersect),
          ),
          _BarButton(
            label: 'Exclude',
            customIcon: const BooleanIcon(op: BooleanOpType.exclude),
            onTap: () => c.booleanOp(BooleanOpType.exclude),
          ),
        ],
        _BarButton(
          label: 'All',
          onTap: () {
            final visibleLayerIds = c.doc.layers
                .where((l) => l.visible && !l.locked)
                .map((l) => l.id)
                .toSet();
            c.selectObjects(
              c.doc.objects
                  .where(
                    (o) =>
                        o.visible &&
                        !o.locked &&
                        visibleLayerIds.contains(o.layerId) &&
                        o.groupParentId == null &&
                        o.clipParentId == null,
                  )
                  .map((o) => o.id)
                  .toList(),
            );
          },
        ),
        _BarButton(label: 'Clear', onTap: c.clearSelection),
        _BarButton(label: 'Done', primary: true, onTap: c.toggleMultiSelect),
      ],
    );
  }
}
