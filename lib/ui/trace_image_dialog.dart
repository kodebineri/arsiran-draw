import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'app_palette.dart';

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
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: KromiaPalette.adapt(Color(0xFFCBD5E1)),
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ),
            Text(
              valueLabel,
              style: TextStyle(
                fontSize: 11.5,
                color: KromiaPalette.adapt(Color(0xFF94A3B8)),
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
              activeTrackColor: KromiaPalette.adapt(Color(0xFF4F7DF3)),
              inactiveTrackColor: KromiaPalette.adapt(Color(0x33FFFFFF)),
              thumbColor: KromiaPalette.white,
              thumbShape: RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: RoundSliderOverlayShape(overlayRadius: 14),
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
      insetPadding: EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 420),
        child: Container(
          padding: EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: KromiaPalette.dialogSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: KromiaPalette.adapt(Color(0x1FFFFFFF))),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    LucideIcons.spline,
                    size: 18,
                    color: KromiaPalette.adapt(Color(0xFF7DA2FF)),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Trace Image to Vector',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: KromiaPalette.white,
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Convert raster pixels into editable filled vector paths',
                          style: TextStyle(
                            fontSize: 11,
                            color: KromiaPalette.adapt(Color(0xFF94A3B8)),
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: ValueKey('trace-close'),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      LucideIcons.x,
                      size: 18,
                      color: KromiaPalette.adapt(Color(0xFFCBD5E1)),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 12),
              _slider(
                key: ValueKey('trace-colors'),
                label: 'Colors',
                valueLabel: _colors == 1 ? 'Silhouette' : '$_colors layers',
                value: _colors.toDouble(),
                min: 1,
                max: 8,
                divisions: 7,
                onChanged: (v) => setState(() => _colors = v.round()),
              ),
              _slider(
                key: ValueKey('trace-threshold'),
                label: 'Threshold / Background Cutoff',
                valueLabel: '${(_threshold * 100).round()}%',
                value: _threshold,
                min: 0,
                max: 1,
                onChanged: (v) => setState(() => _threshold = v),
              ),
              _slider(
                key: ValueKey('trace-detail'),
                label: 'Detail & Simplification',
                valueLabel: '${(_detail * 100).round()}%',
                value: _detail,
                min: 0,
                max: 1,
                onChanged: (v) => setState(() => _detail = v),
              ),
              SizedBox(height: 4),
              Text(
                'Higher detail keeps more edge points. The original image is replaced by the traced paths and can be restored with Undo.',
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.4,
                  color: KromiaPalette.adapt(Color(0xFF94A3B8)),
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Cancel',
                      style: TextStyle(
                        color: KromiaPalette.adapt(Color(0xFFCBD5E1)),
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ),
                  SizedBox(width: 8),
                  FilledButton.icon(
                    key: ValueKey('trace-confirm'),
                    onPressed: () => Navigator.of(context).pop(
                      TraceSettings(
                        colors: _colors,
                        threshold: _threshold,
                        detail: _detail,
                      ),
                    ),
                    icon: Icon(LucideIcons.spline, size: 16),
                    label: Text(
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
