import 'dart:convert';
import 'dart:typed_data';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'app_palette.dart';
import 'slider_batch_scope.dart';

import '../core/units.dart';
import '../models/vector.dart';
import '../state/studio_controller.dart';

Color get _fillAccent => ArsiranPalette.adapt(Color(0xFF4F7DF3));
Color get _fillAccentSoft => ArsiranPalette.adapt(Color(0xFF7DA2FF));
Color get _fillMuted => ArsiranPalette.adapt(Color(0xFF94A3B8));
Color get _fillSlate300 => ArsiranPalette.adapt(Color(0xFFCBD5E1));
Uint8List? _decodeDataUri(String src) {
  if (!src.startsWith('data:')) return null;
  final comma = src.indexOf(',');
  if (comma < 0) return null;
  final meta = src.substring(0, comma);
  final data = src.substring(comma + 1);
  try {
    if (meta.contains(';base64')) return base64Decode(data);
    return Uint8List.fromList(utf8.encode(Uri.decodeComponent(data)));
  } catch (_) {
    return null;
  }
}

/// Shared image-fill picker/controls used by the Fill panel and Style panel.
class ImageFillControls extends StatelessWidget {
  const ImageFillControls({
    super.key,
    required this.controller,
    this.showUseSelected = false,
    this.compact = false,
  });

  final StudioController controller;
  final bool showUseSelected;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final style = c.activeStyle;
    final rotationUnit = c.doc.artboard.rotationUnit;
    String formatAngle(double degrees) =>
        formatAngleInUnit(degrees, rotationUnit);
    final src = style.fillImageSrc;
    final hasImage = src != null && src.isNotEmpty;
    final selectedIsImage = c.selectedObject is ImageObject;
    final canUseSelected = showUseSelected && selectedIsImage;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasImage) ...[
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 36,
                  height: 36,
                  color: ArsiranPalette.adapt(Color(0x22000000)),
                  child: Builder(
                    builder: (context) {
                      final bytes = _decodeDataUri(src);
                      if (bytes == null) {
                        return Icon(
                          LucideIcons.image,
                          size: 16,
                          color: _fillAccentSoft,
                        );
                      }
                      return Image.memory(
                        bytes,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Icon(
                          LucideIcons.image,
                          size: 16,
                          color: _fillAccentSoft,
                        ),
                      );
                    },
                  ),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Image Fill',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: _fillSlate300,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
              _MiniButton(
                key: ValueKey('fill-image-import'),
                icon: LucideIcons.imagePlus,
                label: 'Replace',
                onTap: c.importFillImage,
              ),
            ],
          ),
          if (canUseSelected) ...[
            SizedBox(height: 6),
            _MiniButton(
              key: ValueKey('fill-image-use-selected'),
              icon: LucideIcons.image,
              label: 'Use Selected Image',
              onTap: c.useSelectedImageAsFill,
            ),
          ],
          SizedBox(height: 8),
          Row(
            children: [
              for (final mode in ImageFillMode.values) ...[
                Expanded(
                  child: _ModeChip(
                    key: ValueKey('fill-image-mode-${mode.name}'),
                    label: switch (mode) {
                      ImageFillMode.tile => 'Tile',
                      ImageFillMode.cover => 'Cover',
                      ImageFillMode.contain => 'Fit',
                      ImageFillMode.stretch => 'Stretch',
                    },
                    active: style.fillImageMode == mode,
                    onTap: () =>
                        c.updateActiveStyle(fillImageMode: mode),
                  ),
                ),
                if (mode != ImageFillMode.values.last)
                  SizedBox(width: 4),
              ],
            ],
          ),
          SizedBox(height: 8),
          _FillSlider(
            sliderKey: ValueKey('fill-image-scale'),
            label: 'Image Scale',
            value: style.fillImageScale.clamp(0.1, 4.0),
            min: 0.1,
            max: 4.0,
            display: '${style.fillImageScale.toStringAsFixed(style.fillImageScale < 10 ? 2 : 0)}x',
            displayBuilder: (v) => '${v.toStringAsFixed(v < 10 ? 2 : 0)}x',
            onChanged: (v) => c.updateActiveStyle(fillImageScale: v),
          ),
          _FillSlider(
            sliderKey: ValueKey('fill-image-rotation'),
            label: 'Image Rotation',
            value: style.fillImageRotation.clamp(0.0, 360.0),
            min: 0,
            max: 360,
            display: formatAngle(style.fillImageRotation),
            displayBuilder: formatAngle,
            parseInput: (raw) =>
                parseAngleInput(raw, defaultUnit: rotationUnit),
            onChanged: (v) => c.updateActiveStyle(fillImageRotation: v),
          ),
        ] else ...[
          _MiniButton(
            key: ValueKey('fill-image-import'),
            icon: LucideIcons.imagePlus,
            label: 'Import Image Fill',
            onTap: c.importFillImage,
          ),
          if (canUseSelected) ...[
            SizedBox(height: 6),
            _MiniButton(
              key: ValueKey('fill-image-use-selected'),
              icon: LucideIcons.image,
              label: 'Use Selected Image',
              onTap: c.useSelectedImageAsFill,
            ),
          ],
          SizedBox(height: 6),
          Text(
            'Choose an image to use as a tile, cover, fit, or stretched shape fill.',
            style: TextStyle(
              fontSize: 10,
              height: 1.35,
              color: _fillMuted,
              fontFamily: 'Plus Jakarta Sans',
            ),
          ),
        ],
      ],
    );
  }
}

class _MiniButton extends StatelessWidget {
  const _MiniButton({
    super.key,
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
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 34,
        padding: EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: ArsiranPalette.adapt(Color(0x1F4F7DF3)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: ArsiranPalette.adapt(Color(0x4D4F7DF3))),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: _fillAccentSoft),
            SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _fillAccentSoft,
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

class _ModeChip extends StatelessWidget {
  const _ModeChip({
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
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? _fillAccent : ArsiranPalette.adapt(Color(0x14FFFFFF)),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active ? _fillAccent : ArsiranPalette.adapt(Color(0x1FFFFFFF)),
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: active ? ArsiranPalette.onAccent : _fillSlate300,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
      ),
    );
  }
}

class _FillSlider extends StatefulWidget {
  const _FillSlider({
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
  State<_FillSlider> createState() => _FillSliderState();
}

class _FillSliderState extends State<_FillSlider> {
  double? _preview;

  void _handleDrag(double? value) {
    if (!mounted) return;
    if (value == null) {
      if (_preview != null) setState(() => _preview = null);
    } else {
      setState(() => _preview = value);
    }
  }

  double? _parseFillDisplayInput(String raw, String display) {
    var text = raw.trim();
    if (text.isEmpty) return null;
    final suffixMatch = RegExp(r'[a-zA-Z%°]+\s*$').firstMatch(display.trim());
    final suffix = suffixMatch?.group(0)?.trim() ?? '';
    if (suffix == '%' || text.endsWith('%')) {
      if (text.endsWith('%')) {
        text = text.substring(0, text.length - 1).trim();
      }
      final parsed = double.tryParse(text);
      return parsed == null || !parsed.isFinite ? null : parsed / 100;
    }
    if (suffix.isNotEmpty &&
        text.toLowerCase().endsWith(suffix.toLowerCase())) {
      text = text.substring(0, text.length - suffix.length).trim();
    }
    final parsed = double.tryParse(text);
    return parsed == null || !parsed.isFinite ? null : parsed;
  }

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

  @override
  Widget build(BuildContext context) {
    final shownValue = _preview ?? widget.value;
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
                  color: _fillMuted,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ),
            EditableValueText(
              display: _displayFor(shownValue),
              displayKey: ValueKey('fill-slider-value-${widget.label}'),
              textStyle: TextStyle(
                fontSize: 11,
                color: _fillSlate300,
                fontFamily: 'JetBrains Mono',
              ),
              onSubmitted: (raw) {
                final parsed = widget.parseInput?.call(raw) ??
                    _parseFillDisplayInput(raw, _displayFor(shownValue));
                if (parsed == null || !parsed.isFinite) return;
                widget.onChanged(
                  parsed.clamp(widget.min, widget.max).toDouble(),
                );
              },
            ),
          ],
        ),
        SizedBox(
          height: 26,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              activeTrackColor: _fillAccent,
              inactiveTrackColor: ArsiranPalette.adapt(Color(0x33FFFFFF)),
              thumbColor: ArsiranPalette.white,
              thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: RoundSliderOverlayShape(overlayRadius: 12),
            ),
            child: BatchedSlider(
              sliderKey: widget.sliderKey,
              value: widget.value,
              min: widget.min,
              max: widget.max,
              onDragValueChanged: _handleDrag,
              onChanged: widget.onChanged,
            ),
          ),
        ),
      ],
    );
  }
}
