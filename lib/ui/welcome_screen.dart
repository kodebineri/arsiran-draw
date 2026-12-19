import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/project_store.dart';
import '../core/renderer.dart';
import '../core/templates.dart';
import '../core/units.dart';
import '../models/vector.dart';
import '../state/studio_controller.dart';
import 'artboard_limit_dialog.dart';
import 'inspector_panel.dart' show showColorPickerDialog;

const _bg = Color(0xFF111317);
const _panel = Color(0xFF191C23);
const _surface = Color(0xFF0D0F14);
const _accent = Color(0xFF4F7DF3);
const _accentSoft = Color(0xFF7DA2FF);
const _muted = Color(0xFF94A3B8);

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
    return ColoredBox(
      color: background ?? _surface,
      child: CustomPaint(
        painter: _ThumbnailPainter(doc: doc, padding: padding),
        size: Size.infinite,
      ),
    );
  }
}

class _ThumbnailPainter extends CustomPainter {
  const _ThumbnailPainter({required this.doc, required this.padding});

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
  TemplateCategory? _templateCategory;
  String _projectSearch = '';
  String? _confirmDeleteId;

  late final Map<String, VectorDocument> _templatePreviews;
  late final TextEditingController _nameController;
  late final TextEditingController _widthController;
  late final TextEditingController _heightController;
  late final TextEditingController _dpiController;
  LengthUnit _customUnit = LengthUnit.px;
  String _customBg = '#FFFFFF';
  bool _customTransparent = false;

  StudioController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _templatePreviews = {
      for (final template in projectTemplates)
        template.id: template.createDocument(),
    };
    _nameController = TextEditingController(text: 'Untitled Artwork');
    _widthController = TextEditingController(text: '1280');
    _heightController = TextEditingController(text: '800');
    _dpiController = TextEditingController(text: '300');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    _dpiController.dispose();
    super.dispose();
  }

  double get _customWidth => double.tryParse(_widthController.text.trim()) ?? 0;
  double get _customHeight => double.tryParse(_heightController.text.trim()) ?? 0;
  double get _customDpi =>
      sanitizeDpi(double.tryParse(_dpiController.text.trim()) ?? defaultDpi);

  void _setCustomSize(num width, num height) {
    _widthController.text = formatDimensionValue(width.toDouble());
    _heightController.text = formatDimensionValue(height.toDouble());
    setState(() {});
  }

  bool _matchesPaperPreset(PaperSizePreset preset, double dpi) {
    final width = unitFromMm(preset.widthMm, _customUnit, dpi: dpi);
    final height = unitFromMm(preset.heightMm, _customUnit, dpi: dpi);
    return formatDimensionValue(_customWidth) ==
            formatDimensionValue(width) &&
        formatDimensionValue(_customHeight) == formatDimensionValue(height);
  }

  List<({String key, String label, String detail, bool selected, VoidCallback onTap})>
      _quickDimensionPresets(double dpi) {
    if (_customUnit == LengthUnit.px || _customUnit == LengthUnit.dp) {
      return [
        for (final preset in customSizePresets)
          (
            key: 'custom-preset-${preset.label}',
            label: preset.label,
            detail: '${preset.width.round()} x ${preset.height.round()}',
            selected: _customWidth == preset.width &&
                _customHeight == preset.height,
            onTap: () => _setCustomSize(preset.width, preset.height),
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

    final screenWidth = MediaQuery.sizeOf(context).width;
    final pagePadding = screenWidth >= 640 ? 32.0 : 16.0;
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context, pagePadding),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1280),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: pagePadding),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Welcome to Kromia Studio',
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Open a saved project or start a new illustration from a template or custom canvas.',
                            style: TextStyle(fontSize: 14, color: _muted),
                          ),
                          const SizedBox(height: 40),
                          _buildSavedProjects(projects, filteredProjects),
                          const SizedBox(height: 40),
                          Container(
                            padding: const EdgeInsets.only(top: 8),
                            decoration: const BoxDecoration(
                              border: Border(
                                top: BorderSide(color: Color(0x1AFFFFFF)),
                              ),
                            ),
                            child: _buildCreateSection(filteredTemplates),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, double horizontalPadding) {
    return Container(
      height: 64,
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      decoration: const BoxDecoration(
        color: _panel,
        border: Border(bottom: BorderSide(color: Color(0x1AFFFFFF))),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 640;
          return Row(
            children: [
              const Flexible(
                child: Text(
                  'Kromia',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              const Spacer(),
              if (compact) ...[
                _HeaderIconButton(
                  icon: LucideIcons.folderOpen,
                  tooltip: 'Import Project',
                  onPressed: c.importProjectFromFile,
                ),
                if (c.hasActiveCanvas) ...[
                  const SizedBox(width: 8),
                  _HeaderIconButton(
                    icon: LucideIcons.arrowRight,
                    tooltip: 'Back to Canvas',
                    accent: true,
                    onPressed: c.resumeCanvas,
                  ),
                ],
              ] else ...[
                _HeaderButton(
                  icon: LucideIcons.folderOpen,
                  label: 'Import Project',
                  onPressed: c.importProjectFromFile,
                ),
                if (c.hasActiveCanvas) ...[
                  const SizedBox(width: 10),
                  InkWell(
                    onTap: c.resumeCanvas,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      height: 42,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: _accent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Back to Canvas',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(width: 8),
                          Icon(
                            LucideIcons.arrowRight,
                            size: 16,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildSavedProjects(
    List<SavedProject> projects,
    List<SavedProject> filteredProjects,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 520;
            final titleRow = Row(
              children: [
                const Flexible(
                  child: Text(
                    'Saved Projects',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${projects.length} ${projects.length == 1 ? 'project' : 'projects'}',
                  style: const TextStyle(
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
                style: const TextStyle(fontSize: 12, color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Search saved projects...',
                  hintStyle: const TextStyle(color: Color(0xFF64748B)),
                  prefixIcon: const Icon(
                    LucideIcons.search,
                    size: 18,
                    color: _muted,
                  ),
                  filled: true,
                  fillColor: _panel,
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0x1AFFFFFF)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _accent),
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
                    const SizedBox(height: 12),
                    searchField,
                  ],
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: titleRow),
                if (projects.length > 3) ...[
                  const SizedBox(width: 12),
                  searchField,
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        if (projects.isEmpty)
          Builder(
            builder: (context) => Container(
              width: double.infinity,
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: _panel,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0x1AFFFFFF)),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 360;
                  const description = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'No saved projects yet',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Your projects appear here automatically as you create and edit on the canvas.',
                        style: TextStyle(fontSize: 12, color: _muted),
                      ),
                    ],
                  );
                  final importButton = _HeaderButton(
                    icon: LucideIcons.folderOpen,
                    label: compact ? 'Import' : 'Import .kromia.json',
                    onPressed: c.importProjectFromFile,
                  );
                  if (compact) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        description,
                        const SizedBox(height: 16),
                        importButton,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      const Expanded(child: description),
                      const SizedBox(width: 12),
                      importButton,
                    ],
                  );
                },
              ),
            ),
          )
        else if (filteredProjects.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0x1AFFFFFF)),
            ),
            child: Row(
              children: [
                Text(
                  'No saved projects match “$_projectSearch”.',
                  style: const TextStyle(fontSize: 13, color: _muted),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => setState(() => _projectSearch = ''),
                  child: const Text('Clear search'),
                ),
              ],
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 1080
                  ? 4
                  : constraints.maxWidth >= 680
                  ? 2
                  : 1;
              final tileWidth =
                  (constraints.maxWidth - 16 * (columns - 1)) / columns;
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filteredProjects.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  mainAxisExtent: tileWidth * 10 / 16 + 115,
                ),
                itemBuilder: (context, index) => _ProjectCard(
                  project: filteredProjects[index],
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

  Widget _buildCreateSection(List<ProjectTemplate> filteredTemplates) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 520;
                const title = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Create New Project',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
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
                final toggle = Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: _panel,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0x1AFFFFFF)),
                  ),
                  child: Row(
                    mainAxisSize: compact ? MainAxisSize.max : MainAxisSize.min,
                    children: [
                      if (compact)
                        Expanded(child: templateTab)
                      else
                        templateTab,
                      if (compact)
                        Expanded(child: customTab)
                      else
                        customTab,
                    ],
                  ),
                );
                if (compact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      title,
                      const SizedBox(height: 12),
                      toggle,
                    ],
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
        const SizedBox(height: 20),
        if (_templateMode)
          _buildTemplates(filteredTemplates)
        else
          _buildCustomForm(),
      ],
    );
  }

  Widget _buildTemplates(List<ProjectTemplate> filteredTemplates) {
    final categories = <(TemplateCategory?, String)>[
      (null, 'All Templates'),
      (TemplateCategory.illustration, 'Illustration'),
      (TemplateCategory.social, 'Social & Print'),
      (TemplateCategory.ui, 'UI & Slides'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (category, label) in categories) ...[
                _CategoryChip(
                  label: label,
                  selected: _templateCategory == category,
                  onTap: () => setState(() => _templateCategory = category),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 1080
                ? 4
                : constraints.maxWidth >= 640
                ? 2
                : 1;
            final tileWidth =
                (constraints.maxWidth - 16 * (columns - 1)) / columns;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filteredTemplates.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                mainAxisExtent: tileWidth * 10 / 16 + 116,
              ),
              itemBuilder: (context, index) {
                final template = filteredTemplates[index];
                final previewDoc = _templatePreviews[template.id]!;
                return _TemplateCard(
                  template: template,
                  previewDoc: previewDoc,
                  onTap: () => c.createFromTemplate(template),
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildCustomForm() {
    final dpi = _customDpi;
    final widthValue = _customWidth > 0
        ? _customWidth
        : unitFromPx(1280, _customUnit, dpi: dpi);
    final heightValue = _customHeight > 0
        ? _customHeight
        : unitFromPx(800, _customUnit, dpi: dpi);
    final previewAspect =
        (widthValue / (heightValue == 0 ? 1 : heightValue))
            .clamp(0.3, 2.6)
            .toDouble();
    final previewWidthPx = pxFromUnit(widthValue, _customUnit, dpi: dpi);
    final previewHeightPx = pxFromUnit(heightValue, _customUnit, dpi: dpi);
    final quickPresets = _quickDimensionPresets(dpi);
    final bgOptions = <(String, String, bool)>[
      ('White', '#FFFFFF', false),
      ('Warm Paper', '#F8FAFC', false),
      ('Studio Dark', '#111317', false),
      ('Transparent', '#FFFFFF', true),
    ];
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x1AFFFFFF)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          final compactForm = constraints.maxWidth < 520;
          final unitSelector = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Length Unit',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFCBD5E1),
                ),
              ),
              const SizedBox(height: 6),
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
                    if (unit != LengthUnit.inch) const SizedBox(width: 6),
                  ],
                ],
              ),
            ],
          );
          final dpiField = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Resolution (DPI)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFCBD5E1),
                ),
              ),
              const SizedBox(height: 6),
              _DarkTextField(
                fieldKey: const ValueKey('custom-dpi-field'),
                controller: _dpiController,
                keyboardType: TextInputType.number,
                mono: true,
                fontSize: 14,
                onChanged: (_) => setState(() {}),
              ),
            ],
          );
          final controls = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Project Name',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFCBD5E1),
                ),
              ),
              const SizedBox(height: 6),
              _DarkTextField(
                controller: _nameController,
                hintText: 'Untitled Artwork',
                fontSize: 14,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 20),
              if (compactForm) ...[
                unitSelector,
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(width: 160, child: dpiField),
                ),
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: unitSelector),
                    const SizedBox(width: 14),
                    SizedBox(width: 124, child: dpiField),
                  ],
                ),
              const SizedBox(height: 20),
              const Text(
                'Quick Dimensions',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFCBD5E1),
                ),
              ),
              const SizedBox(height: 8),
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
                            child: _PresetButton(
                              key: ValueKey(quickPresets[i].key),
                              label: quickPresets[i].label,
                              detail: quickPresets[i].detail,
                              selected: quickPresets[i].selected,
                              onTap: quickPresets[i].onTap,
                            ),
                          ),
                          if (i < row + 2 && i < quickPresets.length - 1)
                            const SizedBox(width: 8),
                        ],
                      ],
                    ),
                    if (row + 3 < quickPresets.length)
                      const SizedBox(height: 8),
                  ],
                ],
              ),
              const SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Width (${_customUnit.label})',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFCBD5E1),
                          ),
                        ),
                        const SizedBox(height: 6),
                        _DarkTextField(
                          fieldKey: const ValueKey('custom-width-field'),
                          controller: _widthController,
                          keyboardType: TextInputType.number,
                          mono: true,
                          fontSize: 14,
                          onChanged: (_) => setState(() {}),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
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
                        color: const Color(0x14FFFFFF),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        LucideIcons.arrowLeftRight,
                        size: 17,
                        color: Color(0xFFE2E8F0),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Height (${_customUnit.label})',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFCBD5E1),
                          ),
                        ),
                        const SizedBox(height: 6),
                        _DarkTextField(
                          fieldKey: const ValueKey('custom-height-field'),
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
              const SizedBox(height: 8),
              Text(
                '≈ ${previewWidthPx.round()} × ${previewHeightPx.round()} px at ${dpi.round()} DPI',
                style: const TextStyle(
                  fontSize: 11,
                  color: _muted,
                  fontFamily: 'JetBrains Mono',
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Artboard Background',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFCBD5E1),
                ),
              ),
              const SizedBox(height: 8),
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
                height: 340,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: _surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0x1AFFFFFF)),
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
                      const SizedBox(height: 8),
                      Text(
                        '${formatDimensionValue(widthValue)} × ${formatDimensionValue(heightValue)} ${_customUnit.label}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFCBD5E1),
                          fontFamily: 'JetBrains Mono',
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${previewWidthPx.round()} × ${previewHeightPx.round()} px · ${dpi.round()} DPI',
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: _muted,
                          fontFamily: 'JetBrains Mono',
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Max per side: ${formatArtboardLimitValue(maxArtboardPixels, _customUnit, dpi: dpi)} (${maxArtboardPixels.round()} px)',
                        key: const ValueKey('custom-max-size-hint'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 10,
                          color: _muted,
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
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
                        detail:
                            'The requested canvas size is outside the supported range.',
                      );
                      if (!mounted) return;
                      return;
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
                    c.createCustomProject(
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
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(LucideIcons.filePlus2, size: 16),
                  label: const Text(
                    'Create Custom Project',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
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
                const SizedBox(width: 24),
                Container(
                  width: rightWidth,
                  padding: const EdgeInsets.only(left: 24),
                  decoration: const BoxDecoration(
                    border: Border(left: BorderSide(color: Color(0x1AFFFFFF))),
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
              const SizedBox(height: 22),
              preview,
            ],
          );
        },
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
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
            color: accent ? _accent : const Color(0x14FFFFFF),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            size: 18,
            color: accent ? Colors.white : _accentSoft,
          ),
        ),
      ),
    );
  }
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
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
        backgroundColor: const Color(0x14FFFFFF),
        foregroundColor: const Color(0xFFE2E8F0),
        minimumSize: const Size(0, 42),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: Icon(icon, size: 16, color: _accentSoft),
      label: Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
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
        padding: const EdgeInsets.symmetric(horizontal: 14),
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
              color: selected ? Colors.white : const Color(0xFFCBD5E1),
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : const Color(0xFFCBD5E1),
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
        padding: const EdgeInsets.symmetric(horizontal: 13),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? const Color(0x24FFFFFF) : _panel,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0x2EFFFFFF) : const Color(0x14FFFFFF),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: selected ? Colors.white : _muted,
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
  });

  final SavedProject project;
  final bool confirmingDelete;
  final VoidCallback onOpen;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x1AFFFFFF)),
      ),
      clipBehavior: Clip.antiAlias,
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
                      padding: const EdgeInsets.all(12),
                      child: _DocumentThumbnail(
                        doc: project.doc,
                        padding: 0,
                        background: const Color(0xFF0D0F14),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          project.doc.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${project.doc.artboard.width.round()}×${project.doc.artboard.height.round()}  ·  ${project.doc.layers.length} ${project.doc.layers.length == 1 ? 'layer' : 'layers'}  ·  ${formatRelativeTime(project.updatedAt)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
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
            padding: const EdgeInsets.fromLTRB(14, 4, 12, 12),
            child: Row(
              children: [
                TextButton(
                  onPressed: onOpen,
                  style: TextButton.styleFrom(
                    backgroundColor: const Color(0x0FFFFFFF),
                    foregroundColor: const Color(0xFFE2E8F0),
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Open',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: onDuplicate,
                  tooltip: 'Duplicate project',
                  icon: const Icon(LucideIcons.copy, size: 16),
                  color: _muted,
                  style: IconButton.styleFrom(
                    fixedSize: const Size(40, 40),
                    minimumSize: const Size(40, 40),
                    maximumSize: const Size(40, 40),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                if (confirmingDelete)
                  TextButton.icon(
                    onPressed: onDelete,
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(0x40F43F5E),
                      foregroundColor: const Color(0xFFFDA4AF),
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(LucideIcons.check, size: 14),
                    label: const Text('Delete', style: TextStyle(fontSize: 12)),
                  )
                else
                  IconButton(
                    onPressed: onDelete,
                    tooltip: 'Delete project',
                    icon: const Icon(LucideIcons.trash2, size: 16),
                    color: _muted,
                    style: IconButton.styleFrom(
                      fixedSize: const Size(40, 40),
                      minimumSize: const Size(40, 40),
                      maximumSize: const Size(40, 40),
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
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({
    required this.template,
    required this.previewDoc,
    required this.onTap,
  });

  final ProjectTemplate template;
  final VectorDocument previewDoc;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _panel,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0x1AFFFFFF)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 16 / 10,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: const BoxDecoration(
                    color: Color(0xFF0D0F14),
                    border: Border(
                      bottom: BorderSide(color: Color(0x14FFFFFF)),
                    ),
                  ),
                  child: _DocumentThumbnail(
                    doc: previewDoc,
                    padding: 0,
                    background: const Color(0xFF0D0F14),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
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
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                    height: 1.25,
                                  ),
                                ),
                              ),
                              const Icon(
                                LucideIcons.plus,
                                size: 16,
                                color: _muted,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  template.categoryLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: _muted,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 6),
                                child: Text(
                                  '·',
                                  style: TextStyle(fontSize: 12, color: _muted),
                                ),
                              ),
                              Text(
                                '${template.width.round()}×${template.height.round()}',
                                style: const TextStyle(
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
                        child: Text(
                          template.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: _muted,
                          ),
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
          color: selected ? _accent : const Color(0x40000000),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? _accent : const Color(0x14FFFFFF),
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
                color: selected ? Colors.white : const Color(0xFFCBD5E1),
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
  });

  final String label;
  final String detail;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0x2E4F7DF3) : const Color(0x40000000),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? _accent : const Color(0x14FFFFFF),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Color(0xFFCBD5E1),
                height: 1.2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              detail,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                color: _muted,
                fontFamily: 'JetBrains Mono',
                height: 1.2,
              ),
            ),
          ],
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
          color: Colors.white,
          fontFamily: mono ? 'JetBrains Mono' : 'Plus Jakarta Sans',
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: const TextStyle(color: Color(0xFF64748B)),
          filled: true,
          fillColor: const Color(0x4D000000),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0x1FFFFFFF)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _accent),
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
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? const Color(0x334F7DF3) : const Color(0x40000000),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? _accent : const Color(0x1AFFFFFF),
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
                border: Border.all(color: const Color(0x33FFFFFF)),
              ),
              child: transparent
                  ? const CustomPaint(painter: _CheckerPainter())
                  : null,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: selected ? Colors.white : const Color(0xFFCBD5E1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckerPainter extends CustomPainter {
  const _CheckerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    drawCheckerboard(canvas, Offset.zero & size);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CustomPreviewPainter extends CustomPainter {
  const _CustomPreviewPainter({required this.color, required this.transparent});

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
