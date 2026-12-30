import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'app_palette.dart';

import '../pro_bridge/pro_api.dart';
import '../core/free_limits.dart';
import '../core/units.dart';
import '../models/vector.dart';
import '../state/studio_controller.dart';
import 'phone_sheet.dart';
import 'rename_dialog.dart';

class ExportRequest {
  ExportRequest({
    required this.format,
    required this.dpi,
    this.action = ExportAction.save,
    this.options = const ExportOptions(),
    this.selectionOnly = false,
  });

  final ExportFormat format;
  final double dpi;
  final ExportAction action;
  final ExportOptions options;
  final bool selectionOnly;
}

Future<ExportRequest?> showExportDialog(
  BuildContext context, {
  required VectorDocument doc,
  StudioController? controller,
  bool initialSelectionOnly = false,
}) {
  if (isPhonePortrait(context)) {
    return showPhoneSheet<ExportRequest>(
      context: context,
      heightFactor: 0.92,
      maxHeight: 760,
      builder: (_) => _ExportDialog(
        doc: doc,
        controller: controller,
        sheet: true,
        initialSelectionOnly: initialSelectionOnly,
      ),
    );
  }
  return showDialog<ExportRequest>(
    context: context,
    builder: (_) => _ExportDialog(
      doc: doc,
      controller: controller,
      initialSelectionOnly: initialSelectionOnly,
    ),
  );
}

class _ExportDialog extends StatefulWidget {
  const _ExportDialog({
    required this.doc,
    this.controller,
    this.sheet = false,
    this.initialSelectionOnly = false,
  });

  final VectorDocument doc;
  final StudioController? controller;

  /// Renders inside [PhoneSheetScaffold] instead of an [AlertDialog].
  final bool sheet;

  /// Opens with the free Export Selection scope already enabled when the
  /// controller has an active selection (used by the canvas context menu).
  final bool initialSelectionOnly;

  @override
  State<_ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<_ExportDialog> {
  static const List<({double dpi, String hint})> _dpiPresets = [
    (dpi: 72, hint: 'Screen'),
    (dpi: 96, hint: 'Web'),
    (dpi: 150, hint: 'Draft print'),
    (dpi: 300, hint: 'Print'),
    (dpi: 600, hint: 'High detail'),
    (dpi: 1200, hint: 'Ultra high'),
    (dpi: 2400, hint: 'Maximum'),
  ];

  late final TextEditingController _dpiController;
  late final TextEditingController _widthController;
  late final TextEditingController _heightController;
  late final TextEditingController _bleedController;
  ExportFormat _format = ExportFormat.png;
  ExportAction _action = ExportAction.save;
  bool _batchAllPages = false;
  bool _selectionOnly = false;
  bool _aspectLocked = true;
  bool _customOutputSize = false;
  bool _printReadyPdf = false;
  bool _pdfCropMarks = true;
  bool _svgClean = false;
  bool _svgMinify = false;
  String? _selectedPresetId;

  StudioController? get _controller => widget.controller;
  bool get _proUnlocked => _controller?.brushBundleUnlocked ?? false;

  /// Legacy standalone dialog calls (no controller) keep the full DPI range;
  /// the editor always passes the controller so free-tier limits apply.
  bool get _unlimited => _controller == null || _proUnlocked;

  bool get _canSelectExport {
    final controller = _controller;
    if (controller == null) return false;
    return controller.selectedObjects.isNotEmpty &&
        controller.exportSelectionBounds != null;
  }

  BoundingBox? get _selectionBounds =>
      _selectionOnly ? _controller?.exportSelectionBounds : null;

  /// Artboard used for dimensions, limits, and summaries. Selection exports
  /// crop to the selection bounds and always use a transparent background.
  Artboard get _effectiveArtboard {
    final bounds = _selectionBounds;
    if (bounds == null) return widget.doc.artboard;
    return widget.doc.artboard.copyWith(
      width: math.max(1.0, bounds.width.ceilToDouble()),
      height: math.max(1.0, bounds.height.ceilToDouble()),
      transparentBackground: true,
    );
  }

  bool get _pixelBased => isPixelBasedUnit(widget.doc.artboard.unit);

  double get _maxDpi => _unlimited ? kMaxExportDpi : kFreeMaxExportDpi;

  double get _effectiveProjectDpi {
    final projectDpi = sanitizeDpi(widget.doc.artboard.dpi);
    // Pixel-unit documents export 1:1 with their pixel dimensions by default;
    // project DPI is irrelevant to their export limit.
    if (_pixelBased) return projectDpi;
    return projectDpi > _maxDpi ? _maxDpi : projectDpi;
  }

  @override
  void initState() {
    super.initState();
    _selectionOnly = widget.initialSelectionOnly && _canSelectExport;
    final initialDpi = _effectiveProjectDpi;
    final initialDims = exportPixelDimensions(_effectiveArtboard, initialDpi);
    _dpiController = TextEditingController(
      text: formatDimensionValue(initialDpi),
    );
    _widthController = TextEditingController(text: '${initialDims.width}');
    _heightController = TextEditingController(text: '${initialDims.height}');
    _bleedController = TextEditingController(text: '3');
  }

  @override
  void dispose() {
    _dpiController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    _bleedController.dispose();
    super.dispose();
  }

  double? get _parsedDpi {
    final value = double.tryParse(_dpiController.text.trim());
    if (value == null || !value.isFinite || value < 36 || value > 2400) {
      return null;
    }
    return value;
  }

  bool get _dpiOverLimit {
    if (_pixelBased) return false;
    final parsed = _parsedDpi;
    return parsed != null && parsed > _maxDpi;
  }

  bool get _pixelOverLimit {
    if (!_pixelBased || _unlimited) return false;
    final parsed = _parsedOutputSize;
    if (parsed == null) return false;
    return math.max(parsed.width, parsed.height) > kFreeMaxPixelOutputSide;
  }

  int? _parseOutputDimension(String raw) {
    final value = int.tryParse(raw.trim());
    if (value == null || value < 1 || value > 8192) return null;
    return value;
  }

  ({int width, int height})? get _parsedOutputSize {
    final width = _parseOutputDimension(_widthController.text);
    final height = _parseOutputDimension(_heightController.text);
    if (width == null || height == null) return null;
    return (width: width, height: height);
  }

  bool get _widthValid => _parseOutputDimension(_widthController.text) != null;
  bool get _heightValid =>
      _parseOutputDimension(_heightController.text) != null;

  double? get _parsedBleedMm {
    final value = double.tryParse(_bleedController.text.trim());
    if (value == null || !value.isFinite || value < 0 || value > 20) {
      return null;
    }
    return value;
  }

  void _syncOutputSizeFromDpi(double dpi) {
    final dims = exportPixelDimensions(_effectiveArtboard, dpi);
    _widthController.text = '${dims.width}';
    _heightController.text = '${dims.height}';
  }

  void _syncDpiFromOutput({
    int? width,
    int? height,
  }) {
    final artboard = _effectiveArtboard;
    double? derived;
    if (width != null && width > 0) {
      derived = sanitizeDpi(artboard.dpi) * width / artboard.width;
    } else if (height != null && height > 0) {
      derived = sanitizeDpi(artboard.dpi) * height / artboard.height;
    }
    if (derived == null) return;
    _dpiController.text = formatDimensionValue(sanitizeDpi(derived));
    _dpiController.selection = TextSelection.collapsed(
      offset: _dpiController.text.length,
    );
  }

  void _setDpi(double value) {
    setState(() {
      _dpiController.text = formatDimensionValue(value);
      _dpiController.selection = TextSelection.collapsed(
        offset: _dpiController.text.length,
      );
      _customOutputSize = false;
      _syncOutputSizeFromDpi(value);
    });
  }

  Future<void> _chooseDpi(double value) async {
    if (!_pixelBased && value > _maxDpi + 1e-6) {
      if (!await _ensurePro(
        'Free physical-unit exports are limited to '
        '${kFreeMaxExportDpi.round()} DPI. Unlock higher export DPI with '
        'Arsiran Draw Pro.',
      )) {
        return;
      }
    }
    if (!mounted) return;
    if (!_pixelBased && value > _maxDpi + 1e-6) return;
    _setDpi(value);
  }

  void _onDpiChanged(String _) {
    setState(() {
      _customOutputSize = false;
      final parsed = _parsedDpi;
      if (parsed != null) _syncOutputSizeFromDpi(parsed);
    });
  }

  void _onOutputWidthChanged(String raw) {
    final width = _parseOutputDimension(raw);
    setState(() {
      _customOutputSize = true;
      if (width != null) {
        if (_aspectLocked) {
          final artboard = _effectiveArtboard;
          final height = (width * artboard.height / artboard.width)
              .round()
              .clamp(1, 8192);
          _heightController.text = '$height';
        }
        _syncDpiFromOutput(width: width);
      }
    });
  }

  void _onOutputHeightChanged(String raw) {
    final height = _parseOutputDimension(raw);
    setState(() {
      _customOutputSize = true;
      if (height != null) {
        if (_aspectLocked) {
          final artboard = _effectiveArtboard;
          final width = (height * artboard.width / artboard.height)
              .round()
              .clamp(1, 8192);
          _widthController.text = '$width';
        }
        _syncDpiFromOutput(height: height);
      }
    });
  }

  void _toggleAspectLock() {
    setState(() {
      _aspectLocked = !_aspectLocked;
      if (_aspectLocked) {
        final width = _parseOutputDimension(_widthController.text);
        if (width != null) {
          final artboard = _effectiveArtboard;
          final height = (width * artboard.height / artboard.width)
              .round()
              .clamp(1, 8192);
          _heightController.text = '$height';
          _customOutputSize = true;
          _syncDpiFromOutput(width: width);
        }
      }
    });
  }

  void _setBleed(double value) {
    setState(() {
      _bleedController.text = formatDimensionValue(value);
      _bleedController.selection = TextSelection.collapsed(
        offset: _bleedController.text.length,
      );
    });
  }

  Future<bool> _ensurePro([String? reason]) async {
    final controller = _controller;
    if (controller == null) return false;
    var unlocked = controller.brushBundleUnlocked;
    if (!unlocked) {
      unlocked = await controller.ensureBrushBundleUnlocked(reason: reason);
    }
    if (!mounted) return false;
    setState(() {});
    return unlocked;
  }

  /// Free export scope: crop to the current selection with a transparent
  /// background. Available without Pro gating.
  void _setSelectionOnly(bool next) {
    if (next == _selectionOnly) return;
    if (next && !_canSelectExport) return;
    setState(() {
      _selectionOnly = next;
      if (next) {
        if (_format == ExportFormat.json) _format = ExportFormat.png;
        _batchAllPages = false;
      }
      _customOutputSize = false;
      final dpi = _parsedDpi ?? _effectiveProjectDpi;
      _syncOutputSizeFromDpi(dpi);
    });
  }

  Future<void> _toggleBatchAllPages() async {
    final next = !_batchAllPages;
    if (next &&
        !await _ensurePro(
          'Unlock batch export for all pages with Arsiran Draw Pro.',
        )) {
      return;
    }
    if (!mounted) return;
    setState(() => _batchAllPages = next);
  }

  Future<void> _togglePrintReadyPdf() async {
    final next = !_printReadyPdf;
    if (next &&
        !await _ensurePro(
          'Unlock print-ready PDF with bleed and crop marks.',
        )) {
      return;
    }
    if (!mounted) return;
    setState(() => _printReadyPdf = next);
  }

  Future<void> _toggleSvgClean() async {
    final next = !_svgClean;
    if (next && !await _ensurePro('Unlock Pro SVG cleanup options.')) return;
    if (!mounted) return;
    setState(() => _svgClean = next);
  }

  Future<void> _toggleSvgMinify() async {
    final next = !_svgMinify;
    if (next && !await _ensurePro('Unlock Pro SVG minify options.')) return;
    if (!mounted) return;
    setState(() => _svgMinify = next);
  }

  ExportOptions _effectiveOptions([ExportFormat? format]) {
    final target = format ?? _format;
    final customSize = target != ExportFormat.json && _customOutputSize
        ? _parsedOutputSize
        : null;
    return ExportOptions(
      batchAllPages: target != ExportFormat.json &&
          !_selectionOnly &&
          _batchAllPages,
      printReadyPdf: target == ExportFormat.pdf && _printReadyPdf,
      pdfBleedMm: _parsedBleedMm ?? 3,
      pdfCropMarks: _pdfCropMarks,
      svgClean: target == ExportFormat.svg && _svgClean,
      svgMinify: target == ExportFormat.svg && _svgMinify,
      outputWidth: customSize?.width,
      outputHeight: customSize?.height,
    );
  }

  bool get _usesTrimGuides {
    if (_selectionOnly) return false;
    final artboard = widget.doc.artboard;
    return detectTrimGuideInsets(
          artboard.width,
          artboard.height,
          widget.doc.guides,
        ) !=
        null;
  }

  bool get _canSubmit {
    if (_format == ExportFormat.json) return true;
    if (_pixelBased) {
      if (_parsedOutputSize == null) return false;
      if (_pixelOverLimit) return false;
    } else {
      if (_parsedDpi == null) return false;
      if (_dpiOverLimit) return false;
      if (_parsedOutputSize == null) return false;
    }
    if (_format == ExportFormat.pdf && _printReadyPdf) {
      if (!_usesTrimGuides && _parsedBleedMm == null) return false;
    }
    return true;
  }

  String get _primaryActionLabel => switch (_action) {
        ExportAction.save => 'Export ${_formatLabel(_format)}',
        ExportAction.share => 'Share ${_formatLabel(_format)}',
        ExportAction.drive => 'Save to Drive',
        ExportAction.print => 'Print PDF',
      };

  IconData get _primaryActionIcon => switch (_action) {
        ExportAction.save => LucideIcons.save,
        ExportAction.share => LucideIcons.share2,
        ExportAction.drive => LucideIcons.cloudUpload,
        ExportAction.print => LucideIcons.printer,
      };

  String _formatLabel(ExportFormat format) => switch (format) {
        ExportFormat.svg => 'SVG',
        ExportFormat.pdf => 'PDF',
        ExportFormat.png => 'PNG',
        ExportFormat.jpg => 'JPG',
        ExportFormat.html => 'HTML',
        ExportFormat.json => 'JSON',
      };

  Future<void> _saveExportPreset() async {
    final controller = _controller;
    if (controller == null) return;
    if (!await _ensurePro('Save export presets and unlock Pro production tools.')) return;
    if (!mounted) return;
    final currentDpi = _parsedDpi ?? sanitizeDpi(widget.doc.artboard.dpi);
    final currentSize = _parsedOutputSize;
    final initialName = _pixelBased && currentSize != null
        ? '${_formatLabel(_format)} ${currentSize.width}x${currentSize.height}'
        : '${_formatLabel(_format)} ${currentDpi.round()} DPI';
    final name = await showRenameDialog(
      context,
      title: 'Save Export Preset',
      initialValue: initialName,
      confirmLabel: 'Save Preset',
    );
    if (name == null || !mounted) return;
    final saved = await controller.saveExportPreset(
      name: name,
      format: _format,
      dpi: currentDpi,
      options: _effectiveOptions(),
    );
    if (!mounted) return;
    if (saved) {
      final normalized = normalizePresetName(name, fallback: 'Export Preset');
      final presets = controller.settings.exportPresets;
      final matched = presets
          .where((preset) => preset.name.toLowerCase() == normalized.toLowerCase())
          .firstOrNull;
      setState(() => _selectedPresetId = matched?.id);
    }
  }

  Future<void> _applyPreset(ExportPreset preset) async {
    if (preset.options.usesProFeatures &&
        !await _ensurePro('Unlock Pro export options with Arsiran Draw Pro.')) {
      return;
    }
    if (!mounted) return;
    final presetDpi = sanitizeDpi(preset.dpi);
    final presetDims = resolveExportPixelDimensions(
      _effectiveArtboard,
      presetDpi,
      outputWidth: preset.options.outputWidth,
      outputHeight: preset.options.outputHeight,
    );
    setState(() {
      _format = preset.format == ExportFormat.json && _selectionOnly
          ? ExportFormat.png
          : preset.format;
      _dpiController.text = formatDimensionValue(presetDpi);
      _dpiController.selection = TextSelection.collapsed(
        offset: _dpiController.text.length,
      );
      _widthController.text = '${presetDims.width}';
      _heightController.text = '${presetDims.height}';
      _customOutputSize = preset.options.hasExplicitOutputSize;
      _batchAllPages = _selectionOnly ? false : preset.options.batchAllPages;
      _printReadyPdf = preset.options.printReadyPdf;
      _bleedController.text = formatDimensionValue(preset.options.safeBleedMm);
      _pdfCropMarks = preset.options.pdfCropMarks;
      _svgClean = preset.options.svgClean;
      _svgMinify = preset.options.svgMinify;
      _selectedPresetId = preset.id;
    });
  }

  Future<void> _deletePreset(ExportPreset preset) async {
    final controller = _controller;
    if (controller == null) return;
    await controller.deleteExportPreset(preset.id);
    if (!mounted) return;
    setState(() {
      if (_selectedPresetId == preset.id) _selectedPresetId = null;
    });
  }

  void _submit(ExportAction action) {
    final dpi = _parsedDpi ?? _effectiveProjectDpi;
    final resolvedDpi = _pixelBased
        ? (dpi > kMaxExportDpi ? kMaxExportDpi : dpi)
        : (dpi > _maxDpi ? _maxDpi : dpi);
    Navigator.of(context).pop(
      ExportRequest(
        format: _format,
        dpi: resolvedDpi,
        action: action,
        options: action == ExportAction.print
            ? _effectiveOptions(ExportFormat.pdf)
            : _effectiveOptions(),
        selectionOnly: _selectionOnly && _canSelectExport,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final artboard = _effectiveArtboard;
    final dpi = _parsedDpi ?? _effectiveProjectDpi;
    final parsedOutput = _parsedOutputSize;
    final dims = parsedOutput == null
        ? exportPixelDimensions(artboard, dpi)
        : (width: parsedOutput.width, height: parsedOutput.height);
    final resolutionLabel =
        resolutionLabelForPixels(dims.width, dims.height);
    final resolutionSuffix =
        resolutionLabel == null ? '' : ' ($resolutionLabel)';
    final artboardResolutionLabel = _pixelBased
        ? resolutionLabelForPixels(
            artboard.width.round(),
            artboard.height.round(),
          )
        : null;
    final physical = formatPhysicalDimensions(artboard);
    final canSubmit = _canSubmit;
    final locked = !_proUnlocked;
    final selectionPrefix = _selectionOnly ? 'Selection · ' : '';
    final scopeLabel = _selectionOnly ? 'Selection' : 'Page';

    String summary;
    if (_format == ExportFormat.json) {
      summary = 'Arsiran Draw project data · layers, objects, styles, and templates';
    } else if (_format == ExportFormat.pdf) {
      summary = _pixelBased
          ? '${selectionPrefix}Embedded raster ${dims.width} × ${dims.height} px$resolutionSuffix'
          : '$scopeLabel $physical · embedded raster ${dims.width} × ${dims.height} px$resolutionSuffix';
    } else if (_format == ExportFormat.svg) {
      summary =
          '$selectionPrefix${dims.width} × ${dims.height} px$resolutionSuffix viewport · vector output';
    } else if (_format == ExportFormat.html) {
      summary =
          '$selectionPrefix${dims.width} × ${dims.height} px$resolutionSuffix viewport · HTML + CSS styled vector output';
    } else {
      summary = _pixelBased
          ? '$selectionPrefix${dims.width} × ${dims.height} px$resolutionSuffix'
          : '$scopeLabel ${dims.width} × ${dims.height} px$resolutionSuffix · $physical · ${dpi.round()} DPI';
    }
    if (_format != ExportFormat.json && _batchAllPages && !_selectionOnly) {
      summary = _format == ExportFormat.pdf
          ? 'All pages · one multi-page PDF · ${dims.width} × ${dims.height} px$resolutionSuffix per page'
          : 'All pages · one ZIP archive · ${_formatLabel(_format)} files · ${dims.width} × ${dims.height} px$resolutionSuffix';
    }
    if (_action == ExportAction.print) {
      final pages = widget.doc.pages.length;
      final printScope = _selectionOnly ? 'Selection' : 'Current page';
      summary = _batchAllPages && !_selectionOnly
          ? 'All $pages ${pages == 1 ? 'page' : 'pages'} · one multi-page PDF · ${dims.width} × ${dims.height} px$resolutionSuffix per page'
          : _pixelBased
          ? '$printScope · PDF · ${dims.width} × ${dims.height} px$resolutionSuffix'
          : '$printScope · PDF · ${dims.width} × ${dims.height} px$resolutionSuffix · ${dpi.round()} DPI';
    }

    final contentColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
                padding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: ArsiranPalette.adapt(Color(0x40000000)),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: ArsiranPalette.adapt(Color(0x14FFFFFF))),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.doc.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: ArsiranPalette.white,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      _pixelBased
                          ? '${artboard.width.round()} × ${artboard.height.round()} px${artboardResolutionLabel == null ? '' : ' · $artboardResolutionLabel'}'
                          : '$physical · project ${sanitizeDpi(artboard.dpi).round()} DPI',
                      key: const ValueKey('export-document-info'),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                        fontFamily: 'JetBrains Mono',
                      ),
                    ),
                  ],
                ),
              ),
              if (_canSelectExport) ...[
                SizedBox(height: 10),
                _selectionScopeCard(),
              ],
              SizedBox(height: 16),
              _sectionLabel('Action'),
              SizedBox(height: 8),
              _destinationSection(),
              SizedBox(height: 16),
              _sectionLabel('Format'),
              SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final cardWidth = (constraints.maxWidth - 10) / 2;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _formatCard(
                        cardWidth,
                        ExportFormat.svg,
                        'SVG',
                        'Vector · scalable',
                        LucideIcons.fileCode,
                      ),
                      _formatCard(
                        cardWidth,
                        ExportFormat.pdf,
                        'PDF',
                        'Page · physical size',
                        LucideIcons.fileText,
                      ),
                      _formatCard(
                        cardWidth,
                        ExportFormat.png,
                        'PNG',
                        'Lossless · transparency',
                        LucideIcons.image,
                      ),
                      _formatCard(
                        cardWidth,
                        ExportFormat.jpg,
                        'JPG',
                        'Compact · white background',
                        LucideIcons.fileImage,
                      ),
                      _formatCard(
                        cardWidth,
                        ExportFormat.html,
                        'HTML',
                        'Web · styled with CSS',
                        LucideIcons.globe,
                      ),
                      _formatCard(
                        cardWidth,
                        ExportFormat.json,
                        'JSON',
                        _selectionOnly
                            ? 'Unavailable for selection'
                            : 'Editable project file',
                        LucideIcons.fileJson,
                        disabled: _selectionOnly,
                      ),
                    ],
                  );
                },
              ),
              SizedBox(height: 16),
              if (_format != ExportFormat.json) ...[
                if (!_pixelBased) ...[
                  Row(
                    children: [
                      Expanded(child: _sectionLabel('Export DPI')),
                    SizedBox(
                      width: 108,
                      height: 38,
                      child: TextField(
                        key: ValueKey('export-dpi-field'),
                        controller: _dpiController,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.right,
                        onChanged: _onDpiChanged,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: _parsedDpi == null || _dpiOverLimit
                              ? ArsiranPalette.adapt(Color(0xFFFDA4AF))
                              : ArsiranPalette.white,
                          fontFamily: 'JetBrains Mono',
                        ),
                        decoration: InputDecoration(
                          suffixText: 'DPI',
                          suffixStyle: TextStyle(
                            fontSize: 10.5,
                            color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                            fontFamily: 'JetBrains Mono',
                          ),
                          filled: true,
                          fillColor: ArsiranPalette.adapt(Color(0x4D000000)),
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                              color: _parsedDpi == null || _dpiOverLimit
                                  ? ArsiranPalette.adapt(Color(0xAAFB7185))
                                  : ArsiranPalette.adapt(Color(0x1FFFFFFF)),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                              color: _parsedDpi == null || _dpiOverLimit
                                  ? ArsiranPalette.adapt(Color(0xFFFB7185))
                                  : ArsiranPalette.adapt(Color(0xFF4F7DF3)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (!_unlimited) ...[
                  SizedBox(height: 6),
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
                          'Free: up to ${kFreeMaxExportDpi.round()} DPI · '
                          'Upgrade to Arsiran Draw Pro for up to '
                          '${kMaxExportDpi.round()} DPI',
                          key: ValueKey('export-dpi-limit-hint'),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                SizedBox(height: 8),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cardWidth = (constraints.maxWidth - 16) / 3;
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final preset in _dpiPresets)
                          _dpiCard(cardWidth, preset.dpi, preset.hint),
                      ],
                    );
                  },
                ),
                if (_parsedDpi == null)
                  Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'Enter a DPI between 36 and 2400.',
                      style: TextStyle(
                        fontSize: 11,
                        color: ArsiranPalette.adapt(Color(0xFFFDA4AF)),
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  )
                else if (_dpiOverLimit)
                  Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'Free exports are limited to '
                      '${kFreeMaxExportDpi.round()} DPI. Upgrade to Arsiran Draw Pro '
                      'for higher export DPI.',
                      key: ValueKey('export-dpi-limit-message'),
                      style: TextStyle(
                        fontSize: 11,
                        color: ArsiranPalette.adapt(Color(0xFFFDA4AF)),
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ),
                ],
                if (_pixelBased || arsiranProPackage) ...[
                  SizedBox(height: 10),
                  _outputSizeSection(),
                  if (_pixelBased) ...[
                    if (!_unlimited) ...[
                      if (_pixelOverLimit)
                        Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Free px/dp exports are limited to '
                                '$kFreeMaxPixelOutputSide px on the longest '
                                'side. Upgrade to Arsiran Draw Pro for 4K/8K.',
                                key: ValueKey('export-pixel-limit-message'),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: ArsiranPalette.adapt(
                                    Color(0xFFFDA4AF),
                                  ),
                                  fontFamily: 'Plus Jakarta Sans',
                                ),
                              ),
                              const SizedBox(height: 4),
                              TextButton.icon(
                                key: const ValueKey('export-pixel-unlock'),
                                onPressed: () => _ensurePro(
                                  'Unlock 4K/8K px/dp exports and higher '
                                  'output sizes with Arsiran Draw Pro.',
                                ),
                                style: TextButton.styleFrom(
                                  foregroundColor: ArsiranPalette.accentSoft,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 2,
                                  ),
                                  minimumSize: const Size(0, 28),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                icon: const Icon(LucideIcons.crown, size: 12),
                                label: const Text(
                                  'Unlock 4K/8K with Pro',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    fontFamily: 'Plus Jakarta Sans',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Text(
                            'Free: up to $kFreeMaxPixelOutputSide px '
                            'longest side · Pro: up to 8K (8192 px)',
                            key: ValueKey('export-pixel-limit-hint'),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                              fontFamily: 'Plus Jakarta Sans',
                            ),
                          ),
                        ),
                    ],
                  ] else if (_format == ExportFormat.pdf ||
                      _format == ExportFormat.png ||
                      _format == ExportFormat.jpg)
                    Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text(
                        'Output dimensions are capped at 8192 px on each side.',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: ArsiranPalette.adapt(Color(0xFF64748B)),
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    ),
                ],
                SizedBox(height: 12),
                _summaryBox(summary),
                if (arsiranProPackage) ...[
                  if (!_selectionOnly) ...[
                    SizedBox(height: 10),
                    _batchToggle(locked),
                  ],
                  if (_format == ExportFormat.pdf) ...[
                    SizedBox(height: 10),
                    _pdfProductionSection(locked),
                  ],
                  if (_format == ExportFormat.svg) ...[
                    SizedBox(height: 10),
                    _svgOutputSection(locked),
                  ],
                ],
              ] else ...[
                _summaryBox(summary, sansMono: true),
              ],
              if (arsiranProPackage) ...[
                SizedBox(height: 14),
                _presetSection(locked),
              ],
              if (widget.doc.attributions.isNotEmpty) ...[
                SizedBox(height: 12),
                Container(
                  key: ValueKey('export-attributions'),
                  padding: EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ArsiranPalette.adapt(Color(0x40000000)),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: ArsiranPalette.adapt(Color(0x1AFFFFFF))),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            LucideIcons.fileText,
                            size: 14,
                            color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                          ),
                          SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Asset credits (${widget.doc.attributions.length})',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: ArsiranPalette.adapt(Color(0xFFE2E8F0)),
                                fontFamily: 'Plus Jakarta Sans',
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 6),
                      for (final attribution in widget.doc.attributions)
                        Padding(
                          padding: EdgeInsets.only(bottom: 4),
                          child: Text(
                            attribution.creditLine.trim().isEmpty
                                ? attribution.title
                                : attribution.creditLine,
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.35,
                              color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                              fontFamily: 'Plus Jakarta Sans',
                            ),
                          ),
                        ),
                      SizedBox(height: 2),
                      Text(
                        'Full source and license metadata is included in JSON export; framed credit captions stay visible in the exported artwork.',
                        style: TextStyle(
                          fontSize: 10,
                          height: 1.35,
                          color: ArsiranPalette.adapt(Color(0xFF64748B)),
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
      ],
    );

    if (widget.sheet) {
      return PhoneSheetScaffold(
        key: const ValueKey('export-sheet'),
        title: 'Export Artwork',
        closeKey: const ValueKey('export-sheet-close'),
        onClose: () => Navigator.of(context).pop(),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: contentColumn,
        ),
        footer: Row(
          children: [
            Expanded(
              child: SizedBox(height: 44, child: _cancelButton(context)),
            ),
            SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: SizedBox(height: 44, child: _confirmButton(canSubmit)),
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
        'Export Artwork',
        style: TextStyle(
          color: ArsiranPalette.white,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          fontFamily: 'Plus Jakarta Sans',
        ),
      ),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(child: contentColumn),
      ),
      actions: [
        _cancelButton(context),
        _confirmButton(canSubmit),
      ],
    );
  }

  Widget _cancelButton(BuildContext context) {
    return TextButton(
      onPressed: () => Navigator.of(context).pop(),
      style: TextButton.styleFrom(
        foregroundColor: ArsiranPalette.secondaryText,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      child: Text('Cancel'),
    );
  }

  Widget _confirmButton(bool canSubmit) {
    return FilledButton.icon(
      key: ValueKey('export-confirm'),
      onPressed: canSubmit ? () => _submit(_action) : null,
      style: FilledButton.styleFrom(
        backgroundColor: ArsiranPalette.accent,
        foregroundColor: ArsiranPalette.onAccent,
        disabledBackgroundColor: ArsiranPalette.adapt(Color(0x334F7DF3)),
        disabledForegroundColor: ArsiranPalette.mutedText,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      icon: Icon(_primaryActionIcon, size: 16),
      label: Text(_primaryActionLabel),
    );
  }

  Widget _sectionLabel(String text) => Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
          fontFamily: 'Plus Jakarta Sans',
        ),
      );

  Widget _summaryBox(String summary, {bool sansMono = false}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: ArsiranPalette.adapt(Color(0x334F7DF3)),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: ArsiranPalette.adapt(Color(0x404F7DF3))),
      ),
      child: Text(
        summary,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
          fontFamily: sansMono ? 'Plus Jakarta Sans' : 'JetBrains Mono',
        ),
      ),
    );
  }

  Widget _proPill({required bool locked}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: ArsiranPalette.adapt(Color(0x334F7DF3)),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: ArsiranPalette.adapt(Color(0x664F7DF3))),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (locked) ...[
            Icon(
              LucideIcons.crown,
              size: 9,
              color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
            ),
            SizedBox(width: 3),
          ],
          Text(
            'PRO',
            style: TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
              fontFamily: 'Plus Jakarta Sans',
            ),
          ),
        ],
      ),
    );
  }

  Widget _toggleSwitch({required bool value}) {
    return Container(
      width: 36,
      height: 20,
      padding: EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: value
            ? ArsiranPalette.accent
            : ArsiranPalette.adapt(Color(0x33FFFFFF)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Align(
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: value
                ? ArsiranPalette.onAccent
                : ArsiranPalette.adapt(Color(0xFFCBD5E1)),
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }

  Widget _toggleRow({
    required Key key,
    required String title,
    required String subtitle,
    required bool value,
    required VoidCallback onTap,
    bool pro = false,
    bool locked = false,
  }) {
    final disabledLook = pro && locked;
    return Opacity(
      opacity: disabledLook ? 0.55 : 1,
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: ArsiranPalette.adapt(Color(0xFFE2E8F0)),
                              fontFamily: 'Plus Jakarta Sans',
                            ),
                          ),
                        ),
                        if (pro) ...[
                          SizedBox(width: 6),
                          _proPill(locked: locked),
                        ],
                      ],
                    ),
                    SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.3,
                        color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 10),
              _toggleSwitch(value: value),
            ],
          ),
        ),
      ),
    );
  }

  Widget _productionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool locked,
    required List<Widget> children,
  }) {
    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ArsiranPalette.adapt(Color(0x40000000)),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ArsiranPalette.adapt(Color(0x14FFFFFF))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: ArsiranPalette.adapt(Color(0x334F7DF3)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  size: 14,
                  color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: ArsiranPalette.white,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
              _proPill(locked: locked),
            ],
          ),
          SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 10.5,
              height: 1.3,
              color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
              fontFamily: 'Plus Jakarta Sans',
            ),
          ),
          SizedBox(height: 6),
          ...children,
        ],
      ),
    );
  }

  Widget _selectionScopeCard() {
    final controller = _controller;
    final bounds = controller?.exportSelectionBounds;
    if (controller == null || bounds == null) return const SizedBox.shrink();
    final count = controller.selectedObjects.length;
    final width = math.max(1, bounds.width.ceil());
    final height = math.max(1, bounds.height.ceil());
    final active = _selectionOnly;
    final detail =
        '$count ${count == 1 ? 'object' : 'objects'} · $width × $height px · transparent background';
    return Container(
      key: const ValueKey('export-selection-scope'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: active
            ? ArsiranPalette.adapt(Color(0x264F7DF3))
            : ArsiranPalette.adapt(Color(0x40000000)),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: active
              ? ArsiranPalette.adapt(Color(0xAA4F7DF3))
              : ArsiranPalette.adapt(Color(0x14FFFFFF)),
        ),
      ),
      child: InkWell(
        key: const ValueKey('export-selection-only'),
        onTap: () => _setSelectionOnly(!active),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: active
                      ? ArsiranPalette.adapt(Color(0x334F7DF3))
                      : ArsiranPalette.adapt(Color(0x14FFFFFF)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  LucideIcons.copy,
                  size: 15,
                  color: active
                      ? ArsiranPalette.adapt(Color(0xFF7DA2FF))
                      : ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Export selection only',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: ArsiranPalette.white,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      key: const ValueKey('export-selection-info'),
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.3,
                        color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _toggleSwitch(value: active),
            ],
          ),
        ),
      ),
    );
  }

  Widget _batchToggle(bool locked) {
    final count = widget.doc.pages.length;
    final pageLabel = '$count ${count == 1 ? 'page' : 'pages'}';
    final isPdf = _format == ExportFormat.pdf;
    return _productionCard(
      icon: LucideIcons.layers,
      title: 'Batch Export All Pages',
      subtitle: isPdf
          ? '$pageLabel · one multi-page PDF'
          : '$pageLabel · one file per page in a ZIP archive',
      locked: locked,
      children: [
        _toggleRow(
          key: ValueKey('export-batch-all'),
          title: isPdf ? 'Combine all pages' : 'Batch all pages',
          subtitle: isPdf
              ? 'Combines every page into one multi-page PDF.'
              : 'Exports every page as a ${_formatLabel(_format)} file inside one ZIP archive.',
          value: _batchAllPages,
          pro: true,
          locked: locked,
          onTap: _toggleBatchAllPages,
        ),
      ],
    );
  }

  Widget _pdfProductionSection(bool locked) {
    final artboard = _effectiveArtboard;
    final bleedValue = _parsedBleedMm ?? 3;
    final layout = computePdfPrintLayout(
      artboard,
      _selectionOnly ? const <Guide>[] : widget.doc.guides,
      bleedMm: bleedValue,
      cropMarks: _pdfCropMarks,
    );
    final useGuides = layout.usesTrimGuides;
    final bleedValid = useGuides || _parsedBleedMm != null;
    return _productionCard(
      icon: LucideIcons.scissors,
      title: 'Print-Ready PDF',
      subtitle:
          'Adds PDF Trim/Bleed boxes, bleed artwork, and crop marks for print shops.',
      locked: locked,
      children: [
        _toggleRow(
          key: ValueKey('export-pdf-print-ready'),
          title: 'Bleed & crop marks',
          subtitle: 'TrimBox and BleedBox are embedded in the PDF page.',
          value: _printReadyPdf,
          pro: true,
          locked: locked,
          onTap: _togglePrintReadyPdf,
        ),
        if (_printReadyPdf) ...[
          SizedBox(height: 6),
          if (useGuides)
            Container(
              key: ValueKey('export-pdf-guides-bleed'),
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: ArsiranPalette.adapt(Color(0x264F7DF3)),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: ArsiranPalette.adapt(Color(0x554F7DF3))),
              ),
              child: Text(
                'Trim guides detected · ${layout.bleedMm.toStringAsFixed(2)} mm bleed from document guides',
                style: TextStyle(
                  fontSize: 10.5,
                  color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Bleed per edge',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                ),
                SizedBox(
                  width: 106,
                  height: 36,
                  child: TextField(
                    key: ValueKey('export-pdf-bleed'),
                    controller: _bleedController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textAlign: TextAlign.right,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(
                      fontSize: 12,
                      color: _parsedBleedMm == null
                          ? ArsiranPalette.adapt(Color(0xFFFDA4AF))
                          : ArsiranPalette.white,
                      fontFamily: 'JetBrains Mono',
                    ),
                    decoration: InputDecoration(
                      suffixText: 'mm',
                      suffixStyle: TextStyle(
                        fontSize: 10.5,
                        color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                        fontFamily: 'JetBrains Mono',
                      ),
                      filled: true,
                      fillColor: ArsiranPalette.adapt(Color(0x4D000000)),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: BorderSide(
                          color: _parsedBleedMm == null
                              ? ArsiranPalette.adapt(Color(0xAAFB7185))
                              : ArsiranPalette.adapt(Color(0x1FFFFFFF)),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: BorderSide(
                          color: _parsedBleedMm == null
                              ? ArsiranPalette.adapt(Color(0xFFFB7185))
                              : ArsiranPalette.adapt(Color(0xFF4F7DF3)),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (!bleedValid)
              Padding(
                padding: EdgeInsets.only(top: 5),
                child: Text(
                  'Enter a bleed between 0 and 20 mm.',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: ArsiranPalette.adapt(Color(0xFFFDA4AF)),
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
            SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final value in const [0.0, 3.0, 5.0, 10.0])
                  _bleedChip(value),
              ],
            ),
          ],
          SizedBox(height: 4),
          _toggleRow(
            key: ValueKey('export-pdf-crop-marks'),
            title: 'Crop marks',
            subtitle: 'Marks sit outside the bleed area in a white slug margin.',
            value: _pdfCropMarks,
            onTap: () => setState(() => _pdfCropMarks = !_pdfCropMarks),
          ),
          SizedBox(height: 4),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: ArsiranPalette.adapt(Color(0x334F7DF3)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Trim ${formatDimensionValue(layout.finalWidthMm)} × ${formatDimensionValue(layout.finalHeightMm)} mm'
              ' · bleed ${layout.bleedMm.toStringAsFixed(1)} mm'
              ' · media ${formatDimensionValue(layout.mediaWidthMm)} × ${formatDimensionValue(layout.mediaHeightMm)} mm',
              style: TextStyle(
                fontSize: 10.5,
                height: 1.35,
                color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                fontFamily: 'JetBrains Mono',
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _svgOutputSection(bool locked) {
    return _productionCard(
      icon: LucideIcons.fileCode,
      title: 'SVG Output Options',
      subtitle: 'Optimize vector markup for handoff or the web.',
      locked: locked,
      children: [
        _toggleRow(
          key: ValueKey('export-svg-clean'),
          title: 'Clean SVG',
          subtitle: 'Removes default presentation attributes and empty groups.',
          value: _svgClean,
          pro: true,
          locked: locked,
          onTap: _toggleSvgClean,
        ),
        _toggleRow(
          key: ValueKey('export-svg-minify'),
          title: 'Minify SVG',
          subtitle: 'Drops the XML declaration and inter-tag whitespace.',
          value: _svgMinify,
          pro: true,
          locked: locked,
          onTap: _toggleSvgMinify,
        ),
      ],
    );
  }

  Widget _presetSection(bool locked) {
    final controller = _controller;
    final presets =
        controller?.settings.exportPresets ?? const <ExportPreset>[];
    final dpiValid = _format == ExportFormat.json || _parsedDpi != null;
    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ArsiranPalette.adapt(Color(0x40000000)),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ArsiranPalette.adapt(Color(0x14FFFFFF))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.bookmark,
                size: 14,
                color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
              ),
              SizedBox(width: 6),
              Expanded(child: _sectionLabel('Saved Export Presets')),
              _proPill(locked: locked),
            ],
          ),
          SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: Text(
                  controller == null
                      ? 'Open this dialog from the editor to reuse saved formats, DPI, print and SVG settings.'
                      : 'Reuse your format, DPI, batch, print and SVG settings.',
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.3,
                    color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
              SizedBox(width: 8),
              Opacity(
                opacity: controller != null && locked ? 0.55 : 1,
                child: TextButton.icon(
                  key: ValueKey('export-preset-save'),
                  onPressed: controller != null && dpiValid
                      ? _saveExportPreset
                      : null,
                  style: TextButton.styleFrom(
                    foregroundColor: controller != null && locked
                        ? ArsiranPalette.mutedText
                        : ArsiranPalette.accentSoft,
                    disabledForegroundColor: ArsiranPalette.mutedText,
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    minimumSize: Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: Icon(
                    controller != null && !locked
                        ? LucideIcons.bookmarkPlus
                        : LucideIcons.crown,
                    size: 13,
                  ),
                  label: Text(
                    'Save As...',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (presets.isNotEmpty) ...[
            SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in presets)
                  Opacity(
                    opacity: locked &&
                            preset.options.usesProFeatures
                        ? 0.55
                        : 1,
                    child: _presetChip(preset),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _presetChip(ExportPreset preset) {
    final selected = _selectedPresetId == preset.id;
    final options = <String>[];
    if (preset.options.batchAllPages) options.add('Batch');
    if (preset.options.printReadyPdf) options.add('Print');
    if (preset.options.svgClean) options.add('Clean');
    if (preset.options.svgMinify) options.add('Minify');
    final detail = [
      _formatLabel(preset.format),
      '${preset.dpi.round()} DPI',
      if (options.isNotEmpty) options.join(' + '),
    ].join(' · ');
    return Container(
      key: ValueKey('export-preset-${preset.id}'),
      constraints: BoxConstraints(maxWidth: 230),
      decoration: BoxDecoration(
        color: selected
            ? ArsiranPalette.adapt(Color(0x2E4F7DF3))
            : ArsiranPalette.adapt(Color(0x33000000)),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: selected
              ? ArsiranPalette.accent
              : ArsiranPalette.adapt(Color(0x1FFFFFFF)),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: InkWell(
              key: ValueKey('export-preset-apply-${preset.id}'),
              onTap: () => _applyPreset(preset),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: EdgeInsets.fromLTRB(10, 7, 6, 7),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      preset.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? ArsiranPalette.white
                            : ArsiranPalette.adapt(Color(0xFFE2E8F0)),
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                        fontFamily: 'JetBrains Mono',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          InkWell(
            key: ValueKey('export-preset-delete-${preset.id}'),
            onTap: () => _deletePreset(preset),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: EdgeInsets.all(7),
              child: Icon(
                LucideIcons.x,
                size: 13,
                color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bleedChip(double value) {
    final selected = _parsedBleedMm == value;
    return InkWell(
      key: ValueKey('export-pdf-bleed-${value.round()}'),
      onTap: () => _setBleed(value),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 28,
        padding: EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? ArsiranPalette.adapt(Color(0xFF4F7DF3))
              : ArsiranPalette.adapt(Color(0x14FFFFFF)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          '${value.round()} mm',
          style: TextStyle(
            fontSize: 10.5,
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

  Widget _destinationSection() {
    final destinations =
        <({ExportAction action, String label, String detail, IconData icon})>[
      (
        action: ExportAction.save,
        label: 'Save file',
        detail: 'Download to a chosen location',
        icon: LucideIcons.save,
      ),
      (
        action: ExportAction.share,
        label: 'Share',
        detail: 'Open the system share sheet',
        icon: LucideIcons.share2,
      ),
      if (_controller?.printService.isAvailable ?? false)
        (
          action: ExportAction.print,
          label: 'Print',
          detail: 'System print dialog · PDF',
          icon: LucideIcons.printer,
        ),
      if (_controller?.googleDriveService.isAvailable ?? false)
        (
          action: ExportAction.drive,
          label: 'Save to Drive',
          detail: 'Upload to your Google Drive',
          icon: LucideIcons.cloudUpload,
        ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final singleColumn = constraints.maxWidth < 420;
        final cardWidth = singleColumn
            ? constraints.maxWidth
            : (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final destination in destinations)
              _destinationCard(
                cardWidth,
                destination.action,
                destination.label,
                destination.detail,
                destination.icon,
              ),
          ],
        );
      },
    );
  }

  Widget _destinationCard(
    double width,
    ExportAction action,
    String label,
    String detail,
    IconData icon,
  ) {
    final selected = _action == action;
    return SizedBox(
      width: width,
      child: InkWell(
        key: ValueKey('export-destination-${action.name}'),
        onTap: () => setState(() => _action = action),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 58,
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? ArsiranPalette.adapt(Color(0x264F7DF3))
                : ArsiranPalette.adapt(Color(0x40000000)),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? ArsiranPalette.adapt(Color(0xAA4F7DF3))
                  : ArsiranPalette.adapt(Color(0x1FFFFFFF)),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: selected
                      ? ArsiranPalette.adapt(Color(0x334F7DF3))
                      : ArsiranPalette.adapt(Color(0x14FFFFFF)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  size: 15,
                  color: selected
                      ? ArsiranPalette.adapt(Color(0xFF7DA2FF))
                      : ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? ArsiranPalette.white
                            : ArsiranPalette.adapt(Color(0xFFE2E8F0)),
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                    SizedBox(height: 1),
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        height: 1.2,
                        color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Icon(
                  LucideIcons.check,
                  size: 14,
                  color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _formatCard(
    double width,
    ExportFormat format,
    String label,
    String detail,
    IconData icon, {
    bool disabled = false,
  }) {
    final selected = _format == format && !disabled;
    return Opacity(
      opacity: disabled ? 0.45 : 1,
      child: SizedBox(
        width: width,
        child: InkWell(
          key: ValueKey('export-format-${format.name}'),
          onTap: disabled ? null : () => setState(() => _format = format),
          borderRadius: BorderRadius.circular(12),
          child: Container(
          height: 64,
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? ArsiranPalette.adapt(Color(0x264F7DF3))
                : ArsiranPalette.adapt(Color(0x40000000)),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? ArsiranPalette.adapt(Color(0xAA4F7DF3))
                  : ArsiranPalette.adapt(Color(0x1FFFFFFF)),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: selected
                      ? ArsiranPalette.adapt(Color(0x334F7DF3))
                      : ArsiranPalette.adapt(Color(0x14FFFFFF)),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  icon,
                  size: 16,
                  color: selected
                      ? ArsiranPalette.adapt(Color(0xFF7DA2FF))
                      : ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                ),
              ),
              SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? ArsiranPalette.white
                            : ArsiranPalette.adapt(Color(0xFFE2E8F0)),
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                    SizedBox(height: 1),
                    Text(
                      detail,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        height: 1.2,
                        color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Icon(
                  LucideIcons.check,
                  size: 14,
                  color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                ),
            ],
          ),
          ),
        ),
      ),
    );
  }

  Widget _outputSizeSection() {
    final parsed = _parsedOutputSize;
    final invalid = parsed == null;
    final resolutionLabel = parsed == null
        ? null
        : resolutionLabelForPixels(parsed.width, parsed.height);
    final labelStyle = TextStyle(
      fontSize: 10.5,
      fontWeight: FontWeight.w600,
      color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
      fontFamily: 'Plus Jakarta Sans',
    );
    return Container(
      key: const ValueKey('export-output-size-section'),
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ArsiranPalette.adapt(Color(0x40000000)),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ArsiranPalette.adapt(Color(0x14FFFFFF))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: _sectionLabel('Output Size')),
              if (resolutionLabel != null) ...[
                Container(
                  key: const ValueKey('export-resolution-label'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: ArsiranPalette.adapt(Color(0x264F7DF3)),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: ArsiranPalette.adapt(Color(0x664F7DF3)),
                    ),
                  ),
                  child: Text(
                    resolutionLabel,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: ArsiranPalette.accentSoft,
                      fontFamily: 'Plus Jakarta Sans',
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              if (_customOutputSize && !_pixelBased)
                TextButton(
                  key: const ValueKey('export-size-follow-dpi'),
                  onPressed: () => _chooseDpi(_effectiveProjectDpi),
                  style: TextButton.styleFrom(
                    foregroundColor: ArsiranPalette.accentSoft,
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Follow DPI',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Width (px)', style: labelStyle),
                    SizedBox(height: 5),
                    _outputSizeField(
                      key: const ValueKey('export-width-field'),
                      controller: _widthController,
                      invalid: !_widthValid,
                      onChanged: _onOutputWidthChanged,
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8),
              Tooltip(
                message: _aspectLocked
                    ? 'Unlock aspect ratio'
                    : 'Lock aspect ratio',
                child: InkWell(
                  key: const ValueKey('export-aspect-lock'),
                  onTap: _toggleAspectLock,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: _aspectLocked
                          ? ArsiranPalette.adapt(Color(0x334F7DF3))
                          : ArsiranPalette.adapt(Color(0x14FFFFFF)),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _aspectLocked
                            ? ArsiranPalette.adapt(Color(0x884F7DF3))
                            : ArsiranPalette.adapt(Color(0x1FFFFFFF)),
                      ),
                    ),
                    child: Icon(
                      _aspectLocked ? LucideIcons.lock : LucideIcons.lockOpen,
                      size: 16,
                      color: _aspectLocked
                          ? ArsiranPalette.adapt(Color(0xFF7DA2FF))
                          : ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                    ),
                  ),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Height (px)', style: labelStyle),
                    SizedBox(height: 5),
                    _outputSizeField(
                      key: const ValueKey('export-height-field'),
                      controller: _heightController,
                      invalid: !_heightValid,
                      onChanged: _onOutputHeightChanged,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (invalid)
            Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Enter width and height between 1 and 8192 px.',
                style: TextStyle(
                  fontSize: 10.5,
                  color: ArsiranPalette.adapt(Color(0xFFFDA4AF)),
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            )
          else
            Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                _pixelBased
                    ? '${parsed.width} × ${parsed.height} px${resolutionLabel == null ? '' : ' · $resolutionLabel'} output · enter width and height in pixels.'
                    : '${parsed.width} × ${parsed.height} px${resolutionLabel == null ? '' : ' · $resolutionLabel'} output · editing size updates DPI; selecting a DPI resets size.',
                style: TextStyle(
                  fontSize: 10,
                  height: 1.35,
                  color: ArsiranPalette.adapt(Color(0xFF64748B)),
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _outputSizeField({
    required Key key,
    required TextEditingController controller,
    required bool invalid,
    required ValueChanged<String> onChanged,
  }) {
    return SizedBox(
      height: 38,
      child: TextField(
        key: key,
        controller: controller,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.right,
        onChanged: onChanged,
        style: TextStyle(
          fontSize: 12.5,
          color: invalid
              ? ArsiranPalette.adapt(Color(0xFFFDA4AF))
              : ArsiranPalette.white,
          fontFamily: 'JetBrains Mono',
        ),
        decoration: InputDecoration(
          suffixText: 'px',
          suffixStyle: TextStyle(
            fontSize: 10.5,
            color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
            fontFamily: 'JetBrains Mono',
          ),
          filled: true,
          fillColor: ArsiranPalette.adapt(Color(0x4D000000)),
          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: invalid
                  ? ArsiranPalette.adapt(Color(0xAAFB7185))
                  : ArsiranPalette.adapt(Color(0x1FFFFFFF)),
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: invalid
                  ? ArsiranPalette.adapt(Color(0xFFFB7185))
                  : ArsiranPalette.adapt(Color(0xFF4F7DF3)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _dpiCard(double width, double value, String hint) {
    final selected = _parsedDpi == value;
    final locked = value > _maxDpi + 1e-6;
    final dims = exportPixelDimensions(_effectiveArtboard, value);
    return Opacity(
      opacity: locked ? 0.55 : 1,
      child: SizedBox(
        width: width,
        child: InkWell(
          key: ValueKey('export-dpi-card-${value.round()}'),
          onTap: () => _chooseDpi(value),
          borderRadius: BorderRadius.circular(11),
          child: Container(
            height: 68,
            padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: selected
                  ? ArsiranPalette.adapt(Color(0x264F7DF3))
                  : ArsiranPalette.adapt(Color(0x40000000)),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: selected
                    ? ArsiranPalette.adapt(Color(0xAA4F7DF3))
                    : ArsiranPalette.adapt(Color(0x1FFFFFFF)),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${value.round()} DPI',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? ArsiranPalette.white
                              : ArsiranPalette.adapt(Color(0xFFE2E8F0)),
                          fontFamily: 'JetBrains Mono',
                        ),
                      ),
                    ),
                    if (selected)
                      Icon(
                        LucideIcons.check,
                        size: 13,
                        color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                      )
                    else if (locked)
                      Icon(
                        LucideIcons.crown,
                        size: 11,
                        color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                      ),
                  ],
                ),
                SizedBox(height: 2),
                Text(
                  hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    color: selected
                        ? ArsiranPalette.adapt(Color(0xFFE2E8F0))
                        : ArsiranPalette.adapt(Color(0xFF94A3B8)),
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
                Text(
                  '${dims.width} × ${dims.height} px',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 8.5,
                    color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                    fontFamily: 'JetBrains Mono',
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
