import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/free_limits.dart';
import 'app_palette.dart';

typedef OnboardingOpenPro = Future<void> Function(String? reason);
typedef OnboardingInteractionChanged = void Function(bool active);

class OnboardingSlidePreview extends StatelessWidget {
  const OnboardingSlidePreview({
    super.key,
    required this.slideId,
    required this.onOpenPro,
    required this.onInteractionChanged,
  });

  final String slideId;
  final OnboardingOpenPro onOpenPro;
  final OnboardingInteractionChanged onInteractionChanged;

  @override
  Widget build(BuildContext context) {
    return switch (slideId) {
      'feature-1' => _StylusDrawPreview(
          onInteractionChanged: onInteractionChanged,
        ),
      'feature-2' => _BezierEditPreview(
          onInteractionChanged: onInteractionChanged,
        ),
      'feature-3' => _ExportWorkflowPreview(onOpenPro: onOpenPro),
      'pro' => _ProToolkitPreview(onOpenPro: onOpenPro),
      _ => const _IntroPipelinePreview(),
    };
  }
}

Color get _accent => ArsiranPalette.accent;
Color get _accentSoft => ArsiranPalette.accentSoft;
Color get _surface => ArsiranPalette.surface;
Color get _panel => ArsiranPalette.panel;
Color get _border => ArsiranPalette.border;
Color get _text => ArsiranPalette.primaryText;
Color get _textSecondary => ArsiranPalette.secondaryText;
Color get _textMuted => ArsiranPalette.mutedText;
Color get _pro => ArsiranPalette.pro;
Color get _proSoft => ArsiranPalette.proSoft;
Color get _proBorder => ArsiranPalette.proBorder;

BoxDecoration _previewSurfaceDecoration() => BoxDecoration(
      color: _surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: _border),
    );

class _IntroPipelinePreview extends StatefulWidget {
  const _IntroPipelinePreview();

  @override
  State<_IntroPipelinePreview> createState() => _IntroPipelinePreviewState();
}

class _IntroPipelinePreviewState extends State<_IntroPipelinePreview> {
  String _stage = 'edit';

  @override
  Widget build(BuildContext context) {
    final steps = [
      (id: 'draw', label: 'Draw', detail: 'Stylus strokes', icon: LucideIcons.penTool),
      (id: 'edit', label: 'Edit', detail: 'Live curves', icon: LucideIcons.spline),
      (id: 'export', label: 'Export', detail: 'Print & web', icon: LucideIcons.fileCode),
    ];
    return Container(
      key: const ValueKey('onboarding-preview-intro'),
      padding: const EdgeInsets.all(12),
      decoration: _previewSurfaceDecoration(),
      child: Column(
        children: [
          Row(
            children: [
              for (var i = 0; i < steps.length; i++) ...[
                Expanded(
                  child: _PipelineStepButton(
                    key: ValueKey('onboarding-stage-${steps[i].id}'),
                    label: steps[i].label,
                    detail: steps[i].detail,
                    icon: steps[i].icon,
                    active: _stage == steps[i].id,
                    onTap: () => setState(() => _stage = steps[i].id),
                  ),
                ),
                if (i < steps.length - 1)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Icon(
                      LucideIcons.arrowRight,
                      size: 13,
                      color: _textMuted.withValues(alpha: 0.55),
                    ),
                  ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Container(
            height: 58,
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final showOffline = constraints.maxWidth > 360;
                return Row(
                  children: [
                    Expanded(
                      child: CustomPaint(
                        painter: _IntroStagePainter(
                          stage: _stage,
                          panel: _panel,
                          accent: _accent,
                          accentSoft: _accentSoft,
                          muted: _textMuted,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                    if (showOffline) ...[
                      const SizedBox(width: 10),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.hardDrive, size: 13, color: _accentSoft),
                          const SizedBox(width: 5),
                          Text(
                            'Saved locally · Offline',
                            style: TextStyle(
                              color: _textMuted,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              fontFamily: 'Plus Jakarta Sans',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PipelineStepButton extends StatelessWidget {
  const _PipelineStepButton({
    super.key,
    required this.label,
    required this.detail,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final String detail;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        decoration: BoxDecoration(
          color: active
              ? _accent.withValues(alpha: 0.16)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? _accent.withValues(alpha: 0.45) : _border,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 13, color: active ? _accentSoft : _textSecondary),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: active ? _accentSoft : _textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 1),
            Text(
              detail,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: active ? _text : _textMuted,
                fontSize: 9.5,
                height: 1.1,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IntroStagePainter extends CustomPainter {
  const _IntroStagePainter({
    required this.stage,
    required this.panel,
    required this.accent,
    required this.accentSoft,
    required this.muted,
  });

  final String stage;
  final Color panel;
  final Color accent;
  final Color accentSoft;
  final Color muted;

  Path _curve() => Path()
    ..moveTo(18, 46)
    ..cubicTo(64, 4, 108, 62, 162, 24)
    ..cubicTo(192, 4, 218, 40, 244, 20);

  Paint _ribbonPaint(double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = accent;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.scale(size.width / 260, size.height / 64);
    final path = _curve();
    if (stage == 'draw') {
      canvas.drawPath(path, _ribbonPaint(3.2));
    } else if (stage == 'export') {
      _drawDashed(
        canvas,
        Path()..addRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(14, 10, 232, 44),
            const Radius.circular(6),
          ),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = accentSoft.withValues(alpha: 0.7),
        dash: 3,
        gap: 3,
      );
      final tick = Paint()
        ..color = muted.withValues(alpha: 0.65)
        ..strokeWidth = 1;
      canvas.drawLine(const Offset(8, 10), const Offset(14, 10), tick);
      canvas.drawLine(const Offset(14, 4), const Offset(14, 10), tick);
      canvas.drawLine(const Offset(246, 10), const Offset(252, 10), tick);
      canvas.drawLine(const Offset(246, 4), const Offset(246, 10), tick);
      canvas.drawLine(const Offset(8, 54), const Offset(14, 54), tick);
      canvas.drawLine(const Offset(14, 54), const Offset(14, 60), tick);
      canvas.drawLine(const Offset(246, 54), const Offset(252, 54), tick);
      canvas.drawLine(const Offset(246, 54), const Offset(246, 60), tick);
      canvas.drawPath(path, _ribbonPaint(4.5));
    } else {
      canvas.drawPath(path, _ribbonPaint(3.2));
      final handlePaint = Paint()
        ..color = accentSoft.withValues(alpha: 0.85)
        ..strokeWidth = 1.2;
      canvas.drawLine(const Offset(18, 46), const Offset(64, 4), handlePaint);
      canvas.drawLine(const Offset(162, 24), const Offset(112, 58), handlePaint);
      final controlFill = Paint()..color = panel;
      final controlStroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = accentSoft;
      for (final p in const [Offset(64, 4), Offset(112, 58)]) {
        canvas.drawCircle(p, 3, controlFill);
        canvas.drawCircle(p, 3, controlStroke);
      }
      final nodeFill = Paint()..color = panel;
      final nodeStroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = accent;
      for (final p in const [Offset(18, 46), Offset(162, 24), Offset(244, 20)]) {
        final r = Rect.fromCenter(center: p, width: 8, height: 8);
        canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(1.5)), nodeFill);
        canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(1.5)), nodeStroke);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _IntroStagePainter oldDelegate) =>
      oldDelegate.stage != stage ||
      oldDelegate.panel != panel ||
      oldDelegate.accent != accent ||
      oldDelegate.accentSoft != accentSoft ||
      oldDelegate.muted != muted;
}

void _drawDashed(
  Canvas canvas,
  Path path,
  Paint paint, {
  required double dash,
  required double gap,
}) {
  final metrics = path.computeMetrics();
  for (final metric in metrics) {
    var distance = 0.0;
    while (distance < metric.length) {
      final next = (distance + dash).clamp(0.0, metric.length).toDouble();
      canvas.drawPath(metric.extractPath(distance, next), paint);
      distance += dash + gap;
    }
  }
}

enum _ScratchTool { pen, brush, marker }

class _ScratchStroke {
  _ScratchStroke({required this.tool, required this.points});

  final _ScratchTool tool;
  final List<Offset> points;
}

class _StylusDrawPreview extends StatefulWidget {
  const _StylusDrawPreview({required this.onInteractionChanged});

  final OnboardingInteractionChanged onInteractionChanged;

  @override
  State<_StylusDrawPreview> createState() => _StylusDrawPreviewState();
}

class _StylusDrawPreviewState extends State<_StylusDrawPreview> {
  _ScratchTool _tool = _ScratchTool.brush;
  late List<_ScratchStroke> _strokes;
  _ScratchStroke? _active;
  bool _hasDrawn = false;

  @override
  void initState() {
    super.initState();
    _strokes = _sampleStrokes();
  }

  List<_ScratchStroke> _sampleStrokes() => [
        _ScratchStroke(
          tool: _ScratchTool.brush,
          points: const [
            Offset(26, 74),
            Offset(58, 40),
            Offset(96, 24),
            Offset(132, 48),
            Offset(168, 72),
            Offset(212, 52),
            Offset(256, 28),
            Offset(306, 40),
            Offset(344, 24),
          ],
        ),
        _ScratchStroke(
          tool: _ScratchTool.marker,
          points: const [
            Offset(46, 92),
            Offset(110, 80),
            Offset(184, 90),
            Offset(264, 74),
            Offset(332, 66),
          ],
        ),
      ];

  Offset _mapPoint(Offset local, Size size) {
    final x = (local.dx / size.width.clamp(1.0, double.infinity) * 380)
        .clamp(0.0, 380.0)
        .toDouble();
    final y = (local.dy / size.height.clamp(1.0, double.infinity) * 116)
        .clamp(0.0, 116.0)
        .toDouble();
    return Offset(x, y);
  }

  void _onDown(PointerDownEvent event, Size size) {
    widget.onInteractionChanged(true);
    final point = _mapPoint(event.localPosition, size);
    setState(() {
      _active = _ScratchStroke(tool: _tool, points: [point]);
      _hasDrawn = true;
    });
  }

  void _onMove(PointerMoveEvent event, Size size) {
    final active = _active;
    if (active == null) return;
    final point = _mapPoint(event.localPosition, size);
    final last = active.points.last;
    if ((point - last).distance < 2.2) return;
    setState(() {
      active.points.add(point);
    });
  }

  void _onUp() {
    final active = _active;
    if (active == null) return;
    widget.onInteractionChanged(false);
    setState(() {
      if (active.points.isNotEmpty) {
        _strokes = [..._strokes, active];
      }
      _active = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tools = const [
      (_ScratchTool.pen, 'Pen'),
      (_ScratchTool.brush, 'Brush'),
      (_ScratchTool.marker, 'Marker'),
    ];
    return Container(
      key: const ValueKey('onboarding-preview-stylus'),
      padding: const EdgeInsets.all(12),
      decoration: _previewSurfaceDecoration(),
      child: Column(
        children: [
          Wrap(
            spacing: 3,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final (tool, label) in tools)
                _ToolTabButton(
                  key: ValueKey('onboarding-scratch-${tool.name}'),
                  label: label,
                  active: _tool == tool,
                  onTap: () => setState(() => _tool = tool),
                ),
              TextButton.icon(
                key: const ValueKey('onboarding-scratch-clear'),
                onPressed: () {
                  setState(() {
                    if (_strokes.isEmpty) {
                      _strokes = _sampleStrokes();
                      _hasDrawn = false;
                    } else {
                      _strokes = [];
                    }
                  });
                },
                style: TextButton.styleFrom(
                  foregroundColor: _textMuted,
                  minimumSize: const Size(0, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(
                  _strokes.isEmpty ? LucideIcons.rotateCcw : LucideIcons.eraser,
                  size: 13,
                ),
                label: Text(
                  _strokes.isEmpty ? 'Sample' : 'Clear',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Container(
            height: 86,
            width: double.infinity,
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            clipBehavior: Clip.antiAlias,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final size = Size(constraints.maxWidth, constraints.maxHeight);
                return MouseRegion(
                  cursor: SystemMouseCursors.precise,
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) => _onDown(e, size),
                    onPointerMove: (e) => _onMove(e, size),
                    onPointerUp: (_) => _onUp(),
                    onPointerCancel: (_) => _onUp(),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CustomPaint(
                          painter: _ScratchPainter(
                            strokes: _strokes,
                            active: _active,
                            border: _border,
                            accentSoft: _accentSoft,
                            textMuted: _textMuted,
                          ),
                        ),
                        if (!_hasDrawn && _strokes.isEmpty)
                          Positioned(
                            right: 10,
                            bottom: 6,
                            child: IgnorePointer(
                              child: Text(
                                'Try sketching here',
                                style: TextStyle(
                                  color: _textMuted,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                  fontFamily: 'Plus Jakarta Sans',
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolTabButton extends StatelessWidget {
  const _ToolTabButton({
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
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? _accent.withValues(alpha: 0.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active ? _accent.withValues(alpha: 0.45) : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: active ? _accentSoft : _textMuted,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
      ),
    );
  }
}

class _ScratchPainter extends CustomPainter {
  const _ScratchPainter({
    required this.strokes,
    required this.active,
    required this.border,
    required this.accentSoft,
    required this.textMuted,
  });

  final List<_ScratchStroke> strokes;
  final _ScratchStroke? active;
  final Color border;
  final Color accentSoft;
  final Color textMuted;

  Path _pathFor(List<Offset> points) {
    if (points.isEmpty) return Path();
    if (points.length == 1) {
      return Path()..moveTo(points.first.dx, points.first.dy);
    }
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length - 1; i++) {
      final current = points[i];
      final next = points[i + 1];
      final mid = Offset((current.dx + next.dx) / 2, (current.dy + next.dy) / 2);
      path.quadraticBezierTo(current.dx, current.dy, mid.dx, mid.dy);
    }
    final last = points.last;
    path.lineTo(last.dx, last.dy);
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.scale(size.width / 380, size.height / 116);
    final grid = Paint()
      ..color = border
      ..strokeWidth = 0.8;
    for (var x = 0.0; x <= 380; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, 116), grid);
    }
    for (var y = 0.0; y <= 116; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(380, y), grid);
    }
    _drawDashed(
      canvas,
      Path()
        ..moveTo(0, 58)
        ..lineTo(380, 58),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = accentSoft.withValues(alpha: 0.3),
      dash: 4,
      gap: 4,
    );

    void drawStroke(_ScratchStroke stroke) {
      final paint = switch (stroke.tool) {
        _ScratchTool.pen => Paint()
          ..color = accentSoft
          ..strokeWidth = 2.4,
        _ScratchTool.brush => Paint()
          ..color = const Color(0xFF4F7DF3)
          ..strokeWidth = 5.5,
        _ScratchTool.marker => Paint()
          ..color = const Color(0xFFF0328A).withValues(alpha: 0.42)
          ..strokeWidth = 11,
      };
      paint
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(_pathFor(stroke.points), paint);
    }

    for (final stroke in strokes) {
      drawStroke(stroke);
    }
    final activeStroke = active;
    if (activeStroke != null) drawStroke(activeStroke);
    if (strokes.isEmpty && activeStroke == null) {
      // Keep textMuted referenced so the painter repaints on theme changes.
      canvas.drawCircle(
        const Offset(0, 0),
        0.01,
        Paint()..color = textMuted,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ScratchPainter oldDelegate) =>
      oldDelegate.strokes != strokes ||
      oldDelegate.active != active ||
      oldDelegate.border != border ||
      oldDelegate.accentSoft != accentSoft ||
      oldDelegate.textMuted != textMuted;
}

class _BezierEditPreview extends StatefulWidget {
  const _BezierEditPreview({required this.onInteractionChanged});

  final OnboardingInteractionChanged onInteractionChanged;

  @override
  State<_BezierEditPreview> createState() => _BezierEditPreviewState();
}

class _BezierEditPreviewState extends State<_BezierEditPreview> {
  static const List<Offset> _defaultPoints = [
    Offset(46, 84),
    Offset(112, 18),
    Offset(266, 18),
    Offset(334, 84),
  ];

  List<Offset> _points = List<Offset>.from(_defaultPoints);
  int? _dragging;
  bool _showFill = true;

  Offset _mapPoint(Offset local, Size size) {
    final x = (local.dx / size.width.clamp(1.0, double.infinity) * 380);
    final y = (local.dy / size.height.clamp(1.0, double.infinity) * 116);
    return Offset(
      x.clamp(16.0, 364.0).toDouble(),
      y.clamp(12.0, 104.0).toDouble(),
    );
  }

  void _onDown(PointerDownEvent event, Size size) {
    final point = _mapPoint(event.localPosition, size);
    var best = -1;
    var bestDistance = 18.0;
    for (var i = 0; i < _points.length; i++) {
      final d = (_points[i] - point).distance;
      if (d < bestDistance) {
        best = i;
        bestDistance = d;
      }
    }
    if (best < 0) return;
    setState(() => _dragging = best);
    widget.onInteractionChanged(true);
  }

  void _onMove(PointerMoveEvent event, Size size) {
    final dragging = _dragging;
    if (dragging == null) return;
    final point = _mapPoint(event.localPosition, size);
    setState(() {
      _points = [..._points]..[dragging] = point;
    });
  }

  void _onUp() {
    if (_dragging == null) return;
    widget.onInteractionChanged(false);
    setState(() => _dragging = null);
  }

  @override
  Widget build(BuildContext context) {
    final c0 = _points[1];
    final c1 = _points[2];
    return Container(
      key: const ValueKey('onboarding-preview-bezier'),
      padding: const EdgeInsets.all(12),
      decoration: _previewSurfaceDecoration(),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Drag any node or handle',
                  style: TextStyle(
                    color: _textMuted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
              InkWell(
                key: const ValueKey('onboarding-bezier-fill'),
                onTap: () => setState(() => _showFill = !_showFill),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _showFill
                        ? _accent.withValues(alpha: 0.16)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _showFill
                          ? _accent.withValues(alpha: 0.45)
                          : _border,
                    ),
                  ),
                  child: Text(
                    'Fill',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _showFill ? _accentSoft : _textMuted,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                key: const ValueKey('onboarding-bezier-reset'),
                tooltip: 'Reset curve',
                onPressed: () => setState(() {
                  _points = List<Offset>.from(_defaultPoints);
                }),
                style: IconButton.styleFrom(
                  foregroundColor: _textMuted,
                  minimumSize: const Size(30, 30),
                  padding: const EdgeInsets.all(5),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(LucideIcons.rotateCcw, size: 14),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Container(
            height: 86,
            width: double.infinity,
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            clipBehavior: Clip.antiAlias,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final size = Size(constraints.maxWidth, constraints.maxHeight);
                return MouseRegion(
                  cursor: _dragging != null
                      ? SystemMouseCursors.grabbing
                      : SystemMouseCursors.grab,
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) => _onDown(e, size),
                    onPointerMove: (e) => _onMove(e, size),
                    onPointerUp: (_) => _onUp(),
                    onPointerCancel: (_) => _onUp(),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CustomPaint(
                          painter: _BezierPreviewPainter(
                            points: _points,
                            showFill: _showFill,
                            panel: _panel,
                            accent: _accent,
                            accentSoft: _accentSoft,
                            muted: _textMuted,
                          ),
                        ),
                        Positioned(
                          left: 10,
                          bottom: 5,
                          child: IgnorePointer(
                            child: Text(
                              'C ${c0.dx.round()},${c0.dy.round()} · ${c1.dx.round()},${c1.dy.round()}',
                              style: TextStyle(
                                color: _textMuted,
                                fontSize: 10,
                                fontFamily: 'JetBrains Mono',
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _BezierPreviewPainter extends CustomPainter {
  const _BezierPreviewPainter({
    required this.points,
    required this.showFill,
    required this.panel,
    required this.accent,
    required this.accentSoft,
    required this.muted,
  });

  final List<Offset> points;
  final bool showFill;
  final Color panel;
  final Color accent;
  final Color accentSoft;
  final Color muted;

  Path _curve() {
    final p0 = points[0];
    final c0 = points[1];
    final c1 = points[2];
    final p1 = points[3];
    return Path()
      ..moveTo(p0.dx, p0.dy)
      ..cubicTo(c0.dx, c0.dy, c1.dx, c1.dy, p1.dx, p1.dy);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.scale(size.width / 380, size.height / 116);
    final p0 = points[0];
    final c0 = points[1];
    final c1 = points[2];
    final p1 = points[3];
    final curve = _curve();
    if (showFill) {
      final fillPath = Path.from(curve)
        ..lineTo(p1.dx, 112)
        ..lineTo(p0.dx, 112)
        ..close();
      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: 0.28),
            accent.withValues(alpha: 0),
          ],
        ).createShader(const Rect.fromLTWH(0, 0, 380, 112));
      canvas.drawPath(fillPath, fillPaint);
    }
    canvas.drawPath(
      curve,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = accent,
    );
    final tangent = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..color = accentSoft;
    _drawDashed(
      canvas,
      Path()
        ..moveTo(p0.dx, p0.dy)
        ..lineTo(c0.dx, c0.dy),
      tangent,
      dash: 3,
      gap: 3,
    );
    _drawDashed(
      canvas,
      Path()
        ..moveTo(p1.dx, p1.dy)
        ..lineTo(c1.dx, c1.dy),
      tangent,
      dash: 3,
      gap: 3,
    );

    final handleFill = Paint()..color = panel;
    final handleStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..color = const Color(0xFFF0328A);
    for (final p in [c0, c1]) {
      canvas.drawCircle(p, 5.5, handleFill);
      canvas.drawCircle(p, 5.5, handleStroke);
    }
    final nodeFill = Paint()..color = panel;
    final nodeStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..color = accentSoft;
    for (final p in [p0, p1]) {
      final rect = Rect.fromCenter(center: p, width: 11, height: 11);
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(2));
      canvas.drawRRect(rrect, nodeFill);
      canvas.drawRRect(rrect, nodeStroke);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BezierPreviewPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.showFill != showFill ||
      oldDelegate.panel != panel ||
      oldDelegate.accent != accent ||
      oldDelegate.accentSoft != accentSoft ||
      oldDelegate.muted != muted;
}

class _ExportWorkflowPreview extends StatefulWidget {
  const _ExportWorkflowPreview({required this.onOpenPro});

  final OnboardingOpenPro onOpenPro;

  @override
  State<_ExportWorkflowPreview> createState() => _ExportWorkflowPreviewState();
}

class _ExportWorkflowPreviewState extends State<_ExportWorkflowPreview> {
  static const List<(String id, String note)> _formats = [
    ('SVG', 'Clean scalable vectors'),
    ('PDF', 'Print & multi-page docs'),
    ('PNG', 'Transparent raster art'),
    ('JPG', 'Opaque web & sharing'),
    ('HTML', 'Embedded vector web page'),
    ('JSON', 'Full editable .arsiran.json'),
  ];

  static const List<(int value, bool pro)> _dpiChoices = [
    (72, false),
    (150, false),
    (300, false),
    (600, true),
    (2400, true),
  ];

  String _format = 'SVG';
  int _dpi = 150;

  @override
  Widget build(BuildContext context) {
    final selectedNote = _formats.firstWhere((f) => f.$1 == _format).$2;
    return Container(
      key: const ValueKey('onboarding-preview-export'),
      padding: const EdgeInsets.all(12),
      decoration: _previewSurfaceDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Export format',
                style: TextStyle(
                  color: _textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  selectedNote,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: _textMuted,
                    fontSize: 10.5,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 360) {
                final width = (constraints.maxWidth - 8) / 3;
                return Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final format in _formats)
                      SizedBox(
                        width: width,
                        child: _ExportChoiceButton(
                          key: ValueKey(
                            'onboarding-export-${format.$1}',
                          ),
                          label: format.$1,
                          active: _format == format.$1,
                          pro: false,
                          onTap: () =>
                              setState(() => _format = format.$1),
                        ),
                      ),
                  ],
                );
              }
              return Row(
                children: [
                  for (var i = 0; i < _formats.length; i++) ...[
                    Expanded(
                      child: _ExportChoiceButton(
                        key: ValueKey(
                          'onboarding-export-${_formats[i].$1}',
                        ),
                        label: _formats[i].$1,
                        active: _format == _formats[i].$1,
                        pro: false,
                        onTap: () =>
                            setState(() => _format = _formats[i].$1),
                      ),
                    ),
                    if (i < _formats.length - 1) const SizedBox(width: 4),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Resolution',
                  style: TextStyle(
                    color: _textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Free: up to ${kFreeMaxExportDpi.round()} DPI',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: _textMuted,
                    fontSize: 10.5,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < _dpiChoices.length; i++) ...[
                Expanded(
                  child: _ExportChoiceButton(
                    key: ValueKey('onboarding-dpi-${_dpiChoices[i].$1}'),
                    label: '${_dpiChoices[i].$1}',
                    active: !_dpiChoices[i].$2 && _dpi == _dpiChoices[i].$1,
                    pro: _dpiChoices[i].$2,
                    onTap: () {
                      if (_dpiChoices[i].$2) {
                        widget.onOpenPro(
                          'Export above ${kFreeMaxExportDpi.round()} DPI '
                          '(${_dpiChoices[i].$1} DPI) requires Arsiran Draw Pro.',
                        );
                      } else {
                        setState(() => _dpi = _dpiChoices[i].$1);
                      }
                    },
                  ),
                ),
                if (i < _dpiChoices.length - 1) const SizedBox(width: 4),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.only(top: 7),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: _border)),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    'poster_artwork.${_format.toLowerCase()}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _textMuted,
                      fontSize: 11,
                      fontFamily: 'JetBrains Mono',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  flex: 2,
                  child: Text(
                    '$_dpi DPI · Watermark-free',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: _textMuted,
                      fontSize: 11,
                      fontFamily: 'Plus Jakarta Sans',
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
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

class _ExportChoiceButton extends StatelessWidget {
  const _ExportChoiceButton({
    super.key,
    required this.label,
    required this.active,
    required this.pro,
    required this.onTap,
  });

  final String label;
  final bool active;
  final bool pro;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final background = active
        ? _accent.withValues(alpha: 0.16)
        : (pro ? _proSoft : _panel);
    final borderColor = active
        ? _accent.withValues(alpha: 0.45)
        : (pro ? _proBorder : _border);
    final foreground = active
        ? _accentSoft
        : (pro ? _pro : _textSecondary);
    return Opacity(
      opacity: pro ? 0.55 : 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (pro) ...[
                Icon(LucideIcons.crown, size: 11, color: foreground),
                const SizedBox(width: 2),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'JetBrains Mono',
                    fontFeatures: const [FontFeature.tabularFigures()],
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

enum _ProBrushSample { taper, wash, chalk }

class _ProToolkitPreview extends StatefulWidget {
  const _ProToolkitPreview({required this.onOpenPro});

  final OnboardingOpenPro onOpenPro;

  @override
  State<_ProToolkitPreview> createState() => _ProToolkitPreviewState();
}

class _ProToolkitPreviewState extends State<_ProToolkitPreview> {
  _ProBrushSample _brush = _ProBrushSample.taper;

  @override
  Widget build(BuildContext context) {
    final phone = MediaQuery.sizeOf(context).width < 600;
    final brushes = [
      (_ProBrushSample.taper, 'Super Taper'),
      (_ProBrushSample.wash, 'Soft Wash'),
      (_ProBrushSample.chalk, 'Pastel Chalk'),
    ];
    return Container(
      key: const ValueKey('onboarding-preview-pro'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _proSoft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _proBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final header = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.crown, size: 14, color: _pro),
                  const SizedBox(width: 5),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 230),
                    child: Text(
                      '30 Pro brushes & 16 patterns',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _pro,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ),
                ],
              );
              final tabs = Wrap(
                spacing: 2,
                runSpacing: 4,
                children: [
                  for (final (id, label) in brushes)
                    InkWell(
                      key: ValueKey('onboarding-pro-brush-${id.name}'),
                      onTap: () => setState(() => _brush = id),
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: _brush == id ? _panel : Colors.transparent,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: _brush == id ? _proBorder : Colors.transparent,
                          ),
                        ),
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: _brush == id ? _text : _textMuted,
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                      ),
                    ),
                ],
              );
              if (constraints.maxWidth < 400) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [header, const SizedBox(height: 6), tabs],
                );
              }
              return Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [header, tabs],
              );
            },
          ),
          const SizedBox(height: 8),
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: CustomPaint(
                    painter: _ProStrokePainter(
                      brush: _brush.name,
                      pro: _pro,
                    ),
                    child: const SizedBox(height: 38, width: double.infinity),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  key: const ValueKey('onboarding-compare-plans'),
                  onTap: () => widget.onOpenPro(null),
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 4,
                    ),
                    child: Text(
                      'See Pro details',
                      style: TextStyle(
                        color: _pro,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.underline,
                        decorationColor: _pro,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!phone) ...[
            const SizedBox(height: 9),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final (i, text) in const [
                  'Unlimited pages',
                  'Up to 2400 DPI',
                  'Bleed & crop marks',
                  'Commercial asset license',
                ].indexed) ...[
                  if (i > 0)
                    Text(
                      '·',
                      style: TextStyle(color: _textMuted, fontSize: 11),
                    ),
                  Text(
                    text,
                    style: TextStyle(
                      color: _textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ProStrokePainter extends CustomPainter {
  const _ProStrokePainter({required this.brush, required this.pro});

  final String brush;
  final Color pro;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.scale(size.width / 260, size.height / 44);
    final path = Path()
      ..moveTo(10, 30)
      ..cubicTo(56, 4, 102, 42, 148, 16)
      ..cubicTo(184, -2, 218, 32, 250, 14);
    Paint? stroke;
    if (brush == 'wash') {
      stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF7DA2FF).withValues(alpha: 0.55);
      canvas.drawPath(path, stroke);
    } else if (brush == 'chalk') {
      stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round
        ..color = pro;
      _drawDashed(canvas, path, stroke, dash: 2, gap: 4);
    } else {
      stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round
        ..color = pro;
      canvas.drawPath(path, stroke);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ProStrokePainter oldDelegate) =>
      oldDelegate.brush != brush || oldDelegate.pro != pro;
}
