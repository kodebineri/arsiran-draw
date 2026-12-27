import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'app_palette.dart';
import 'phone_sheet.dart';

import '../core/image_trace.dart';
import '../core/renderer.dart' show drawCheckerboard, paintVectorObject;
import '../models/vector.dart';

const ObjectStyle _previewBaseStyle = ObjectStyle(
  fillColor: '#7DA2FF',
  fillEnabled: true,
  fillOpacity: 1,
  strokeEnabled: false,
  strokeOpacity: 1,
  opacity: 1,
  blendMode: BlendModeType.normal,
  shadowEnabled: false,
);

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

img.Image? _preparePreviewImage(Uint8List bytes) {
  try {
    final decoded = img.decodeImage(bytes);
    if (decoded == null || decoded.width < 1 || decoded.height < 1) {
      return null;
    }
    // Match the tracer's fixed working resolution so the live preview and the
    // final canvas trace use identical geometry.
    const maxPreviewSide = 384;
    final maxSide = math.max(decoded.width, decoded.height);
    if (maxSide <= maxPreviewSide) return decoded;
    final scale = maxPreviewSide / maxSide;
    final width = math.max(1, (decoded.width * scale).round());
    final height = math.max(1, (decoded.height * scale).round());
    return img.copyResize(
      decoded,
      width: width,
      height: height,
      interpolation: img.Interpolation.average,
    );
  } catch (_) {
    return null;
  }
}

List<PathObject> _tracePreviewJob(Map<String, Object> input) {
  final source = input['image'] as img.Image;
  return traceImageToPaths(
    source,
    layerId: 'preview',
    name: 'Preview',
    baseStyle: _previewBaseStyle,
    x: 0,
    y: 0,
    width: source.width.toDouble(),
    height: source.height.toDouble(),
    settings: TraceSettings(
      colors: input['colors'] as int,
      threshold: input['threshold'] as double,
      detail: input['detail'] as double,
    ),
    useAverageColor: true,
  );
}

Future<TraceSettings?> showTraceImageDialog(
  BuildContext context, {
  required ImageObject image,
  TraceSettings initial = const TraceSettings(),
}) {
  if (isPhonePortrait(context)) {
    return showPhoneSheet<TraceSettings>(
      context: context,
      heightFactor: 0.92,
      maxHeight: 760,
      builder: (_) =>
          _TraceImageDialog(image: image, initial: initial, sheet: true),
    );
  }
  return showDialog<TraceSettings>(
    context: context,
    builder: (_) => _TraceImageDialog(image: image, initial: initial),
  );
}

class _TraceImageDialog extends StatefulWidget {
  const _TraceImageDialog({
    required this.image,
    required this.initial,
    this.sheet = false,
  });

  final ImageObject image;
  final TraceSettings initial;

  /// Renders inside [PhoneSheetScaffold] instead of a centered [Dialog].
  final bool sheet;

  @override
  State<_TraceImageDialog> createState() => _TraceImageDialogState();
}

class _TraceImageDialogState extends State<_TraceImageDialog> {
  late int _colors = widget.initial.colors.clamp(1, 8);
  late double _threshold = widget.initial.threshold.clamp(0.0, 1.0);
  late double _detail = widget.initial.detail.clamp(0.0, 1.0);

  Uint8List? _imageBytes;
  img.Image? _previewSource;
  double _sourceWidth = 1;
  double _sourceHeight = 1;
  List<PathObject>? _previewPaths;
  bool _previewLoading = true;
  bool _previewBusy = false;
  bool _previewDirty = false;
  String? _previewError;
  Timer? _previewTimer;

  @override
  void initState() {
    super.initState();
    unawaited(_preparePreview());
  }

  @override
  void dispose() {
    _previewTimer?.cancel();
    super.dispose();
  }

  Future<void> _preparePreview() async {
    final bytes = _decodeDataUri(widget.image.src);
    if (bytes == null) {
      if (!mounted) return;
      setState(() {
        _previewLoading = false;
        _previewError = 'Preview unavailable for this image';
      });
      return;
    }
    setState(() => _imageBytes = bytes);
    try {
      final prepared = await compute(_preparePreviewImage, bytes);
      if (!mounted) return;
      if (prepared == null) {
        setState(() {
          _previewLoading = false;
          _previewError = 'Could not decode image for preview';
        });
        return;
      }
      setState(() {
        _previewSource = prepared;
        _sourceWidth = prepared.width.toDouble();
        _sourceHeight = prepared.height.toDouble();
        _previewLoading = true;
        _previewError = null;
      });
      _requestPreview(immediate: true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _previewLoading = false;
        _previewError = 'Preview unavailable for this image';
      });
    }
  }

  void _requestPreview({bool immediate = false}) {
    _previewDirty = true;
    if (immediate) {
      _previewTimer?.cancel();
      _previewTimer = null;
      _flushPreview();
      return;
    }
    // Throttle rapid slider changes so the preview stays responsive while
    // remaining close to real time.
    if (_previewTimer != null) return;
    _previewTimer = Timer(const Duration(milliseconds: 70), () {
      _previewTimer = null;
      _flushPreview();
    });
  }

  void _flushPreview() {
    _previewTimer?.cancel();
    _previewTimer = null;
    final source = _previewSource;
    if (source == null || _previewBusy || !_previewDirty) return;
    _previewDirty = false;
    _previewBusy = true;
    final input = <String, Object>{
      'image': source,
      'colors': _colors,
      'threshold': _threshold,
      'detail': _detail,
    };
    compute(_tracePreviewJob, input).then((paths) {
      if (!mounted) return;
      _previewBusy = false;
      if (_previewDirty) {
        _flushPreview();
        return;
      }
      setState(() {
        _previewPaths = paths;
        _previewLoading = false;
        _previewError = null;
      });
    }).catchError((Object _) {
      if (!mounted) return;
      _previewBusy = false;
      if (_previewDirty) {
        _flushPreview();
        return;
      }
      setState(() {
        _previewLoading = false;
        _previewPaths = null;
        _previewError = 'Could not build preview';
      });
    });
  }

  void _updateSettings(VoidCallback apply) {
    setState(() {
      apply();
      if (_previewSource != null) {
        _previewLoading = true;
        _previewError = null;
      }
    });
    if (_previewSource != null) _requestPreview();
  }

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
                  color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ),
            Text(
              valueLabel,
              style: TextStyle(
                fontSize: 11.5,
                color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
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
              activeTrackColor: ArsiranPalette.adapt(Color(0xFF4F7DF3)),
              inactiveTrackColor: ArsiranPalette.adapt(Color(0x33FFFFFF)),
              thumbColor: ArsiranPalette.white,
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

  Widget _buildPreview() {
    final paths = _previewPaths;
    final status = _previewError != null
        ? Text(
            _previewError!,
            key: const ValueKey('trace-preview-error'),
            style: TextStyle(
              fontSize: 11,
              color: ArsiranPalette.adapt(Color(0xFFFDA4AF)),
              fontFamily: 'Plus Jakarta Sans',
            ),
          )
        : _previewLoading
            ? Row(
                key: const ValueKey('trace-preview-loading'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 11,
                    height: 11,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                    ),
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Updating preview…',
                    style: TextStyle(
                      fontSize: 11,
                      color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                ],
              )
            : paths != null
                ? Text(
                    '${paths.length} vector path${paths.length == 1 ? '' : 's'}',
                    key: const ValueKey('trace-preview-count'),
                    style: TextStyle(
                      fontSize: 11,
                      color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                      fontFamily: 'JetBrains Mono',
                    ),
                  )
                : const SizedBox.shrink();

    final originalPane = _PreviewPane(
      key: const ValueKey('trace-preview-original'),
      label: 'Original',
      child: _imageBytes == null
          ? Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                ),
              ),
            )
          : Image.memory(
              _imageBytes!,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
            ),
    );

    final vectorPane = _PreviewPane(
      key: const ValueKey('trace-preview-vector'),
      label: 'Vector Preview',
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            key: const ValueKey('trace-preview-canvas'),
            painter: _TracePreviewPainter(
              paths: paths,
              sourceWidth: _sourceWidth,
              sourceHeight: _sourceHeight,
            ),
          ),
          if (paths != null && paths.isEmpty)
            Center(
              child: Text(
                'No traceable areas found',
                style: TextStyle(
                  fontSize: 11,
                  color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                ),
              ),
            ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              LucideIcons.eye,
              size: 14,
              color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
            ),
            SizedBox(width: 7),
            Text(
              'Live Preview',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
            Spacer(),
            status,
          ],
        ),
        SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final sideBySide = constraints.maxWidth >= 540;
            if (sideBySide) {
              return SizedBox(
                height: 236,
                child: Row(
                  children: [
                    Expanded(child: originalPane),
                    SizedBox(width: 10),
                    Expanded(child: vectorPane),
                  ],
                ),
              );
            }
            return Column(
              children: [
                SizedBox(height: 140, child: originalPane),
                SizedBox(height: 10),
                SizedBox(height: 140, child: vectorPane),
              ],
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.sizeOf(context);
    final settingsBody = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildPreview(),
        SizedBox(height: 14),
        _slider(
          key: const ValueKey('trace-colors'),
          label: 'Colors',
          valueLabel:
              _colors == 1 ? 'Silhouette' : '$_colors layers',
          value: _colors.toDouble(),
          min: 1,
          max: 8,
          divisions: 7,
          onChanged: (v) => _updateSettings(
            () => _colors = v.round(),
          ),
        ),
        _slider(
          key: const ValueKey('trace-threshold'),
          label: 'Threshold / Background Cutoff',
          valueLabel: '${(_threshold * 100).round()}%',
          value: _threshold,
          min: 0,
          max: 1,
          onChanged: (v) => _updateSettings(
            () => _threshold = v,
          ),
        ),
        _slider(
          key: const ValueKey('trace-detail'),
          label: 'Detail & Smoothing',
          valueLabel: '${(_detail * 100).round()}%',
          value: _detail,
          min: 0,
          max: 1,
          onChanged: (v) => _updateSettings(
            () => _detail = v,
          ),
        ),
        SizedBox(height: 4),
        Text(
          'Lower detail smooths edges into fewer curve points. Higher detail follows the original image more closely and keeps small features. The original image is replaced by the traced paths and can be restored with Undo.',
          style: TextStyle(
            fontSize: 10.5,
            height: 1.4,
            color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
      ],
    );
    final cancelButton = TextButton(
      onPressed: () => Navigator.of(context).pop(),
      child: Text(
        'Cancel',
        style: TextStyle(
          color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
          fontFamily: 'Plus Jakarta Sans',
        ),
      ),
    );
    final confirmButton = FilledButton.icon(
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
    );
    if (widget.sheet) {
      return PhoneSheetScaffold(
        key: const ValueKey('trace-image-sheet'),
        title: 'Trace Image to Vector',
        closeKey: const ValueKey('trace-close'),
        onClose: () => Navigator.of(context).pop(),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: settingsBody,
        ),
        footer: Row(
          children: [
            Expanded(
              child: SizedBox(height: 44, child: cancelButton),
            ),
            SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: SizedBox(height: 44, child: confirmButton),
            ),
          ],
        ),
      );
    }
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 760,
          maxHeight: math.max(240, media.height - 32),
        ),
        child: Container(
          padding: EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: ArsiranPalette.dialogSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: ArsiranPalette.adapt(Color(0x1FFFFFFF))),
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
                    color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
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
                            color: ArsiranPalette.white,
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Convert raster pixels into editable filled vector paths',
                          style: TextStyle(
                            fontSize: 11,
                            color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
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
                    icon: Icon(
                      LucideIcons.x,
                      size: 18,
                      color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(child: settingsBody),
              ),
              SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  cancelButton,
                  SizedBox(width: 8),
                  confirmButton,
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreviewPane extends StatelessWidget {
  const _PreviewPane({
    super.key,
    required this.label,
    required this.child,
  });

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: ArsiranPalette.adapt(Color(0xFF0D0F14)),
          border: Border.all(color: ArsiranPalette.adapt(Color(0x14FFFFFF))),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            child,
            Positioned(
              left: 8,
              top: 8,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: ArsiranPalette.adapt(Color(0xB3000000)),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: ArsiranPalette.adapt(Color(0xFFE2E8F0)),
                      fontFamily: 'Plus Jakarta Sans',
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
}

class _TracePreviewPainter extends CustomPainter {
  const _TracePreviewPainter({
    required this.paths,
    required this.sourceWidth,
    required this.sourceHeight,
  });

  final List<PathObject>? paths;
  final double sourceWidth;
  final double sourceHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final background = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawRect(
      background,
      Paint()..color = ArsiranPalette.adapt(Color(0xFF0D0F14)),
    );
    final current = paths;
    if (current == null ||
        current.isEmpty ||
        sourceWidth <= 0 ||
        sourceHeight <= 0) {
      return;
    }
    const pad = 12.0;
    final availW = math.max(1.0, size.width - pad * 2);
    final availH = math.max(1.0, size.height - pad * 2);
    final scale = math.min(availW / sourceWidth, availH / sourceHeight);
    final drawW = sourceWidth * scale;
    final drawH = sourceHeight * scale;
    final dx = (size.width - drawW) / 2;
    final dy = (size.height - drawH) / 2;
    canvas.save();
    canvas.translate(dx, dy);
    canvas.clipRect(Rect.fromLTWH(0, 0, drawW, drawH));
    canvas.scale(scale);
    drawCheckerboard(
      canvas,
      Rect.fromLTWH(0, 0, sourceWidth, sourceHeight),
    );
    for (final path in current) {
      paintVectorObject(canvas, path, drawEffects: false);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TracePreviewPainter oldDelegate) {
    return !identical(oldDelegate.paths, paths) ||
        oldDelegate.sourceWidth != sourceWidth ||
        oldDelegate.sourceHeight != sourceHeight;
  }
}
