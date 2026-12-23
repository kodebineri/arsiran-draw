import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';
import 'slider_batch_scope.dart';

import '../core/pattern_fills.dart';
import '../core/renderer.dart' show parseColor;
import '../core/units.dart';
import '../state/studio_controller.dart';

Color get _patternAccent => ArsiranPalette.adapt(Color(0xFF4F7DF3));
Color get _patternAccentSoft => ArsiranPalette.adapt(Color(0xFF7DA2FF));
Color get _patternMuted => ArsiranPalette.adapt(Color(0xFF94A3B8));
Color get _patternSlate300 => ArsiranPalette.adapt(Color(0xFFCBD5E1));

class PatternFillControls extends StatefulWidget {
  const PatternFillControls({
    super.key,
    required this.controller,
    this.compact = false,
    this.showSliders = true,
  });

  final StudioController controller;
  final bool compact;
  final bool showSliders;

  @override
  State<PatternFillControls> createState() => _PatternFillControlsState();
}

class _PatternFillControlsState extends State<PatternFillControls> {
  PatternCategory? _category;

  @override
  void initState() {
    super.initState();
    // The compact Fill-tool popover starts with the active pattern's category
    // so its list stays short; the inspector version shows every pattern.
    _category = widget.compact
        ? vectorPatternPresetById(
            widget.controller.activeStyle.fillPatternId,
          ).category
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final style = c.activeStyle;
    final unlocked = c.brushBundleUnlocked;
    final rotationUnit = c.doc.artboard.rotationUnit;
    final presets = _category == null
        ? vectorPatternPresets
        : vectorPatternPresets
            .where((p) => p.category == _category)
            .toList();
    final ink = parseColor(style.fillColor);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              unlocked ? LucideIcons.shapes : LucideIcons.lock,
              size: 13,
              color: unlocked ? _patternAccentSoft : _patternMuted,
            ),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                unlocked ? 'Pro Patterns' : 'Pro Patterns · locked',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: _patternSlate300,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ),
            Text(
              '${vectorPatternPresets.length} vector fills',
              style: TextStyle(
                fontSize: 9.5,
                color: _patternMuted,
                fontFamily: 'JetBrains Mono',
              ),
            ),
          ],
        ),
        SizedBox(height: 8),
        Wrap(
          spacing: 5,
          runSpacing: 5,
          children: [
            _PatternCategoryChip(
              key: const ValueKey('pattern-category-all'),
              label: 'All',
              active: _category == null,
              onTap: () => setState(() => _category = null),
            ),
            for (final category in PatternCategory.values)
              _PatternCategoryChip(
                key: ValueKey('pattern-category-${category.name}'),
                label: category.label,
                active: _category == category,
                onTap: () => setState(() => _category = category),
              ),
          ],
        ),
        SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth = (constraints.maxWidth - 6) / 2;
            return Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final preset in presets)
                  SizedBox(
                    width: cardWidth,
                    child: _PatternSwatchCard(
                      key: ValueKey('pattern-option-${preset.id}'),
                      preset: preset,
                      ink: ink,
                      selected: style.fillPatternId == preset.id,
                      locked: !unlocked,
                      compact: widget.compact,
                      onTap: () async {
                        await c.selectPatternFill(preset.id);
                      },
                    ),
                  ),
              ],
            );
          },
        ),
        if (widget.showSliders) ...[
          SizedBox(height: 8),
          _PatternSlider(
            sliderKey: const ValueKey('fill-pattern-scale'),
            label: 'Pattern Scale',
            value: style.fillPatternScale.clamp(0.25, 4.0),
            min: 0.25,
            max: 4.0,
            display: '${style.fillPatternScale.toStringAsFixed(2)}x',
            displayBuilder: (v) {
              final text = v.toStringAsFixed(v < 10 ? 2 : 1);
              return '${text}x';
            },
            parseInput: (raw) {
              final text = raw.trim().toLowerCase().replaceAll('x', '').trim();
              final parsed = double.tryParse(text);
              if (parsed == null || !parsed.isFinite) return null;
              return parsed.clamp(0.25, 4.0).toDouble();
            },
            onChanged: (v) => c.updateActiveStyle(fillPatternScale: v),
          ),
          SizedBox(height: 2),
          _PatternSlider(
            sliderKey: const ValueKey('fill-pattern-rotation'),
            label: 'Pattern Angle',
            value: style.fillPatternRotation.clamp(0.0, 360.0),
            min: 0,
            max: 360,
            display: formatAngleInUnit(style.fillPatternRotation, rotationUnit),
            displayBuilder: (v) => formatAngleInUnit(v, rotationUnit),
            parseInput: (raw) =>
                parseAngleInput(raw, defaultUnit: rotationUnit),
            onChanged: (v) => c.updateActiveStyle(fillPatternRotation: v),
          ),
        ],
      ],
    );
  }
}

class _PatternCategoryChip extends StatelessWidget {
  const _PatternCategoryChip({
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
          color: active ? _patternAccent : ArsiranPalette.adapt(Color(0x14FFFFFF)),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active
                ? _patternAccent
                : ArsiranPalette.adapt(Color(0x1FFFFFFF)),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: active ? ArsiranPalette.onAccent : _patternSlate300,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
      ),
    );
  }
}

class _PatternSwatchCard extends StatelessWidget {
  const _PatternSwatchCard({
    super.key,
    required this.preset,
    required this.ink,
    required this.selected,
    required this.locked,
    required this.compact,
    required this.onTap,
  });

  final VectorPatternPreset preset;
  final Color ink;
  final bool selected;
  final bool locked;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final previewHeight = compact ? 22.0 : 30.0;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: selected
              ? ArsiranPalette.adapt(Color(0x334F7DF3))
              : ArsiranPalette.adapt(Color(0x0DFFFFFF)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? _patternAccentSoft
                : ArsiranPalette.adapt(Color(0x14FFFFFF)),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Container(
                height: previewHeight,
                color: ArsiranPalette.adapt(Color(0xFF0B1220)),
                child: CustomPaint(
                  painter: _PatternSwatchPainter(
                    preset: preset,
                    color: ink,
                    tileSize: compact ? 22 : 28,
                  ),
                ),
              ),
            ),
            SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    preset.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? ArsiranPalette.white : _patternSlate300,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                ),
                if (locked) ...[
                  SizedBox(width: 3),
                  Icon(LucideIcons.lock, size: 10, color: _patternMuted),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PatternSwatchPainter extends CustomPainter {
  const _PatternSwatchPainter({
    required this.preset,
    required this.color,
    required this.tileSize,
  });

  final VectorPatternPreset preset;
  final Color color;
  final double tileSize;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var y = -tileSize; y < size.height + tileSize; y += tileSize) {
      for (var x = -tileSize; x < size.width + tileSize; x += tileSize) {
        canvas.save();
        canvas.translate(x, y);
        paintPatternTile(
          canvas,
          preset: preset,
          size: tileSize,
          color: color,
        );
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PatternSwatchPainter oldDelegate) =>
      oldDelegate.preset.id != preset.id ||
      oldDelegate.color.toARGB32() != color.toARGB32() ||
      oldDelegate.tileSize != tileSize;
}

class _PatternSlider extends StatefulWidget {
  const _PatternSlider({
    required this.sliderKey,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.display,
    required this.onChanged,
    this.displayBuilder,
    this.parseInput,
  });

  final Key sliderKey;
  final String label;
  final double value;
  final double min;
  final double max;
  final String display;
  final String Function(double value)? displayBuilder;
  final double? Function(String raw)? parseInput;
  final ValueChanged<double> onChanged;

  @override
  State<_PatternSlider> createState() => _PatternSliderState();
}

class _PatternSliderState extends State<_PatternSlider> {
  double? _preview;

  void _handleDragValue(double? value) {
    if (!mounted) return;
    if (value == null) {
      if (_preview != null) setState(() => _preview = null);
    } else {
      setState(() => _preview = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final safeMax =
        widget.max <= widget.min ? widget.min + 0.001 : widget.max;
    final shown = _preview ?? widget.value;
    final display =
        widget.displayBuilder?.call(shown) ?? widget.display;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.label,
                style: TextStyle(
                  fontSize: 11,
                  color: _patternSlate300,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ),
            EditableValueText(
              display: display,
              displayKey: ValueKey('pattern-value-${widget.label}'),
              textStyle: TextStyle(
                fontSize: 11,
                color: _patternSlate300,
                fontFamily: 'JetBrains Mono',
              ),
              onSubmitted: (raw) {
                final parsed = widget.parseInput?.call(raw);
                if (parsed == null || !parsed.isFinite) return;
                widget.onChanged(parsed.clamp(widget.min, safeMax).toDouble());
              },
            ),
          ],
        ),
        SizedBox(
          height: 28,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              activeTrackColor: _patternAccent,
              inactiveTrackColor: ArsiranPalette.adapt(Color(0x33FFFFFF)),
              thumbColor: ArsiranPalette.white,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              trackShape: const RoundedRectSliderTrackShape(),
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
