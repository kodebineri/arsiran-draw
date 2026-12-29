import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';

import '../core/free_limits.dart';
import '../core/units.dart';
import '../models/vector.dart';
import '../state/studio_controller.dart';
import 'artboard_limit_dialog.dart';
import 'glass_surface.dart';
import 'phone_sheet.dart';
import 'rename_dialog.dart';

Color get _accent => ArsiranPalette.adapt(Color(0xFF4F7DF3));
Color get _accentSoft => ArsiranPalette.adapt(Color(0xFF7DA2FF));
Color get _muted => ArsiranPalette.adapt(Color(0xFF94A3B8));
Color get _slate300 => ArsiranPalette.adapt(Color(0xFFCBD5E1));

/// Height of the full-width page bar on portrait phones.
const double kPhonePageNavigatorHeight = 54;

/// Top/left inset of the phone page bar when rulers are hidden.
const double kPhonePageNavigatorEdgeInset = 8;

class PageNavigator extends StatelessWidget {
  const PageNavigator({super.key, required this.controller});

  final StudioController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final phone = isPhonePortrait(context);
    final total = c.doc.pages.length;
    final index = c.doc.activePageIndex;
    final pageNumber = index + 1;
    final activeName = c.doc.pages.isNotEmpty
        ? c.doc.pages[index].name
        : 'Page $pageNumber';
    final pageLocked = !c.isProUnlocked && !c.canAddPage;
    final nameStyle = TextStyle(
      fontSize: phone ? 13 : 11.5,
      fontWeight: FontWeight.w600,
      color: _slate300,
      height: 1.1,
      fontFamily: 'Plus Jakarta Sans',
    );
    final countStyle = TextStyle(
      fontSize: phone ? 10.5 : 8.5,
      color: _muted,
      height: 1.1,
      fontFamily: 'Plus Jakarta Sans',
    );
    final overview = InkWell(
      key: ValueKey('page-overview-button'),
      onTap: () => showPagesDialog(context, c),
      borderRadius: BorderRadius.circular(phone ? 10 : 8),
      child: Container(
        height: phone ? 44 : 32,
        padding: EdgeInsets.symmetric(horizontal: phone ? 10 : 9),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: phone ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Icon(LucideIcons.files, size: phone ? 16 : 13, color: _accentSoft),
            SizedBox(width: phone ? 7 : 5),
            if (phone)
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activeName,
                      key: ValueKey('page-active-name'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: nameStyle,
                    ),
                    Text(
                      'Page $pageNumber / $total',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: countStyle,
                    ),
                  ],
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activeName,
                      key: ValueKey('page-active-name'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: nameStyle,
                    ),
                    Text(
                      'Page $pageNumber / $total',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: countStyle,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
    return GlassSurface(
      key: const ValueKey('page-navigator'),
      height: phone ? kPhonePageNavigatorHeight : 40,
      padding: EdgeInsets.all(phone ? 4 : 3),
      color: ArsiranPalette.adapt(Color(0xF2191C23)),
      borderRadius: BorderRadius.circular(phone ? 14 : 12),
      border: Border.all(
        color: ArsiranPalette.adapt(
          ArsiranPalette.isLiquid ? Color(0x24FFFFFF) : Color(0x26FFFFFF),
        ),
      ),
      boxShadow: [
        BoxShadow(
          color: ArsiranPalette.adapt(Color(0x66000000)),
          blurRadius: 14,
          offset: Offset(0, 5),
        ),
      ],
      blurSigma: 18,
      child: Row(
        mainAxisSize: phone ? MainAxisSize.max : MainAxisSize.min,
        children: [
          _PageNavIcon(
            key: ValueKey('page-prev'),
            icon: LucideIcons.chevronLeft,
            tooltip: 'Previous page',
            enabled: index > 0,
            onTap: c.selectPreviousPage,
          ),
          if (phone) Expanded(child: overview) else overview,
          _PageNavIcon(
            key: ValueKey('page-next'),
            icon: LucideIcons.chevronRight,
            tooltip: 'Next page',
            enabled: index < total - 1,
            onTap: c.selectNextPage,
          ),
          SizedBox(width: phone ? 4 : 2),
          _PageNavIcon(
            key: ValueKey('new-page-button'),
            icon: pageLocked ? LucideIcons.crown : LucideIcons.plus,
            tooltip: pageLocked
                ? 'Free limit: $kFreeMaxPages pages — upgrade to Pro'
                : (c.isProUnlocked
                      ? 'New page'
                      : 'New page · Free: $kFreeMaxPages pages'),
            highlighted: !pageLocked,
            locked: pageLocked,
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
    this.locked = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool enabled;
  final bool highlighted;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final phone = isPhonePortrait(context);
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: !enabled ? 0.35 : (locked ? 0.55 : 1),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(phone ? 10 : 8),
          child: Container(
            width: phone ? 44 : 32,
            height: phone ? 44 : 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: highlighted ? _accent : Colors.transparent,
              borderRadius: BorderRadius.circular(phone ? 10 : 8),
            ),
            child: Icon(
              icon,
              size: phone ? 18 : 15,
              color: highlighted
                  ? ArsiranPalette.onAccent
                  : (locked ? _accentSoft : _slate300),
            ),
          ),
        ),
      ),
    );
  }
}

class _NewPageSpec {
  _NewPageSpec({required this.name, required this.width, required this.height});

  final String name;
  final double width;
  final double height;
}

Future<void> showNewPageDialog(
  BuildContext context,
  StudioController controller,
) async {
  if (!controller.canAddPage &&
      !await controller.ensureProFeatureUnlocked(
        'Free projects support up to $kFreeMaxPages pages. Unlock unlimited '
        'pages with Arsiran Draw Pro.',
      )) {
    return;
  }
  if (!context.mounted) return;
  final spec = await showPhoneAwareDialog<_NewPageSpec>(
    context: context,
    builder: (_, sheet) => _NewPageDialog(controller: controller, sheet: sheet),
  );
  if (spec == null) return;
  await controller.createPage(
    name: spec.name,
    width: spec.width,
    height: spec.height,
  );
}

class _NewPageDialog extends StatefulWidget {
  const _NewPageDialog({required this.controller, this.sheet = false});

  final StudioController controller;
  final bool sheet;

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
        _error = 'Page dimensions exceed the supported canvas size limit.';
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
    if (!widget.controller.isProUnlocked) {
      final pixelBased = isPixelBasedUnit(_unit);
      final needsDpiPro = !pixelBased && _dpi > kFreeMaxExportDpi;
      final needsCanvasPro = !fitsFreeCanvasLimits(
        widthPx: width,
        heightPx: height,
        unit: _unit,
        dpi: _dpi,
      );
      if (needsDpiPro || needsCanvasPro) {
        final unlocked = await widget.controller.ensureProFeatureUnlocked(
          needsDpiPro
              ? 'Free resolution is limited to ${kFreeMaxExportDpi.round()} DPI. Unlock higher resolution with Arsiran Draw Pro.'
              : freeCanvasLimitReason(_unit),
        );
        if (!unlocked || !mounted) return;
      }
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
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: _slate300,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
        SizedBox(height: 6),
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
            color: ArsiranPalette.white,
            fontFamily: numeric ? 'JetBrains Mono' : 'Plus Jakarta Sans',
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: ArsiranPalette.adapt(Color(0x4D000000)),
            helperText: helper,
            helperStyle: TextStyle(
              fontSize: 10.5,
              color: _muted,
              fontFamily: 'Plus Jakarta Sans',
            ),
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

  @override
  Widget build(BuildContext context) {
    final pxW = _resolveWidth();
    final pxH = _resolveHeight();
    final resolutionLabel = pxW == null || pxH == null
        ? null
        : resolutionLabelForPixels(pxW.round(), pxH.round());
    final summary = pxW == null || pxH == null
        ? 'Enter valid dimensions'
        : '${pxW.round()} × ${pxH.round()} px${resolutionLabel == null ? '' : ' · $resolutionLabel'}';
    final dialog = AlertDialog(
      backgroundColor: ArsiranPalette.dialogSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: ArsiranPalette.adapt(Color(0x1FFFFFFF))),
      ),
      title: Text(
        'New Page',
        style: TextStyle(
          color: ArsiranPalette.white,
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
                fieldKey: ValueKey('new-page-name-field'),
              ),
              SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _field(
                      label: 'Width (${_unit.label})',
                      controller: _widthController,
                      fieldKey: ValueKey('new-page-width-field'),
                      numeric: true,
                    ),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: _field(
                      label: 'Height (${_unit.label})',
                      controller: _heightController,
                      fieldKey: ValueKey('new-page-height-field'),
                      numeric: true,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 10),
              Text(
                'Default size matches the current page. '
                'Uses current background and DPI · $summary',
                style: TextStyle(
                  fontSize: 10.5,
                  color: _muted,
                  height: 1.35,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              if (_error != null) ...[
                SizedBox(height: 8),
                Text(
                  _error!,
                  key: ValueKey('new-page-error'),
                  style: TextStyle(
                    fontSize: 11,
                    color: ArsiranPalette.adapt(Color(0xFFFDA4AF)),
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
          child: Text('Cancel'),
        ),
        FilledButton(
          key: ValueKey('new-page-create-button'),
          onPressed: () => _create(),
          style: FilledButton.styleFrom(
            backgroundColor: _accent,
            foregroundColor: ArsiranPalette.onAccent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text('Create Page'),
        ),
      ],
    );
    return presentPhoneDialog(sheet: widget.sheet, dialog: dialog);
  }
}

Future<void> showPagesDialog(
  BuildContext context,
  StudioController controller,
) {
  return showPhoneAwareDialog<void>(
    context: context,
    builder: (_, sheet) => _PagesDialog(controller: controller, sheet: sheet),
  );
}

class _PagesDialog extends StatelessWidget {
  const _PagesDialog({required this.controller, this.sheet = false});

  final StudioController controller;
  final bool sheet;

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
    final dialog = AlertDialog(
      backgroundColor: ArsiranPalette.dialogSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: ArsiranPalette.adapt(Color(0x1FFFFFFF))),
      ),
      title: Text(
        'Pages',
        style: TextStyle(
          color: ArsiranPalette.white,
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
                  if (!controller.isProUnlocked) ...[
                    Container(
                      key: ValueKey('pages-free-limit-hint'),
                      width: double.infinity,
                      margin: EdgeInsets.only(bottom: 10),
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: ArsiranPalette.adapt(Color(0x1A4F7DF3)),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: ArsiranPalette.adapt(Color(0x334F7DF3)),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(LucideIcons.crown, size: 12, color: _accentSoft),
                          SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              'Free: $kFreeMaxPages pages · Upgrade to Arsiran '
                              'Pro for unlimited pages',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: _accentSoft,
                                fontFamily: 'Plus Jakarta Sans',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  for (var index = 0; index < pages.length; index++)
                    Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: _PageRow(
                        key: ValueKey('page-row-${pages[index].id}'),
                        page: pages[index],
                        index: index,
                        active: index == activeIndex,
                        canDelete: pages.length > 1,
                        duplicateLocked:
                            !controller.canAddPage &&
                            !controller.isProUnlocked,
                        onSelect: () {
                          controller.selectPage(index);
                          Navigator.of(context).pop();
                        },
                        onRename: () => _rename(context, pages[index]),
                        onDuplicate: () =>
                            controller.duplicatePage(pages[index].id),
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
          child: Text('Close'),
        ),
      ],
    );
    return presentPhoneDialog(sheet: sheet, dialog: dialog);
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
    required this.onDuplicate,
    required this.onDelete,
    this.duplicateLocked = false,
  });

  final DocumentPage page;
  final int index;
  final bool active;
  final bool canDelete;
  final bool duplicateLocked;
  final VoidCallback onSelect;
  final VoidCallback onRename;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final phone = isPhonePortrait(context);
    return InkWell(
      onTap: onSelect,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: EdgeInsets.all(phone ? 12 : 10),
        decoration: BoxDecoration(
          color: active
              ? ArsiranPalette.adapt(Color(0x334F7DF3))
              : ArsiranPalette.adapt(Color(0x40000000)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active
                ? _accentSoft
                : ArsiranPalette.adapt(Color(0x1FFFFFFF)),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: phone ? 38 : 34,
              height: phone ? 38 : 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active
                    ? _accent
                    : ArsiranPalette.adapt(Color(0x14FFFFFF)),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${index + 1}',
                style: TextStyle(
                  fontSize: phone ? 13 : 12,
                  fontWeight: FontWeight.w700,
                  color: active
                      ? ArsiranPalette.onAccent
                      : ArsiranPalette.white,
                  fontFamily: 'JetBrains Mono',
                ),
              ),
            ),
            SizedBox(width: phone ? 12 : 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    page.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: phone ? 13.5 : 12.5,
                      fontWeight: FontWeight.w600,
                      color: _slate300,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    formatPhysicalDimensions(page.artboard),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: phone ? 10.5 : 10,
                      color: _muted,
                      fontFamily: 'JetBrains Mono',
                    ),
                  ),
                ],
              ),
            ),
            _PageRowButton(
              key: ValueKey('page-duplicate-${page.id}'),
              icon: duplicateLocked ? LucideIcons.crown : LucideIcons.copyPlus,
              tooltip: duplicateLocked
                  ? 'Free limit: $kFreeMaxPages pages — upgrade to Pro'
                  : 'Duplicate page',
              locked: duplicateLocked,
              onTap: onDuplicate,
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
    this.locked = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool enabled;
  final bool danger;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final phone = isPhonePortrait(context);
    final size = phone ? 38.0 : 28.0;
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: !enabled ? 0.35 : (locked ? 0.55 : 1),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(phone ? 9 : 7),
          child: Container(
            width: size,
            height: size,
            margin: EdgeInsets.only(left: phone ? 6 : 4),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: danger
                  ? ArsiranPalette.adapt(Color(0x26F43F5E))
                  : ArsiranPalette.adapt(Color(0x14FFFFFF)),
              borderRadius: BorderRadius.circular(phone ? 9 : 7),
            ),
            child: Icon(
              icon,
              size: phone ? 16 : 13,
              color: danger
                  ? ArsiranPalette.adapt(Color(0xFFFDA4AF))
                  : (locked ? _accentSoft : _slate300),
            ),
          ),
        ),
      ),
    );
  }
}
