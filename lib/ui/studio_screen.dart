import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';

import '../core/boolean_ops.dart';
import '../core/free_limits.dart';
import '../core/google_drive_config.dart';
import '../core/brush_engine.dart' show brushTypeLabel;
import '../core/group_mask.dart';
import '../core/renderer.dart' show parseColor, resolvedGradient;
import '../core/units.dart';
import '../models/vector.dart';
import '../state/studio_controller.dart';
import 'artboard_limit_dialog.dart';
import 'boolean_icon.dart';
import 'brand_mark.dart';
import 'context_menu.dart';
import 'export_dialog.dart';
import 'free_assets_dialogs.dart';
import 'google_drive_picker_dialog.dart';
import 'glass_surface.dart';
import 'image_fill_controls.dart';
import 'insert_image_source_dialog.dart';
import 'inspector_panel.dart';
import 'missing_fonts_dialog.dart';
import '../pro_bridge/pro_api.dart';
import 'page_controls.dart';
import 'phone_sheet.dart';
import 'rename_dialog.dart';
import 'review_prompt.dart';
import 'settings_page.dart';
import 'slider_batch_scope.dart';
import 'spiral_icon.dart';
import 'studio_canvas.dart';
import 'text_edit_dialog.dart';

Color get _bg => ArsiranPalette.adapt(Color(0xFF111317));
Color get _panel => ArsiranPalette.adapt(Color(0xFF191C23));
Color get _accent => ArsiranPalette.adapt(Color(0xFF4F7DF3));
Color get _accentSoft => ArsiranPalette.adapt(Color(0xFF7DA2FF));
Color get _muted => ArsiranPalette.adapt(Color(0xFF94A3B8));

/// Height of the horizontal tool bar shown on portrait phones.
const double _kBottomToolBarHeight = 60;

class StudioScreen extends StatefulWidget {
  const StudioScreen({
    super.key,
    required this.controller,
    this.canvasAreaKey,
    this.externalUrlLauncher,
  });

  final StudioController controller;
  final GlobalKey? canvasAreaKey;

  /// Optional override for opening external links (tests inject a fake).
  final ReviewUrlLauncher? externalUrlLauncher;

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
    } else if (_isPortraitPhone && _rightTab != null) {
      // Rotated into portrait with a side panel open: move it to the sheet.
      final tab = _rightTab!;
      _rightTab = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openPhonePanelSheet(tab);
      });
    }
  }

  bool get _isPortraitPhone {
    final size = MediaQuery.sizeOf(context);
    return size.width < 768 && size.height > size.width;
  }

  void _toggleRightTab(String tab) {
    if (_isPortraitPhone) {
      _openPhonePanelSheet(tab);
      return;
    }
    setState(() => _rightTab = _rightTab == tab ? null : tab);
  }

  /// Portrait phones open Style/Layers/Palette as a modal bottom sheet rather
  /// than the docked side panel or a centered dialog. The route gives us the
  /// scrim, slide/fade transition, swipe-to-dismiss and Android back handling
  /// for free, which is the expected mobile pattern for a tall inspector.
  Future<void> _openPhonePanelSheet(String initialTab) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      barrierColor: ArsiranPalette.adapt(Color(0x80000000)),
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => _PanelBottomSheet(controller: c, initialTab: initialTab),
    );
  }

  Future<void> _openDocumentModal() async {
    final phoneSheet = isPhonePortrait(context);
    final result = phoneSheet
        ? await showPhoneSheet<_DocumentSettingsResult>(
            context: context,
            heightFactor: 0.86,
            maxHeight: 680,
            builder: (_) => _DocumentSettingsDialog(controller: c, sheet: true),
          )
        : await showDialog<_DocumentSettingsResult>(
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

  Future<void> _openExportDialog({bool selectionOnly = false}) async {
    final request = await showExportDialog(
      context,
      doc: c.doc,
      controller: c,
      initialSelectionOnly: selectionOnly,
    );
    if (request == null) return;
    final exported = await c.exportArtwork(
      request.format,
      dpi: request.dpi,
      action: request.action,
      options: request.options,
      selectionOnly: request.selectionOnly,
    );
    if (!exported || !mounted) return;
    final milestone = c.takeReviewPromptMilestone();
    if (milestone == null || !mounted) return;
    final action = await showPostExportReviewPrompt(
      context,
      exportCount: milestone,
    );
    if (action != ReviewPromptAction.rate) return;
    await c.markReviewRated();
    final opened = await openStoreReviewPage(
      launcher: widget.externalUrlLauncher,
    );
    if (!opened && mounted) {
      c.showToast('Could not open the store listing');
    }
  }

  Future<void> _openSettingsPage() {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SettingsPage(controller: c)),
    );
  }

  Future<void> _openFreeAssetDialog() async {
    final result = await showFreeAssetDialog(
      context,
      attributions: c.doc.attributions,
    );
    if (!mounted || result == null) return;
    switch (result.kind) {
      case FreeAssetKind.icon:
        final icon = result.icon!;
        c.insertSvgIcon(icon.svg, name: icon.label);
      case FreeAssetKind.vector:
        final vector = result.vector!;
        c.insertSvgVector(
          vector.svg,
          name: vector.label,
          creditLine: vector.creditLine,
          attribution: AssetAttribution(
            id: '',
            creditLine: vector.fullCreditLine,
            title: vector.label,
            creator: vector.creator,
            license: vector.license,
            licenseUrl: vector.licenseUrl,
            sourceUrl: vector.sourceUrl,
            kind: 'vector',
          ),
        );
      case FreeAssetKind.image:
        final image = result.image!;
        await c.insertImageFromUrl(
          image.imageUrl,
          image.title,
          creditLine: image.attributionCaption,
          attribution: AssetAttribution(
            id: '',
            creditLine: image.creditLine,
            title: image.title,
            creator: image.creator,
            license: image.license,
            licenseUrl: image.licenseUrl,
            sourceUrl: image.sourceUrl,
            kind: 'image',
          ),
        );
    }
  }

  Future<void> _insertImageFromLocal() async {
    await c.importImages(
      fontResolver: (missing) =>
          resolveMissingFontsWithDialog(context, missing),
    );
  }

  Future<void> _openInsertImage() async {
    if (!c.googleDriveService.isAvailable) {
      await _insertImageFromLocal();
      return;
    }
    final source = await showInsertImageSourceDialog(context);
    if (!mounted || source == null) return;
    switch (source) {
      case InsertImageSource.local:
        await _insertImageFromLocal();
      case InsertImageSource.googleDrive:
        await _openFromGoogleDriveInsert();
    }
  }

  Future<void> _openFromGoogleDriveInsert() async {
    if (!c.googleDriveService.isAvailable) return;
    final file = await showGoogleDriveFilePicker(
      context,
      service: c.googleDriveService,
      title: 'Insert from Google Drive',
      subtitle:
          'Images, SVG, PDF, AI, EPS and PSD — free with your Google account.',
      extensions: GoogleDriveConfig.insertExtensions,
    );
    if (!mounted || file == null) return;
    await c.insertImagesFromGoogleDrive(
      file,
      fontResolver: (missing) =>
          resolveMissingFontsWithDialog(context, missing),
    );
  }

  @override
  Widget build(BuildContext context) {
    ArsiranPalette.setBrightness(Theme.of(context).brightness);
    return SliderBatchScope(
      onStart: c.beginHistoryBatch,
      onEnd: c.finishHistoryBatch,
      child: Scaffold(
        backgroundColor: _bg,
        // Dialogs (rename, export, settings, etc.) handle keyboard avoidance
        // themselves. Resizing the full editor workspace on every IME frame
        // repaints the canvas and panels behind the dialog and makes the
        // keyboard animation appear to move in slow motion.
        resizeToAvoidBottomInset: false,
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
                        // Portrait phones put the tool rail on the bottom so
                        // the canvas gets the full screen width.
                        final portraitPhone =
                            constraints.maxWidth < 768 &&
                            constraints.maxHeight > constraints.maxWidth;
                        final panel = _rightTab == null
                            ? null
                            : InspectorPanel(controller: c, tab: _rightTab!);
                        final toolRail = _ToolRail(
                          controller: c,
                          onInsertFreeAsset: _openFreeAssetDialog,
                          onInsertImage: _openInsertImage,
                          horizontal: portraitPhone,
                          onOpenPanel: _toggleRightTab,
                        );
                        final workspace = portraitPhone
                            ? Column(
                                children: [
                                  Expanded(child: _buildCanvasArea()),
                                  toolRail,
                                ],
                              )
                            : Row(
                                children: [
                                  toolRail,
                                  Expanded(child: _buildCanvasArea()),
                                  if (wide && panel != null)
                                    SizedBox(width: 320, child: panel),
                                ],
                              );
                        if (wide || panel == null || portraitPhone) {
                          return workspace;
                        }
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
                                shadowColor: ArsiranPalette.adapt(
                                  Color(0xCC000000),
                                ),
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
                  onEditText: (obj) {
                    if (obj is TextObject) {
                      editTextObjectDialog(context, c, obj);
                    } else if (obj is ButtonObject) {
                      editButtonLabelDialog(context, c, obj);
                    }
                  },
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
                  onExportSelection: () =>
                      _openExportDialog(selectionOnly: true),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCanvasArea() {
    final phonePortrait = isPhonePortrait(context);
    final phoneFillTray = c.activeTool == ToolId.fill && phonePortrait;
    final rulerMetrics = canvasRulerMetrics(context);
    // Keep the phone page bar clear of the gesture-safe ruler strips.
    final phoneNavTop = c.showRulers
        ? rulerMetrics.topThickness + 6
        : kPhonePageNavigatorEdgeInset;
    final phoneNavLeft = c.showRulers
        ? rulerMetrics.leftThickness + 6
        : kPhonePageNavigatorEdgeInset;
    // Vertical/horizontal guide remove buttons must sit below the phone page
    // bar so they remain visible and tappable on portrait phones.
    final guideTopInset = phonePortrait
        ? phoneNavTop + kPhonePageNavigatorHeight + 6
        : 0.0;
    return Stack(
      key: widget.canvasAreaKey,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: StudioCanvas(controller: c, guideTopInset: guideTopInset),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: phonePortrait ? 8 : 16,
          child: Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: phonePortrait ? 8 : 16),
              child: c.multiSelectMode
                  ? _MultiSelectBar(controller: c)
                  : _ContextBar(controller: c),
            ),
          ),
        ),
        if (c.activeTool == ToolId.fill)
          phoneFillTray
              ? Positioned(
                  left: 8,
                  right: 8,
                  bottom: 8,
                  child: _FillFloatingPanel(controller: c, phone: true),
                )
              : Positioned(
                  top: 16,
                  left: 16,
                  child: _FillFloatingPanel(controller: c),
                ),
        if (phonePortrait)
          Positioned(
            top: phoneNavTop,
            left: phoneNavLeft,
            right: kPhonePageNavigatorEdgeInset,
            child: PageNavigator(controller: c),
          )
        else
          Positioned(
            top: c.showRulers ? 28 : 16,
            right: 16,
            child: PageNavigator(controller: c),
          ),
      ],
    );
  }

  PreferredSizeWidget _buildHeader(BuildContext context) {
    return PreferredSize(
      preferredSize: Size.fromHeight(56),
      child: GlassSurface(
        height: 56,
        padding: EdgeInsets.symmetric(horizontal: 12),
        color: _panel,
        borderRadius: BorderRadius.zero,
        border: Border(
          bottom: BorderSide(color: ArsiranPalette.adapt(Color(0x1AFFFFFF))),
        ),
        blurSigma: 18,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showLabels = constraints.maxWidth >= 800;
            final showBrand = constraints.maxWidth >= 900;
            final showZoomControls = constraints.maxWidth >= 1180;
            // Phones: the fixed header cluster (settings/undo/redo + panel
            // toggles) plus the left buttons' minimum widths overflow ~360 dp
            // screens, so compact undo/redo and keep the panel switches on the
            // phone bottom tool bar instead of a nested header menu.
            final compactHeader = constraints.maxWidth < 768;
            final phonePortrait = isPhonePortrait(context);
            final showPanelToggles = !compactHeader;
            final showProBadge = c.isProUnlocked && constraints.maxWidth >= 460;
            final documentSettingsButton = _HeaderTextButton(
              key: const ValueKey('header-document-settings'),
              icon: LucideIcons.fileText,
              label: c.doc.name,
              onTap: _openDocumentModal,
              tooltip: 'Document settings',
              maxWidth: showBrand ? 230 : 140,
              fillWidth: phonePortrait,
            );
            return Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      _HeaderTextButton(
                        icon: LucideIcons.chevronLeft,
                        label: null,
                        onTap: c.returnToWelcome,
                        tooltip: 'Saved Projects & New Project',
                      ),
                      if (showBrand) ...[
                        SizedBox(width: 6),
                        const BrandMark(size: 28),
                        SizedBox(width: 8),
                        Text(
                          'Draw',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: ArsiranPalette.white,
                            letterSpacing: -0.3,
                            height: 1,
                          ),
                        ),
                        if (showProBadge) ...[
                          SizedBox(width: 6),
                          const _HeaderProBadge(),
                        ],
                        SizedBox(width: 8),
                      ] else ...[
                        SizedBox(width: 6),
                        if (showProBadge) ...[
                          const _HeaderProBadge(),
                          SizedBox(width: 6),
                        ],
                      ],
                      if (phonePortrait)
                        Expanded(child: documentSettingsButton)
                      else
                        Flexible(child: documentSettingsButton),
                      if (!phonePortrait) ...[
                        SizedBox(width: 6),
                        _HeaderTextButton(
                          icon: LucideIcons.share2,
                          label: null,
                          onTap: _openExportDialog,
                          tooltip: 'Export artwork',
                          maxWidth: 110,
                        ),
                      ],
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!compactHeader)
                      _HeaderIconButton(
                        key: ValueKey('studio-settings-button'),
                        icon: LucideIcons.settings,
                        tooltip: 'Settings',
                        compact: true,
                        onTap: _openSettingsPage,
                      ),
                    _HeaderIconButton(
                      icon: LucideIcons.undo2,
                      tooltip: 'Undo',
                      compact: compactHeader,
                      enabled: c.historyPast.isNotEmpty,
                      onTap: c.undo,
                    ),
                    _HeaderIconButton(
                      icon: LucideIcons.redo2,
                      tooltip: 'Redo',
                      compact: compactHeader,
                      enabled: c.historyFuture.isNotEmpty,
                      onTap: c.redo,
                    ),
                    if (compactHeader) ...[
                      if (!phonePortrait)
                        _HeaderPanelsButton(
                          activePanel: _rightTab,
                          onTogglePanel: _toggleRightTab,
                        ),
                      _HeaderOverflowButton(
                        controller: c,
                        onOpenSettings: _openSettingsPage,
                        onOpenExport: _openExportDialog,
                      ),
                    ],
                    if (constraints.maxWidth >= 768) ...[
                      SizedBox(width: 6),
                      Container(
                        width: 1,
                        height: 24,
                        color: ArsiranPalette.adapt(Color(0x1AFFFFFF)),
                        margin: EdgeInsets.only(right: 6),
                      ),
                      _HeaderIconButton(
                        key: ValueKey('toggle-rulers'),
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
                      ValueListenableBuilder<double>(
                        valueListenable: c.rotationNotifier,
                        builder: (context, rotation, _) {
                          if (rotation.abs() < 1e-4) {
                            return const SizedBox.shrink();
                          }
                          final degrees =
                              (rotation * 180 / math.pi).round();
                          return _HeaderIconButton(
                            key: const ValueKey('reset-view-rotation'),
                            icon: LucideIcons.rotateCcw,
                            tooltip: 'Reset Canvas Rotation ($degrees°)',
                            compact: true,
                            onTap: () {
                              c.resetViewRotation();
                              c.showToast('Canvas rotation reset');
                            },
                          );
                        },
                      ),
                      if (showZoomControls) ...[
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
                            constraints: BoxConstraints(minWidth: 54),
                            padding: EdgeInsets.symmetric(horizontal: 8),
                            alignment: Alignment.center,
                            child: ValueListenableBuilder<double>(
                              valueListenable: c.zoomNotifier,
                              builder: (context, zoom, _) => Text(
                                '${(zoom * 100).round()}%',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: ArsiranPalette.adapt(
                                    Color(0xFFCBD5E1),
                                  ),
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
                          onTap: c.fitToScreen,
                        ),
                      ],
                    ],
                  ],
                ),
                if (showPanelToggles) ...[
                  SizedBox(width: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _PanelToggle(
                        key: ValueKey('panel-toggle-style'),
                        icon: LucideIcons.slidersHorizontal,
                        label: showLabels ? 'Style' : null,
                        active: _rightTab == 'style',
                        onTap: () => _toggleRightTab('style'),
                      ),
                      SizedBox(width: 6),
                      _PanelToggle(
                        key: ValueKey('panel-toggle-layers'),
                        icon: LucideIcons.layers,
                        label: showLabels ? 'Layers' : null,
                        active: _rightTab == 'layers',
                        onTap: () => _toggleRightTab('layers'),
                      ),
                      SizedBox(width: 6),
                      _PanelToggle(
                        key: ValueKey('panel-toggle-palette'),
                        icon: LucideIcons.palette,
                        label: showLabels ? 'Palette' : null,
                        active: _rightTab == 'palette',
                        onTap: () => _toggleRightTab('palette'),
                      ),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DocumentSettingsResult {
  _DocumentSettingsResult({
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
  const _DocumentSettingsDialog({required this.controller, this.sheet = false});

  final StudioController controller;

  /// Renders inside [PhoneSheetScaffold] instead of an [AlertDialog].
  final bool sheet;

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

  void _swapDimensions() {
    final width = _widthController.text;
    _widthController.text = _heightController.text;
    _heightController.text = width;
    setState(() {});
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
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
        SizedBox(height: 6),
        TextField(
          key: fieldKey,
          controller: controller,
          keyboardType: keyboard,
          onChanged: (_) => setState(() {}),
          style: TextStyle(
            fontSize: 13,
            color: ArsiranPalette.white,
            fontFamily: mono ? 'JetBrains Mono' : 'Plus Jakarta Sans',
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: ArsiranPalette.adapt(Color(0x4D000000)),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                color: ArsiranPalette.adapt(Color(0x1FFFFFFF)),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: _accent),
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
        detail: 'The current document width or height is outside the supported canvas range.',
      );
      if (!mounted) return;
      return;
    }
    final controller = widget.controller;
    final currentDpi = sanitizeDpi(doc.artboard.dpi);
    if (!isPixelBasedUnit(_unit) &&
        (dpi - currentDpi).abs() > 0.01 &&
        dpi > kFreeMaxExportDpi &&
        !controller.isProUnlocked) {
      final unlocked = await controller.ensureProFeatureUnlocked(
        'Free resolution is limited to ${kFreeMaxExportDpi.round()} DPI. '
        'Unlock higher resolution with Arsiran Draw Pro.',
      );
      if (!unlocked || !mounted) return;
    }
    final withinFree = fitsFreeCanvasLimits(
      widthPx: widthPxRaw,
      heightPx: heightPxRaw,
      unit: _unit,
      dpi: dpi,
    );
    final preservingExisting =
        widthPxRaw <= doc.artboard.width + 0.5 &&
        heightPxRaw <= doc.artboard.height + 0.5 &&
        (dpi - sanitizeDpi(doc.artboard.dpi)).abs() <= 0.01 &&
        _unit == doc.artboard.unit;
    if (!withinFree && !preservingExisting && !controller.isProUnlocked) {
      final unlocked = await controller.ensureProFeatureUnlocked(
        freeCanvasLimitReason(_unit),
      );
      if (!unlocked || !mounted) return;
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

  Widget _buildFormContent({required String summary, required double dpi}) {
    final controller = widget.controller;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _field('Project Name', _nameController),
        SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: _field(
                'Width (${_unit.label})',
                _widthController,
                keyboard: TextInputType.number,
                mono: true,
                fieldKey: ValueKey('document-width-field'),
              ),
            ),
            SizedBox(width: 10),
            Tooltip(
              message: 'Swap width and height',
              child: InkWell(
                key: const ValueKey('document-swap-dimensions'),
                onTap: _swapDimensions,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ArsiranPalette.adapt(Color(0x14FFFFFF)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    LucideIcons.arrowLeftRight,
                    size: 17,
                    color: ArsiranPalette.adapt(Color(0xFFE2E8F0)),
                  ),
                ),
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: _field(
                'Height (${_unit.label})',
                _heightController,
                keyboard: TextInputType.number,
                mono: true,
                fieldKey: ValueKey('document-height-field'),
              ),
            ),
          ],
        ),
        SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final unitBlock = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Length Unit',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
                SizedBox(height: 6),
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
                      if (unit != LengthUnit.inch) SizedBox(width: 6),
                    ],
                  ],
                ),
              ],
            );
            final pixelBased = isPixelBasedUnit(_unit);
            final dpiField = pixelBased
                ? null
                : _field(
                    'Resolution (DPI)',
                    _dpiController,
                    keyboard: TextInputType.number,
                    mono: true,
                    fieldKey: ValueKey('document-dpi-field'),
                  );
            final pixelNote = Row(
              key: const ValueKey('document-pixel-note'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  controller.isProUnlocked
                      ? LucideIcons.info
                      : LucideIcons.crown,
                  size: 12,
                  color: controller.isProUnlocked
                      ? ArsiranPalette.adapt(Color(0xFF94A3B8))
                      : ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                ),
                SizedBox(width: 5),
                Expanded(
                  child: Text(
                    controller.isProUnlocked
                        ? 'DPI does not apply to px/dp canvases; export size uses pixels up to 8K (8192 px).'
                        : 'DPI does not apply to px/dp canvases. Free canvases and exports are limited to $kFreeMaxPixelSize px on the longest side.',
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.3,
                      color: controller.isProUnlocked
                          ? ArsiranPalette.adapt(Color(0xFF94A3B8))
                          : ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                ),
              ],
            );
            if (pixelBased) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [unitBlock, SizedBox(height: 10), pixelNote],
              );
            }
            if (constraints.maxWidth < 380) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  unitBlock,
                  SizedBox(height: 14),
                  SizedBox(width: 140, child: dpiField!),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: unitBlock),
                SizedBox(width: 14),
                SizedBox(width: 128, child: dpiField!),
              ],
            );
          },
        ),
        SizedBox(height: 8),
        Text(
          summary,
          style: TextStyle(
            fontSize: 11,
            color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
            fontFamily: 'JetBrains Mono',
          ),
        ),
        SizedBox(height: 4),
        if (controller.isProUnlocked)
          Text(
            'Max per side: ${formatArtboardLimitValue(maxArtboardPixels, _unit, dpi: dpi)} (${maxArtboardPixels.round()} px)',
            key: ValueKey('document-max-size-hint'),
            style: TextStyle(
              fontSize: 10.5,
              color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
              fontFamily: 'Plus Jakarta Sans',
            ),
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                LucideIcons.crown,
                size: 12,
                color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
              ),
              SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Free max: ${freeCanvasSizeLimitSummary(_unit)} · Upgrade to Pro for larger canvases',
                  key: ValueKey('document-max-size-hint'),
                  style: TextStyle(
                    fontSize: 10.5,
                    color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
            ],
          ),
        if (!controller.isProUnlocked && !isPixelBasedUnit(_unit)) ...[
          SizedBox(height: 3),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                LucideIcons.crown,
                size: 12,
                color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
              ),
              SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Free resolution up to ${kFreeMaxExportDpi.round()} DPI · Upgrade to Pro for higher DPI',
                  key: ValueKey('document-dpi-limit-hint'),
                  style: TextStyle(
                    fontSize: 10.5,
                    color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
            ],
          ),
        ],
        SizedBox(height: 14),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Rotation Unit',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
            SizedBox(height: 6),
            Row(
              children: [
                for (final unit in RotationUnit.values) ...[
                  Expanded(
                    child: _DocumentUnitButton(
                      key: ValueKey('document-rotation-unit-${unit.name}'),
                      label: unit.label,
                      selected: _rotationUnit == unit,
                      onTap: () => setState(() => _rotationUnit = unit),
                    ),
                  ),
                  if (unit != RotationUnit.rad) SizedBox(width: 6),
                ],
              ],
            ),
          ],
        ),
        SizedBox(height: 14),
        _field('Background Hex', _bgController),
        SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                'Transparent Artboard',
                style: TextStyle(
                  fontSize: 12.5,
                  color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ),
            Switch(
              value: _transparent,
              activeThumbColor: ArsiranPalette.onAccent,
              activeTrackColor: _accent,
              inactiveThumbColor: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
              inactiveTrackColor: ArsiranPalette.adapt(Color(0x33FFFFFF)),
              trackOutlineColor: WidgetStatePropertyAll(Colors.transparent),
              onChanged: (v) => setState(() => _transparent = v),
            ),
          ],
        ),
      ],
    );
  }

  Widget _cancelButton(BuildContext context) {
    return TextButton(
      onPressed: () => Navigator.of(context).pop(),
      style: TextButton.styleFrom(
        foregroundColor: _muted,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: Text('Cancel'),
    );
  }

  Widget _applyButton() {
    return FilledButton(
      key: ValueKey('document-apply'),
      onPressed: _apply,
      style: FilledButton.styleFrom(
        backgroundColor: _accent,
        foregroundColor: ArsiranPalette.onAccent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: Text('Apply Changes'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pxW = _currentPxWidth();
    final pxH = _currentPxHeight();
    final dpi = _currentDpi();
    final resolutionLabel = pxW == null || pxH == null
        ? null
        : resolutionLabelForPixels(pxW.round(), pxH.round());
    final summary = pxW == null || pxH == null
        ? 'Enter valid dimensions'
        : '≈ ${pxW.round().clamp(1, 99999)} × ${pxH.round().clamp(1, 99999)} px${resolutionLabel == null ? '' : ' · $resolutionLabel'}${isPixelBasedUnit(_unit) ? '' : ' at ${dpi.round()} DPI'}';
    final form = _buildFormContent(summary: summary, dpi: dpi);

    if (widget.sheet) {
      return PhoneSheetScaffold(
        key: const ValueKey('document-settings-sheet'),
        title: 'Document Settings',
        closeKey: const ValueKey('document-settings-close'),
        onClose: () => Navigator.of(context).pop(),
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
              child: SizedBox(height: 44, child: _applyButton()),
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
        'Document Settings',
        style: TextStyle(
          color: ArsiranPalette.white,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          fontFamily: 'Plus Jakarta Sans',
        ),
      ),
      content: SizedBox(width: 480, child: SingleChildScrollView(child: form)),
      actions: [_cancelButton(context), _applyButton()],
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
          color: selected
              ? ArsiranPalette.adapt(Color(0xFF4F7DF3))
              : ArsiranPalette.adapt(Color(0x40000000)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? _accent : ArsiranPalette.adapt(Color(0x1FFFFFFF)),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected
                ? ArsiranPalette.onAccent
                : ArsiranPalette.adapt(Color(0xFFCBD5E1)),
            fontFamily: 'JetBrains Mono',
          ),
        ),
      ),
    );
  }
}

class _HeaderProBadge extends StatelessWidget {
  const _HeaderProBadge();

  @override
  Widget build(BuildContext context) {
    final pro = ArsiranPalette.pro;
    return Tooltip(
      message: 'Arsiran Draw Pro active',
      child: Container(
        key: const ValueKey('header-pro-badge'),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: ArsiranPalette.proSoft,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: ArsiranPalette.proBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.crown, size: 10, color: pro),
            const SizedBox(width: 3),
            Text(
              'PRO',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: pro,
                fontFamily: 'JetBrains Mono',
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderTextButton extends StatelessWidget {
  const _HeaderTextButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    required this.tooltip,
    this.maxWidth,
    this.fillWidth = false,
  });

  final IconData icon;
  final String? label;
  final VoidCallback onTap;
  final String tooltip;
  final double? maxWidth;

  /// Stretch the button to the available row width (phone portrait header).
  final bool fillWidth;

  @override
  Widget build(BuildContext context) {
    final button = Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 40,
          width: fillWidth ? double.infinity : null,
          padding: EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: ArsiranPalette.adapt(Color(0x12FFFFFF)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: fillWidth ? MainAxisSize.max : MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: _accentSoft),
              if (label != null) ...[
                SizedBox(width: 7),
                Flexible(
                  child: Text(
                    label!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: ArsiranPalette.adapt(Color(0xFFE2E8F0)),
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (fillWidth) return button;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth ?? 220),
      child: button,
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
            color: active
                ? ArsiranPalette.adapt(Color(0x334F7DF3))
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            size: compact ? 17 : 20,
            color: active
                ? _accentSoft
                : (enabled
                      ? ArsiranPalette.adapt(Color(0xFFCBD5E1))
                      : ArsiranPalette.adapt(Color(0xFF475569))),
          ),
        ),
      ),
    );
    return Opacity(opacity: enabled ? 1 : 0.35, child: button);
  }
}

/// Phone-width header overflow ("⋮") menu. At <768dp the header has no room
/// for the grid/snap/ruler and zoom controls, so they collapse into this menu
/// while staying reachable. Mirrors the >=768dp header buttons' behavior.
class _HeaderOverflowButton extends StatelessWidget {
  const _HeaderOverflowButton({
    required this.controller,
    required this.onOpenSettings,
    required this.onOpenExport,
  });

  final StudioController controller;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenExport;

  PopupMenuItem<String> _item({
    required String value,
    required IconData icon,
    required String label,
    bool active = false,
  }) {
    return PopupMenuItem<String>(
      value: value,
      key: ValueKey('overflow-$value'),
      height: 44,
      padding: EdgeInsets.symmetric(horizontal: 14),
      child: SizedBox(
        width: 196,
        child: Row(
          children: [
            Icon(icon, size: 18, color: active ? _accentSoft : _muted),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  color: ArsiranPalette.secondaryText,
                ),
              ),
            ),
            if (active) Icon(LucideIcons.check, size: 16, color: _accentSoft),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final visible = c.settings.visibleToolbarItems.toSet();
    final showConstrain = visible.contains('constrain');
    final showStylusPen = visible.contains('stylusPen');
    final showModifierItems = showConstrain || showStylusPen;
    return PopupMenuButton<String>(
      key: const ValueKey('header-overflow-menu'),
      tooltip: 'Canvas view & zoom',
      position: PopupMenuPosition.under,
      borderRadius: BorderRadius.circular(12),
      color: ArsiranPalette.dialogSurface,
      elevation: 16,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onSelected: (value) {
        switch (value) {
          case 'zoom-in':
            c.zoomBy(1.18);
            break;
          case 'zoom-out':
            c.zoomBy(0.85);
            break;
          case 'fit':
            c.fitToScreen();
            break;
          case 'reset-rotation':
            c.resetViewRotation();
            c.showToast('Canvas rotation reset');
            break;
          case 'grid':
            c.setShowGrid(!c.showGrid);
            break;
          case 'snap':
            c.setSnapEnabled(!c.snapEnabled);
            c.showToast(c.snapEnabled ? 'Smart Snap On' : 'Smart Snap Off');
            break;
          case 'rulers':
            c.setShowRulers(!c.showRulers);
            break;
          case 'constrain':
            {
              final next = !c.constrainMode;
              c.setConstrainMode(next);
              c.showToast(next ? '1:1 & 45° Constrain On' : 'Constrain Off');
              break;
            }
          case 'stylusPen':
            {
              final next = !c.palmRejection;
              c.setPalmRejection(next);
              c.showToast(
                next ? 'Palm Rejection (Beta) On' : 'Palm Rejection (Beta) Off',
              );
              break;
            }
          case 'export':
            onOpenExport();
            break;
          case 'settings':
            onOpenSettings();
            break;
        }
      },
      itemBuilder: (context) => [
        _item(
          value: 'export',
          icon: LucideIcons.share2,
          label: 'Export Artwork',
        ),
        PopupMenuDivider(height: 8),
        _item(value: 'zoom-in', icon: LucideIcons.zoomIn, label: 'Zoom In'),
        _item(value: 'zoom-out', icon: LucideIcons.zoomOut, label: 'Zoom Out'),
        _item(
          value: 'fit',
          icon: LucideIcons.maximize2,
          label: 'Fit to Screen',
        ),
        if (c.viewport.hasRotation)
          _item(
            value: 'reset-rotation',
            icon: LucideIcons.rotateCcw,
            label: 'Reset Rotation',
          ),
        PopupMenuDivider(height: 8),
        _item(
          value: 'grid',
          icon: LucideIcons.grid3x3,
          label: 'Grid',
          active: c.showGrid,
        ),
        _item(
          value: 'snap',
          icon: LucideIcons.magnet,
          label: 'Smart Snap',
          active: c.snapEnabled,
        ),
        _item(
          value: 'rulers',
          icon: LucideIcons.ruler,
          label: 'Rulers & Guides',
          active: c.showRulers,
        ),
        if (showModifierItems) ...[
          PopupMenuDivider(height: 8),
          if (showConstrain)
            _item(
              value: 'constrain',
              icon: LucideIcons.lock,
              label: '1:1 Constrain',
              active: c.constrainMode,
            ),
          if (showStylusPen)
            _item(
              value: 'stylusPen',
              icon: LucideIcons.tablet,
              label: 'Palm Rejection',
              active: c.palmRejection,
            ),
        ],
        PopupMenuDivider(height: 8),
        _item(value: 'settings', icon: LucideIcons.settings, label: 'Settings'),
      ],
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        child: Icon(
          LucideIcons.ellipsisVertical,
          size: 20,
          color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
        ),
      ),
    );
  }
}

/// Phone-width panel switcher. The three header toggles (Style/Layers/Palette)
/// don't fit at <768dp, so they collapse into one compact button that opens a
/// menu instead of adding more buttons to the vertical tool rail.
class _HeaderPanelsButton extends StatelessWidget {
  const _HeaderPanelsButton({
    required this.activePanel,
    required this.onTogglePanel,
  });

  final String? activePanel;
  final ValueChanged<String> onTogglePanel;

  PopupMenuItem<String> _item(String value, IconData icon, String label) {
    final active = activePanel == value;
    return PopupMenuItem<String>(
      value: value,
      key: ValueKey('panels-$value'),
      height: 44,
      padding: EdgeInsets.symmetric(horizontal: 14),
      child: SizedBox(
        width: 160,
        child: Row(
          children: [
            Icon(icon, size: 18, color: active ? _accentSoft : _muted),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  color: ArsiranPalette.secondaryText,
                ),
              ),
            ),
            if (active) Icon(LucideIcons.check, size: 16, color: _accentSoft),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      key: const ValueKey('header-panels-menu'),
      tooltip: 'Panels: Style, Layers & Palette',
      position: PopupMenuPosition.under,
      borderRadius: BorderRadius.circular(12),
      color: ArsiranPalette.dialogSurface,
      elevation: 16,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onSelected: onTogglePanel,
      itemBuilder: (context) => [
        _item('style', LucideIcons.slidersHorizontal, 'Style'),
        _item('layers', LucideIcons.layers, 'Layers'),
        _item('palette', LucideIcons.palette, 'Palette'),
      ],
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        child: Icon(
          LucideIcons.panelRight,
          size: 20,
          color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
        ),
      ),
    );
  }
}

/// Portrait-phone inspector shown with [showModalBottomSheet]. A fixed-height
/// sheet with a drag handle, current-panel title, close button, and scrollable
/// content. Panel switching happens from the phone bottom toolbar, so there is
/// no duplicate Style/Layers/Palette tab strip inside the sheet.
class _PanelBottomSheet extends StatelessWidget {
  const _PanelBottomSheet({required this.controller, required this.initialTab});

  final StudioController controller;
  final String initialTab;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.sizeOf(context);
    final sheetHeight = math.min(600.0, media.height * 0.82);
    final topRadius = BorderRadius.vertical(top: Radius.circular(20));
    final (label, icon) = switch (initialTab) {
      'layers' => ('Layers', LucideIcons.layers),
      'palette' => ('Palette', LucideIcons.palette),
      _ => ('Style', LucideIcons.slidersHorizontal),
    };
    return Material(
      key: const ValueKey('panel-sheet'),
      color: ArsiranPalette.dialogSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 16,
      shadowColor: ArsiranPalette.adapt(Color(0xCC000000)),
      shape: RoundedRectangleBorder(
        borderRadius: topRadius,
        side: BorderSide(color: ArsiranPalette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: sheetHeight,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              const SizedBox(height: 8),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: ArsiranPalette.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Row(
                  children: [
                    Icon(icon, size: 18, color: _accentSoft),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        label,
                        key: const ValueKey('panel-sheet-title'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: ArsiranPalette.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    ),
                    _HeaderIconButton(
                      key: const ValueKey('panel-sheet-close'),
                      icon: LucideIcons.x,
                      tooltip: 'Close Panel',
                      compact: true,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Container(
                height: 1,
                color: ArsiranPalette.adapt(Color(0x1AFFFFFF)),
              ),
              Expanded(
                child: SliderBatchScope(
                  onStart: controller.beginHistoryBatch,
                  onEnd: controller.finishHistoryBatch,
                  child: ListenableBuilder(
                    listenable: controller,
                    builder: (context, _) => InspectorPanel(
                      controller: controller,
                      tab: initialTab,
                      popup: true,
                    ),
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
        padding: EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: active ? _accent : ArsiranPalette.adapt(Color(0x14FFFFFF)),
          borderRadius: BorderRadius.circular(12),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: ArsiranPalette.adapt(Color(0x4D4F7DF3)),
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
              color: active
                  ? ArsiranPalette.onAccent
                  : ArsiranPalette.adapt(Color(0xFFE2E8F0)),
            ),
            if (label != null) ...[
              SizedBox(width: 6),
              Text(
                label!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: active
                      ? ArsiranPalette.onAccent
                      : ArsiranPalette.adapt(Color(0xFFE2E8F0)),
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
  const _FillFloatingPanel({required this.controller, this.phone = false});

  final StudioController controller;

  /// Portrait-phone layout: a bottom-docked, full-width scrollable tray so the
  /// canvas above stays visible and tappable for filling objects.
  final bool phone;

  static final _fillStyles = <(FillType, String)>[
    (FillType.solid, 'Solid'),
    (FillType.linear, 'Linear'),
    (FillType.radial, 'Radial'),
    (FillType.reflect, 'Reflect'),
    (FillType.image, 'Image'),
    if (vectorPatternPresets.isNotEmpty) (FillType.pattern, 'Pattern'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final style = c.activeStyle;
    final fillType = style.fillType;
    final transparency = (1 - style.fillOpacity).clamp(0.0, 1.0);
    final media = MediaQuery.sizeOf(context);
    final panelWidth = phone
        ? math.max(200.0, media.width - 16)
        : math.max(200.0, math.min(268.0, media.width - 100));
    final maxTrayHeight = math.min(420.0, media.height * 0.46);
    final closeSize = phone ? 36.0 : 26.0;
    final swatchWidth = phone ? 46.0 : 38.0;
    final swatchHeight = phone ? 36.0 : 32.0;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(LucideIcons.paintBucket, size: 16, color: _accentSoft),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Fill',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: ArsiranPalette.white,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ),
            Flexible(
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
            SizedBox(width: 4),
            Tooltip(
              message: 'Close fill panel',
              child: InkWell(
                key: ValueKey('fill-panel-close'),
                borderRadius: BorderRadius.circular(8),
                onTap: () => c.setTool(ToolId.select),
                child: SizedBox(
                  width: closeSize,
                  height: closeSize,
                  child: Icon(
                    LucideIcons.x,
                    size: phone ? 18 : 15,
                    color: _muted,
                  ),
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 12),
        Text(
          'Fill Color',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _muted,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
        SizedBox(height: 6),
        Row(
          children: [
            InkWell(
              key: ValueKey('fill-panel-color'),
              borderRadius: BorderRadius.circular(10),
              onTap: () async {
                final picked = await showColorPickerDialog(
                  context,
                  style.fillColor,
                  controller: c,
                );
                if (picked != null && picked.isNotEmpty) {
                  c.updateActiveStyle(fillColor: picked);
                }
              },
              child: Container(
                width: swatchWidth,
                height: swatchHeight,
                decoration: BoxDecoration(
                  color: parseColor(style.fillColor)
                      .withValues(alpha: style.fillOpacity.clamp(0.0, 1.0)),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: ArsiranPalette.adapt(Color(0x33FFFFFF)),
                  ),
                ),
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                style.fillColor.toUpperCase(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                  fontFamily: 'JetBrains Mono',
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 12),
        Text(
          'Fill Style',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _muted,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
        SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) {
            final chipWidth = (constraints.maxWidth - 8) / 3;
            return Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final fillStyle in _fillStyles)
                  SizedBox(
                    width: chipWidth,
                    child: _FillStyleChip(
                      key: ValueKey('fill-panel-style-${fillStyle.$1.name}'),
                      label: fillStyle.$2,
                      height: phone ? 36 : 32,
                      active: fillType == fillStyle.$1,
                      pro: fillStyle.$1 == FillType.pattern,
                      locked:
                          fillStyle.$1 == FillType.pattern &&
                          !c.isProUnlocked,
                      onTap: () {
                        final type = fillStyle.$1;
                        if (type == FillType.image) {
                          c.updateActiveStyle(
                            fillType: FillType.image,
                            fillEnabled: true,
                            clearGradient: true,
                          );
                        } else if (type == FillType.pattern) {
                          c.selectPatternFill(c.activeStyle.fillPatternId);
                        } else {
                          c.updateActiveStyle(
                            fillType: type,
                            fillGradient: type == FillType.solid
                                ? null
                                : resolvedGradient(style),
                            clearGradient: type == FillType.solid,
                            clearFillImage: true,
                          );
                        }
                      },
                    ),
                  ),
              ],
            );
          },
        ),
        if (fillType == FillType.image) ...[
          SizedBox(height: 10),
          ImageFillControls(
            key: ValueKey('fill-panel-image-controls'),
            controller: c,
            showUseSelected: true,
          ),
        ],
        if (fillType == FillType.pattern) ...[
          SizedBox(height: 10),
          PatternFillControls(
            key: ValueKey('fill-panel-pattern-controls'),
            controller: c,
            compact: true,
            showSliders: false,
          ),
        ],
        SizedBox(height: 12),
        _FillTransparencyControl(controller: c, transparency: transparency),
      ],
    );

    if (phone) {
      return GlassSurface(
        key: const ValueKey('fill-floating-panel'),
        width: panelWidth,
        constraints: BoxConstraints(maxHeight: maxTrayHeight),
        padding: EdgeInsets.all(14),
        color: ArsiranPalette.adapt(Color(0xF2191C23)),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: ArsiranPalette.adapt(
            ArsiranPalette.isLiquid ? Color(0x24FFFFFF) : Color(0x1FFFFFFF),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: ArsiranPalette.adapt(Color(0x73000000)),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
        blurSigma: 20,
        child: SingleChildScrollView(
          key: const ValueKey('fill-panel-phone-scroll'),
          child: content,
        ),
      );
    }

    return GlassSurface(
      key: const ValueKey('fill-floating-panel'),
      width: panelWidth,
      padding: EdgeInsets.all(14),
      color: ArsiranPalette.adapt(Color(0xF2191C23)),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: ArsiranPalette.adapt(
          ArsiranPalette.isLiquid ? Color(0x24FFFFFF) : Color(0x1FFFFFFF),
        ),
      ),
      boxShadow: [
        BoxShadow(
          color: ArsiranPalette.adapt(Color(0x73000000)),
          blurRadius: 24,
          offset: Offset(0, 10),
        ),
      ],
      blurSigma: 20,
      child: content,
    );
  }
}

class _FillTransparencyControl extends StatefulWidget {
  const _FillTransparencyControl({
    required this.controller,
    required this.transparency,
  });

  final StudioController controller;
  final double transparency;

  @override
  State<_FillTransparencyControl> createState() =>
      _FillTransparencyControlState();
}

class _FillTransparencyControlState extends State<_FillTransparencyControl> {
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
    final transparency = (_preview ?? widget.transparency).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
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
            EditableValueText(
              display: '${(transparency * 100).round()}%',
              displayKey: const ValueKey('slider-value-Fill Transparency'),
              textStyle: TextStyle(
                fontSize: 12,
                color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                fontFamily: 'JetBrains Mono',
              ),
              onSubmitted: (raw) {
                var text = raw.trim();
                if (text.endsWith('%')) {
                  text = text.substring(0, text.length - 1).trim();
                }
                final parsed = double.tryParse(text);
                if (parsed == null || !parsed.isFinite) return;
                final next = (parsed / 100).clamp(0.0, 1.0).toDouble();
                widget.controller.updateActiveStyle(fillOpacity: 1 - next);
              },
            ),
          ],
        ),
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
            ),
            child: BatchedSlider(
              sliderKey: ValueKey('fill-panel-transparency'),
              value: widget.transparency,
              min: 0,
              max: 1,
              onDragValueChanged: _handleDrag,
              onChanged: (v) =>
                  widget.controller.updateActiveStyle(fillOpacity: 1 - v),
            ),
          ),
        ),
      ],
    );
  }
}

class _FillStyleChip extends StatelessWidget {
  const _FillStyleChip({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
    this.pro = false,
    this.locked = false,
    this.height = 32,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final bool pro;
  final bool locked;
  final double height;

  @override
  Widget build(BuildContext context) {
    final foreground = active
        ? ArsiranPalette.onAccent
        : (locked ? _muted : ArsiranPalette.adapt(Color(0xFFCBD5E1)));
    return Opacity(
      opacity: locked ? 0.55 : 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? _accent : ArsiranPalette.adapt(Color(0x14FFFFFF)),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: active ? _accent : ArsiranPalette.adapt(Color(0x1FFFFFFF)),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: foreground,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
              if (pro) ...[
                const SizedBox(width: 3),
                Icon(
                  LucideIcons.crown,
                  size: 10,
                  color: locked
                      ? _muted
                      : (active ? foreground : ArsiranPalette.pro),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolRail extends StatelessWidget {
  const _ToolRail({
    required this.controller,
    required this.onInsertImage,
    this.onInsertFreeAsset,
    this.horizontal = false,
    this.onOpenPanel,
  });

  final StudioController controller;
  final VoidCallback onInsertImage;
  final VoidCallback? onInsertFreeAsset;

  /// Portrait phones show the tools as a horizontal bottom bar so the canvas
  /// keeps the full screen width instead of losing 60px to a side rail.
  final bool horizontal;

  /// Phone bottom bar panel shortcuts (Style/Layers/Palette); opens the panel
  /// bottom sheet directly instead of going through a header popup menu.
  final ValueChanged<String>? onOpenPanel;

  static final _tools = <(ToolId, IconData, String)>[
    (ToolId.select, LucideIcons.mousePointer2, 'Select'),
    (ToolId.node, LucideIcons.spline, 'Edit Curve'),
    (ToolId.perspective, LucideIcons.scale3d, 'Perspective'),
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
      padding: horizontal
          ? EdgeInsets.only(right: 4)
          : EdgeInsets.only(bottom: 4),
      child: Tooltip(
        message: label,
        waitDuration: Duration(milliseconds: 400),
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
                  ? [
                      BoxShadow(
                        color: ArsiranPalette.adapt(Color(0x4D4F7DF3)),
                        blurRadius: 10,
                        offset: Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: tool == ToolId.spiral
                ? SpiralIcon(
                    size: 20,
                    color: active
                        ? ArsiranPalette.onAccent
                        : ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                  )
                : Icon(
                    icon,
                    size: 20,
                    color: active
                        ? ArsiranPalette.onAccent
                        : ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                  ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = controller.settings.visibleToolbarItems.toSet();
    final showConstrain = visible.contains('constrain');
    final showStylusPen = visible.contains('stylusPen');
    final borderColor = ArsiranPalette.adapt(
      ArsiranPalette.isLiquid ? Color(0x24FFFFFF) : Color(0x1AFFFFFF),
    );
    final toolButtons = <Widget>[
      for (final (tool, icon, label) in _tools) ...[
        if (visible.contains(tool.name)) _toolButton(tool, icon, label),
        if (tool == ToolId.text) ...[
          if (visible.contains('button'))
            _toolButton(
              ToolId.select,
              LucideIcons.mousePointerClick,
              'Insert Button',
              onTap: () => controller.insertButton(),
            ),
          if (visible.contains('connector'))
            _toolButton(
              ToolId.select,
              LucideIcons.arrowRight,
              'Insert Connector Arrow',
              onTap: () => controller.insertConnector(),
            ),
          if (visible.contains('image'))
            _toolButton(
              ToolId.select,
              LucideIcons.imagePlus,
              'Insert Image',
              onTap: onInsertImage,
            ),
          if (visible.contains('freeAsset'))
            _toolButton(
              ToolId.select,
              LucideIcons.boxes,
              'Insert Free Asset',
              onTap: onInsertFreeAsset,
            ),
        ],
      ],
    ];
    final modifiers = <Widget>[
      if (showConstrain)
        _ModifierButton(
          icon: LucideIcons.lock,
          label: '1:1',
          active: controller.constrainMode,
          activeColor: ArsiranPalette.adapt(Color(0xFFFCD34D)),
          activeBackground: ArsiranPalette.adapt(Color(0x33F59E0B)),
          activeBorder: ArsiranPalette.adapt(Color(0x80F59E0B)),
          tooltip: 'Lock 1:1 Aspect & 45° Angles',
          onTap: () {
            final next = !controller.constrainMode;
            controller.setConstrainMode(next);
            controller.showToast(
              next ? '1:1 & 45° Constrain On' : 'Constrain Off',
            );
          },
        ),
      if (showStylusPen)
        _ModifierButton(
          icon: LucideIcons.tablet,
          label: 'Palm',
          active: controller.palmRejection,
          activeColor: ArsiranPalette.adapt(Color(0xFF6EE7B7)),
          activeBackground: ArsiranPalette.adapt(Color(0x3310B981)),
          activeBorder: ArsiranPalette.adapt(Color(0x806EE7B7)),
          tooltip: controller.palmRejection
              ? 'Palm Rejection (Beta) Active — Stylus Draws, Touch Pans/Zooms When Stylus Is Up'
              : 'Palm Rejection (Beta) Off — Finger + Stylus Draw',
          onTap: () {
            final next = !controller.palmRejection;
            controller.setPalmRejection(next);
            controller.showToast(
              next ? 'Palm Rejection (Beta) On' : 'Palm Rejection (Beta) Off',
            );
          },
        ),
    ];

    if (horizontal) {
      return GlassSurface(
        key: const ValueKey('tool-bottom-bar'),
        height: _kBottomToolBarHeight,
        color: ArsiranPalette.adapt(Color(0xF2191C23)),
        borderRadius: BorderRadius.zero,
        border: Border(top: BorderSide(color: borderColor)),
        blurSigma: 18,
        padding: EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                key: const ValueKey('tool-bottom-bar-scroll'),
                scrollDirection: Axis.horizontal,
                child: Row(children: toolButtons),
              ),
            ),
            if (onOpenPanel != null) ...[
              Container(
                width: 1,
                height: 28,
                margin: EdgeInsets.symmetric(horizontal: 8),
                color: borderColor,
              ),
              _ModifierButton(
                key: const ValueKey('phone-panel-style'),
                icon: LucideIcons.slidersHorizontal,
                label: 'Style',
                showLabel: false,
                active: false,
                activeColor: ArsiranPalette.onAccent,
                activeBackground: _accent,
                activeBorder: _accent,
                tooltip: 'Style Panel',
                onTap: () => onOpenPanel!('style'),
              ),
              SizedBox(width: 4),
              _ModifierButton(
                key: const ValueKey('phone-panel-layers'),
                icon: LucideIcons.layers,
                label: 'Layers',
                showLabel: false,
                active: false,
                activeColor: ArsiranPalette.onAccent,
                activeBackground: _accent,
                activeBorder: _accent,
                tooltip: 'Layers Panel',
                onTap: () => onOpenPanel!('layers'),
              ),
              SizedBox(width: 4),
              _ModifierButton(
                key: const ValueKey('phone-panel-palette'),
                icon: LucideIcons.palette,
                label: 'Palette',
                showLabel: false,
                active: false,
                activeColor: ArsiranPalette.onAccent,
                activeBackground: _accent,
                activeBorder: _accent,
                tooltip: 'Palette Panel',
                onTap: () => onOpenPanel!('palette'),
              ),
            ],
          ],
        ),
      );
    }

    return GlassSurface(
      key: const ValueKey('tool-rail'),
      width: 60,
      color: ArsiranPalette.adapt(Color(0xF2191C23)),
      borderRadius: BorderRadius.zero,
      border: Border(right: BorderSide(color: borderColor)),
      blurSigma: 18,
      child: Column(
        children: [
          Expanded(
            child: _ToolListScroller(child: Column(children: toolButtons)),
          ),
          if (modifiers.isNotEmpty)
            Container(
              padding: EdgeInsets.fromLTRB(8, 8, 8, 8),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: ArsiranPalette.adapt(Color(0x1AFFFFFF)),
                  ),
                ),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < modifiers.length; i++) ...[
                    if (i > 0) SizedBox(height: 6),
                    modifiers[i],
                  ],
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
        ? [
            ArsiranPalette.adapt(Color(0xF2191C23)),
            ArsiranPalette.adapt(Color(0x00191C23)),
          ]
        : [
            ArsiranPalette.adapt(Color(0x00191C23)),
            ArsiranPalette.adapt(Color(0xF2191C23)),
          ];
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
          boxShadow: [
            BoxShadow(
              color: ArsiranPalette.adapt(Color(0x664F7DF3)),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Icon(
          top ? LucideIcons.chevronUp : LucideIcons.chevronDown,
          size: 14,
          color: ArsiranPalette.onAccent,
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
            key: ValueKey('tool-rail-scroll'),
            controller: _scrollController,
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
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
    super.key,
    required this.icon,
    required this.label,
    required this.active,
    required this.activeColor,
    required this.activeBackground,
    required this.activeBorder,
    required this.tooltip,
    required this.onTap,
    this.showLabel = true,
  });

  final IconData icon;
  final String label;
  final bool active;
  final Color activeColor;
  final Color activeBackground;
  final Color activeBorder;
  final String tooltip;
  final VoidCallback onTap;
  final bool showLabel;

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
              Icon(
                icon,
                size: showLabel ? 14 : 20,
                color: active ? activeColor : _muted,
              ),
              if (showLabel) ...[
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
    final phone = isPhonePortrait(context);
    final media = MediaQuery.sizeOf(context);
    final phoneWidth = math.max(200.0, media.width - 16);
    final maxTrayHeight = math.min(420.0, media.height * 0.46);
    return GlassSurface(
      key: phone ? const ValueKey('floating-menu-phone') : null,
      width: phone ? phoneWidth : null,
      constraints: phone
          ? BoxConstraints(maxHeight: maxTrayHeight)
          : BoxConstraints(maxWidth: 1000),
      padding: phone
          ? EdgeInsets.symmetric(horizontal: 10, vertical: 10)
          : EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      color: ArsiranPalette.adapt(Color(0xF2191C23)),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: accentBorder
            ? ArsiranPalette.adapt(Color(0x994F7DF3))
            : groupBorder
            ? ArsiranPalette.adapt(Color(0x80A78BFA))
            : ArsiranPalette.adapt(
                ArsiranPalette.isLiquid ? Color(0x24FFFFFF) : Color(0x1FFFFFFF),
              ),
      ),
      boxShadow: [
        BoxShadow(
          color: ArsiranPalette.adapt(Color(0x73000000)),
          blurRadius: 20,
          offset: Offset(0, 8),
        ),
      ],
      blurSigma: 20,
      child: phone
          ? SingleChildScrollView(
              key: const ValueKey('floating-menu-phone-scroll'),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: children,
              ),
            )
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(mainAxisSize: MainAxisSize.min, children: children),
            ),
    );
  }
}

class _BarButton extends StatelessWidget {
  const _BarButton({
    super.key,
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
    Color background = ArsiranPalette.adapt(Color(0x14FFFFFF));
    Color foreground = ArsiranPalette.adapt(Color(0xFFE2E8F0));
    Color iconColor = _accentSoft;
    if (primary || active) {
      background = _accent;
      foreground = ArsiranPalette.onAccent;
      iconColor = ArsiranPalette.onAccent;
    } else if (danger) {
      background = ArsiranPalette.adapt(Color(0x26F43F5E));
      foreground = ArsiranPalette.adapt(Color(0xFFFDA4AF));
      iconColor = ArsiranPalette.adapt(Color(0xFFFDA4AF));
    } else if (violet) {
      background = ArsiranPalette.adapt(Color(0x33A78BFA));
      foreground = ArsiranPalette.adapt(Color(0xFFE9D5FF));
      iconColor = ArsiranPalette.adapt(Color(0xFFC4B5FD));
    }
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 3),
      child: Opacity(
        opacity: disabled ? 0.35 : 1,
        child: InkWell(
          onTap: disabled ? null : onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 40,
            padding: EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (customIcon != null) ...[
                  customIcon!,
                  SizedBox(width: 6),
                ] else if (icon != null) ...[
                  Icon(icon, size: 15, color: iconColor),
                  SizedBox(width: 6),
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

  static const _ratioShapeTools = <ToolId>[ToolId.rect, ToolId.ellipse];

  static String _ratioShapeLabel(ToolId tool) =>
      tool == ToolId.rect ? 'Rectangle' : 'Ellipse';

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final pen = c.penDraft;
    final selected = c.selectedObjects;
    final selectedObj = c.selectedObject;
    final tool = c.activeTool;

    if (c.multiSelectMode) return SizedBox.shrink();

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
          Padding(
            padding: EdgeInsets.only(left: 6, right: 2),
            child: Icon(LucideIcons.brush, size: 15, color: _accentSoft),
          ),
          _monoText(
            c.activeProBrush?.name ??
                (c.activeBrush == BrushType.custom
                    ? c.customBrushName
                    : '${brushTypeLabel(c.activeBrush)} Brush'),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              c.activeProBrush != null
                  ? 'Pressure & speed aware · color, size & smoothing in Style'
                  : 'Choose brush presets, color, size & smoothing in Style',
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
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              c.defaultTextMode == TextMode.point
                  ? 'Tap to type · Drag for frame'
                  : 'Tap or drag box to frame text',
              style: TextStyle(fontSize: 11.5, color: _muted),
            ),
          ),
        ],
      );
    }

    if (_ratioShapeTools.contains(tool)) {
      final isRect = tool == ToolId.rect;
      final hint = c.keepAspectRatio
          ? (isRect ? 'Drag for square' : 'Drag for circle')
          : 'Drag on canvas to draw';
      return _FloatingPill(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 6, right: 2),
            child: Icon(
              isRect ? LucideIcons.square : LucideIcons.circle,
              size: 15,
              color: _accentSoft,
            ),
          ),
          _monoText(_ratioShapeLabel(tool)),
          _KeepRatioToggle(
            keepRatio: c.keepAspectRatio,
            onChanged: _setDefaultKeepRatio,
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Text(hint, style: TextStyle(fontSize: 11.5, color: _muted)),
          ),
        ],
      );
    }

    if (tool == ToolId.node && selectedObj != null) {
      if (selectedObj is TextObject) {
        return _FloatingPill(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                'Text element',
                style: TextStyle(
                  fontSize: 12,
                  color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                ),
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
        return _FloatingPill(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                'Use Select tool to resize, rotate, or clip image',
                style: TextStyle(
                  fontSize: 12,
                  color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                ),
              ),
            ),
          ],
        );
      }
      if (selectedObj is GroupObject) {
        return _FloatingPill(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                'Group container',
                style: TextStyle(
                  fontSize: 12,
                  color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                ),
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
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                'Convert shape to Bezier nodes to edit curves',
                style: TextStyle(
                  fontSize: 12,
                  color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                ),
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
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                'Tap node or handle to edit · Tap curve to add node',
                style: TextStyle(
                  fontSize: 12,
                  color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                ),
              ),
            ),
          _BarButton(
            label: pathObj.closed ? 'Open Path' : 'Close Path',
            onTap: c.toggleSelectedPathClosed,
          ),
          if (c.canBreakApartSelectedCurves)
            _BarButton(
              label: 'Break Apart',
              icon: LucideIcons.scissors,
              onTap: c.breakApartSelectedCurves,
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
              c.canCreateTextOnPath ||
              c.canBreakApartSelectedCurves)) {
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
            if (c.canBreakApartSelectedCurves)
              _BarButton(
                label: 'Break Apart',
                icon: LucideIcons.scissors,
                onTap: c.breakApartSelectedCurves,
              ),
            _BarButton(
              key: const ValueKey('multi-select-context-delete'),
              label: 'Delete',
              icon: LucideIcons.trash2,
              danger: true,
              onTap: c.deleteSelected,
            ),
            if (canApplyBoolean(selected)) ...[
              _BarButton(
                label: 'Union',
                customIcon: BooleanIcon(op: BooleanOpType.union),
                onTap: () => c.booleanOp(BooleanOpType.union),
              ),
              _BarButton(
                label: 'Subtract',
                customIcon: BooleanIcon(op: BooleanOpType.subtract),
                onTap: () => c.booleanOp(BooleanOpType.subtract),
              ),
              _BarButton(
                label: 'Intersect',
                customIcon: BooleanIcon(op: BooleanOpType.intersect),
                onTap: () => c.booleanOp(BooleanOpType.intersect),
              ),
              _BarButton(
                label: 'Exclude',
                customIcon: BooleanIcon(op: BooleanOpType.exclude),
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
              constraints: BoxConstraints(maxWidth: 120),
              child: Padding(
                padding: EdgeInsets.only(left: 6, right: 6),
                child: Text(
                  single.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: ArsiranPalette.white,
                  ),
                ),
              ),
            ),
            _KeepRatioToggle(
              keepRatio: keepRatio,
              onChanged: (keep) => _setKeepRatio(single, keep),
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
            if (single is PathObject && c.canBreakApartSelectedCurves)
              _BarButton(
                label: 'Break Apart',
                icon: LucideIcons.scissors,
                onTap: c.breakApartSelectedCurves,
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

    return SizedBox.shrink();
  }

  void _setKeepRatio(VectorObject obj, bool keep) {
    if (obj is ImageObject) {
      if (obj.aspectLocked != keep) {
        controller.commitObjectChange(obj.copyWith(aspectLocked: keep));
        controller.showToast(keep ? 'Keep Aspect Ratio' : 'Unconstrained');
      }
    } else {
      controller.setKeepAspectRatio(keep);
      controller.showToast(keep ? 'Keep Aspect Ratio' : 'Unconstrained');
    }
  }

  void _setDefaultKeepRatio(bool keep) {
    if (controller.keepAspectRatio == keep) return;
    controller.setKeepAspectRatio(keep);
    controller.showToast(keep ? 'Keep Aspect Ratio' : 'Unconstrained');
  }

  Widget _monoText(String text) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
          fontFamily: 'JetBrains Mono',
        ),
      ),
    );
  }
}

class _KeepRatioToggle extends StatelessWidget {
  const _KeepRatioToggle({required this.keepRatio, required this.onChanged});

  final bool keepRatio;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ArsiranPalette.adapt(const Color(0x4D000000)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _BarButton(
            key: const ValueKey('keep-ratio-on'),
            label: 'Keep Ratio',
            icon: LucideIcons.lock,
            active: keepRatio,
            onTap: () => onChanged(true),
          ),
          _BarButton(
            key: const ValueKey('keep-ratio-free'),
            label: 'Unconstrained',
            icon: LucideIcons.unlock,
            active: !keepRatio,
            onTap: () => onChanged(false),
          ),
        ],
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
          padding: EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            '${c.selectedObjectIds.length} selected',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: ArsiranPalette.white,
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
        if (c.canBreakApartSelectedCurves)
          _BarButton(
            label: 'Break Apart',
            icon: LucideIcons.scissors,
            onTap: c.breakApartSelectedCurves,
          ),
        _BarButton(
          key: const ValueKey('multi-select-delete'),
          label: 'Delete',
          icon: LucideIcons.trash2,
          danger: true,
          onTap: c.deleteSelected,
        ),
        if (canBoolean) ...[
          _BarButton(
            label: 'Union',
            customIcon: BooleanIcon(op: BooleanOpType.union),
            onTap: () => c.booleanOp(BooleanOpType.union),
          ),
          _BarButton(
            label: 'Subtract',
            customIcon: BooleanIcon(op: BooleanOpType.subtract),
            onTap: () => c.booleanOp(BooleanOpType.subtract),
          ),
          _BarButton(
            label: 'Intersect',
            customIcon: BooleanIcon(op: BooleanOpType.intersect),
            onTap: () => c.booleanOp(BooleanOpType.intersect),
          ),
          _BarButton(
            label: 'Exclude',
            customIcon: BooleanIcon(op: BooleanOpType.exclude),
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
