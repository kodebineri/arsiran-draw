import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';
import 'fox_mascot.dart';

import '../pro_bridge/pro_api.dart';
import '../core/free_limits.dart';
import '../core/google_drive_config.dart';
import '../core/project_store.dart';
import '../core/renderer.dart';
import '../core/settings_store.dart';
import '../core/templates.dart';
import '../core/units.dart';
import '../models/vector.dart';
import '../state/studio_controller.dart';
import 'artboard_limit_dialog.dart';
import 'brand_mark.dart';
import 'google_drive_picker_dialog.dart';
import 'glass_surface.dart';
import 'inspector_panel.dart' show showColorPickerDialog;
import 'phone_sheet.dart';
import 'missing_fonts_dialog.dart';
import 'rename_dialog.dart';
import 'settings_page.dart';
import 'welcome_decoration.dart';

Color get _bg => ArsiranPalette.adapt(Color(0xFF111317));
Color get _panel => ArsiranPalette.adapt(Color(0xFF191C23));
Color get _surface => ArsiranPalette.adapt(Color(0xFF0D0F14));
Color get _accent => ArsiranPalette.adapt(Color(0xFF4F7DF3));
Color get _accentSoft => ArsiranPalette.adapt(Color(0xFF7DA2FF));
Color get _muted => ArsiranPalette.adapt(Color(0xFF94A3B8));

class _DocumentThumbnail extends StatelessWidget {
  const _DocumentThumbnail({
    required this.doc,
    this.padding = 12,
    this.background,
  });

  final VectorDocument doc;
  final double padding;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ColoredBox(
        color: background ?? _surface,
        child: CustomPaint(
          painter: _ThumbnailPainter(doc: doc, padding: padding),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _ThumbnailPainter extends CustomPainter {
  _ThumbnailPainter({required this.doc, required this.padding});

  final VectorDocument doc;
  final double padding;

  @override
  void paint(Canvas canvas, Size size) {
    paintDocumentThumbnail(canvas, doc, size, padding: padding);
  }

  @override
  bool shouldRepaint(covariant _ThumbnailPainter oldDelegate) =>
      oldDelegate.doc != doc || oldDelegate.padding != padding;
}

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, required this.controller});

  final StudioController controller;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  bool _templateMode = true;
  bool _showProTemplates = false;
  TemplateCategory? _templateCategory;
  ProTemplateCategory? _proTemplateCategory;
  String _projectSearch = '';
  String? _confirmDeleteId;

  late final Map<String, VectorDocument> _templatePreviews;
  late final Map<String, VectorDocument> _packPreviews;
  late final TextEditingController _nameController;
  late final TextEditingController _widthController;
  late final TextEditingController _heightController;
  late final TextEditingController _dpiController;
  LengthUnit _customUnit = LengthUnit.px;
  AppSettings? _appliedSettings;
  String _customBg = '#FFFFFF';
  bool _customTransparent = false;

  StudioController get c => widget.controller;

  void _applySettingsDefaults(AppSettings settings) {
    final unit = settings.defaultUnit ?? LengthUnit.px;
    final savedDpi = settings.defaultDpi;
    final useSavedDpi =
        savedDpi != null &&
        (c.isProUnlocked || savedDpi <= kFreeMaxExportDpi);
    final fallbackDpi = c.isProUnlocked
        ? defaultDpi.round()
        : kFreeDefaultDpi.round();
    final dpi = (useSavedDpi ? savedDpi : fallbackDpi).toDouble();
    _customUnit = unit;
    _dpiController.text = formatDimensionValue(dpi);
    _widthController.text = formatDimensionValue(
      unitFromPx(1280, unit, dpi: dpi),
    );
    _heightController.text = formatDimensionValue(
      unitFromPx(800, unit, dpi: dpi),
    );
  }

  Future<void> _openSettingsPage() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SettingsPage(controller: c)),
    );
    if (mounted) {
      setState(() => _appliedSettings = null);
    }
  }

  Future<void> _openFromGoogleDrive() async {
    if (!c.googleDriveService.isAvailable) return;
    final file = await showGoogleDriveFilePicker(
      context,
      service: c.googleDriveService,
      title: 'Open from Google Drive',
      subtitle: 'Projects, vectors, PDFs and images — free with your Google account.',
      extensions: GoogleDriveConfig.openExtensions,
    );
    if (!mounted || file == null) return;
    await c.openFromGoogleDriveFile(
      file,
      fontResolver: (missing) =>
          resolveMissingFontsWithDialog(context, missing),
    );
  }

  @override
  void initState() {
    super.initState();
    _templatePreviews = {
      for (final template in [...projectTemplates, ...proProjectTemplates])
        template.id: template.createDocument(),
    };
    _packPreviews = {
      for (final pack in proVectorPacks)
        pack.id: buildProPackDocument(pack),
    };
    _nameController = TextEditingController(text: 'Untitled Artwork');
    _widthController = TextEditingController(text: '1280');
    _heightController = TextEditingController(text: '800');
    _dpiController = TextEditingController(
      text: formatDimensionValue(kFreeDefaultDpi),
    );
    _appliedSettings = c.settings;
    _applySettingsDefaults(c.settings);
    c.packs.addListener(_handlePacksChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowPackOffer());
  }

  void _handlePacksChanged() => _maybeShowPackOffer();

  /// Offers currently active (available, not-yet-owned) add-on packs as a
  /// popup on Welcome once the remote catalog has loaded, at most once per
  /// app session. The full store opens if the user buys a pack or chooses to
  /// browse all packs.
  void _maybeShowPackOffer() {
    if (!mounted || c.packOfferPopupShown) return;
    final packs = c.packs;
    if (!packs.isAvailable || !packs.initialized) return;
    if (packs.isLoadingCatalog && packs.catalog.isEmpty) return;
    if (packs.catalog.isEmpty) return;
    c.packOfferPopupShown = true;
    if (!packs.catalog.any((pack) => !packs.owns(pack))) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final openStore = await showActivePackOfferPopup(context, c);
      if (!mounted || !openStore) return;
      await showPackStoreSheet(context, c);
    });
  }

  @override
  void dispose() {
    c.packs.removeListener(_handlePacksChanged);
    _nameController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    _dpiController.dispose();
    super.dispose();
  }

  double get _customWidth => double.tryParse(_widthController.text.trim()) ?? 0;
  double get _customHeight =>
      double.tryParse(_heightController.text.trim()) ?? 0;
  double get _customDpi {
    final parsed = double.tryParse(_dpiController.text.trim());
    if (parsed == null || !parsed.isFinite || parsed <= 0) {
      return sanitizeDpi(
        c.isProUnlocked ? defaultDpi : kFreeDefaultDpi,
      );
    }
    return sanitizeDpi(parsed);
  }

  void _setCustomSize(num width, num height) {
    _widthController.text = formatDimensionValue(width.toDouble());
    _heightController.text = formatDimensionValue(height.toDouble());
    setState(() {});
  }

  double _presetWidth(CustomCanvasPreset preset) =>
      unitFromPx(preset.width, _customUnit, dpi: preset.dpi);

  double _presetHeight(CustomCanvasPreset preset) =>
      unitFromPx(preset.height, _customUnit, dpi: preset.dpi);

  void _applySavedSizePreset(CustomCanvasPreset preset) {
    _setCustomSize(_presetWidth(preset), _presetHeight(preset));
  }

  bool _matchesSavedSizePreset(CustomCanvasPreset preset) {
    return formatDimensionValue(_customWidth) ==
            formatDimensionValue(_presetWidth(preset)) &&
        formatDimensionValue(_customHeight) ==
            formatDimensionValue(_presetHeight(preset));
  }

  Future<void> _saveCustomSizePreset() async {
    final dpi = _customDpi;
    final widthValue = _customWidth;
    final heightValue = _customHeight;
    final widthPxRaw = pxFromUnit(widthValue, _customUnit, dpi: dpi);
    final heightPxRaw = pxFromUnit(heightValue, _customUnit, dpi: dpi);
    if (widthPxRaw < minArtboardPixels ||
        widthPxRaw > maxArtboardPixels ||
        heightPxRaw < minArtboardPixels ||
        heightPxRaw > maxArtboardPixels) {
      await showArtboardSizeLimitDialog(
        context,
        unit: _customUnit,
        dpi: dpi,
        detail: 'The requested canvas size is outside the supported range.',
      );
      if (!mounted) return;
      return;
    }
    final unlocked = await c.ensureBrushBundleUnlocked(
      reason: 'Save custom canvas size presets with Arsiran Draw Pro.',
    );
    if (!unlocked || !mounted) return;
    if (widthPxRaw > c.maxCanvasPixels || heightPxRaw > c.maxCanvasPixels) {
      await showArtboardSizeLimitDialog(
        context,
        unit: _customUnit,
        dpi: dpi,
        detail: 'The requested canvas size is outside the supported range.',
      );
      if (!mounted) return;
      return;
    }
    final name = await showRenameDialog(
      context,
      title: 'Save Size Preset',
      initialValue:
          '${formatDimensionValue(widthValue)} x ${formatDimensionValue(heightValue)} ${_customUnit.label}',
      confirmLabel: 'Save Preset',
    );
    if (name == null || !mounted) return;
    await c.saveCustomSizePreset(
      name: name,
      width: pxDimensionFromUnit(widthValue, _customUnit, dpi: dpi),
      height: pxDimensionFromUnit(heightValue, _customUnit, dpi: dpi),
      unit: _customUnit,
      dpi: dpi,
    );
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _deleteSavedSizePreset(CustomCanvasPreset preset) async {
    await c.deleteCustomSizePreset(preset.id);
    if (!mounted) return;
    setState(() {});
  }

  bool _matchesPaperPreset(PaperSizePreset preset, double dpi) {
    final width = unitFromMm(preset.widthMm, _customUnit, dpi: dpi);
    final height = unitFromMm(preset.heightMm, _customUnit, dpi: dpi);
    return formatDimensionValue(_customWidth) == formatDimensionValue(width) &&
        formatDimensionValue(_customHeight) == formatDimensionValue(height);
  }

  List<
    ({
      String key,
      String label,
      String detail,
      bool selected,
      bool requiresPro,
      VoidCallback onTap,
    })
  > _quickDimensionPresets(double dpi) {
    if (_customUnit == LengthUnit.px || _customUnit == LengthUnit.dp) {
      final currentPxW = pxFromUnit(_customWidth, _customUnit, dpi: dpi);
      final currentPxH = pxFromUnit(_customHeight, _customUnit, dpi: dpi);
      return [
        for (final preset in customSizePresets)
          (
            key: 'custom-preset-${preset.label}',
            label: preset.label,
            detail:
                '${preset.width.round()} x ${preset.height.round()}',
            selected:
                (currentPxW - preset.width).abs() < 0.5 &&
                (currentPxH - preset.height).abs() < 0.5,
            requiresPro: !fitsFreeCanvasLimits(
              widthPx: preset.width,
              heightPx: preset.height,
              unit: _customUnit,
              dpi: dpi,
            ),
            onTap: () {
              if (_customUnit == LengthUnit.px) {
                _setCustomSize(preset.width, preset.height);
              } else {
                _setCustomSize(
                  unitFromPx(preset.width, LengthUnit.dp, dpi: dpi),
                  unitFromPx(preset.height, LengthUnit.dp, dpi: dpi),
                );
              }
            },
          ),
      ];
    }
    return [
      for (final preset in paperSizePresets)
        (
          key: 'custom-paper-${preset.label}',
          label: preset.label,
          detail:
              '${formatDimensionValue(unitFromMm(preset.widthMm, _customUnit, dpi: dpi))} x '
              '${formatDimensionValue(unitFromMm(preset.heightMm, _customUnit, dpi: dpi))} '
              '${_customUnit.label}',
          selected: _matchesPaperPreset(preset, dpi),
          requiresPro: !fitsFreeCanvasLimits(
            widthPx: pxFromUnit(preset.widthMm, LengthUnit.mm, dpi: dpi),
            heightPx: pxFromUnit(preset.heightMm, LengthUnit.mm, dpi: dpi),
            unit: _customUnit,
            dpi: dpi,
          ),
          onTap: () => _setCustomSize(
            unitFromMm(preset.widthMm, _customUnit, dpi: dpi),
            unitFromMm(preset.heightMm, _customUnit, dpi: dpi),
          ),
        ),
    ];
  }

  void _selectCustomUnit(LengthUnit next) {
    if (next == _customUnit) return;
    final dpi = _customDpi;
    final widthPx = pxFromUnit(_customWidth, _customUnit, dpi: dpi);
    final heightPx = pxFromUnit(_customHeight, _customUnit, dpi: dpi);
    _widthController.text = formatDimensionValue(
      unitValueFromPxForDisplay(widthPx, next, dpi: dpi),
    );
    _heightController.text = formatDimensionValue(
      unitValueFromPxForDisplay(heightPx, next, dpi: dpi),
    );
    setState(() => _customUnit = next);
  }

  @override
  Widget build(BuildContext context) {
    ArsiranPalette.setBrightness(Theme.of(context).brightness);
    final currentSettings = c.settings;
    if (!identical(_appliedSettings, currentSettings)) {
      final shouldApplyDefaults = _appliedSettings == null ||
          _appliedSettings!.defaultUnit != currentSettings.defaultUnit ||
          _appliedSettings!.defaultDpi != currentSettings.defaultDpi;
      _appliedSettings = currentSettings;
      if (shouldApplyDefaults) _applySettingsDefaults(currentSettings);
    }
    final projects = c.projects;
    final filteredProjects = _projectSearch.trim().isEmpty
        ? projects
        : projects
              .where(
                (p) => p.doc.name.toLowerCase().contains(
                  _projectSearch.trim().toLowerCase(),
                ),
              )
              .toList();
    final filteredTemplates = _templateCategory == null
        ? projectTemplates
        : projectTemplates
              .where((t) => t.category == _templateCategory)
              .toList();
    final filteredProTemplates = _proTemplateCategory == null
        ? proProjectTemplates
        : proProjectTemplates
              .where((t) => t.proCategory == _proTemplateCategory)
              .toList();

    final screenWidth = MediaQuery.sizeOf(context).width;
    final pagePadding = screenWidth >= 640 ? 32.0 : 16.0;
    final compact = screenWidth < 640;
    final phonePortrait = isPhonePortrait(context);
    final wide = screenWidth >= 900;
    final startColumn = _buildStartColumn(
      filteredTemplates,
      filteredProTemplates,
      projects,
    );
    final savedColumn = _buildSavedProjects(projects, filteredProjects);
    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const Positioned.fill(
            child: WelcomeBackdropDecoration(
              key: ValueKey('welcome-decoration'),
            ),
          ),
          SafeArea(
            child: Stack(
              fit: StackFit.expand,
              children: [
                SingleChildScrollView(
              padding: EdgeInsets.only(top: 84, bottom: 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 1280),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: pagePadding),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (phonePortrait) ...[
                          const BrandMark(
                            key: ValueKey('welcome-brand-logo'),
                            size: 40,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Welcome to Arsiran Draw',
                            style: TextStyle(
                              fontSize: 24,
                              height: 1.15,
                              fontWeight: FontWeight.w700,
                              color: ArsiranPalette.white,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Start a new artwork or continue where you left off.',
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.4,
                              color: _muted,
                            ),
                          ),
                        ] else
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const BrandMark(
                                key: ValueKey('welcome-brand-logo'),
                                size: 46,
                              ),
                              SizedBox(width: compact ? 12 : 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Welcome to Arsiran Draw',
                                      style: TextStyle(
                                        fontSize: compact ? 25 : 30,
                                        fontWeight: FontWeight.w700,
                                        color: ArsiranPalette.white,
                                        letterSpacing: -0.5,
                                      ),
                                    ),
                                    SizedBox(height: 6),
                                    Text(
                                      compact
                                          ? 'Start a new artwork or continue where you left off.'
                                          : 'Start a new artwork or continue where you left off. Saved projects stay on the right.',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: _muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        SizedBox(height: phonePortrait ? 20 : (compact ? 24 : 32)),
                        if (wide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 5, child: startColumn),
                              const SizedBox(width: 28),
                              Expanded(flex: 6, child: savedColumn),
                            ],
                          )
                        else if (phonePortrait) ...[
                          Column(
                            key: const ValueKey('welcome-start-section'),
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [_buildPrimaryActions(projects)],
                          ),
                          SizedBox(height: phonePortrait ? 28 : 34),
                          savedColumn,
                          SizedBox(height: phonePortrait ? 28 : 34),
                          _buildCreateSection(
                            filteredTemplates,
                            filteredProTemplates,
                          ),
                        ] else ...[
                          startColumn,
                          const SizedBox(height: 34),
                          savedColumn,
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
                Positioned(
                  top: 16,
                  right: pagePadding,
                  child: _buildFloatingActions(compact: compact),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStartColumn(
    List<ProjectTemplate> filteredTemplates,
    List<ProjectTemplate> filteredProTemplates,
    List<SavedProject> projects,
  ) {
    return Column(
      key: const ValueKey('welcome-start-section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildPrimaryActions(projects),
        const SizedBox(height: 26),
        _buildCreateSection(filteredTemplates, filteredProTemplates),
      ],
    );
  }

  Widget _buildPrimaryActions(List<SavedProject> projects) {
    final active = c.hasActiveCanvas;
    final latest = projects.isNotEmpty ? projects.first : null;
    final continueDoc = active ? c.doc : latest?.doc;
    final activeSaved = active
        ? projects.where((p) => p.id == c.doc.id).firstOrNull
        : null;
    final continueUpdatedAt = active
        ? (activeSaved?.updatedAt ?? latest?.updatedAt)
        : latest?.updatedAt;
    final SavedProject? continueProject =
        continueDoc == null ? null : latest;
    final startCard = _WelcomeActionCard(
      key: const ValueKey('welcome-start-new'),
      icon: LucideIcons.plus,
      title: 'Start New',
      subtitle: 'Blank canvas · 1280 × 800 px',
      emphasized: true,
      onTap: () async {
        await c.createCustomProject(
          name: 'Untitled Artwork',
          width: 1280,
          height: 800,
          backgroundColor: '#FFFFFF',
          transparentBackground: false,
        );
      },
    );
    final continueCard = continueDoc == null
        ? null
        : _WelcomeActionCard(
            key: const ValueKey('welcome-continue'),
            icon: LucideIcons.play,
            title: 'Continue',
            subtitle:
                '${continueDoc.name}'
                '${continueUpdatedAt == null ? '' : ' · ${formatRelativeTime(continueUpdatedAt)}'}',
            emphasized: false,
            onTap: () async {
              if (active) {
                c.resumeCanvas();
              } else if (continueProject != null) {
                await c.openProjectFromSaved(continueProject);
              }
            },
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        startCard,
        if (continueCard != null) ...[
          const SizedBox(height: 10),
          continueCard,
        ],
      ],
    );
  }

  Widget _buildFloatingActions({required bool compact}) {
    return GlassSurface(
      padding: EdgeInsets.all(6),
      color: _panel,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: ArsiranPalette.adapt(Color(0x1AFFFFFF))),
      blurSigma: 18,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _HeaderIconButton(
            key: const ValueKey('welcome-settings-button'),
            icon: LucideIcons.settings,
            tooltip: 'Settings',
            onPressed: _openSettingsPage,
          ),
          if (c.googleDriveService.isAvailable) ...[
            SizedBox(width: compact ? 8 : 10),
            if (compact)
              _HeaderIconButton(
                key: const ValueKey('welcome-drive-button'),
                icon: LucideIcons.cloudDownload,
                tooltip: 'Open from Google Drive',
                onPressed: _openFromGoogleDrive,
              )
            else
              _HeaderButton(
                key: const ValueKey('welcome-drive-button'),
                icon: LucideIcons.cloudDownload,
                label: 'Google Drive',
                onPressed: _openFromGoogleDrive,
              ),
          ],
          SizedBox(width: compact ? 8 : 10),
          if (compact)
            _HeaderIconButton(
              icon: LucideIcons.folderOpen,
              tooltip: 'Import Project',
              onPressed: c.importProjectFromFile,
            )
          else
            _HeaderButton(
              icon: LucideIcons.folderOpen,
              label: 'Import Project',
              onPressed: c.importProjectFromFile,
            ),
          if (c.hasActiveCanvas) ...[
            SizedBox(width: compact ? 8 : 10),
            if (compact)
              _HeaderIconButton(
                icon: LucideIcons.arrowRight,
                tooltip: 'Back to Canvas',
                accent: true,
                onPressed: c.resumeCanvas,
              )
            else
              InkWell(
                onTap: c.resumeCanvas,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  height: 42,
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: _accent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Back to Canvas',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: ArsiranPalette.onAccent,
                        ),
                      ),
                      SizedBox(width: 8),
                      Icon(
                        LucideIcons.arrowRight,
                        size: 16,
                        color: ArsiranPalette.onAccent,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildSavedProjects(
    List<SavedProject> projects,
    List<SavedProject> filteredProjects,
  ) {
    final phonePortrait = isPhonePortrait(context);
    return Column(
      key: const ValueKey('welcome-saved-section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 520;
            final titleRow = Row(
              children: [
                Flexible(
                  child: Text(
                    'Saved Projects',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: ArsiranPalette.white,
                    ),
                  ),
                ),
                SizedBox(width: 12),
                Text(
                  '${projects.length} ${projects.length == 1 ? 'project' : 'projects'}',
                  style: TextStyle(
                    fontSize: 12,
                    color: _muted,
                    fontFamily: 'JetBrains Mono',
                  ),
                ),
              ],
            );
            final searchField = SizedBox(
              width: compact ? double.infinity : 240,
              height: 40,
              child: TextField(
                onChanged: (v) => setState(() => _projectSearch = v),
                style: TextStyle(fontSize: 12, color: ArsiranPalette.white),
                decoration: InputDecoration(
                  hintText: 'Search saved projects...',
                  hintStyle: TextStyle(
                    color: ArsiranPalette.adapt(Color(0xFF64748B)),
                  ),
                  prefixIcon: Icon(LucideIcons.search, size: 18, color: _muted),
                  filled: true,
                  fillColor: _panel,
                  contentPadding: EdgeInsets.symmetric(vertical: 8),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: ArsiranPalette.adapt(Color(0x1AFFFFFF)),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: _accent),
                  ),
                ),
              ),
            );
            if (compact) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  titleRow,
                  if (projects.length > 3) ...[
                    SizedBox(height: 12),
                    searchField,
                  ],
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: titleRow),
                if (projects.length > 3) ...[SizedBox(width: 12), searchField],
              ],
            );
          },
        ),
        SizedBox(height: 16),
        if (projects.isEmpty)
          Builder(
            builder: (context) => Container(
              width: double.infinity,
              padding: EdgeInsets.all(phonePortrait ? 20 : 32),
              decoration: BoxDecoration(
                color: _panel,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: ArsiranPalette.adapt(Color(0x1AFFFFFF)),
                ),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 480;
                  final mascot = FoxMascot(
                    asset: foxMascotHeroAsset,
                    imageKey: const ValueKey('welcome-empty-mascot'),
                    size: compact ? 64 : 84,
                    semanticLabel:
                        'Arsiran Draw fox mascot holding a paintbrush',
                    glowColor: _accentSoft,
                    glowOpacity: ArsiranPalette.isDark ? 0.20 : 0.14,
                  );
                  final description = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Create your first project',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: ArsiranPalette.white,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Use Start New or a template — your project appears here automatically as you edit on the canvas.',
                        style: TextStyle(fontSize: 12, color: _muted),
                      ),
                    ],
                  );
                  final importButton = _HeaderButton(
                    icon: LucideIcons.folderOpen,
                    label: compact ? 'Import' : 'Import .arsiran.json',
                    onPressed: c.importProjectFromFile,
                  );
                  if (compact) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            mascot,
                            SizedBox(width: 10),
                            Expanded(child: description),
                          ],
                        ),
                        SizedBox(height: 16),
                        importButton,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      mascot,
                      SizedBox(width: 14),
                      Expanded(child: description),
                      SizedBox(width: 12),
                      importButton,
                    ],
                  );
                },
              ),
            ),
          )
        else if (filteredProjects.isEmpty)
          GlassSurface(
            width: double.infinity,
            padding: EdgeInsets.all(24),
            color: _panel,
            borderRadius: BorderRadius.circular(16),
            blurSigma: 16,
            matte: true,
            child: Row(
              children: [
                Text(
                  'No saved projects match "$_projectSearch".',
                  style: TextStyle(fontSize: 13, color: _muted),
                ),
                Spacer(),
                TextButton(
                  onPressed: () => setState(() => _projectSearch = ''),
                  child: Text('Clear search'),
                ),
              ],
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 1040
                  ? 3
                  : constraints.maxWidth >= 420
                  ? 2
                  : 1;
              final compactCards = phonePortrait && columns == 1;
              final tileWidth =
                  (constraints.maxWidth - 16 * (columns - 1)) / columns;
              return GridView.builder(
                shrinkWrap: true,
                physics: NeverScrollableScrollPhysics(),
                itemCount: filteredProjects.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: compactCards ? 10 : 16,
                  mainAxisExtent: compactCards
                      ? 116
                      : tileWidth * 10 / 16 + 115,
                ),
                itemBuilder: (context, index) => _ProjectCard(
                  project: filteredProjects[index],
                  compact: compactCards,
                  confirmingDelete:
                      _confirmDeleteId == filteredProjects[index].id,
                  onOpen: () => c.openProjectFromSaved(filteredProjects[index]),
                  onDuplicate: () =>
                      c.duplicateSavedProject(filteredProjects[index].id),
                  onDelete: () {
                    if (_confirmDeleteId == filteredProjects[index].id) {
                      setState(() => _confirmDeleteId = null);
                      c.deleteSavedProject(filteredProjects[index].id);
                    } else {
                      setState(
                        () => _confirmDeleteId = filteredProjects[index].id,
                      );
                    }
                  },
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildCreateSection(
    List<ProjectTemplate> filteredTemplates,
    List<ProjectTemplate> filteredProTemplates,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: Padding(
            padding: EdgeInsets.only(top: 8),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 520;
                final title = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Choose a Starting Point',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: ArsiranPalette.white,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Start quickly with a starter template or configure exact custom dimensions.',
                      style: TextStyle(fontSize: 12, color: _muted),
                    ),
                  ],
                );
                final templateTab = _ModeTab(
                  selected: _templateMode,
                  icon: LucideIcons.layoutTemplate,
                  label: 'From Template',
                  onTap: () => setState(() => _templateMode = true),
                );
                final customTab = _ModeTab(
                  selected: !_templateMode,
                  icon: LucideIcons.slidersHorizontal,
                  label: 'Custom Canvas',
                  onTap: () => setState(() => _templateMode = false),
                );
                final toggle = GlassSurface(
                  padding: EdgeInsets.all(4),
                  color: _panel,
                  borderRadius: BorderRadius.circular(12),
                  blurSigma: 16,
                  child: Row(
                    mainAxisSize: compact ? MainAxisSize.max : MainAxisSize.min,
                    children: [
                      if (compact)
                        Expanded(child: templateTab)
                      else
                        templateTab,
                      if (compact) Expanded(child: customTab) else customTab,
                    ],
                  ),
                );
                if (compact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [title, SizedBox(height: 12), toggle],
                  );
                }
                return Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: 12,
                  spacing: 16,
                  children: [title, toggle],
                );
              },
            ),
          ),
        ),
        SizedBox(height: 20),
        if (_templateMode)
          _buildTemplates(filteredTemplates, filteredProTemplates)
        else
          _buildCustomForm(),
      ],
    );
  }

  Widget _buildTemplates(
    List<ProjectTemplate> filteredTemplates,
    List<ProjectTemplate> filteredProTemplates,
  ) {
    final freeCategories = <(TemplateCategory?, String)>[
      (null, 'All Starter'),
      (TemplateCategory.illustration, 'Illustration'),
      (TemplateCategory.social, 'Social & Print'),
      (TemplateCategory.ui, 'UI & Slides'),
    ];
    bool proLocked = !c.brushBundleUnlocked;
    final hasProTemplates = proProjectTemplates.isNotEmpty;
    final showProTemplates = _showProTemplates && hasProTemplates;
    return Column(
      key: ValueKey(
        showProTemplates ? 'pro-template-library' : 'starter-template-library',
      ),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _CategoryChip(
                key: const ValueKey('template-library-starter'),
                label: 'Starter Templates',
                selected: !showProTemplates,
                onTap: () => setState(() => _showProTemplates = false),
              ),
              if (hasProTemplates) ...[
              SizedBox(width: 8),
              _CategoryChip(
                key: const ValueKey('template-library-pro'),
                label: 'Pro Templates · ${proProjectTemplates.length}',
                selected: showProTemplates,
                onTap: () => setState(() => _showProTemplates = true),
              ),
              ],
              if (c.packCatalogAvailable) ...[
                const SizedBox(width: 8),
                _CategoryChip(
                  key: const ValueKey('template-library-packs'),
                  label: 'Add-on Packs',
                  selected: false,
                  onTap: () => showPackStoreSheet(context, c),
                ),
              ],
            ],
          ),
        ),
        SizedBox(height: 12),
        if (!showProTemplates) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (category, label) in freeCategories) ...[
                  _CategoryChip(
                    label: label,
                    selected: _templateCategory == category,
                    onTap: () => setState(() => _templateCategory = category),
                  ),
                  SizedBox(width: 8),
                ],
              ],
            ),
          ),
          SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 860
                  ? 3
                  : constraints.maxWidth >= 420
                  ? 2
                  : 1;
              final compactCards = constraints.maxWidth < 420;
              final tileWidth =
                  (constraints.maxWidth - 16 * (columns - 1)) / columns;
              return GridView.builder(
                shrinkWrap: true,
                physics: NeverScrollableScrollPhysics(),
                itemCount: filteredTemplates.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: compactCards ? 10 : 16,
                  mainAxisExtent: compactCards
                      ? 126
                      : tileWidth * 10 / 16 + 116,
                ),
                itemBuilder: (context, index) {
                  final template = filteredTemplates[index];
                  final previewDoc = _templatePreviews[template.id]!;
                  return _TemplateCard(
                    key: ValueKey('template-${template.id}'),
                    template: template,
                    previewDoc: previewDoc,
                    compact: compactCards,
                    locked: false,
                    onTap: () => c.openTemplate(template),
                  );
                },
              );
            },
          ),
        ] else ...[
          Container(
            key: const ValueKey('pro-license-banner'),
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            decoration: BoxDecoration(
              color: _accent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _accent.withValues(alpha: 0.32)),
            ),
            child: Row(
              children: [
                Icon(
                  proLocked ? LucideIcons.crown : LucideIcons.badgeCheck,
                  size: 18,
                  color: _accentSoft,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        proLocked
                            ? 'Pro Templates & Packs'
                            : 'Pro Asset License',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: ArsiranPalette.white,
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$proAssetLicenseSummary Unlock ${proProjectTemplates.length} job templates, '
                        '${proVectorPacks.length} vector packs, and ${proPalettes.length} curated palettes.',
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.35,
                          color: _muted,
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  key: const ValueKey('pro-license-open'),
                  onPressed: () => showProAssetLicenseDialog(context),
                  style: TextButton.styleFrom(
                    foregroundColor: _accentSoft,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(0, 36),
                  ),
                  child: const Text(
                    'View license',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _CategoryChip(
                key: const ValueKey('pro-template-category-all'),
                label: 'All Pro',
                selected: _proTemplateCategory == null,
                onTap: () => setState(() => _proTemplateCategory = null),
              ),
              for (final category in ProTemplateCategory.values)
                _CategoryChip(
                  key: ValueKey('pro-template-category-${category.name}'),
                  label: category.label,
                  selected: _proTemplateCategory == category,
                  onTap: () =>
                      setState(() => _proTemplateCategory = category),
                ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 860
                  ? 3
                  : constraints.maxWidth >= 420
                  ? 2
                  : 1;
              final compactCards = constraints.maxWidth < 420;
              final tileWidth =
                  (constraints.maxWidth - 16 * (columns - 1)) / columns;
              return GridView.builder(
                shrinkWrap: true,
                physics: NeverScrollableScrollPhysics(),
                itemCount: filteredProTemplates.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: compactCards ? 10 : 16,
                  mainAxisExtent: compactCards
                      ? 132
                      : tileWidth * 10 / 16 + 164,
                ),
                itemBuilder: (context, index) {
                  final template = filteredProTemplates[index];
                  final previewDoc = _templatePreviews[template.id]!;
                  return _TemplateCard(
                    key: ValueKey('pro-template-${template.id}'),
                    template: template,
                    previewDoc: previewDoc,
                    compact: compactCards,
                    locked: proLocked,
                    onTap: () => c.openTemplate(template),
                  );
                },
              );
            },
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Curated Vector Packs & Palettes',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: ArsiranPalette.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Start a new canvas from a pack of editable vector elements with its palette.',
                      style: TextStyle(fontSize: 12, color: _muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${proVectorPacks.length} packs',
                style: TextStyle(
                  fontSize: 12,
                  color: _muted,
                  fontFamily: 'JetBrains Mono',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 280
                  ? 2
                  : 1;
              final tileWidth =
                  (constraints.maxWidth - 14 * (columns - 1)) / columns;
              return Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  for (final pack in proVectorPacks)
                    SizedBox(
                      width: tileWidth,
                      child: _ProPackCard(
                        key: ValueKey('pro-pack-${pack.id}'),
                        pack: pack,
                        previewDoc: _packPreviews[pack.id]!,
                        locked: proLocked,
                        onTap: () => c.openProPack(pack),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _buildCustomForm() {
    final phonePortrait = isPhonePortrait(context);
    final dpi = _customDpi;
    final widthValue = _customWidth > 0
        ? _customWidth
        : unitFromPx(1280, _customUnit, dpi: dpi);
    final heightValue = _customHeight > 0
        ? _customHeight
        : unitFromPx(800, _customUnit, dpi: dpi);
    final previewAspect = (widthValue / (heightValue == 0 ? 1 : heightValue))
        .clamp(0.3, 2.6)
        .toDouble();
    final previewWidthPx = pxFromUnit(widthValue, _customUnit, dpi: dpi);
    final previewHeightPx = pxFromUnit(heightValue, _customUnit, dpi: dpi);
    final previewResolution = resolutionLabelForPixels(
      previewWidthPx.round(),
      previewHeightPx.round(),
    );
    final quickPresets = _quickDimensionPresets(dpi);
    final savedSizes = c.settings.customCanvasPresets;
    final proLocked = !c.brushBundleUnlocked;
    final bgOptions = <(String, String, bool)>[
      ('White', '#FFFFFF', false),
      ('Warm Paper', '#F8FAFC', false),
      ('Studio Dark', '#111317', false),
      ('Transparent', '#FFFFFF', true),
    ];
    return GlassSurface(
      padding: EdgeInsets.all(phonePortrait ? 16 : 24),
      color: _panel,
      borderRadius: BorderRadius.circular(16),
      blurSigma: 20,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          final unitSelector = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Length Unit',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                ),
              ),
              SizedBox(height: 6),
              Row(
                children: [
                  for (final unit in LengthUnit.values) ...[
                    Expanded(
                      child: _CustomUnitButton(
                        key: ValueKey('custom-unit-${unit.name}'),
                        unit: unit,
                        selected: _customUnit == unit,
                        onTap: () => _selectCustomUnit(unit),
                      ),
                    ),
                    if (unit != LengthUnit.inch) SizedBox(width: 6),
                  ],
                ],
              ),
            ],
          );
          final pixelBasedUnit = isPixelBasedUnit(_customUnit);
          final dpiLocked = dpi > kFreeMaxExportDpi && proLocked;
          final dpiField = pixelBasedUnit
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Resolution (DPI)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                      ),
                    ),
                    SizedBox(height: 6),
                    _DarkTextField(
                      fieldKey: ValueKey('custom-dpi-field'),
                      controller: _dpiController,
                      keyboardType: TextInputType.number,
                      mono: true,
                      fontSize: 14,
                      onChanged: (_) => setState(() {}),
                    ),
                    if (!c.isProUnlocked) ...[
                      SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            LucideIcons.crown,
                            size: 10,
                            color: dpiLocked ? ArsiranPalette.pro : _muted,
                          ),
                          SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              dpiLocked
                                  ? '${dpi.round()} DPI needs Pro'
                                  : 'Free: up to ${kFreeMaxExportDpi.round()} DPI',
                              key: ValueKey('custom-dpi-limit-hint'),
                              maxLines: 2,
                              style: TextStyle(
                                fontSize: 9.5,
                                height: 1.2,
                                fontWeight: FontWeight.w600,
                                color: dpiLocked
                                    ? ArsiranPalette.pro
                                    : _muted,
                                fontFamily: 'Plus Jakarta Sans',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                );
          final pixelNote = Row(
            key: const ValueKey('custom-pixel-note'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                proLocked ? LucideIcons.crown : LucideIcons.info,
                size: 11,
                color: proLocked ? ArsiranPalette.pro : _muted,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  proLocked
                      ? 'DPI does not apply to px/dp canvases. Free canvases and '
                            'exports are limited to $kFreeMaxPixelSize px on '
                            'the longest side.'
                      : 'DPI does not apply to px/dp canvases. Export size uses '
                            'pixel dimensions up to 8K (8192 px).',
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.3,
                    color: _muted,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
            ],
          );
          final controls = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Project Name',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                ),
              ),
              SizedBox(height: 6),
              _DarkTextField(
                controller: _nameController,
                hintText: 'Untitled Artwork',
                fontSize: 14,
                onChanged: (_) => setState(() {}),
              ),
              SizedBox(height: 20),
              unitSelector,
              if (pixelBasedUnit) ...[
                SizedBox(height: 8),
                pixelNote,
              ],
              SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Quick Dimensions',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                      ),
                    ),
                  ),
                  SizedBox(width: 8),
                  Opacity(
                    opacity: proLocked ? 0.55 : 1,
                    child: TextButton.icon(
                      key: ValueKey('custom-size-save'),
                      onPressed: _saveCustomSizePreset,
                      style: TextButton.styleFrom(
                        foregroundColor:
                            proLocked ? _muted : _accentSoft,
                        padding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        minimumSize: Size(0, 30),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: Icon(
                        proLocked
                            ? LucideIcons.crown
                            : LucideIcons.bookmarkPlus,
                        size: 13,
                      ),
                      label: Text(
                        'Save Size · Pro',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8),
              Column(
                children: [
                  for (var row = 0; row < quickPresets.length; row += 3) ...[
                    Row(
                      children: [
                        for (
                          var i = row;
                          i < row + 3 && i < quickPresets.length;
                          i++
                        ) ...[
                          Expanded(
                            child: Builder(
                              builder: (context) {
                                final preset = quickPresets[i];
                                final locked =
                                    preset.requiresPro && proLocked;
                                return _PresetButton(
                                  key: ValueKey(preset.key),
                                  label: preset.label,
                                  detail: preset.detail,
                                  selected: preset.selected,
                                  requiresPro: preset.requiresPro,
                                  locked: locked,
                                  onTap: () async {
                                    if (locked) {
                                      final unlocked = await c
                                          .ensureProFeatureUnlocked(
                                            'Unlock 4K/8K canvases and other '
                                            'Pro sizes with Arsiran Draw Pro.',
                                          );
                                      if (!unlocked || !mounted) return;
                                    }
                                    preset.onTap();
                                  },
                                );
                              },
                            ),
                          ),
                          if (i < row + 2 && i < quickPresets.length - 1)
                            SizedBox(width: 8),
                        ],
                      ],
                    ),
                    if (row + 3 < quickPresets.length) SizedBox(height: 8),
                  ],
                ],
              ),
              if (savedSizes.isNotEmpty) ...[
                SizedBox(height: 14),
                Row(
                  children: [
                    Icon(
                      LucideIcons.bookmark,
                      size: 13,
                      color: _muted,
                    ),
                    SizedBox(width: 5),
                    Text(
                      'Saved Sizes',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 7),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final preset in savedSizes)
                      _SavedSizePresetChip(
                        key: ValueKey('saved-size-${preset.id}'),
                        applyKey: ValueKey('saved-size-apply-${preset.id}'),
                        deleteKey: ValueKey('saved-size-delete-${preset.id}'),
                        name: preset.name,
                        detail:
                            '${formatDimensionValue(_presetWidth(preset))} x '
                            '${formatDimensionValue(_presetHeight(preset))} ${_customUnit.label}',
                        selected: _matchesSavedSizePreset(preset),
                        onTap: () => _applySavedSizePreset(preset),
                        onDelete: () => _deleteSavedSizePreset(preset),
                      ),
                  ],
                ),
              ],
              SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Width (${_customUnit.label})',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                          ),
                        ),
                        SizedBox(height: 6),
                        _DarkTextField(
                          fieldKey: ValueKey('custom-width-field'),
                          controller: _widthController,
                          keyboardType: TextInputType.number,
                          mono: true,
                          fontSize: 14,
                          onChanged: (_) => setState(() {}),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 10),
                  InkWell(
                    onTap: () {
                      final w = _customWidth;
                      final h = _customHeight;
                      _setCustomSize(h, w);
                    },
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
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Height (${_customUnit.label})',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                          ),
                        ),
                        SizedBox(height: 6),
                        _DarkTextField(
                          fieldKey: ValueKey('custom-height-field'),
                          controller: _heightController,
                          keyboardType: TextInputType.number,
                          mono: true,
                          fontSize: 14,
                          onChanged: (_) => setState(() {}),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (dpiField != null) ...[
                SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(width: 160, child: dpiField),
                ),
              ],
              SizedBox(height: 8),
              Text(
                '≈ ${previewWidthPx.round()} × ${previewHeightPx.round()} px${previewResolution == null ? '' : ' · $previewResolution'}${pixelBasedUnit ? '' : ' at ${dpi.round()} DPI'}',
                style: TextStyle(
                  fontSize: 11,
                  color: _muted,
                  fontFamily: 'JetBrains Mono',
                ),
              ),
              SizedBox(height: 20),
              Text(
                'Artboard Background',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                ),
              ),
              SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final (label, color, transparent) in bgOptions)
                    _BackgroundButton(
                      label: label,
                      color: color,
                      transparent: transparent,
                      selected: transparent
                          ? _customTransparent
                          : !_customTransparent &&
                                _customBg.toUpperCase() == color.toUpperCase(),
                      onTap: () {
                        setState(() {
                          _customTransparent = transparent;
                          if (!transparent) _customBg = color;
                        });
                      },
                    ),
                  _BackgroundButton(
                    label: 'Custom',
                    color: _customBg,
                    transparent: false,
                    selected:
                        !_customTransparent &&
                        !bgOptions.any(
                          (o) =>
                              !o.$3 &&
                              o.$2.toUpperCase() == _customBg.toUpperCase(),
                        ),
                    onTap: () async {
                      final picked = await showColorPickerDialog(
                        context,
                        _customBg,
                      );
                      if (picked != null && picked.isNotEmpty) {
                        setState(() {
                          _customTransparent = false;
                          _customBg = picked;
                        });
                      }
                    },
                  ),
                ],
              ),
            ],
          );

          final preview = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: phonePortrait ? 240 : 340,
                child: Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(phonePortrait ? 18 : 24),
                  decoration: BoxDecoration(
                    color: _surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: ArsiranPalette.adapt(Color(0x1AFFFFFF)),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CustomPaint(
                        size: Size(
                          previewAspect >= 1 ? 160 : 140 * previewAspect,
                          previewAspect >= 1 ? 160 / previewAspect : 140,
                        ),
                        painter: _CustomPreviewPainter(
                          color: _customBg,
                          transparent: _customTransparent,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        '${formatDimensionValue(widthValue)} × ${formatDimensionValue(heightValue)} ${_customUnit.label}',
                        style: TextStyle(
                          fontSize: 12,
                          color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                          fontFamily: 'JetBrains Mono',
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        '${previewWidthPx.round()} × ${previewHeightPx.round()} px${previewResolution == null ? '' : ' · $previewResolution'}${pixelBasedUnit ? '' : ' · ${dpi.round()} DPI'}',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: _muted,
                          fontFamily: 'JetBrains Mono',
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        c.isProUnlocked
                            ? 'Max per side: ${formatArtboardLimitValue(maxArtboardPixels, _customUnit, dpi: dpi)} (${maxArtboardPixels.round()} px)'
                            : 'Free max: ${freeCanvasSizeLimitSummary(_customUnit)}${isPixelBasedUnit(_customUnit) ? '' : ' at up to ${kFreeMaxExportDpi.round()} DPI'} · Upgrade to Pro for larger canvases',
                        key: ValueKey('custom-max-size-hint'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10,
                          color: _muted,
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: () async {
                    final widthPxRaw = pxFromUnit(
                      widthValue,
                      _customUnit,
                      dpi: dpi,
                    );
                    final heightPxRaw = pxFromUnit(
                      heightValue,
                      _customUnit,
                      dpi: dpi,
                    );
                    if (widthPxRaw < minArtboardPixels ||
                        widthPxRaw > maxArtboardPixels ||
                        heightPxRaw < minArtboardPixels ||
                        heightPxRaw > maxArtboardPixels) {
                      await showArtboardSizeLimitDialog(
                        context,
                        unit: _customUnit,
                        dpi: dpi,
                        detail: 'The requested canvas size is outside the supported range.',
                      );
                      if (!mounted) return;
                      return;
                    }
                    if (!fitsFreeCanvasLimits(
                          widthPx: widthPxRaw,
                          heightPx: heightPxRaw,
                          unit: _customUnit,
                          dpi: dpi,
                        ) &&
                        !c.isProUnlocked) {
                      final unlocked = await c.ensureProFeatureUnlocked(
                        freeCanvasLimitReason(_customUnit),
                      );
                      if (!unlocked || !mounted) return;
                    }
                    final widthPx = pxDimensionFromUnit(
                      widthValue,
                      _customUnit,
                      dpi: dpi,
                    );
                    final heightPx = pxDimensionFromUnit(
                      heightValue,
                      _customUnit,
                      dpi: dpi,
                    );
                    await c.createCustomProject(
                      name: _nameController.text.trim(),
                      width: widthPx,
                      height: heightPx,
                      backgroundColor: _customBg,
                      transparentBackground: _customTransparent,
                      unit: _customUnit,
                      dpi: dpi,
                    );
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: ArsiranPalette.onAccent,
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: Icon(LucideIcons.filePlus2, size: 16),
                  label: Text(
                    'Create Custom Project',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: ArsiranPalette.onAccent,
                    ),
                  ),
                ),
              ),
            ],
          );

          if (wide) {
            final leftWidth = (constraints.maxWidth - 24) * 7 / 12;
            final rightWidth = (constraints.maxWidth - 24) * 5 / 12;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: leftWidth, child: controls),
                SizedBox(width: 24),
                Container(
                  width: rightWidth,
                  padding: EdgeInsets.only(left: 24),
                  decoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(
                        color: ArsiranPalette.adapt(Color(0x1AFFFFFF)),
                      ),
                    ),
                  ),
                  child: preview,
                ),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              controls,
              SizedBox(height: phonePortrait ? 16 : 22),
              preview,
            ],
          );
        },
      ),
    );
  }
}

class _WelcomeActionCard extends StatelessWidget {
  const _WelcomeActionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.emphasized = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final accent = ArsiranPalette.accent;
    final accentSoft = ArsiranPalette.accentSoft;
    final onAccent = ArsiranPalette.onAccent;
    final titleColor = emphasized ? onAccent : ArsiranPalette.white;
    final subtitleColor = emphasized
        ? onAccent.withValues(alpha: 0.86)
        : _muted;
    final iconBackground = emphasized
        ? onAccent.withValues(alpha: 0.16)
        : accent.withValues(alpha: 0.16);
    final iconColor = emphasized ? onAccent : accentSoft;
    final gradientEnd =
        Color.lerp(accent, ArsiranPalette.adapt(Color(0xFF8B5CF6)), 0.55) ??
        accent;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          constraints: const BoxConstraints(minHeight: 88),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            gradient: emphasized
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [accent, gradientEnd],
                  )
                : null,
            color: emphasized ? null : _panel,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: emphasized
                  ? Colors.transparent
                  : ArsiranPalette.adapt(Color(0x1AFFFFFF)),
            ),
            boxShadow: emphasized
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.26),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: subtitleColor,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                LucideIcons.arrowRight,
                size: 18,
                color: emphasized ? onAccent : accentSoft,
              ),
            ],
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
    required this.onPressed,
    this.accent = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: accent ? _accent : ArsiranPalette.adapt(Color(0x14FFFFFF)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            size: 18,
            color: accent ? ArsiranPalette.onAccent : _accentSoft,
          ),
        ),
      ),
    );
  }
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: ArsiranPalette.adapt(Color(0x14FFFFFF)),
        foregroundColor: ArsiranPalette.adapt(Color(0xFFE2E8F0)),
        minimumSize: Size(0, 42),
        padding: EdgeInsets.symmetric(horizontal: 16),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: Icon(icon, size: 16, color: _accentSoft),
      label: Text(
        label,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        height: 40,
        padding: EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: selected ? _accent : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected
                  ? ArsiranPalette.onAccent
                  : ArsiranPalette.adapt(Color(0xFFCBD5E1)),
            ),
            SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? ArsiranPalette.onAccent
                      : ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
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
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 38,
        padding: EdgeInsets.symmetric(horizontal: 13),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? ArsiranPalette.adapt(Color(0x24FFFFFF)) : _panel,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? ArsiranPalette.adapt(Color(0x2EFFFFFF))
                : ArsiranPalette.adapt(Color(0x14FFFFFF)),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: selected ? ArsiranPalette.white : _muted,
          ),
        ),
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.project,
    required this.confirmingDelete,
    required this.onOpen,
    required this.onDuplicate,
    required this.onDelete,
    this.compact = false,
  });

  final SavedProject project;
  final bool confirmingDelete;
  final VoidCallback onOpen;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (compact) return _buildCompact(context);
    return GlassSurface(
      color: _panel,
      borderRadius: BorderRadius.circular(16),
      blurSigma: 16,
      matte: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: InkWell(
              onTap: onOpen,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: _DocumentThumbnail(
                        doc: project.doc,
                        padding: 0,
                        background: ArsiranPalette.adapt(Color(0xFF0D0F14)),
                      ),
                    ),
                  ),
                  Container(
                    padding: EdgeInsets.fromLTRB(14, 14, 14, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          project.doc.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: ArsiranPalette.white,
                            height: 1.25,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          '${project.doc.artboard.width.round()}×${project.doc.artboard.height.round()}  ·  ${project.doc.layers.length} ${project.doc.layers.length == 1 ? 'layer' : 'layers'}  ·  ${formatRelativeTime(project.updatedAt)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: _muted,
                            fontFamily: 'JetBrains Mono',
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(14, 4, 12, 12),
            child: Row(
              children: [
                TextButton(
                  onPressed: onOpen,
                  style: TextButton.styleFrom(
                    backgroundColor: ArsiranPalette.adapt(Color(0x0FFFFFFF)),
                    foregroundColor: ArsiranPalette.adapt(Color(0xFFE2E8F0)),
                    minimumSize: Size(0, 38),
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    'Open',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                  ),
                ),
                Spacer(),
                IconButton(
                  onPressed: onDuplicate,
                  tooltip: 'Duplicate project',
                  icon: Icon(LucideIcons.copy, size: 16),
                  color: _muted,
                  style: IconButton.styleFrom(
                    fixedSize: Size(40, 40),
                    minimumSize: Size(40, 40),
                    maximumSize: Size(40, 40),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                if (confirmingDelete)
                  TextButton.icon(
                    onPressed: onDelete,
                    style: TextButton.styleFrom(
                      backgroundColor: ArsiranPalette.adapt(Color(0x40F43F5E)),
                      foregroundColor: ArsiranPalette.adapt(Color(0xFFFDA4AF)),
                      minimumSize: Size(0, 38),
                      padding: EdgeInsets.symmetric(horizontal: 10),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: Icon(LucideIcons.check, size: 14),
                    label: Text('Delete', style: TextStyle(fontSize: 12)),
                  )
                else
                  IconButton(
                    onPressed: onDelete,
                    tooltip: 'Delete project',
                    icon: Icon(LucideIcons.trash2, size: 16),
                    color: _muted,
                    style: IconButton.styleFrom(
                      fixedSize: Size(40, 40),
                      minimumSize: Size(40, 40),
                      maximumSize: Size(40, 40),
                      padding: EdgeInsets.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompact(BuildContext context) {
    final thumbBg = ArsiranPalette.adapt(Color(0xFF0D0F14));
    final meta =
        '${project.doc.artboard.width.round()}×${project.doc.artboard.height.round()} · '
        '${project.doc.layers.length} ${project.doc.layers.length == 1 ? 'layer' : 'layers'} · '
        '${formatRelativeTime(project.updatedAt)}';
    return GlassSurface(
      color: _panel,
      borderRadius: BorderRadius.circular(16),
      blurSigma: 16,
      matte: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 104,
                    height: 78,
                    color: thumbBg,
                    padding: const EdgeInsets.all(6),
                    child: _DocumentThumbnail(
                      doc: project.doc,
                      padding: 0,
                      background: thumbBg,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        project.doc.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: ArsiranPalette.white,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: _muted,
                          fontFamily: 'JetBrains Mono',
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          TextButton(
                            onPressed: onOpen,
                            style: TextButton.styleFrom(
                              backgroundColor: ArsiranPalette.adapt(
                                Color(0x0FFFFFFF),
                              ),
                              foregroundColor: ArsiranPalette.adapt(
                                Color(0xFFE2E8F0),
                              ),
                              minimumSize: const Size(0, 34),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: Text(
                              'Open',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                height: 1.2,
                              ),
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            onPressed: onDuplicate,
                            tooltip: 'Duplicate project',
                            icon: Icon(LucideIcons.copy, size: 15),
                            color: _muted,
                            style: IconButton.styleFrom(
                              fixedSize: const Size(34, 34),
                              minimumSize: const Size(34, 34),
                              maximumSize: const Size(34, 34),
                              padding: EdgeInsets.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          if (confirmingDelete)
                            TextButton.icon(
                              onPressed: onDelete,
                              style: TextButton.styleFrom(
                                backgroundColor: ArsiranPalette.adapt(
                                  Color(0x40F43F5E),
                                ),
                                foregroundColor: ArsiranPalette.adapt(
                                  Color(0xFFFDA4AF),
                                ),
                                minimumSize: const Size(0, 34),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              icon: Icon(LucideIcons.check, size: 13),
                              label: Text(
                                'Delete',
                                style: TextStyle(fontSize: 11),
                              ),
                            )
                          else
                            IconButton(
                              onPressed: onDelete,
                              tooltip: 'Delete project',
                              icon: Icon(LucideIcons.trash2, size: 15),
                              color: _muted,
                              style: IconButton.styleFrom(
                                fixedSize: const Size(34, 34),
                                minimumSize: const Size(34, 34),
                                maximumSize: const Size(34, 34),
                                padding: EdgeInsets.zero,
                                tapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                        ],
                      ),
                    ],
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

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({
    super.key,
    required this.template,
    required this.previewDoc,
    required this.onTap,
    this.locked = false,
    this.compact = false,
  });

  final ProjectTemplate template;
  final VectorDocument previewDoc;
  final VoidCallback onTap;
  final bool locked;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (compact) return _buildCompact(context);
    return Opacity(
      opacity: locked ? 0.55 : 1,
      child: GlassSurface(
        color: _panel,
        borderRadius: BorderRadius.circular(16),
        blurSigma: 16,
        matte: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 16 / 10,
                child: Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ArsiranPalette.adapt(Color(0xFF0D0F14)),
                    border: Border(
                      bottom: BorderSide(
                        color: ArsiranPalette.adapt(Color(0x14FFFFFF)),
                      ),
                    ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _DocumentThumbnail(
                        doc: previewDoc,
                        padding: 0,
                        background: ArsiranPalette.adapt(Color(0xFF0D0F14)),
                      ),
                      if (previewDoc.pages.length > 1)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: _PagesBadge(
                            key: ValueKey('template-pages-${template.id}'),
                            count: previewDoc.pages.length,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  template.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: ArsiranPalette.white,
                                    height: 1.25,
                                  ),
                                ),
                              ),
                              if (template.isPro) ...[
                                const _ProBadge(),
                                const SizedBox(width: 6),
                              ],
                              Icon(
                                locked ? LucideIcons.crown : LucideIcons.plus,
                                size: 16,
                                color: locked ? _accentSoft : _muted,
                              ),
                            ],
                          ),
                          SizedBox(height: 6),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  template.categoryLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: _muted,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                              Padding(
                                padding: EdgeInsets.symmetric(horizontal: 6),
                                child: Text(
                                  '·',
                                  style: TextStyle(fontSize: 12, color: _muted),
                                ),
                              ),
                              Text(
                                '${template.width.round()}×${template.height.round()}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: _muted,
                                  fontFamily: 'JetBrains Mono',
                                  height: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (template.paletteId != null) ...[
                              _PaletteDots(
                                colors: proPaletteById(template.paletteId!).colors,
                              ),
                              const SizedBox(height: 4),
                            ],
                            Text(
                              template.description,
                              maxLines: template.isPro ? 1 : 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.35,
                                color: _muted,
                              ),
                            ),
                            if (template.isPro) ...[
                              const SizedBox(height: 5),
                              Row(
                                children: [
                                  Icon(
                                    LucideIcons.badgeCheck,
                                    size: 11,
                                    color: _accentSoft,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      template.paletteId == null
                                          ? 'Commercial use · No attribution'
                                          : '${proPaletteById(template.paletteId!).name} · Commercial use, no attribution',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w600,
                                        color: _accentSoft,
                                        height: 1.2,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildCompact(BuildContext context) {
    final previewBg = ArsiranPalette.adapt(Color(0xFF0D0F14));
    return Opacity(
      opacity: locked ? 0.55 : 1,
      child: GlassSurface(
        color: _panel,
        borderRadius: BorderRadius.circular(16),
        blurSigma: 16,
        matte: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 112,
                      height: 80,
                      color: previewBg,
                      padding: const EdgeInsets.all(6),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _DocumentThumbnail(
                            doc: previewDoc,
                            padding: 0,
                            background: previewBg,
                          ),
                          if (previewDoc.pages.length > 1)
                            Positioned(
                              top: 4,
                              right: 4,
                              child: _PagesBadge(
                                key: ValueKey(
                                  'template-pages-${template.id}',
                                ),
                                count: previewDoc.pages.length,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                template.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: ArsiranPalette.white,
                                  height: 1.2,
                                ),
                              ),
                            ),
                            if (template.isPro) ...[
                              const SizedBox(width: 4),
                              const _ProBadge(),
                            ],
                            const SizedBox(width: 4),
                            Icon(
                              locked ? LucideIcons.crown : LucideIcons.plus,
                              size: 15,
                              color: locked ? _accentSoft : _muted,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                template.categoryLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: _muted,
                                  height: 1.2,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 5),
                              child: Text(
                                '·',
                                style: TextStyle(fontSize: 10.5, color: _muted),
                              ),
                            ),
                            Text(
                              '${template.width.round()}×${template.height.round()}',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: _muted,
                                fontFamily: 'JetBrains Mono',
                                height: 1.2,
                              ),
                            ),
                          ],
                        ),
                        if (template.paletteId != null) ...[
                          const SizedBox(height: 4),
                          _PaletteDots(
                            colors: proPaletteById(template.paletteId!).colors,
                            size: 10,
                          ),
                        ],
                        const SizedBox(height: 4),
                        Text(
                          template.description,
                          maxLines: template.isPro ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            height: 1.3,
                            color: _muted,
                          ),
                        ),
                        if (template.isPro) ...[
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Icon(
                                LucideIcons.badgeCheck,
                                size: 10,
                                color: _accentSoft,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  template.paletteId == null
                                      ? 'Commercial use · No attribution'
                                      : '${proPaletteById(template.paletteId!).name} · Commercial use, no attribution',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w600,
                                    color: _accentSoft,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PagesBadge extends StatelessWidget {
  const _PagesBadge({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: ArsiranPalette.adapt(const Color(0xE60D0F14)),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _accent.withValues(alpha: 0.65)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.layers, size: 9, color: _accentSoft),
          const SizedBox(width: 3),
          Text(
            '$count PAGES',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: _accentSoft,
              fontFamily: 'JetBrains Mono',
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProBadge extends StatelessWidget {
  const _ProBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: _accent.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _accent.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            LucideIcons.crown,
            size: 9,
            color: _accentSoft,
          ),
          const SizedBox(width: 3),
          Text(
            'PRO',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: _accentSoft,
              fontFamily: 'JetBrains Mono',
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _PaletteDots extends StatelessWidget {
  const _PaletteDots({required this.colors, this.size = 11});

  final List<String> colors;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final hex in colors.take(6))
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: parseColor(hex),
                shape: BoxShape.circle,
                border: Border.all(
                  color: ArsiranPalette.adapt(Color(0x33FFFFFF)),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ProPackCard extends StatelessWidget {
  const _ProPackCard({
    super.key,
    required this.pack,
    required this.previewDoc,
    required this.locked,
    required this.onTap,
  });

  final ProVectorPack pack;
  final VectorDocument previewDoc;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = pack.palette;
    return Opacity(
      opacity: locked ? 0.55 : 1,
      child: GlassSurface(
        color: _panel,
        borderRadius: BorderRadius.circular(16),
        blurSigma: 16,
        matte: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Container(
                  margin: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: ArsiranPalette.adapt(Color(0x14FFFFFF)),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _DocumentThumbnail(
                    doc: previewDoc,
                    padding: 6,
                    background: previewDoc.artboard.transparentBackground
                        ? _surface
                        : parseColor(previewDoc.artboard.backgroundColor),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            pack.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: ArsiranPalette.white,
                              fontFamily: 'Plus Jakarta Sans',
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (locked)
                          Icon(LucideIcons.crown, size: 14, color: _accentSoft)
                        else
                          const _ProBadge(),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${pack.category}  ·  ${palette.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: _muted,
                        fontFamily: 'JetBrains Mono',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _PaletteDots(colors: palette.colors, size: 10),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${previewDoc.objects.length} editable elements',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontSize: 9.5,
                              color: _muted,
                              fontFamily: 'JetBrains Mono',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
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

class _SavedSizePresetChip extends StatelessWidget {
  const _SavedSizePresetChip({
    super.key,
    required this.applyKey,
    required this.deleteKey,
    required this.name,
    required this.detail,
    required this.selected,
    required this.onTap,
    required this.onDelete,
  });

  final Key applyKey;
  final Key deleteKey;
  final String name;
  final String detail;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxWidth: 220),
      decoration: BoxDecoration(
        color: selected
            ? ArsiranPalette.adapt(Color(0x2E4F7DF3))
            : ArsiranPalette.adapt(Color(0x40000000)),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: selected ? _accent : ArsiranPalette.adapt(Color(0x14FFFFFF)),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: InkWell(
              key: applyKey,
              onTap: onTap,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: EdgeInsets.fromLTRB(10, 7, 5, 7),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: ArsiranPalette.adapt(Color(0xFFE2E8F0)),
                      ),
                    ),
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        color: _muted,
                        fontFamily: 'JetBrains Mono',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          InkWell(
            key: deleteKey,
            onTap: onDelete,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: EdgeInsets.all(7),
              child: Icon(LucideIcons.x, size: 13, color: _muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomUnitButton extends StatelessWidget {
  const _CustomUnitButton({
    super.key,
    required this.unit,
    required this.selected,
    required this.onTap,
  });

  final LengthUnit unit;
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
          color: selected ? _accent : ArsiranPalette.adapt(Color(0x40000000)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? _accent : ArsiranPalette.adapt(Color(0x14FFFFFF)),
          ),
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              unit.label,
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
        ),
      ),
    );
  }
}

class _PresetButton extends StatelessWidget {
  const _PresetButton({
    super.key,
    required this.label,
    required this.detail,
    required this.selected,
    required this.onTap,
    this.requiresPro = false,
    this.locked = false,
  });

  final String label;
  final String detail;
  final bool selected;
  final VoidCallback onTap;
  final bool requiresPro;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: requiresPro
          ? (locked
                ? 'Requires Arsiran Draw Pro'
                : 'Pro size')
          : '',
      child: Opacity(
        opacity: locked ? 0.55 : 1,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: BoxConstraints(minHeight: 48),
            width: double.infinity,
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: selected
                  ? ArsiranPalette.adapt(Color(0x2E4F7DF3))
                  : ArsiranPalette.adapt(Color(0x40000000)),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected
                    ? _accent
                    : ArsiranPalette.adapt(Color(0x14FFFFFF)),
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
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: locked ? _muted : ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                          height: 1.2,
                        ),
                      ),
                    ),
                    if (requiresPro) ...[
                      SizedBox(width: 4),
                      Icon(
                        LucideIcons.crown,
                        key: ValueKey('preset-crown-$label'),
                        size: 12,
                        color: locked ? _muted : ArsiranPalette.pro,
                      ),
                    ],
                  ],
                ),
                SizedBox(height: 2),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: _muted,
                    fontFamily: 'JetBrains Mono',
                    height: 1.2,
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

class _DarkTextField extends StatelessWidget {
  const _DarkTextField({
    required this.controller,
    this.hintText,
    this.keyboardType,
    this.onChanged,
    this.mono = false,
    this.fontSize = 13,
    this.fieldKey,
  });

  final TextEditingController controller;
  final String? hintText;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final bool mono;
  final double fontSize;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: TextField(
        key: fieldKey,
        controller: controller,
        keyboardType: keyboardType,
        onChanged: onChanged,
        style: TextStyle(
          fontSize: fontSize,
          color: ArsiranPalette.white,
          fontFamily: mono ? 'JetBrains Mono' : 'Plus Jakarta Sans',
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(color: ArsiranPalette.adapt(Color(0xFF64748B))),
          filled: true,
          fillColor: ArsiranPalette.adapt(Color(0x4D000000)),
          contentPadding: EdgeInsets.symmetric(horizontal: 14),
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
      ),
    );
  }
}

class _BackgroundButton extends StatelessWidget {
  const _BackgroundButton({
    required this.label,
    required this.color,
    required this.transparent,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String color;
  final bool transparent;
  final bool selected;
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
          color: selected
              ? ArsiranPalette.adapt(Color(0x334F7DF3))
              : ArsiranPalette.adapt(Color(0x40000000)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? _accent : ArsiranPalette.adapt(Color(0x1AFFFFFF)),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: transparent ? null : parseColor(color),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: ArsiranPalette.adapt(Color(0x33FFFFFF)),
                ),
              ),
              child: transparent
                  ? CustomPaint(painter: _CheckerPainter())
                  : null,
            ),
            SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: selected
                    ? ArsiranPalette.adapt(Color(0xFFE2E8F0))
                    : ArsiranPalette.adapt(Color(0xFFCBD5E1)),
              ),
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
    drawCheckerboard(canvas, Offset.zero & size);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CustomPreviewPainter extends CustomPainter {
  _CustomPreviewPainter({required this.color, required this.transparent});

  final String color;
  final bool transparent;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (transparent) {
      drawCheckerboard(canvas, rect);
    } else {
      canvas.drawRect(rect, Paint()..color = parseColor(color));
    }
  }

  @override
  bool shouldRepaint(covariant _CustomPreviewPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.transparent != transparent;
}
