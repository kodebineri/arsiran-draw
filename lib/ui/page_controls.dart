import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/units.dart';
import '../models/vector.dart';
import '../state/studio_controller.dart';
import 'artboard_limit_dialog.dart';
import 'rename_dialog.dart';

const _panel = Color(0xFF191C23);
const _accent = Color(0xFF4F7DF3);
const _accentSoft = Color(0xFF7DA2FF);
const _muted = Color(0xFF94A3B8);
const _slate300 = Color(0xFFCBD5E1);

class PageNavigator extends StatelessWidget {
  const PageNavigator({super.key, required this.controller});

  final StudioController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final total = c.doc.pages.length;
    final index = c.doc.activePageIndex;
    final pageNumber = index + 1;
    final activeName =
        c.doc.pages.isNotEmpty ? c.doc.pages[index].name : 'Page $pageNumber';
    return Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xF2191C23),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x26FFFFFF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PageNavIcon(
            key: const ValueKey('page-prev'),
            icon: LucideIcons.chevronLeft,
            tooltip: 'Previous page',
            enabled: index > 0,
            onTap: c.selectPreviousPage,
          ),
          InkWell(
            key: const ValueKey('page-overview-button'),
            onTap: () => showPagesDialog(context, c),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    LucideIcons.files,
                    size: 13,
                    color: _accentSoft,
                  ),
                  const SizedBox(width: 5),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 130),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activeName,
                          key: const ValueKey('page-active-name'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: _slate300,
                            height: 1.1,
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                        Text(
                          'Page $pageNumber / $total',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 8.5,
                            color: _muted,
                            height: 1.1,
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          _PageNavIcon(
            key: const ValueKey('page-next'),
            icon: LucideIcons.chevronRight,
            tooltip: 'Next page',
            enabled: index < total - 1,
            onTap: c.selectNextPage,
          ),
          const SizedBox(width: 2),
          _PageNavIcon(
            key: const ValueKey('new-page-button'),
            icon: LucideIcons.plus,
            tooltip: 'New page',
            highlighted: true,
            onTap: () => showNewPageDialog(context, c),
          ),
        ],
      ),
    );
  }
}

class _PageNavIcon extends StatelessWidget {
  const _PageNavIcon({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.enabled = true,
    this.highlighted = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool enabled;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: enabled ? 1 : 0.35,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: highlighted ? _accent : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              size: 15,
              color: highlighted ? Colors.white : _slate300,
            ),
          ),
        ),
      ),
    );
  }
}

class _NewPageSpec {
  const _NewPageSpec({
    required this.name,
    required this.width,
    required this.height,
  });

  final String name;
  final double width;
  final double height;
}

Future<void> showNewPageDialog(
  BuildContext context,
  StudioController controller,
) async {
  final spec = await showDialog<_NewPageSpec>(
    context: context,
    builder: (_) => _NewPageDialog(controller: controller),
  );
  if (spec == null) return;
  controller.createPage(
    name: spec.name,
    width: spec.width,
    height: spec.height,
  );
}

class _NewPageDialog extends StatefulWidget {
  const _NewPageDialog({required this.controller});

  final StudioController controller;

  @override
  State<_NewPageDialog> createState() => _NewPageDialogState();
}

class _NewPageDialogState extends State<_NewPageDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _widthController;
  late final TextEditingController _heightController;
  late final String _initialWidthText;
  late final String _initialHeightText;
  late final LengthUnit _unit;
  late final double _dpi;
  late final Artboard _artboard;
  String? _error;

  @override
  void initState() {
    super.initState();
    _artboard = widget.controller.doc.artboard;
    _unit = _artboard.unit;
    _dpi = _artboard.dpi;
    _nameController = TextEditingController(
      text: 'Page ${widget.controller.doc.pages.length + 1}',
    );
    _initialWidthText = formatDimensionValue(
      unitValueFromPxForDisplay(_artboard.width, _unit, dpi: _dpi),
    );
    _initialHeightText = formatDimensionValue(
      unitValueFromPxForDisplay(_artboard.height, _unit, dpi: _dpi),
    );
    _widthController = TextEditingController(text: _initialWidthText);
    _heightController = TextEditingController(text: _initialHeightText);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    super.dispose();
  }

  double? _resolveWidth() {
    final text = _widthController.text.trim();
    if (text == _initialWidthText) return _artboard.width;
    final value = double.tryParse(text);
    if (value == null || !value.isFinite || value <= 0) return null;
    return pxFromUnit(value, _unit, dpi: _dpi);
  }

  double? _resolveHeight() {
    final text = _heightController.text.trim();
    if (text == _initialHeightText) return _artboard.height;
    final value = double.tryParse(text);
    if (value == null || !value.isFinite || value <= 0) return null;
    return pxFromUnit(value, _unit, dpi: _dpi);
  }

  Future<void> _create() async {
    final width = _resolveWidth();
    final height = _resolveHeight();
    if (width == null || height == null) {
      setState(() => _error = 'Enter valid page dimensions.');
      return;
    }
    if (width < minArtboardPixels ||
        width > maxArtboardPixels ||
        height < minArtboardPixels ||
        height > maxArtboardPixels) {
      setState(() {
        _error =
            'Page dimensions exceed the supported canvas size limit.';
      });
      await showArtboardSizeLimitDialog(
        context,
        unit: _unit,
        dpi: _dpi,
        detail: 'The requested page width or height is outside the supported range.',
      );
      if (!mounted) return;
      return;
    }
    final name = _nameController.text.trim();
    Navigator.of(context).pop(
      _NewPageSpec(
        name: name.isEmpty
            ? 'Page ${widget.controller.doc.pages.length + 1}'
            : name,
        width: width.roundToDouble(),
        height: height.roundToDouble(),
      ),
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    required Key fieldKey,
    bool numeric = false,
    String? helper,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: _slate300,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: fieldKey,
          controller: controller,
          keyboardType: numeric ? TextInputType.number : TextInputType.text,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _create(),
          style: TextStyle(
            fontSize: 13,
            color: Colors.white,
            fontFamily: numeric ? 'JetBrains Mono' : 'Plus Jakarta Sans',
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: const Color(0x4D000000),
            helperText: helper,
            helperStyle: const TextStyle(
              fontSize: 10.5,
              color: _muted,
              fontFamily: 'Plus Jakarta Sans',
            ),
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

  @override
  Widget build(BuildContext context) {
    final pxW = _resolveWidth();
    final pxH = _resolveHeight();
    final summary = pxW == null || pxH == null
        ? 'Enter valid dimensions'
        : '${pxW.round()} × ${pxH.round()} px';
    return AlertDialog(
      backgroundColor: _panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0x1FFFFFFF)),
      ),
      title: const Text(
        'New Page',
        style: TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          fontFamily: 'Plus Jakarta Sans',
        ),
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field(
                label: 'Page Name',
                controller: _nameController,
                fieldKey: const ValueKey('new-page-name-field'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _field(
                      label: 'Width (${_unit.label})',
                      controller: _widthController,
                      fieldKey: const ValueKey('new-page-width-field'),
                      numeric: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _field(
                      label: 'Height (${_unit.label})',
                      controller: _heightController,
                      fieldKey: const ValueKey('new-page-height-field'),
                      numeric: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Default size matches the current page. '
                'Uses current background and DPI · $summary',
                style: const TextStyle(
                  fontSize: 10.5,
                  color: _muted,
                  height: 1.35,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  key: const ValueKey('new-page-error'),
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFFFDA4AF),
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ],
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
          key: const ValueKey('new-page-create-button'),
          onPressed: () => _create(),
          style: FilledButton.styleFrom(
            backgroundColor: _accent,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text('Create Page'),
        ),
      ],
    );
  }
}

Future<void> showPagesDialog(
  BuildContext context,
  StudioController controller,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _PagesDialog(controller: controller),
  );
}

class _PagesDialog extends StatelessWidget {
  const _PagesDialog({required this.controller});

  final StudioController controller;

  Future<void> _rename(BuildContext context, DocumentPage page) async {
    final next = await showRenameDialog(
      context,
      title: 'Rename Page',
      initialValue: page.name,
    );
    if (next == null || next == page.name) return;
    controller.renamePage(page.id, next);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0x1FFFFFFF)),
      ),
      title: const Text(
        'Pages',
        style: TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          fontFamily: 'Plus Jakarta Sans',
        ),
      ),
      content: SizedBox(
        width: 400,
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final pages = controller.doc.pages;
            final activeIndex = controller.doc.activePageIndex;
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var index = 0; index < pages.length; index++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _PageRow(
                        key: ValueKey('page-row-${pages[index].id}'),
                        page: pages[index],
                        index: index,
                        active: index == activeIndex,
                        canDelete: pages.length > 1,
                        onSelect: () {
                          controller.selectPage(index);
                          Navigator.of(context).pop();
                        },
                        onRename: () => _rename(context, pages[index]),
                        onDelete: () => controller.deletePage(pages[index].id),
                      ),
                    ),
                ],
              ),
            );
          },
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
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _PageRow extends StatelessWidget {
  const _PageRow({
    super.key,
    required this.page,
    required this.index,
    required this.active,
    required this.canDelete,
    required this.onSelect,
    required this.onRename,
    required this.onDelete,
  });

  final DocumentPage page;
  final int index;
  final bool active;
  final bool canDelete;
  final VoidCallback onSelect;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onSelect,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: active ? const Color(0x334F7DF3) : const Color(0x40000000),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? _accentSoft : const Color(0x1FFFFFFF),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? _accent : const Color(0x14FFFFFF),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${index + 1}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  fontFamily: 'JetBrains Mono',
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    page.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _slate300,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatPhysicalDimensions(page.artboard),
                    style: const TextStyle(
                      fontSize: 10,
                      color: _muted,
                      fontFamily: 'JetBrains Mono',
                    ),
                  ),
                ],
              ),
            ),
            _PageRowButton(
              key: ValueKey('page-rename-${page.id}'),
              icon: LucideIcons.pencil,
              tooltip: 'Rename page',
              onTap: onRename,
            ),
            _PageRowButton(
              key: ValueKey('page-delete-${page.id}'),
              icon: LucideIcons.trash2,
              tooltip: 'Delete page',
              danger: true,
              enabled: canDelete,
              onTap: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

class _PageRowButton extends StatelessWidget {
  const _PageRowButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.enabled = true,
    this.danger = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool enabled;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: enabled ? 1 : 0.35,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(7),
          child: Container(
            width: 28,
            height: 28,
            margin: const EdgeInsets.only(left: 4),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: danger ? const Color(0x26F43F5E) : const Color(0x14FFFFFF),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Icon(
              icon,
              size: 13,
              color: danger ? const Color(0xFFFDA4AF) : _slate300,
            ),
          ),
        ),
      ),
    );
  }
}
