import 'dart:math' as math;

import '../models/vector.dart';
import '../pro/core/brush_presets.dart';
import 'geometry.dart';
import 'ids.dart';

class BrushPreviewSpec {
  const BrushPreviewSpec({
    required this.widthFactor,
    required this.opacityFactor,
    this.cap = StrokeCapType.round,
    this.dash = StrokeDashType.solid,
    this.ribbon = false,
  });

  final double widthFactor;
  final double opacityFactor;
  final StrokeCapType cap;
  final StrokeDashType dash;
  final bool ribbon;
}

BrushPreviewSpec brushPreviewSpec(BrushType type) => switch (type) {
      BrushType.ink => const BrushPreviewSpec(
          widthFactor: 1,
          opacityFactor: 1,
          cap: StrokeCapType.round,
        ),
      BrushType.marker => const BrushPreviewSpec(
          widthFactor: 1.4,
          opacityFactor: 0.85,
          cap: StrokeCapType.square,
        ),
      BrushType.highlighter => const BrushPreviewSpec(
          widthFactor: 3.0,
          opacityFactor: 0.3,
          cap: StrokeCapType.butt,
        ),
      BrushType.calligraphy => const BrushPreviewSpec(
          widthFactor: 0.7,
          opacityFactor: 1,
          ribbon: true,
        ),
      BrushType.taper => const BrushPreviewSpec(
          widthFactor: 0.65,
          opacityFactor: 1,
          ribbon: true,
        ),
      BrushType.chalk => const BrushPreviewSpec(
          widthFactor: 0.5,
          opacityFactor: 0.55,
          cap: StrokeCapType.round,
        ),
      BrushType.watercolor => const BrushPreviewSpec(
          widthFactor: 2.2,
          opacityFactor: 0.22,
          cap: StrokeCapType.round,
        ),
      BrushType.dotted => const BrushPreviewSpec(
          widthFactor: 1.1,
          opacityFactor: 1,
          cap: StrokeCapType.round,
          dash: StrokeDashType.dotted,
        ),
      BrushType.custom => const BrushPreviewSpec(
          widthFactor: 1.4,
          opacityFactor: 0.8,
          cap: StrokeCapType.round,
        ),
    };

String brushTypeLabel(BrushType type) => switch (type) {
      BrushType.ink => 'Ink',
      BrushType.marker => 'Marker',
      BrushType.highlighter => 'Highlighter',
      BrushType.calligraphy => 'Calligraphy',
      BrushType.taper => 'Tapered',
      BrushType.chalk => 'Chalk',
      BrushType.watercolor => 'Watercolor',
      BrushType.dotted => 'Dotted',
      BrushType.custom => 'Custom',
    };

/// Builds one or more vector objects for a brush stroke.
List<VectorObject> buildBrushStroke({
  required List<Point> points,
  required BrushType brush,
  required double smoothing,
  required ObjectStyle style,
  required String layerId,
  String? customImageSrc,
  double customImageWidth = 1,
  double customImageHeight = 1,
  double customSpacing = 0.25,
  bool customFollowStroke = true,
}) {
  if (points.length < 2) return const [];
  final baseWidth = math.max(1.0, style.strokeWidth);
  final baseOpacity = style.strokeOpacity.clamp(0.0, 1.0);
  final nodes = fitFreehandStroke(points, smoothing, false);
  if (nodes.length < 2) return const [];
  final label = brushTypeLabel(brush);

  ObjectStyle strokeStyle({
    required double width,
    required double opacity,
    required StrokeCapType cap,
    StrokeDashType dash = StrokeDashType.solid,
    bool fillMode = false,
  }) =>
      style.copyWith(
        fillEnabled: fillMode,
        fillType: fillMode ? FillType.solid : style.fillType,
        fillColor: fillMode ? style.strokeColor : style.fillColor,
        fillOpacity: fillMode ? opacity : style.fillOpacity,
        clearGradient: fillMode,
        strokeEnabled: !fillMode,
        strokeColor: style.strokeColor,
        strokeWidth: width,
        strokeOpacity: opacity,
        strokeCap: cap,
        strokeJoin: fillMode ? StrokeJoinType.round : StrokeJoinType.round,
        strokeDash: dash,
        shadowEnabled: false,
      );

  PathObject simpleStroke(
    String suffix,
    List<AnchorNode> pathNodes, {
    required double width,
    required double opacity,
    required StrokeCapType cap,
    StrokeDashType dash = StrokeDashType.solid,
  }) =>
      PathObject(
        id: uid('brush'),
        name: '$label Brush$suffix',
        layerId: layerId,
        visible: true,
        locked: false,
        nodes: pathNodes,
        closed: false,
        style: strokeStyle(
          width: width,
          opacity: opacity,
          cap: cap,
          dash: dash,
        ),
      );

  switch (brush) {
    case BrushType.ink:
      return [
        simpleStroke(
          '',
          nodes,
          width: baseWidth,
          opacity: baseOpacity,
          cap: StrokeCapType.round,
        ),
      ];
    case BrushType.marker:
      return [
        simpleStroke(
          '',
          nodes,
          width: baseWidth * 1.4,
          opacity: (baseOpacity * 0.85).clamp(0.0, 1.0),
          cap: StrokeCapType.square,
        ),
      ];
    case BrushType.highlighter:
      return [
        simpleStroke(
          '',
          nodes,
          width: baseWidth * 3.0,
          opacity: (baseOpacity * 0.3).clamp(0.0, 1.0),
          cap: StrokeCapType.butt,
        ),
      ];
    case BrushType.dotted:
      return [
        simpleStroke(
          '',
          nodes,
          width: baseWidth * 1.1,
          opacity: baseOpacity,
          cap: StrokeCapType.round,
          dash: StrokeDashType.dotted,
        ),
      ];
    case BrushType.calligraphy:
      return _ribbonObjects(
        nodes: nodes,
        layerId: layerId,
        label: '$label Brush',
        style: style,
        widthFactor: (t, angle) {
          final nib = -35 * math.pi / 180;
          return 0.24 + 0.76 * (math.sin(angle - nib)).abs();
        },
      );
    case BrushType.taper:
      return _ribbonObjects(
        nodes: nodes,
        layerId: layerId,
        label: '$label Brush',
        style: style,
        widthFactor: (t, angle) {
          final taper = math.pow(math.sin(math.pi * t.clamp(0.0, 1.0)), 0.55);
          return 0.16 + 0.84 * taper.toDouble();
        },
      );
    case BrushType.chalk:
      final passes = <VectorObject>[];
      final amplitude = math.max(0.5, baseWidth * 0.14);
      for (var pass = 0; pass < 4; pass++) {
        final jittered = _jitterPoints(points, pass * 17 + 3, amplitude);
        final passNodes = fitFreehandStroke(jittered, smoothing, false);
        if (passNodes.length < 2) continue;
        passes.add(
          simpleStroke(
            ' ${pass + 1}',
            passNodes,
            width: math.max(1.0, baseWidth * 0.35),
            opacity: (baseOpacity * 0.55).clamp(0.0, 1.0),
            cap: StrokeCapType.round,
          ),
        );
      }
      return passes;
    case BrushType.watercolor:
      final passes = <VectorObject>[];
      const widths = [1.9, 1.45, 1.0];
      const opacities = [0.16, 0.14, 0.1];
      for (var pass = 0; pass < widths.length; pass++) {
        final jittered = _jitterPoints(
          points,
          pass * 23 + 7,
          math.max(0.4, baseWidth * 0.08),
        );
        final passNodes = fitFreehandStroke(jittered, smoothing, false);
        if (passNodes.length < 2) continue;
        passes.add(
          simpleStroke(
            ' ${pass + 1}',
            passNodes,
            width: math.max(1.0, baseWidth * widths[pass]),
            opacity: (baseOpacity * opacities[pass]).clamp(0.0, 1.0),
            cap: StrokeCapType.round,
          ),
        );
      }
      return passes;
    case BrushType.custom:
      final src = customImageSrc;
      if (src == null || src.isEmpty) return const [];
      return _customBrushStamps(
        nodes: nodes,
        src: src,
        naturalWidth: customImageWidth > 0 ? customImageWidth : 1,
        naturalHeight: customImageHeight > 0 ? customImageHeight : 1,
        spacing: customSpacing.clamp(0.05, 1.5).toDouble(),
        followStroke: customFollowStroke,
        style: style,
        layerId: layerId,
      );
  }
}

List<VectorObject> _customBrushStamps({
  required List<AnchorNode> nodes,
  required String src,
  required double naturalWidth,
  required double naturalHeight,
  required double spacing,
  required bool followStroke,
  required ObjectStyle style,
  required String layerId,
}) {
  if (nodes.length < 2) return const [];
  final stampWidth = math.max(4.0, style.strokeWidth);
  final aspect = naturalHeight / naturalWidth;
  final stampHeight = math.max(2.0, stampWidth * aspect);
  final step = math.max(1.5, stampWidth * spacing);
  final dense = <Point>[nodes.first.point];
  for (var i = 0; i < nodes.length - 1; i++) {
    final cp = getSegmentControlPoints(nodes[i], nodes[i + 1]);
    final approx = dist(cp[0], cp[1]) + dist(cp[1], cp[2]) + dist(cp[2], cp[3]);
    final steps = math.max(2, (approx / math.max(1.0, step / 2)).ceil());
    for (var s = 1; s <= steps; s++) {
      dense.add(evaluateCubic(cp[0], cp[1], cp[2], cp[3], s / steps));
    }
  }
  if (dense.isEmpty) return const [];
  final opacity =
      (style.opacity * style.strokeOpacity).clamp(0.0, 1.0);
  final stampStyle = style.copyWith(
    fillEnabled: false,
    strokeEnabled: false,
    shadowEnabled: false,
    opacity: opacity,
  );

  ImageObject stampAt(Point pos, double angleRad) {
    final deg = followStroke ? angleRad * 180 / math.pi : 0.0;
    return ImageObject(
      id: uid('brush'),
      name: 'Custom Brush Stamp',
      layerId: layerId,
      visible: true,
      locked: false,
      src: src,
      naturalWidth: naturalWidth,
      naturalHeight: naturalHeight,
      x: pos.x - stampWidth / 2,
      y: pos.y - stampHeight / 2,
      width: stampWidth,
      height: stampHeight,
      rotation: deg,
      fitMode: ImageFitMode.fill,
      aspectLocked: false,
      style: stampStyle,
    );
  }

  final stamps = <VectorObject>[];
  final firstNext = dense.length > 1 ? dense[1] : dense.first;
  stamps.add(stampAt(
    dense.first,
    math.atan2(firstNext.y - dense.first.y, firstNext.x - dense.first.x),
  ));
  var lastStampPos = dense.first;
  var nextDistance = step;
  var traveled = 0.0;
  for (var i = 1; i < dense.length; i++) {
    final prev = dense[i - 1];
    final cur = dense[i];
    final segLen = dist(prev, cur);
    if (segLen < 1e-6) continue;
    final prevRef = dense[i == 1 ? 0 : i - 2];
    final nextRef = dense[i == dense.length - 1 ? i : i + 1];
    final angle = math.atan2(nextRef.y - prevRef.y, nextRef.x - prevRef.x);
    while (nextDistance <= traveled + segLen) {
      final t = ((nextDistance - traveled) / segLen).clamp(0.0, 1.0);
      final pos = Point(
        prev.x + (cur.x - prev.x) * t,
        prev.y + (cur.y - prev.y) * t,
      );
      stamps.add(stampAt(pos, angle));
      lastStampPos = pos;
      nextDistance += step;
    }
    traveled += segLen;
  }
  final end = dense.last;
  if (dist(lastStampPos, end) > step * 0.35) {
    final prev = dense.length > 1 ? dense[dense.length - 2] : end;
    stamps.add(
      stampAt(end, math.atan2(end.y - prev.y, end.x - prev.x)),
    );
  }
  return stamps;
}

List<VectorObject> _ribbonObjects({
  required List<AnchorNode> nodes,
  required String layerId,
  required String label,
  required ObjectStyle style,
  required double Function(double t, double angleRad) widthFactor,
}) {
  final center = _sampleNodes(nodes, steps: 8);
  if (center.length < 2) return const [];
  final cum = <double>[0];
  for (var i = 1; i < center.length; i++) {
    cum.add(cum.last + dist(center[i - 1], center[i]));
  }
  final total = cum.last;
  if (total < 0.01) return const [];
  final baseWidth = math.max(1.0, style.strokeWidth * 1.25);
  final left = <Point>[];
  final right = <Point>[];
  for (var i = 0; i < center.length; i++) {
    final prev = center[i == 0 ? 0 : i - 1];
    final next = center[i == center.length - 1 ? i : i + 1];
    final tx = next.x - prev.x;
    final ty = next.y - prev.y;
    final len = math.sqrt(tx * tx + ty * ty);
    if (len < 1e-6) continue;
    final angle = math.atan2(ty, tx);
    final nx = -ty / len;
    final ny = tx / len;
    final t = cum[i] / total;
    final half = baseWidth * widthFactor(t, angle) * 0.5;
    left.add(Point(center[i].x + nx * half, center[i].y + ny * half));
    right.add(Point(center[i].x - nx * half, center[i].y - ny * half));
  }
  if (left.length < 2) return const [];
  final outline = <Point>[...left, ...right.reversed];
  final simplified = simplifyRDP(outline, math.max(0.2, baseWidth * 0.04));
  if (simplified.length < 3) return const [];
  final path = PathObject(
    id: uid('brush'),
    name: label,
    layerId: layerId,
    visible: true,
    locked: false,
    nodes: simplified
        .map((p) => AnchorNode(id: uid('n'), x: p.x, y: p.y))
        .toList(),
    closed: true,
    style: style.copyWith(
      fillEnabled: true,
      fillType: FillType.solid,
      fillColor: style.strokeColor,
      fillOpacity: style.strokeOpacity,
      clearGradient: true,
      strokeEnabled: false,
      shadowEnabled: false,
    ),
  );
  return [path];
}

List<Point> _sampleNodes(List<AnchorNode> nodes, {int steps = 8}) {
  final pts = <Point>[];
  if (nodes.isEmpty) return pts;
  pts.add(nodes.first.point);
  for (var i = 0; i < nodes.length - 1; i++) {
    final cp = getSegmentControlPoints(nodes[i], nodes[i + 1]);
    for (var s = 1; s <= steps; s++) {
      pts.add(evaluateCubic(cp[0], cp[1], cp[2], cp[3], s / steps));
    }
  }
  return pts;
}

List<Point> _jitterPoints(List<Point> pts, int seed, double amplitude) {
  final out = <Point>[];
  for (var i = 0; i < pts.length; i++) {
    final ax = math.sin(i * 0.73 + seed * 1.31);
    final ay = math.cos(i * 0.57 + seed * 2.17);
    out.add(Point(pts[i].x + ax * amplitude, pts[i].y + ay * amplitude));
  }
  return out;
}

// ---------------------------------------------------------------------------
// Pro brush engine
// ---------------------------------------------------------------------------

class _StrokeDynamics {
  const _StrokeDynamics({
    required this.rawPoints,
    required this.rawCum,
    required this.rawTotal,
    required this.center,
    required this.cum,
    required this.total,
    required this.pressure,
    required this.speed,
  });

  final List<Point> rawPoints;
  final List<double> rawCum;
  final double rawTotal;
  final List<Point> center;
  final List<double> cum;
  final double total;
  final List<double> pressure;
  final List<double> speed;
}

double _listAt(List<double> values, int index, double fallback) {
  if (index >= 0 && index < values.length) {
    final value = values[index];
    return value.isFinite ? value : fallback;
  }
  if (values.isNotEmpty) return values.last;
  return fallback;
}

double _average(List<double> values, double fallback) {
  if (values.isEmpty) return fallback;
  var sum = 0.0;
  for (final value in values) {
    sum += value;
  }
  return sum / values.length;
}

double _smooth(double t) {
  final c = t.clamp(0.0, 1.0);
  return c * c * (3 - 2 * c);
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

class _ProRandom {
  _ProRandom(int seed) : _state = (seed & 0x7FFFFFFF) | 1;

  int _state;

  double next() {
    _state = (_state * 1103515245 + 12345) & 0x7FFFFFFF;
    return _state / 0x7FFFFFFF;
  }
}

_StrokeDynamics _buildStrokeDynamics({
  required List<Point> points,
  required List<AnchorNode> nodes,
  required List<double> pressures,
  required List<double> speeds,
}) {
  final center = _sampleNodes(nodes, steps: 6);
  final rawCum = <double>[0];
  for (var i = 1; i < points.length; i++) {
    rawCum.add(rawCum.last + dist(points[i - 1], points[i]));
  }
  final centerCum = <double>[0];
  for (var i = 1; i < center.length; i++) {
    centerCum.add(centerCum.last + dist(center[i - 1], center[i]));
  }
  final rawTotal = math.max(rawCum.last, 0.0001);
  final total = math.max(centerCum.last, 0.0001);
  final mappedPressure = <double>[];
  final mappedSpeed = <double>[];
  var segment = 0;
  for (final distance in centerCum) {
    final target = (distance / total) * rawTotal;
    while (segment < rawCum.length - 2 && rawCum[segment + 1] < target) {
      segment++;
    }
    final a = rawCum[segment];
    final b = rawCum[math.min(segment + 1, rawCum.length - 1)];
    final span = b - a;
    final t = span <= 0.00001 ? 0.0 : ((target - a) / span).clamp(0.0, 1.0);
    final p0 = _listAt(pressures, segment, 0.65);
    final p1 = _listAt(pressures, segment + 1, 0.65);
    final s0 = _listAt(speeds, segment, 0.25);
    final s1 = _listAt(speeds, segment + 1, 0.25);
    mappedPressure.add(_lerp(p0, p1, t).clamp(0.0, 1.0));
    mappedSpeed.add(_lerp(s0, s1, t).clamp(0.0, 1.0));
  }
  return _StrokeDynamics(
    rawPoints: points,
    rawCum: rawCum,
    rawTotal: rawTotal,
    center: center,
    cum: centerCum,
    total: total,
    pressure: mappedPressure,
    speed: mappedSpeed,
  );
}

double _strokeAngle(List<Point> center, int index) {
  final prev = center[math.max(0, index - 1)];
  final next = center[math.min(center.length - 1, index + 1)];
  return math.atan2(next.y - prev.y, next.x - prev.x);
}

double _proWidthFactor(
  ProBrushPreset preset,
  double t,
  double angleRad,
  double pressure,
  double speed, {
  double? minWidthOverride,
}) {
  final minWidth = (minWidthOverride ?? preset.minWidth).clamp(0.02, 1.0);
  var factor = 1.0;
  final tin = preset.taperIn.clamp(0.0, 0.45);
  final tout = preset.taperOut.clamp(0.0, 0.45);
  if (tin > 0) {
    factor *= _lerp(minWidth, 1.0, _smooth((t / tin).clamp(0.0, 1.0)));
  }
  if (tout > 0) {
    factor *= _lerp(minWidth, 1.0, _smooth(((1 - t) / tout).clamp(0.0, 1.0)));
  }
  if (preset.pressureWidth > 0) {
    final p = pressure.clamp(0.0, 1.0);
    factor *= (1 - preset.pressureWidth) +
        preset.pressureWidth * (0.35 + 0.95 * p);
  }
  if (preset.speedWidth > 0) {
    final s = speed.clamp(0.0, 1.0);
    factor *= 1 - preset.speedWidth * 0.5 * s;
  }
  if (preset.nibStrength > 0) {
    final nib = preset.nibAngleDeg * math.pi / 180;
    final nibFactor = math.sin(angleRad - nib).abs();
    factor *= (1 - preset.nibStrength) +
        preset.nibStrength * (0.22 + 0.78 * nibFactor);
  }
  if (preset.waveAmount > 0) {
    factor *= 1 +
        preset.waveAmount *
            math.sin(t * preset.waveCycles * 2 * math.pi + preset.wavePhase);
    factor = factor.clamp(0.15, 2.5);
  }
  return factor.clamp(0.02, 3.0);
}

List<Point> _offsetCenter(
  List<Point> center,
  List<double> cum,
  double total, {
  required double amount,
  required double phase,
}) {
  if (amount <= 0) return center;
  final out = <Point>[];
  for (var i = 0; i < center.length; i++) {
    final t = cum[i] / total;
    final angle = _strokeAngle(center, i);
    final nx = -math.sin(angle);
    final ny = math.cos(angle);
    final wave = math.sin(t * 2 * math.pi * 1.4 + phase) * 0.7 +
        math.sin(t * 2 * math.pi * 3.1 + phase * 1.8) * 0.3;
    final shift = amount * wave;
    out.add(Point(center[i].x + nx * shift, center[i].y + ny * shift));
  }
  return out;
}

List<AnchorNode> _circleNodes(Point center, double radius) {
  const k = 0.5522847498307936;
  final r = math.max(0.12, radius);
  final kr = r * k;
  return [
    AnchorNode(
      id: uid('n'),
      x: center.x,
      y: center.y - r,
      inHandle: Point(-kr, 0),
      outHandle: Point(kr, 0),
      mode: NodeHandleMode.symmetric,
    ),
    AnchorNode(
      id: uid('n'),
      x: center.x + r,
      y: center.y,
      inHandle: Point(0, -kr),
      outHandle: Point(0, kr),
      mode: NodeHandleMode.symmetric,
    ),
    AnchorNode(
      id: uid('n'),
      x: center.x,
      y: center.y + r,
      inHandle: Point(kr, 0),
      outHandle: Point(-kr, 0),
      mode: NodeHandleMode.symmetric,
    ),
    AnchorNode(
      id: uid('n'),
      x: center.x - r,
      y: center.y,
      inHandle: Point(0, kr),
      outHandle: Point(0, -kr),
      mode: NodeHandleMode.symmetric,
    ),
  ];
}

ObjectStyle _brushStrokeOnlyStyle(
  ObjectStyle base, {
  required double width,
  required double opacity,
}) =>
    base.copyWith(
      fillEnabled: false,
      fillType: FillType.solid,
      clearGradient: true,
      clearFillImage: true,
      strokeEnabled: true,
      strokeColor: base.strokeColor,
      strokeWidth: width,
      strokeOpacity: opacity.clamp(0.0, 1.0),
      strokeCap: StrokeCapType.round,
      strokeJoin: StrokeJoinType.round,
      strokeDash: StrokeDashType.solid,
      shadowEnabled: false,
    );

ObjectStyle _brushFillOnlyStyle(
  ObjectStyle base, {
  required double opacity,
}) =>
    base.copyWith(
      fillEnabled: true,
      fillType: FillType.solid,
      fillColor: base.strokeColor,
      fillOpacity: opacity.clamp(0.0, 1.0),
      clearGradient: true,
      clearFillImage: true,
      strokeEnabled: false,
      shadowEnabled: false,
    );

PathObject? _buildDynamicsRibbon({
  required _StrokeDynamics geo,
  required ProBrushPreset preset,
  required String layerId,
  required String name,
  required ObjectStyle style,
  required double baseWidth,
  required double opacity,
  required double Function(int index, double t, double angleRad) widthAt,
  required double jitter,
  required double phase,
  required bool roundedEnds,
}) {
  if (geo.center.length < 2) return null;
  final points = jitter > 0
      ? _offsetCenter(
          geo.center,
          geo.cum,
          geo.total,
          amount: baseWidth * jitter,
          phase: phase,
        )
      : geo.center;
  final left = <Point>[];
  final right = <Point>[];
  final widths = <double>[];
  for (var i = 0; i < points.length; i++) {
    final angle = _strokeAngle(geo.center, i);
    final t = geo.cum[i] / geo.total;
    final width = math.max(0.06, widthAt(i, t, angle));
    widths.add(width);
    final nx = -math.sin(angle);
    final ny = math.cos(angle);
    final half = width / 2;
    left.add(Point(points[i].x + nx * half, points[i].y + ny * half));
    right.add(Point(points[i].x - nx * half, points[i].y - ny * half));
  }
  final outline = <Point>[...left, ...right.reversed];
  final simplified = simplifyRDP(outline, math.max(0.12, baseWidth * 0.02));
  if (simplified.length < 3) return null;
  final nodes = simplified
      .map((p) => AnchorNode(id: uid('n'), x: p.x, y: p.y))
      .toList();
  final subpaths = <SubPath>[];
  if (roundedEnds) {
    final startWidth = widths.first;
    final endWidth = widths.last;
    if (startWidth > 0.2) {
      subpaths.add(
        SubPath(
          nodes: _circleNodes(points.first, startWidth / 2),
          closed: true,
        ),
      );
    }
    if (endWidth > 0.2) {
      subpaths.add(
        SubPath(nodes: _circleNodes(points.last, endWidth / 2), closed: true),
      );
    }
  }
  return PathObject(
    id: uid('brush'),
    name: name,
    layerId: layerId,
    visible: true,
    locked: false,
    nodes: nodes,
    closed: true,
    subpaths: subpaths,
    style: _brushFillOnlyStyle(style, opacity: opacity),
  );
}

List<VectorObject> _buildProFibers({
  required _StrokeDynamics geo,
  required ProBrushPreset preset,
  required String layerId,
  required ObjectStyle style,
  required double baseWidth,
  required double overallOpacity,
  required int maxObjects,
}) {
  if (preset.fiberCount <= 0) return const [];
  final objects = <VectorObject>[];
  final rng = _ProRandom(preset.seed * 7919 + 104729);
  final sampleCount =
      (geo.total / math.max(1.8, baseWidth * 0.46)).round().clamp(7, 72);
  for (var fiber = 0; fiber < preset.fiberCount; fiber++) {
    if (objects.length >= maxObjects) break;
    final phase = rng.next() * math.pi * 2;
    final freq = 1.25 + fiber * 0.19 + rng.next() * 0.8;
    final amplitude =
        baseWidth * preset.jitter * (0.3 + 0.7 * rng.next()) + 0.05;
    final fiberWidth = math.max(
      0.45,
      baseWidth * preset.fiberWidth * (0.65 + rng.next() * 0.7),
    );
    final threshold = (1 - preset.grain.clamp(0.0, 0.95)) * 0.72;
    var run = <Point>[];
    void flushRun() {
      if (run.length >= 2) {
        final smoothed = run.length > 2
            ? fitFreehandStroke(run, 1.5, false)
            : <AnchorNode>[
                for (final p in run) AnchorNode(id: uid('n'), x: p.x, y: p.y),
              ];
        if (smoothed.length >= 2) {
          objects.add(
            PathObject(
              id: uid('brush'),
              name: '${preset.name} Grain',
              layerId: layerId,
              visible: true,
              locked: false,
              nodes: smoothed,
              closed: false,
              style: _brushStrokeOnlyStyle(
                style,
                width: fiberWidth,
                opacity: overallOpacity * preset.fiberOpacity,
              ),
            ),
          );
        }
      }
      run = <Point>[];
    }

    for (var s = 0; s < sampleCount; s++) {
      final t = 0.015 + (s / math.max(1, sampleCount - 1)) * 0.97;
      // Locate the interpolated center sample.
      final target = t * geo.total;
      var idx = 0;
      while (idx < geo.cum.length - 2 && geo.cum[idx + 1] < target) {
        idx++;
      }
      final span = geo.cum[idx + 1] - geo.cum[idx];
      final u = span <= 0.00001
          ? 0.0
          : ((target - geo.cum[idx]) / span).clamp(0.0, 1.0);
      final p0 = geo.center[idx];
      final p1 = geo.center[math.min(idx + 1, geo.center.length - 1)];
      final point = Point(p0.x + (p1.x - p0.x) * u, p0.y + (p1.y - p0.y) * u);
      final angle = _strokeAngle(geo.center, idx);
      final nx = -math.sin(angle);
      final ny = math.cos(angle);
      final wave = math.sin(t * 2 * math.pi * freq + phase) * 0.72 +
          math.sin(t * 2 * math.pi * freq * 2.3 + phase * 1.7) * 0.28;
      final offset = amplitude * wave;
      final sample = Point(point.x + nx * offset, point.y + ny * offset);
      final pressure = geo.pressure[idx];
      final keep = rng.next() > threshold * (1.25 - pressure * 0.35);
      if (keep) {
        run.add(sample);
      } else {
        flushRun();
      }
      if (objects.length >= maxObjects) break;
    }
    flushRun();
  }
  return objects;
}

PathObject? _buildProSpeckles({
  required _StrokeDynamics geo,
  required ProBrushPreset preset,
  required String layerId,
  required ObjectStyle style,
  required double baseWidth,
  required double overallOpacity,
  required double pressureScaleOpacity,
}) {
  if (preset.speckleAmount <= 0 && preset.coreOpacity > 0.001) return null;
  final rng = _ProRandom(preset.seed * 31337 + 7);
  final scatter = preset.coreOpacity <= 0.001;
  final count = scatter
      ? (geo.total / math.max(1.6, baseWidth * preset.scatterSpacing))
          .round()
          .clamp(5, 88)
      : (geo.total /
              math.max(2.0, baseWidth * 0.62) *
              preset.speckleAmount)
          .round()
          .clamp(0, 52);
  if (count <= 0) return null;

  final centers = <({Point center, double radius})>[];
  for (var i = 0; i < count; i++) {
    final t = scatter
        ? 0.025 + (i + rng.next()) / count * 0.95
        : 0.01 + rng.next() * 0.98;
    final target = t.clamp(0.0, 1.0) * geo.total;
    var idx = 0;
    while (idx < geo.cum.length - 2 && geo.cum[idx + 1] < target) {
      idx++;
    }
    final span = geo.cum[idx + 1] - geo.cum[idx];
    final u = span <= 0.00001
        ? 0.0
        : ((target - geo.cum[idx]) / span).clamp(0.0, 1.0);
    final p0 = geo.center[idx];
    final p1 = geo.center[math.min(idx + 1, geo.center.length - 1)];
    final basePoint = Point(p0.x + (p1.x - p0.x) * u, p0.y + (p1.y - p0.y) * u);
    final angle = _strokeAngle(geo.center, idx);
    final nx = -math.sin(angle);
    final ny = math.cos(angle);
    final pressure = geo.pressure[idx].clamp(0.0, 1.0);
    final speed = geo.speed[idx].clamp(0.0, 1.0);
    final r1 = rng.next();
    final r2 = rng.next();
    final double radius;
    final double offset;
    if (scatter) {
      radius = math.max(
            0.35,
            baseWidth *
                preset.scatterSize *
                (0.22 + math.pow(r1, 1.8) * 1.2) *
                (0.58 + 0.42 * pressure) *
                (1 - 0.12 * speed),
          ) +
          0.2;
      offset = baseWidth *
          preset.scatterSpread *
          (r2 * 2 - 1) *
          (0.45 + 0.55 * rng.next());
    } else {
      radius = math.max(
        0.32,
        baseWidth *
            preset.speckleSize *
            (0.45 + r1 * 1.15) *
            (0.65 + 0.35 * pressure) *
            (1 - 0.1 * speed),
      );
      offset = baseWidth *
          preset.scatterSpread *
          (r2 < 0.5 ? -1 : 1) *
          (0.1 + rng.next() * 0.75);
    }
    final c = Point(basePoint.x + nx * offset, basePoint.y + ny * offset);
    centers.add((center: c, radius: radius));
  }
  if (centers.isEmpty) return null;

  final firstNodes = _circleNodes(centers.first.center, centers.first.radius);
  final subpaths = <SubPath>[
    for (final item in centers.skip(1))
      SubPath(nodes: _circleNodes(item.center, item.radius), closed: true),
  ];
  final opacity = (overallOpacity *
          (preset.speckleOpacity > 0 ? preset.speckleOpacity : 1.0) *
          pressureScaleOpacity)
      .clamp(0.0, 1.0);
  if (opacity <= 0.01) return null;
  return PathObject(
    id: uid('brush'),
    name: '${preset.name} Speckles',
    layerId: layerId,
    visible: true,
    locked: false,
    nodes: firstNodes,
    closed: true,
    subpaths: subpaths,
    style: _brushFillOnlyStyle(style, opacity: opacity),
  );
}

/// Builds artist-grade Pro vector brush strokes. The returned objects are
/// regular editable vector objects; no raster stamps are added to the document.
List<VectorObject> buildProBrushStroke({
  required List<Point> points,
  required ProBrushPreset brush,
  required double smoothing,
  required ObjectStyle style,
  required String layerId,
  List<double> pressures = const [],
  List<double> speeds = const [],
}) {
  if (points.length < 2) return const [];
  final nodes = fitFreehandStroke(points, smoothing, false);
  if (nodes.length < 2) return const [];
  final geo = _buildStrokeDynamics(
    points: points,
    nodes: nodes,
    pressures: pressures,
    speeds: speeds,
  );
  if (geo.center.length < 2 || geo.total < 0.02) return const [];

  final baseWidth = math.max(1.0, style.strokeWidth) * brush.widthScale;
  final baseOpacity = style.strokeOpacity.clamp(0.0, 1.0);
  final averagePressure = _average(geo.pressure, 0.65);
  final averageSpeed = _average(geo.speed, 0.25);
  final pressureOpacity = 1 -
      brush.pressureOpacity +
      brush.pressureOpacity * (0.4 + 0.6 * averagePressure);
  final speedOpacity = 1 - brush.speedWidth * 0.18 * averageSpeed;
  final overallOpacity =
      (baseOpacity * brush.opacityScale * pressureOpacity * speedOpacity)
          .clamp(0.0, 1.0);
  if (overallOpacity <= 0.01) return const [];

  final objects = <VectorObject>[];
  double widthForIndex(
    int index,
    double t,
    double angle, {
    double scale = 1,
    double? minWidth,
  }) {
    final factor = _proWidthFactor(
      brush,
      t,
      angle,
      geo.pressure[index],
      geo.speed[index],
      minWidthOverride: minWidth,
    );
    return baseWidth * scale * factor;
  }

  if (brush.coreOpacity > 0.001) {
    final core = _buildDynamicsRibbon(
      geo: geo,
      preset: brush,
      layerId: layerId,
      name: '${brush.name} Stroke',
      style: style,
      baseWidth: baseWidth,
      opacity: overallOpacity * brush.coreOpacity,
      widthAt: (i, t, angle) => widthForIndex(i, t, angle),
      jitter: brush.jitter * 0.2,
      phase: brush.seed * 0.7,
      roundedEnds: brush.roundedEnds,
    );
    if (core != null) objects.add(core);
  }

  for (var p = 0; p < brush.passes.length; p++) {
    final pass = brush.passes[p];
    final ribbon = _buildDynamicsRibbon(
      geo: geo,
      preset: brush,
      layerId: layerId,
      name: '${brush.name} Wash ${p + 1}',
      style: style,
      baseWidth: baseWidth,
      opacity: overallOpacity * pass.opacity,
      widthAt: (i, t, angle) => widthForIndex(
        i,
        t,
        angle,
        scale: pass.widthScale,
        minWidth: pass.minWidth,
      ),
      jitter: pass.jitter,
      phase: brush.seed * 0.41 + p * 1.87,
      roundedEnds: brush.roundedEnds && pass.jitter == 0,
    );
    if (ribbon != null) objects.add(ribbon);
  }

  objects.addAll(
    _buildProFibers(
      geo: geo,
      preset: brush,
      layerId: layerId,
      style: style,
      baseWidth: baseWidth,
      overallOpacity: overallOpacity,
      maxObjects: 64,
    ),
  );

  final speckles = _buildProSpeckles(
    geo: geo,
    preset: brush,
    layerId: layerId,
    style: style,
    baseWidth: baseWidth,
    overallOpacity: overallOpacity,
    pressureScaleOpacity: 1.0,
  );
  if (speckles != null) objects.add(speckles);
  return objects;
}
