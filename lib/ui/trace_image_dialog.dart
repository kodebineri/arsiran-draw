import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/image_trace.dart';

Future<TraceSettings?> showTraceImageDialog(
  BuildContext context, {
  TraceSettings initial = const TraceSettings(),
}) {
  return showDialog<TraceSettings>(
    context: context,
    builder: (_) => _TraceImageDialog(initial: initial),
  );
}

class _TraceImageDialog extends StatefulWidget {
  const _TraceImageDialog({required this.initial});

  final TraceSettings initial;

  @override
  State<_TraceImageDialog> createState() => _TraceImageDialogState();
}

class _TraceImageDialogState extends State<_TraceImageDialog> {
  late int _colors = widget.initial.colors.clamp(1, 8);
  late double _threshold = widget.initial.threshold.clamp(0.0, 1.0);
  late double _detail = widget.initial.detail.clamp(0.0, 1.0);

  Widget _slider({
    required Key key,
    required String label,
    required String valueLabel,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
    int? divisions,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFCBD5E1),
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ),
            Text(
              valueLabel,
              style: const TextStyle(
                fontSize: 11.5,
                color: Color(0xFF94A3B8),
                fontFamily: 'JetBrains Mono',
              ),
            ),
          ],
        ),
        SizedBox(
          height: 30,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              activeTrackColor: const Color(0xFF4F7DF3),
              inactiveTrackColor: const Color(0x33FFFFFF),
              thumbColor: Colors.white,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            ),
            child: Slider(
              key: key,
              value: value,
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xF2191C23),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0x1FFFFFFF)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    LucideIcons.spline,
                    size: 18,
                    color: Color(0xFF7DA2FF),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Trace Image to Vector',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Convert raster pixels into editable filled vector paths',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF94A3B8),
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('trace-close'),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      LucideIcons.x,
                      size: 18,
                      color: Color(0xFFCBD5E1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _slider(
                key: const ValueKey('trace-colors'),
                label: 'Colors',
                valueLabel: _colors == 1 ? 'Silhouette' : '$_colors layers',
                value: _colors.toDouble(),
                min: 1,
                max: 8,
                divisions: 7,
                onChanged: (v) => setState(() => _colors = v.round()),
              ),
              _slider(
                key: const ValueKey('trace-threshold'),
                label: 'Threshold / Background Cutoff',
                valueLabel: '${(_threshold * 100).round()}%',
                value: _threshold,
                min: 0,
                max: 1,
                onChanged: (v) => setState(() => _threshold = v),
              ),
              _slider(
                key: const ValueKey('trace-detail'),
                label: 'Detail & Simplification',
                valueLabel: '${(_detail * 100).round()}%',
                value: _detail,
                min: 0,
                max: 1,
                onChanged: (v) => setState(() => _detail = v),
              ),
              const SizedBox(height: 4),
              const Text(
                'Higher detail keeps more edge points. The original image is replaced by the traced paths and can be restored with Undo.',
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.4,
                  color: Color(0xFF94A3B8),
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(
                        color: Color(0xFFCBD5E1),
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    key: const ValueKey('trace-confirm'),
                    onPressed: () => Navigator.of(context).pop(
                      TraceSettings(
                        colors: _colors,
                        threshold: _threshold,
                        detail: _detail,
                      ),
                    ),
                    icon: const Icon(LucideIcons.spline, size: 16),
                    label: const Text(
                      'Trace to Vector',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
