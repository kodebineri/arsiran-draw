import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'app_palette.dart';
import 'phone_sheet.dart';

import '../core/color_palette.dart';
import '../core/free_limits.dart';
import '../core/ids.dart';
import '../core/renderer.dart' show parseColor;
import '../models/vector.dart';
import '../state/studio_controller.dart';
import 'rename_dialog.dart';

Color get _accent => ArsiranPalette.adapt(Color(0xFF4F7DF3));
Color get _accentSoft => ArsiranPalette.adapt(Color(0xFF7DA2FF));
Color get _muted => ArsiranPalette.adapt(Color(0xFF94A3B8));
Color get _slate300 => ArsiranPalette.adapt(Color(0xFFCBD5E1));
List<PalettePreset> _creatorPresets = [
  PalettePreset.custom,
  PalettePreset.analogous,
  PalettePreset.complementary,
  PalettePreset.triad,
  PalettePreset.square,
  PalettePreset.compound,
  PalettePreset.shades,
  PalettePreset.monochromatic,
];

PalettePreset _presetFromName(String name) {
  for (final preset in PalettePreset.values) {
    if (preset.name == name) return preset;
  }
  return PalettePreset.custom;
}

class _PaletteDraft {
  _PaletteDraft({
    required this.name,
    required this.preset,
    required this.baseColor,
    required this.colors,
  });

  final String name;
  final PalettePreset preset;
  final String baseColor;
  final List<String> colors;
}

Future<_PaletteDraft?> _showPaletteEditorDialog(
  BuildContext context, {
  required String defaultName,
  ColorPalette? initial,
}) {
  return showPhoneAwareDialog<_PaletteDraft>(
    context: context,
    builder: (_, sheet) => _PaletteEditorDialog(
      defaultName: defaultName,
      initial: initial,
      sheet: sheet,
    ),
  );
}

class PaletteManagerPanel extends StatelessWidget {
  const PaletteManagerPanel({super.key, required this.controller});

  final StudioController controller;

  Future<void> _createPalette(BuildContext context) async {
    if (!controller.canAddPalette &&
        !await controller.ensureProFeatureUnlocked(
          'Free projects include up to $kFreeMaxPalettes custom palettes. '
          'Unlock unlimited palettes with Arsiran Draw Pro.',
        )) {
      return;
    }
    if (!context.mounted) return;
    final draft = await _showPaletteEditorDialog(
      context,
      defaultName: 'Palette ${controller.doc.palettes.length + 1}',
    );
    if (draft == null) return;
    await controller.addPalette(
      ColorPalette(
        id: uid('pal'),
        name: draft.name,
        preset: draft.preset.name,
        baseColor: draft.baseColor,
        colors: draft.colors,
      ),
    );
  }

  Future<void> _renamePalette(
    BuildContext context,
    ColorPalette palette,
  ) async {
    final nextName = await showRenameDialog(
      context,
      title: 'Rename Palette',
      initialValue: palette.name,
    );
    if (nextName == null || nextName == palette.name) return;
    controller.updatePalette(palette.copyWith(name: nextName));
  }

  Future<void> _editPalette(
    BuildContext context,
    ColorPalette palette,
  ) async {
    final draft = await _showPaletteEditorDialog(
      context,
      defaultName: palette.name,
      initial: palette,
    );
    if (draft == null) return;
    controller.updatePalette(
      palette.copyWith(
        name: draft.name,
        preset: draft.preset.name,
        baseColor: draft.baseColor,
        colors: draft.colors,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palettes = controller.doc.palettes;
    return ListView(
      key: ValueKey('inspector-palette-list'),
      padding: EdgeInsets.all(16),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Palettes',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: ArsiranPalette.white,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Create and manage color palettes',
                    style: TextStyle(
                      fontSize: 11,
                      color: _muted,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                  if (!controller.isProUnlocked) ...[
                    SizedBox(height: 3),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(LucideIcons.crown, size: 12, color: _accentSoft),
                        SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            'Free: $kFreeMaxPalettes palettes · '
                            '${palettes.length}/$kFreeMaxPalettes used · '
                            'Upgrade to Pro for unlimited',
                            key: ValueKey('palette-limit-hint'),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: _accentSoft,
                              fontFamily: 'Plus Jakarta Sans',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(width: 8),
            _PaletteActionButton(
              key: ValueKey('new-palette-button'),
              icon: controller.canAddPalette
                  ? LucideIcons.plus
                  : LucideIcons.crown,
              label: 'New Palette',
              emphasized: true,
              locked: !controller.canAddPalette,
              onTap: () => _createPalette(context),
            ),
          ],
        ),
        SizedBox(height: 14),
        if (palettes.isEmpty)
          Container(
            key: ValueKey('palette-empty-state'),
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: ArsiranPalette.adapt(Color(0x40000000)),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ArsiranPalette.adapt(Color(0x14FFFFFF))),
            ),
            child: Column(
              children: [
                Icon(
                  LucideIcons.palette,
                  size: 24,
                  color: _accentSoft,
                ),
                SizedBox(height: 8),
                Text(
                  'No palettes yet',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _slate300,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Create a palette with color harmony presets or pick your own custom colors.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: _muted,
                    height: 1.4,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
                SizedBox(height: 10),
                _PaletteActionButton(
                  icon: LucideIcons.plus,
                  label: 'Create Palette',
                  emphasized: true,
                  onTap: () => _createPalette(context),
                ),
              ],
            ),
          )
        else
          for (final palette in palettes) ...[
            _PaletteCard(
              key: ValueKey('palette-card-${palette.id}'),
              palette: palette,
              onApplyColor: controller.applyPaletteColor,
              onRename: () => _renamePalette(context, palette),
              onEdit: () => _editPalette(context, palette),
              onDelete: () => controller.deletePalette(palette.id),
            ),
            SizedBox(height: 12),
          ],
      ],
    );
  }
}

class _PaletteCard extends StatelessWidget {
  const _PaletteCard({
    super.key,
    required this.palette,
    required this.onApplyColor,
    required this.onRename,
    required this.onEdit,
    required this.onDelete,
  });

  final ColorPalette palette;
  final ValueChanged<String> onApplyColor;
  final VoidCallback onRename;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final preset = _presetFromName(palette.preset);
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
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: parseColor(palette.baseColor),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: ArsiranPalette.adapt(Color(0x33FFFFFF))),
                ),
              ),
              SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      palette.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _slate300,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                    SizedBox(height: 1),
                    Text(
                      preset.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        color: _muted,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ],
                ),
              ),
              _PaletteIconButton(
                key: ValueKey('palette-rename-${palette.id}'),
                icon: LucideIcons.pencil,
                tooltip: 'Rename palette',
                onTap: onRename,
              ),
              _PaletteIconButton(
                key: ValueKey('palette-edit-${palette.id}'),
                icon: LucideIcons.slidersHorizontal,
                tooltip: 'Edit palette',
                onTap: onEdit,
              ),
              _PaletteIconButton(
                key: ValueKey('palette-delete-${palette.id}'),
                icon: LucideIcons.trash2,
                tooltip: 'Delete palette',
                danger: true,
                onTap: onDelete,
              ),
            ],
          ),
          SizedBox(height: 10),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              for (final hex in palette.colors)
                Tooltip(
                  message: 'Apply $hex',
                  child: InkWell(
                    key: ValueKey(
                      'palette-swatch-${palette.id}-${hex.toUpperCase()}',
                    ),
                    onTap: () => onApplyColor(hex),
                    borderRadius: BorderRadius.circular(7),
                    child: Container(
                      width: 34,
                      height: 26,
                      decoration: BoxDecoration(
                        color: parseColor(hex),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: ArsiranPalette.adapt(Color(0x33FFFFFF))),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 8),
          Text(
            '${palette.colors.length} colors · tap a swatch to apply',
            style: TextStyle(
              fontSize: 10,
              color: _muted,
              fontFamily: 'Plus Jakarta Sans',
            ),
          ),
        ],
      ),
    );
  }
}

class _PaletteIconButton extends StatelessWidget {
  const _PaletteIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: danger ? ArsiranPalette.adapt(Color(0x26F43F5E)) : ArsiranPalette.adapt(Color(0x14FFFFFF)),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Icon(
            icon,
            size: 13,
            color: danger ? ArsiranPalette.adapt(Color(0xFFFDA4AF)) : _slate300,
          ),
        ),
      ),
    );
  }
}

class _PaletteActionButton extends StatelessWidget {
  const _PaletteActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.emphasized = false,
    this.danger = false,
    this.disabled = false,
    this.locked = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool emphasized;
  final bool danger;
  final bool disabled;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final foreground = disabled
        ? _muted.withValues(alpha: 0.5)
        : locked
            ? _muted
            : emphasized
                ? ArsiranPalette.onAccent
                : danger
                    ? ArsiranPalette.adapt(Color(0xFFFDA4AF))
                    : _slate300;
    return Opacity(
      opacity: disabled ? 0.5 : (locked ? 0.55 : 1),
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 32,
          padding: EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            color: emphasized && !locked
                ? _accent
                : danger
                    ? ArsiranPalette.adapt(Color(0x26F43F5E))
                    : ArsiranPalette.adapt(Color(0x14FFFFFF)),
            borderRadius: BorderRadius.circular(8),
            border: locked
                ? Border.all(color: ArsiranPalette.adapt(Color(0x1FFFFFFF)))
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 13,
                color: locked ? _accentSoft : foreground,
              ),
              SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: foreground,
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

class _PaletteEditorDialog extends StatefulWidget {
  const _PaletteEditorDialog({
    required this.defaultName,
    this.initial,
    this.sheet = false,
  });

  final String defaultName;
  final ColorPalette? initial;
  final bool sheet;

  @override
  State<_PaletteEditorDialog> createState() => _PaletteEditorDialogState();
}

class _PaletteEditorDialogState extends State<_PaletteEditorDialog> {
  static final double _wheelSize = 240;
  static final double _wheelRadiusPadding = 26;

  late final TextEditingController _nameController;
  late HSVColor _baseHsv;
  late PalettePreset _preset;
  late List<String> _customColors;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    final baseColor = initial?.baseColor ?? '#4F7DF3';
    _baseHsv = HSVColor.fromColor(parseColor(baseColor));
    _nameController = TextEditingController(text: initial?.name ?? widget.defaultName);
    _preset = initial == null
        ? PalettePreset.analogous
        : _presetFromName(initial.preset);
    final baseHex = hexFromColor(_baseHsv.toColor());
    if (_preset == PalettePreset.custom &&
        initial != null &&
        initial.colors.isNotEmpty) {
      _customColors = List<String>.from(initial.colors);
    } else {
      _customColors = [baseHex];
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  String get _baseHex => hexFromColor(_baseHsv.toColor());

  List<String> get _colors {
    if (_preset == PalettePreset.custom) {
      return List<String>.from(_customColors);
    }
    return generateColorPalette(_baseHex, _preset);
  }

  void _updateBaseFromWheel(Offset local) {
    final center = Offset(_wheelSize / 2, _wheelSize / 2);
    final radius = _wheelSize / 2 - _wheelRadiusPadding;
    final dx = local.dx - center.dx;
    final dy = local.dy - center.dy;
    final distance = math.sqrt(dx * dx + dy * dy);
    final saturation = (distance / radius).clamp(0.0, 1.0).toDouble();
    var hue = math.atan2(dy, dx) * 180 / math.pi;
    if (hue < 0) hue += 360;
    setState(() {
      _baseHsv = HSVColor.fromAHSV(1, hue % 360, saturation, _baseHsv.value);
    });
  }

  void _addCurrentColor() {
    final current = _baseHex;
    if (_customColors.contains(current)) return;
    setState(() => _customColors.add(current));
  }

  void _removeCustomColor(String color) {
    setState(() => _customColors.remove(color));
  }

  void _clearCustomColors() {
    if (_customColors.isEmpty) return;
    setState(_customColors.clear);
  }

  void _save() {
    final name = _nameController.text.trim();
    final colors = _colors;
    final fallback = colors.isEmpty ? [_baseHex] : colors;
    Navigator.of(context).pop(
      _PaletteDraft(
        name: name.isEmpty ? widget.defaultName : name,
        preset: _preset,
        baseColor: _baseHex,
        colors: fallback,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final baseColor = _baseHsv.toColor();
    final baseHex = _baseHex;
    final colors = _colors;
    final isCustom = _preset == PalettePreset.custom;
    final dialog = AlertDialog(
      backgroundColor: ArsiranPalette.dialogSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: ArsiranPalette.adapt(Color(0x1FFFFFFF))),
      ),
      title: Text(
        widget.initial == null ? 'New Palette' : 'Edit Palette',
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
              Text(
                'Palette Name',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: _slate300,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              SizedBox(height: 6),
              TextField(
                key: ValueKey('palette-name-field'),
                controller: _nameController,
                style: TextStyle(
                  color: ArsiranPalette.white,
                  fontSize: 13,
                  fontFamily: 'Plus Jakarta Sans',
                ),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: ArsiranPalette.adapt(Color(0x4D000000)),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: ArsiranPalette.adapt(Color(0x1FFFFFFF))),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: _accent),
                  ),
                ),
              ),
              SizedBox(height: 14),
              Text(
                'Palette Type',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: _slate300,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final preset in _creatorPresets)
                    InkWell(
                      key: ValueKey('palette-type-${preset.name}'),
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => setState(() => _preset = preset),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _preset == preset
                              ? ArsiranPalette.adapt(Color(0x334F7DF3))
                              : ArsiranPalette.adapt(Color(0x14FFFFFF)),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _preset == preset
                                ? _accentSoft
                                : ArsiranPalette.adapt(Color(0x1FFFFFFF)),
                          ),
                        ),
                        child: Text(
                          preset.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: _preset == preset
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: _preset == preset ? ArsiranPalette.white : _slate300,
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              SizedBox(height: 6),
              Text(
                _preset.description,
                style: TextStyle(
                  fontSize: 10.5,
                  color: _muted,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              SizedBox(height: 12),
              Center(
                child: SizedBox(
                  width: _wheelSize,
                  height: _wheelSize,
                  child: Listener(
                    key: ValueKey('palette-color-wheel'),
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) => _updateBaseFromWheel(e.localPosition),
                    onPointerMove: (e) => _updateBaseFromWheel(e.localPosition),
                    child: CustomPaint(
                      painter: _PaletteWheelPainter(
                        baseHsv: _baseHsv,
                        colors: colors.isEmpty ? [baseHex] : colors,
                      ),
                      size: Size.square(_wheelSize),
                    ),
                  ),
                ),
              ),
              SizedBox(height: 10),
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 38,
                      height: 38,
                      color: baseColor,
                    ),
                  ),
                  SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Base Color',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: _muted,
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                        SizedBox(height: 1),
                        Text(
                          baseHex,
                          key: ValueKey('palette-base-hex'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _slate300,
                            fontFamily: 'JetBrains Mono',
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 38,
                    child: Text(
                      '${(_baseHsv.value * 100).round()}%',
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
              SizedBox(height: 4),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 4,
                  activeTrackColor: HSVColor.fromAHSV(
                    1,
                    _baseHsv.hue,
                    _baseHsv.saturation,
                    1,
                  ).toColor(),
                  inactiveTrackColor: ArsiranPalette.adapt(Color(0x40000000)),
                  thumbColor: ArsiranPalette.white,
                  thumbShape: RoundSliderThumbShape(enabledThumbRadius: 7),
                  overlayShape: RoundSliderOverlayShape(overlayRadius: 14),
                ),
                child: Slider(
                  value: _baseHsv.value.clamp(0, 1),
                  min: 0,
                  max: 1,
                  onChanged: (v) =>
                      setState(() => _baseHsv = _baseHsv.withValue(v)),
                ),
              ),
              SizedBox(height: 4),
              Text(
                isCustom
                    ? 'Custom Colors (${_customColors.length})'
                    : 'Mapped Colors (${colors.length})',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: _slate300,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              SizedBox(height: 7),
              if (isCustom && _customColors.isEmpty)
                Text(
                  'Pick a color on the wheel and add it to build your custom palette.',
                  style: TextStyle(
                    fontSize: 11,
                    color: _muted,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                )
              else if (isCustom)
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final hex in _customColors)
                      _CustomPaletteColorChip(
                        hex: hex,
                        onTap: () => setState(
                          () => _baseHsv = HSVColor.fromColor(parseColor(hex)),
                        ),
                        onRemove: () => _removeCustomColor(hex),
                      ),
                  ],
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final hex in colors)
                      Container(
                        key: ValueKey('palette-editor-swatch-$hex'),
                        width: 52,
                        height: 30,
                        decoration: BoxDecoration(
                          color: parseColor(hex),
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(color: ArsiranPalette.adapt(Color(0x33FFFFFF))),
                        ),
                      ),
                  ],
                ),
              if (isCustom) ...[
                SizedBox(height: 9),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _PaletteActionButton(
                      key: ValueKey('palette-editor-add-current'),
                      icon: LucideIcons.plus,
                      label: 'Add Current Color',
                      emphasized: true,
                      disabled: _customColors.contains(baseHex),
                      onTap: _addCurrentColor,
                    ),
                    _PaletteActionButton(
                      key: ValueKey('palette-editor-clear'),
                      icon: LucideIcons.trash2,
                      label: 'Clear',
                      danger: true,
                      disabled: _customColors.isEmpty,
                      onTap: _clearCustomColors,
                    ),
                  ],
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
          key: ValueKey('palette-save-button'),
          onPressed: _save,
          style: FilledButton.styleFrom(
            backgroundColor: _accent,
            foregroundColor: ArsiranPalette.onAccent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text(widget.initial == null ? 'Create Palette' : 'Save Palette'),
        ),
      ],
    );
    return presentPhoneDialog(sheet: widget.sheet, dialog: dialog);
  }
}

class _CustomPaletteColorChip extends StatelessWidget {
  const _CustomPaletteColorChip({
    required this.hex,
    required this.onTap,
    required this.onRemove,
  });

  final String hex;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey('palette-editor-swatch-$hex'),
      height: 30,
      padding: EdgeInsets.only(left: 5, right: 3),
      decoration: BoxDecoration(
        color: ArsiranPalette.adapt(Color(0x40000000)),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: ArsiranPalette.adapt(Color(0x1FFFFFFF))),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(5),
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: parseColor(hex),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: ArsiranPalette.adapt(Color(0x33FFFFFF))),
              ),
            ),
          ),
          SizedBox(width: 4),
          Text(
            hex,
            style: TextStyle(
              fontSize: 10,
              color: _slate300,
              fontFamily: 'JetBrains Mono',
            ),
          ),
          SizedBox(width: 2),
          InkWell(
            key: ValueKey('palette-editor-remove-$hex'),
            onTap: onRemove,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: EdgeInsets.all(4),
              child: Icon(LucideIcons.x, size: 12, color: _muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _PaletteWheelPainter extends CustomPainter {
  _PaletteWheelPainter({
    required this.baseHsv,
    required this.colors,
  });

  final HSVColor baseHsv;
  final List<String> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius =
        math.min(size.width, size.height) / 2 - _PaletteEditorDialogState._wheelRadiusPadding;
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
    if (baseHsv.value < 1) {
      canvas.drawRect(
        rect,
        Paint()..color = Colors.black.withValues(alpha: 1 - baseHsv.value),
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

    // Map markers by their hue/saturation position on the wheel. Shades and
    // monochromatic variants can land on the same spot, so group by position.
    final groups = <String, ({Offset pos, List<String> colors})>{};
    for (final hex in colors) {
      final hsv = HSVColor.fromColor(parseColor(hex));
      final angle = hsv.hue * math.pi / 180;
      final distance = radius * hsv.saturation;
      final pos = Offset(
        center.dx + math.cos(angle) * distance,
        center.dy + math.sin(angle) * distance,
      );
      final key = '${(pos.dx / 4).round()}:${(pos.dy / 4).round()}';
      final existing = groups[key];
      if (existing == null) {
        groups[key] = (pos: pos, colors: <String>[hex]);
      } else {
        existing.colors.add(hex);
      }
    }

    for (final group in groups.values) {
      if (group.colors.length == 1) {
        final color = parseColor(group.colors.first);
        canvas.drawCircle(
          group.pos,
          8.5,
          Paint()..color = ArsiranPalette.adapt(Color(0x80000000)),
        );
        canvas.drawCircle(group.pos, 7.5, Paint()..color = Colors.white);
        canvas.drawCircle(group.pos, 5.8, Paint()..color = color);
      } else {
        for (var i = 0; i < group.colors.length; i++) {
          final color = parseColor(group.colors[i]);
          final ringRadius = 8.0 + i * 4.0;
          canvas.drawCircle(
            group.pos,
            ringRadius,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4.2
              ..color = ArsiranPalette.adapt(Color(0x80000000)),
          );
          canvas.drawCircle(
            group.pos,
            ringRadius,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.8
              ..color = color,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PaletteWheelPainter oldDelegate) =>
      oldDelegate.baseHsv != baseHsv ||
      oldDelegate.colors.join(',') != colors.join(',');
}
