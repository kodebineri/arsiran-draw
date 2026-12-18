import 'dart:math' as math;

import '../models/vector.dart';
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
