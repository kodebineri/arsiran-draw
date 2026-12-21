import 'dart:math' as math;

import '../models/vector.dart';
import 'connector.dart';
import 'ids.dart';
import 'perspective.dart';
import 'text_layout.dart';

double dist(Point a, Point b) => a.distanceTo(b);

double lerp(double a, double b, double t) => a + (b - a) * t;

Point lerpPoint(Point a, Point b, double t) =>
    Point(lerp(a.x, b.x, t), lerp(a.y, b.y, t));

Point rotatePoint(Point p, Point center, double angleDeg) {
  if (angleDeg == 0) return Point(p.x, p.y);
  final rad = angleDeg * math.pi / 180;
  final cosValue = math.cos(rad);
  final sinValue = math.sin(rad);
  final dx = p.x - center.x;
  final dy = p.y - center.y;
  return Point(
    center.x + dx * cosValue - dy * sinValue,
    center.y + dx * sinValue + dy * cosValue,
  );
}

Point applyObjectTransform(
  Point p,
  Point center, {
  double rotation = 0,
  double shear = 0,
  bool flipX = false,
  bool flipY = false,
}) {
  var lx = p.x - center.x;
  var ly = p.y - center.y;
  if (flipX) lx = -lx;
  if (flipY) ly = -ly;
  if (shear != 0) {
    lx = lx + math.tan(shear * math.pi / 180) * ly;
  }
  if (rotation != 0) {
    final rad = rotation * math.pi / 180;
    final cosValue = math.cos(rad);
    final sinValue = math.sin(rad);
    final rx = lx * cosValue - ly * sinValue;
    final ry = lx * sinValue + ly * cosValue;
    return Point(center.x + rx, center.y + ry);
  }
  return Point(center.x + lx, center.y + ly);
}

Point inverseObjectTransform(
  Point p,
  Point center, {
  double rotation = 0,
  double shear = 0,
  bool flipX = false,
  bool flipY = false,
}) {
  var lx = p.x - center.x;
  var ly = p.y - center.y;
  if (rotation != 0) {
    final rad = -rotation * math.pi / 180;
    final cosValue = math.cos(rad);
    final sinValue = math.sin(rad);
    final rx = lx * cosValue - ly * sinValue;
    final ry = lx * sinValue + ly * cosValue;
    lx = rx;
    ly = ry;
  }
  if (shear != 0) {
    lx = lx - math.tan(shear * math.pi / 180) * ly;
  }
  if (flipX) lx = -lx;
  if (flipY) ly = -ly;
  return Point(center.x + lx, center.y + ly);
}

Point applyShearDelta(Point p, Point anchor, double shearFactor) => Point(
      anchor.x + (p.x - anchor.x) + shearFactor * (p.y - anchor.y),
      p.y,
    );

Point rotateVector(Point v, double angleDeg) {
  if (angleDeg == 0) return Point(v.x, v.y);
  final rad = angleDeg * math.pi / 180;
  final cosValue = math.cos(rad);
  final sinValue = math.sin(rad);
  return Point(
    v.x * cosValue - v.y * sinValue,
    v.x * sinValue + v.y * cosValue,
  );
}

String nodesToSvgPath(List<AnchorNode> nodes, bool closed) {
  if (nodes.isEmpty) return '';
  if (nodes.length == 1) {
    return 'M ${nodes[0].x.toStringAsFixed(2)} ${nodes[0].y.toStringAsFixed(2)}';
  }
  final parts = <String>[
    'M ${nodes[0].x.toStringAsFixed(2)} ${nodes[0].y.toStringAsFixed(2)}'
  ];
  final segmentCount = closed ? nodes.length : nodes.length - 1;
  for (var i = 0; i < segmentCount; i++) {
    final curr = nodes[i];
    final next = nodes[(i + 1) % nodes.length];
    if (curr.outHandle == null && next.inHandle == null) {
      parts.add('L ${next.x.toStringAsFixed(2)} ${next.y.toStringAsFixed(2)}');
    } else {
      final cp1x = curr.x + (curr.outHandle?.x ?? 0);
      final cp1y = curr.y + (curr.outHandle?.y ?? 0);
      final cp2x = next.x + (next.inHandle?.x ?? 0);
      final cp2y = next.y + (next.inHandle?.y ?? 0);
      parts.add(
        'C ${cp1x.toStringAsFixed(2)} ${cp1y.toStringAsFixed(2)}, '
        '${cp2x.toStringAsFixed(2)} ${cp2y.toStringAsFixed(2)}, '
        '${next.x.toStringAsFixed(2)} ${next.y.toStringAsFixed(2)}',
      );
    }
  }
  if (closed) parts.add('Z');
  return parts.join(' ');
}

String pathObjectToSvgPath(PathObject obj) {
  final main = nodesToSvgPath(obj.nodes, obj.closed);
  final extras = obj.subpaths
      .map((sp) => nodesToSvgPath(sp.nodes, sp.closed))
      .where((s) => s.isNotEmpty)
      .toList();
  return [main, ...extras].where((s) => s.isNotEmpty).join(' ');
}

Point evaluateCubic(Point p0, Point p1, Point p2, Point p3, double t) {
  final mt = 1 - t;
  final mt2 = mt * mt;
  final t2 = t * t;
  return Point(
    mt2 * mt * p0.x + 3 * mt2 * t * p1.x + 3 * mt * t2 * p2.x + t2 * t * p3.x,
    mt2 * mt * p0.y + 3 * mt2 * t * p1.y + 3 * mt * t2 * p2.y + t2 * t * p3.y,
  );
}

List<Point> getSegmentControlPoints(AnchorNode a, AnchorNode b) {
  final p0 = Point(a.x, a.y);
  final p1 = a.outHandle == null
      ? p0
      : Point(a.x + a.outHandle!.x, a.y + a.outHandle!.y);
  final p3 = Point(b.x, b.y);
  final p2 = b.inHandle == null
      ? p3
      : Point(b.x + b.inHandle!.x, b.y + b.inHandle!.y);
  return [p0, p1, p2, p3];
}

({List<Point> left, List<Point> right}) splitCubicAt(
  Point p0,
  Point p1,
  Point p2,
  Point p3,
  double t,
) {
  final q0 = lerpPoint(p0, p1, t);
  final q1 = lerpPoint(p1, p2, t);
  final q2 = lerpPoint(p2, p3, t);
  final r0 = lerpPoint(q0, q1, t);
  final r1 = lerpPoint(q1, q2, t);
  final s = lerpPoint(r0, r1, t);
  return (
    left: [p0, q0, r0, s],
    right: [s, r1, q2, p3],
  );
}

class ClosestPoint {
  const ClosestPoint({
    required this.segIndex,
    required this.t,
    required this.point,
    required this.distance,
  });

  final int segIndex;
  final double t;
  final Point point;
  final double distance;
}

ClosestPoint? closestPointOnPath(
  List<AnchorNode> nodes,
  bool closed,
  Point target,
) {
  if (nodes.length < 2) return null;
  final segCount = closed ? nodes.length : nodes.length - 1;
  ClosestPoint? best;
  const samples = 28;

  for (var i = 0; i < segCount; i++) {
    final a = nodes[i];
    final b = nodes[(i + 1) % nodes.length];
    final pts = getSegmentControlPoints(a, b);
    for (var s = 0; s <= samples; s++) {
      final t = s / samples;
      final pt = evaluateCubic(pts[0], pts[1], pts[2], pts[3], t);
      final d = dist(pt, target);
      if (best == null || d < best.distance) {
        best = ClosestPoint(segIndex: i, t: t, point: pt, distance: d);
      }
    }
  }

  if (best != null) {
    final a = nodes[best.segIndex];
    final b = nodes[(best.segIndex + 1) % nodes.length];
    final pts = getSegmentControlPoints(a, b);
    var low = math.max(0.0, best.t - 1 / samples);
    var high = math.min(1.0, best.t + 1 / samples);
    for (var iter = 0; iter < 8; iter++) {
      final t1 = lerp(low, high, 0.33);
      final t2 = lerp(low, high, 0.67);
      final d1 = dist(evaluateCubic(pts[0], pts[1], pts[2], pts[3], t1), target);
      final d2 = dist(evaluateCubic(pts[0], pts[1], pts[2], pts[3], t2), target);
      if (d1 < d2) {
        high = t2;
      } else {
        low = t1;
      }
    }
    final finalT = (low + high) / 2;
    final finalPt = evaluateCubic(pts[0], pts[1], pts[2], pts[3], finalT);
    best = ClosestPoint(
      segIndex: best.segIndex,
      t: finalT,
      point: finalPt,
      distance: dist(finalPt, target),
    );
  }
  return best;
}

({List<AnchorNode> nodes, String insertedId}) insertNodeOnPath(
  List<AnchorNode> nodes,
  bool closed,
  int segIndex,
  double t,
) {
  final nextIdx = (segIndex + 1) % nodes.length;
  final a = nodes[segIndex];
  final b = nodes[nextIdx];
  final isStraight = a.outHandle == null && b.inHandle == null;
  final newId = uid('node');

  if (isStraight) {
    final mid = lerpPoint(a.point, b.point, t);
    final newNode = AnchorNode(
      id: newId,
      x: mid.x,
      y: mid.y,
    );
    final nextNodes = [...nodes];
    nextNodes.insert(segIndex + 1, newNode);
    return (nodes: nextNodes, insertedId: newId);
  }

  final p = getSegmentControlPoints(a, b);
  final split = splitCubicAt(p[0], p[1], p[2], p[3], t);
  final s = split.left[3];
  final updatedA = a.copyWith(
    outHandle: Point(split.left[1].x - a.x, split.left[1].y - a.y),
  );
  final updatedB = b.copyWith(
    inHandle: Point(split.right[2].x - b.x, split.right[2].y - b.y),
  );
  final inserted = AnchorNode(
    id: newId,
    x: s.x,
    y: s.y,
    inHandle: Point(split.left[2].x - s.x, split.left[2].y - s.y),
    outHandle: Point(split.right[1].x - s.x, split.right[1].y - s.y),
    mode: NodeHandleMode.smooth,
  );

  final nextNodes = <AnchorNode>[];
  for (var i = 0; i < nodes.length; i++) {
    if (i == segIndex) {
      nextNodes.add(updatedA);
    } else if (i == nextIdx) {
      nextNodes.add(updatedB);
    } else {
      nextNodes.add(nodes[i]);
    }
    if (i == segIndex) nextNodes.add(inserted);
  }
  return (nodes: nextNodes, insertedId: newId);
}

double _perpendicularDistance(Point pt, Point lineStart, Point lineEnd) {
  final dx = lineEnd.x - lineStart.x;
  final dy = lineEnd.y - lineStart.y;
  final lenSq = dx * dx + dy * dy;
  if (lenSq == 0) return dist(pt, lineStart);
  final t = clampDouble(
    ((pt.x - lineStart.x) * dx + (pt.y - lineStart.y) * dy) / lenSq,
    0,
    1,
  );
  return dist(pt, Point(lineStart.x + t * dx, lineStart.y + t * dy));
}

List<Point> simplifyRDP(List<Point> points, double epsilon) {
  if (points.length <= 2) return points;
  var maxDist = 0.0;
  var index = 0;
  final end = points.length - 1;
  for (var i = 1; i < end; i++) {
    final d = _perpendicularDistance(points[i], points[0], points[end]);
    if (d > maxDist) {
      index = i;
      maxDist = d;
    }
  }
  if (maxDist > epsilon) {
    final left = simplifyRDP(points.sublist(0, index + 1), epsilon);
    final right = simplifyRDP(points.sublist(index), epsilon);
    return [...left.sublist(0, left.length - 1), ...right];
  }
  return [points[0], points[end]];
}

List<AnchorNode> fitFreehandStroke(
  List<Point> rawPoints,
  double smoothingTolerance,
  bool closed,
) {
  if (rawPoints.isEmpty) return [];
  if (rawPoints.length == 1) {
    return [
      AnchorNode(id: uid('node'), x: rawPoints[0].x, y: rawPoints[0].y),
    ];
  }
  final working = closed ? rawPoints.sublist(0, rawPoints.length - 1) : rawPoints;
  final simplified = simplifyRDP(working, math.max(1.5, smoothingTolerance));
  if (simplified.length < 2) {
    return simplified
        .map((p) => AnchorNode(id: uid('node'), x: p.x, y: p.y))
        .toList();
  }
  const tension = 0.25;
  final n = simplified.length;
  return List.generate(n, (i) {
    final pt = simplified[i];
    final prev = closed
        ? simplified[(i - 1 + n) % n]
        : (i > 0 ? simplified[i - 1] : null);
    final next = closed
        ? simplified[(i + 1) % n]
        : (i < n - 1 ? simplified[i + 1] : null);

    if (prev == null && next != null) {
      final d = dist(pt, next) * tension;
      final angle = math.atan2(next.y - pt.y, next.x - pt.x);
      return AnchorNode(
        id: uid('node'),
        x: pt.x,
        y: pt.y,
        outHandle: Point(math.cos(angle) * d, math.sin(angle) * d),
      );
    }
    if (prev != null && next == null) {
      final d = dist(prev, pt) * tension;
      final angle = math.atan2(pt.y - prev.y, pt.x - prev.x);
      return AnchorNode(
        id: uid('node'),
        x: pt.x,
        y: pt.y,
        inHandle: Point(-math.cos(angle) * d, -math.sin(angle) * d),
      );
    }
    if (prev != null && next != null) {
      final vx = next.x - prev.x;
      final vy = next.y - prev.y;
      final len = math.sqrt(vx * vx + vy * vy);
      final safeLen = len == 0 ? 1.0 : len;
      final ux = vx / safeLen;
      final uy = vy / safeLen;
      final dIn = dist(prev, pt) * tension;
      final dOut = dist(pt, next) * tension;
      final v1x = pt.x - prev.x;
      final v1y = pt.y - prev.y;
      final v2x = next.x - pt.x;
      final v2y = next.y - pt.y;
      final l1 = math.sqrt(v1x * v1x + v1y * v1y);
      final l2 = math.sqrt(v2x * v2x + v2y * v2y);
      final safeL1 = l1 == 0 ? 1.0 : l1;
      final safeL2 = l2 == 0 ? 1.0 : l2;
      final dot = (v1x * v2x + v1y * v2y) / (safeL1 * safeL2);

      if (dot < 0.2) {
        return AnchorNode(
          id: uid('node'),
          x: pt.x,
          y: pt.y,
          inHandle: Point(
            (-v1x / safeL1) * dIn * 0.6,
            (-v1y / safeL1) * dIn * 0.6,
          ),
          outHandle: Point(
            (v2x / safeL2) * dOut * 0.6,
            (v2y / safeL2) * dOut * 0.6,
          ),
          mode: NodeHandleMode.corner,
        );
      }
      return AnchorNode(
        id: uid('node'),
        x: pt.x,
        y: pt.y,
        inHandle: Point(-ux * dIn, -uy * dIn),
        outHandle: Point(ux * dOut, uy * dOut),
        mode: NodeHandleMode.smooth,
      );
    }
    return AnchorNode(id: uid('node'), x: pt.x, y: pt.y);
  });
}

List<AnchorNode> buildSpiralNodes({
  required Point center,
  required double radius,
  required double innerRatio,
  required double turns,
  required double startAngle,
  bool clockwise = true,
  int stepsPerTurn = 24,
}) {
  final safeTurns = turns.clamp(0.25, 24.0).toDouble();
  final totalSteps = math.max(12, (safeTurns * stepsPerTurn).round());
  final innerR = radius * innerRatio.clamp(0.0, 0.95).toDouble();
  final direction = clockwise ? 1.0 : -1.0;
  final points = <Point>[];
  for (var i = 0; i <= totalSteps; i++) {
    final t = i / totalSteps;
    final r = innerR + (radius - innerR) * t;
    final angle = startAngle + direction * 2 * math.pi * safeTurns * t;
    points.add(Point(
      center.x + math.cos(angle) * r,
      center.y + math.sin(angle) * r,
    ));
  }
  final nodes = <AnchorNode>[];
  for (var i = 0; i < points.length; i++) {
    final cur = points[i];
    if (i == 0) {
      final next = points[i + 1];
      final dx = next.x - cur.x;
      final dy = next.y - cur.y;
      final len = math.sqrt(dx * dx + dy * dy);
      final handle = len / 3;
      nodes.add(AnchorNode(
        id: uid('n'),
        x: cur.x,
        y: cur.y,
        outHandle: len > 1e-6
            ? Point(dx / len * handle, dy / len * handle)
            : null,
        mode: NodeHandleMode.smooth,
      ));
      continue;
    }
    if (i == points.length - 1) {
      final prev = points[i - 1];
      final dx = cur.x - prev.x;
      final dy = cur.y - prev.y;
      final len = math.sqrt(dx * dx + dy * dy);
      final handle = len / 3;
      nodes.add(AnchorNode(
        id: uid('n'),
        x: cur.x,
        y: cur.y,
        inHandle: len > 1e-6
            ? Point(-dx / len * handle, -dy / len * handle)
            : null,
        mode: NodeHandleMode.smooth,
      ));
      continue;
    }
    final prev = points[i - 1];
    final next = points[i + 1];
    final dx = next.x - prev.x;
    final dy = next.y - prev.y;
    final len = math.sqrt(dx * dx + dy * dy);
    final ux = len > 1e-6 ? dx / len : 1.0;
    final uy = len > 1e-6 ? dy / len : 0.0;
    final inLen = dist(prev, cur) / 3;
    final outLen = dist(cur, next) / 3;
    nodes.add(AnchorNode(
      id: uid('n'),
      x: cur.x,
      y: cur.y,
      inHandle: Point(-ux * inLen, -uy * inLen),
      outHandle: Point(ux * outLen, uy * outLen),
      mode: NodeHandleMode.smooth,
    ));
  }
  return nodes;
}

({List<AnchorNode> nodes, List<SubPath> subpaths, int layerCount})
    buildSpiralPathData({
  required Point center,
  required double radius,
  required int layers,
  required double layerDistance,
  required double innerRatio,
  required double turns,
  required double startAngle,
  required bool clockwise,
}) {
  final safeLayers = layers.clamp(1, 8);
  final layerCount = math.min(safeLayers, math.max(1, radius ~/ 3));
  List<AnchorNode>? mainNodes;
  final extraContours = <SubPath>[];
  for (var layer = 0; layer < layerCount; layer++) {
    final layerRadius =
        radius - (layerCount - 1 - layer) * layerDistance;
    if (layerRadius <= 2 && mainNodes != null) continue;
    final nodes = buildSpiralNodes(
      center: center,
      radius: math.max(2.0, layerRadius),
      innerRatio: innerRatio,
      turns: turns,
      startAngle: startAngle,
      clockwise: clockwise,
    );
    if (mainNodes == null) {
      mainNodes = nodes;
    } else {
      extraContours.add(SubPath(nodes: nodes, closed: false));
    }
  }
  return (
    nodes: mainNodes ?? const <AnchorNode>[],
    subpaths: extraContours,
    layerCount: layerCount,
  );
}

List<Point> getPolygonVertices(PolygonObject obj) {
  final pts = <Point>[];
  final totalPoints = obj.isStar ? obj.sides * 2 : obj.sides;
  final baseAngle = -math.pi / 2;
  final rotationRad = obj.rotation * math.pi / 180;
  final cosR = math.cos(rotationRad);
  final sinR = math.sin(rotationRad);
  final shearTan = math.tan(obj.shear * math.pi / 180);
  for (var i = 0; i < totalPoints; i++) {
    final r = obj.isStar && i.isOdd ? obj.innerRadius : obj.radius;
    final angle = baseAngle + i * math.pi * 2 / totalPoints;
    var lx = math.cos(angle) * r;
    var ly = math.sin(angle) * r;
    if (obj.flipX) lx = -lx;
    if (obj.flipY) ly = -ly;
    if (shearTan != 0) lx = lx + shearTan * ly;
    final rx = lx * cosR - ly * sinR;
    final ry = lx * sinR + ly * cosR;
    pts.add(Point(obj.cx + rx, obj.cy + ry));
  }
  return pts;
}

String polygonToSvgPath(PolygonObject obj) {
  final pts = getPolygonVertices(obj);
  if (pts.isEmpty) return '';
  final body = pts
      .asMap()
      .entries
      .map((e) =>
          '${e.key == 0 ? 'M' : 'L'} ${e.value.x.toStringAsFixed(2)} ${e.value.y.toStringAsFixed(2)}')
      .join(' ');
  return '$body Z';
}

const kappa = 0.5522847498307936;

PathObject shapeToPathObject(VectorObject obj) {
  if (obj is PathObject) return obj;

  PathObject makePath(
    List<AnchorNode> nodes, {
    required bool closed,
    required String name,
  }) =>
      PathObject(
        id: obj.id,
        name: name,
        layerId: obj.layerId,
        visible: obj.visible,
        locked: obj.locked,
        clipParentId: obj.clipParentId,
        groupParentId: obj.groupParentId,
        style: obj.style,
        nodes: nodes,
        closed: closed,
      );

  List<AnchorNode> rotateNodesAround(
    List<AnchorNode> raw,
    Point center,
    double rotation,
  ) =>
      raw.map((n) {
        final p = rotatePoint(n.point, center, rotation);
        return AnchorNode(
          id: n.id,
          x: p.x,
          y: p.y,
          inHandle: n.inHandle == null ? null : rotateVector(n.inHandle!, rotation),
          outHandle:
              n.outHandle == null ? null : rotateVector(n.outHandle!, rotation),
          mode: n.mode,
        );
      }).toList();

  if (obj is RectObject) {
    final cx = obj.x + obj.width / 2;
    final cy = obj.y + obj.height / 2;
    final r = math.min(obj.rx, math.min(obj.width.abs() / 2, obj.height.abs() / 2));
    final x0 = obj.x;
    final y0 = obj.y;
    final x1 = obj.x + obj.width;
    final y1 = obj.y + obj.height;
    List<AnchorNode> raw;
    if (r <= 0.5) {
      raw = [
        AnchorNode(id: uid('n'), x: x0, y: y0),
        AnchorNode(id: uid('n'), x: x1, y: y0),
        AnchorNode(id: uid('n'), x: x1, y: y1),
        AnchorNode(id: uid('n'), x: x0, y: y1),
      ];
    } else {
      final k = r * kappa;
      raw = [
        AnchorNode(id: uid('n'), x: x0 + r, y: y0, inHandle: Point(-k, 0)),
        AnchorNode(id: uid('n'), x: x1 - r, y: y0, outHandle: Point(k, 0)),
        AnchorNode(id: uid('n'), x: x1, y: y0 + r, inHandle: Point(0, -k)),
        AnchorNode(id: uid('n'), x: x1, y: y1 - r, outHandle: Point(0, k)),
        AnchorNode(id: uid('n'), x: x1 - r, y: y1, inHandle: Point(k, 0)),
        AnchorNode(id: uid('n'), x: x0 + r, y: y1, outHandle: Point(-k, 0)),
        AnchorNode(id: uid('n'), x: x0, y: y1 - r, inHandle: Point(0, k)),
        AnchorNode(id: uid('n'), x: x0, y: y0 + r, outHandle: Point(0, -k)),
      ];
    }
    return makePath(
      rotateNodesAround(raw, Point(cx, cy), obj.rotation),
      closed: true,
      name: '${obj.name} (Curve)',
    );
  }

  if (obj is EllipseObject) {
    final kx = obj.rx * kappa;
    final ky = obj.ry * kappa;
    final raw = [
      AnchorNode(
        id: uid('n'),
        x: obj.cx,
        y: obj.cy - obj.ry,
        inHandle: Point(-kx, 0),
        outHandle: Point(kx, 0),
        mode: NodeHandleMode.symmetric,
      ),
      AnchorNode(
        id: uid('n'),
        x: obj.cx + obj.rx,
        y: obj.cy,
        inHandle: Point(0, -ky),
        outHandle: Point(0, ky),
        mode: NodeHandleMode.symmetric,
      ),
      AnchorNode(
        id: uid('n'),
        x: obj.cx,
        y: obj.cy + obj.ry,
        inHandle: Point(kx, 0),
        outHandle: Point(-kx, 0),
        mode: NodeHandleMode.symmetric,
      ),
      AnchorNode(
        id: uid('n'),
        x: obj.cx - obj.rx,
        y: obj.cy,
        inHandle: Point(0, ky),
        outHandle: Point(0, -ky),
        mode: NodeHandleMode.symmetric,
      ),
    ];
    return makePath(
      rotateNodesAround(raw, Point(obj.cx, obj.cy), obj.rotation),
      closed: true,
      name: '${obj.name} (Curve)',
    );
  }

  if (obj is PolygonObject) {
    final pts = getPolygonVertices(obj);
    return makePath(
      pts.map((p) => AnchorNode(id: uid('n'), x: p.x, y: p.y)).toList(),
      closed: true,
      name: '${obj.name} (Curve)',
    );
  }

  if (obj is ConnectorObject) {
    final points = sampleConnectorPath(obj);
    return makePath(
      points
          .map((p) => AnchorNode(id: uid('n'), x: p.x, y: p.y))
          .toList(),
      closed: false,
      name: '${obj.name} (Curve)',
    );
  }

  if (obj is ButtonObject) {
    final cx = obj.x + obj.width / 2;
    final cy = obj.y + obj.height / 2;
    final r = math.min(
      obj.cornerRadius.abs(),
      math.min(obj.width.abs() / 2, obj.height.abs() / 2),
    );
    final x0 = obj.x;
    final y0 = obj.y;
    final x1 = obj.x + obj.width;
    final y1 = obj.y + obj.height;
    List<AnchorNode> raw;
    if (r <= 0.5) {
      raw = [
        AnchorNode(id: uid('n'), x: x0, y: y0),
        AnchorNode(id: uid('n'), x: x1, y: y0),
        AnchorNode(id: uid('n'), x: x1, y: y1),
        AnchorNode(id: uid('n'), x: x0, y: y1),
      ];
    } else {
      final k = r * kappa;
      raw = [
        AnchorNode(id: uid('n'), x: x0 + r, y: y0, inHandle: Point(-k, 0)),
        AnchorNode(id: uid('n'), x: x1 - r, y: y0, outHandle: Point(k, 0)),
        AnchorNode(id: uid('n'), x: x1, y: y0 + r, inHandle: Point(0, -k)),
        AnchorNode(id: uid('n'), x: x1, y: y1 - r, outHandle: Point(0, k)),
        AnchorNode(id: uid('n'), x: x1 - r, y: y1, inHandle: Point(k, 0)),
        AnchorNode(id: uid('n'), x: x0 + r, y: y1, outHandle: Point(-k, 0)),
        AnchorNode(id: uid('n'), x: x0, y: y1 - r, inHandle: Point(0, k)),
        AnchorNode(id: uid('n'), x: x0, y: y0 + r, outHandle: Point(0, -k)),
      ];
    }
    return makePath(
      rotateNodesAround(raw, Point(cx, cy), obj.rotation),
      closed: true,
      name: '${obj.name} (Curve)',
    );
  }

  if (obj is TextObject) {
    final layout = layoutTextObject(obj);
    final bx = obj.x;
    final by = obj.y;
    final nodes = [
      AnchorNode(id: uid('n'), x: bx, y: by),
      AnchorNode(id: uid('n'), x: bx + layout.boxWidth, y: by),
      AnchorNode(id: uid('n'), x: bx + layout.boxWidth, y: by + layout.boxHeight),
      AnchorNode(id: uid('n'), x: bx, y: by + layout.boxHeight),
    ];
    return makePath(nodes, closed: true, name: '${obj.name} (Box)');
  }

  if (obj is ImageObject) {
    final bx = obj.x;
    final by = obj.y;
    final nodes = [
      AnchorNode(id: uid('n'), x: bx, y: by),
      AnchorNode(id: uid('n'), x: bx + obj.width, y: by),
      AnchorNode(id: uid('n'), x: bx + obj.width, y: by + obj.height),
      AnchorNode(id: uid('n'), x: bx, y: by + obj.height),
    ];
    return makePath(nodes, closed: true, name: '${obj.name} (Box)');
  }

  if (obj is GroupObject) {
    return makePath([], closed: true, name: obj.name);
  }

  final line = obj as LineObject;
  return makePath(
    [
      AnchorNode(id: uid('n'), x: line.x1, y: line.y1),
      AnchorNode(id: uid('n'), x: line.x2, y: line.y2),
    ],
    closed: false,
    name: '${line.name} (Curve)',
  );
}

BoundingBox getObjectBounds(
  VectorObject obj, {
  bool ignorePerspective = false,
}) {
  BoundingBox boxFromCorners(List<Point> corners) {
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = -double.infinity;
    var maxY = -double.infinity;
    for (final c in corners) {
      if (c.x < minX) minX = c.x;
      if (c.y < minY) minY = c.y;
      if (c.x > maxX) maxX = c.x;
      if (c.y > maxY) maxY = c.y;
    }
    return BoundingBox(minX, minY, math.max(1, maxX - minX), math.max(1, maxY - minY));
  }

  final perspective = obj.style.perspectiveCorners;
  if (!ignorePerspective &&
      perspective != null &&
      perspective.length == 4) {
    return boxFromCorners(perspective);
  }

  if (obj is GroupObject) return const BoundingBox(0, 0, 1, 1);

  if (obj is RectObject) {
    final cx = obj.x + obj.width / 2;
    final cy = obj.y + obj.height / 2;
    if (obj.rotation == 0 && obj.shear == 0) {
      return BoundingBox(obj.x, obj.y, obj.width, obj.height);
    }
    final center = Point(cx, cy);
    return boxFromCorners([
      Point(obj.x, obj.y),
      Point(obj.x + obj.width, obj.y),
      Point(obj.x + obj.width, obj.y + obj.height),
      Point(obj.x, obj.y + obj.height),
    ]
        .map((c) => applyObjectTransform(
              c,
              center,
              rotation: obj.rotation,
              shear: obj.shear,
              flipX: obj.flipX,
              flipY: obj.flipY,
            ))
        .toList());
  }

  if (obj is ImageObject) {
    final cx = obj.x + obj.width / 2;
    final cy = obj.y + obj.height / 2;
    if (obj.rotation == 0 && obj.shear == 0) {
      return BoundingBox(obj.x, obj.y, obj.width, obj.height);
    }
    final center = Point(cx, cy);
    return boxFromCorners([
      Point(obj.x, obj.y),
      Point(obj.x + obj.width, obj.y),
      Point(obj.x + obj.width, obj.y + obj.height),
      Point(obj.x, obj.y + obj.height),
    ]
        .map((c) => applyObjectTransform(
              c,
              center,
              rotation: obj.rotation,
              shear: obj.shear,
              flipX: obj.flipX,
              flipY: obj.flipY,
            ))
        .toList());
  }

  if (obj is ButtonObject) {
    final cx = obj.x + obj.width / 2;
    final cy = obj.y + obj.height / 2;
    if (obj.rotation == 0 && obj.shear == 0) {
      return BoundingBox(obj.x, obj.y, obj.width, obj.height);
    }
    final center = Point(cx, cy);
    return boxFromCorners([
      Point(obj.x, obj.y),
      Point(obj.x + obj.width, obj.y),
      Point(obj.x + obj.width, obj.y + obj.height),
      Point(obj.x, obj.y + obj.height),
    ]
        .map((c) => applyObjectTransform(
              c,
              center,
              rotation: obj.rotation,
              shear: obj.shear,
              flipX: obj.flipX,
              flipY: obj.flipY,
            ))
        .toList());
  }

  if (obj is TextObject) {
    final layout = layoutTextObject(obj);
    final cx = obj.x + layout.boxWidth / 2;
    final cy = obj.y + layout.boxHeight / 2;
    if (obj.rotation == 0 && obj.shear == 0) {
      return BoundingBox(obj.x, obj.y, layout.boxWidth, layout.boxHeight);
    }
    final center = Point(cx, cy);
    return boxFromCorners([
      Point(obj.x, obj.y),
      Point(obj.x + layout.boxWidth, obj.y),
      Point(obj.x + layout.boxWidth, obj.y + layout.boxHeight),
      Point(obj.x, obj.y + layout.boxHeight),
    ]
        .map((c) => applyObjectTransform(
              c,
              center,
              rotation: obj.rotation,
              shear: obj.shear,
              flipX: obj.flipX,
              flipY: obj.flipY,
            ))
        .toList());
  }

  if (obj is EllipseObject) {
    if (obj.rotation == 0 && obj.shear == 0) {
      return BoundingBox(
          obj.cx - obj.rx, obj.cy - obj.ry, obj.rx * 2, obj.ry * 2);
    }
    final center = Point(obj.cx, obj.cy);
    final pts = <Point>[];
    for (var i = 0; i < 32; i++) {
      final angle = i * math.pi * 2 / 32;
      pts.add(applyObjectTransform(
        Point(obj.cx + math.cos(angle) * obj.rx,
            obj.cy + math.sin(angle) * obj.ry),
        center,
        rotation: obj.rotation,
        shear: obj.shear,
        flipX: obj.flipX,
        flipY: obj.flipY,
      ));
    }
    return boxFromCorners(pts);
  }

  if (obj is PolygonObject) {
    final pts = getPolygonVertices(obj);
    return boxFromCorners(pts);
  }

  if (obj is LineObject) {
    final minX = math.min(obj.x1, obj.x2);
    final maxX = math.max(obj.x1, obj.x2);
    final minY = math.min(obj.y1, obj.y2);
    final maxY = math.max(obj.y1, obj.y2);
    return BoundingBox(minX, minY, math.max(1, maxX - minX), math.max(1, maxY - minY));
  }

  if (obj is ConnectorObject) {
    final minX = math.min(obj.x1, obj.x2);
    final maxX = math.max(obj.x1, obj.x2);
    final minY = math.min(obj.y1, obj.y2);
    final maxY = math.max(obj.y1, obj.y2);
    return BoundingBox(minX, minY, math.max(1, maxX - minX), math.max(1, maxY - minY));
  }

  final path = obj as PathObject;
  final contours = [
    (nodes: path.nodes, closed: path.closed),
    ...path.subpaths.map((s) => (nodes: s.nodes, closed: s.closed)),
  ];
  final allNodes = contours.expand((c) => c.nodes).toList();
  if (allNodes.isEmpty) return const BoundingBox(0, 0, 0, 0);
  if (allNodes.length == 1) {
    return BoundingBox(allNodes[0].x, allNodes[0].y, 1, 1);
  }
  var minX = double.infinity;
  var minY = double.infinity;
  var maxX = -double.infinity;
  var maxY = -double.infinity;

  for (final contour in contours) {
    final nodes = contour.nodes;
    if (nodes.isEmpty) continue;
    if (nodes.length == 1) {
      if (nodes[0].x < minX) minX = nodes[0].x;
      if (nodes[0].y < minY) minY = nodes[0].y;
      if (nodes[0].x > maxX) maxX = nodes[0].x;
      if (nodes[0].y > maxY) maxY = nodes[0].y;
      continue;
    }
    final segCount = contour.closed ? nodes.length : nodes.length - 1;
    for (var i = 0; i < segCount; i++) {
      final pts = getSegmentControlPoints(nodes[i], nodes[(i + 1) % nodes.length]);
      for (var s = 0; s <= 16; s++) {
        final pt = evaluateCubic(pts[0], pts[1], pts[2], pts[3], s / 16);
        if (pt.x < minX) minX = pt.x;
        if (pt.y < minY) minY = pt.y;
        if (pt.x > maxX) maxX = pt.x;
        if (pt.y > maxY) maxY = pt.y;
      }
    }
  }
  return BoundingBox(
    minX,
    minY,
    math.max(1, maxX - minX),
    math.max(1, maxY - minY),
  );
}

/// Returns the four current perspective corner points in top-left, top-right,
/// bottom-right, bottom-left order. Objects without a distortion use the
/// corners of their unwarped bounding box.
List<Point> perspectiveQuadFor(VectorObject obj) {
  final corners = obj.style.perspectiveCorners;
  if (corners != null && corners.length == 4) return corners;
  final b = getObjectBounds(obj, ignorePerspective: true);
  return rectCorners(b);
}

/// Builds the projective transform from the object's unwarped effective
/// bounds to its stored perspective corners. Returns null when no distortion
/// is applied.
PerspectiveTransform? perspectiveTransformFor(VectorObject obj) {
  final corners = obj.style.perspectiveCorners;
  if (corners == null || corners.length != 4) return null;
  final base = obj.copyBase(style: obj.style.copyWith(clearPerspective: true));
  final b = getObjectBounds(base);
  return PerspectiveTransform.fromQuadToQuad(rectCorners(b), corners);
}

VectorObject translateObject(VectorObject obj, double dx, double dy) {
  final perspective = obj.style.perspectiveCorners;
  if (perspective != null && perspective.length == 4) {
    final base = obj.copyBase(
      style: obj.style.copyWith(clearPerspective: true),
    );
    final movedBase = translateObject(base, dx, dy);
    return movedBase.copyBase(
      style: movedBase.style.copyWith(
        perspectiveCorners: perspective
            .map((p) => Point(p.x + dx, p.y + dy))
            .toList(),
      ),
    );
  }
  if (obj is RectObject) return obj.copyWith(x: obj.x + dx, y: obj.y + dy);
  if (obj is ButtonObject) return obj.copyWith(x: obj.x + dx, y: obj.y + dy);
  if (obj is TextObject) return obj.copyWith(x: obj.x + dx, y: obj.y + dy);
  if (obj is ImageObject) return obj.copyWith(x: obj.x + dx, y: obj.y + dy);
  if (obj is EllipseObject) return obj.copyWith(cx: obj.cx + dx, cy: obj.cy + dy);
  if (obj is PolygonObject) return obj.copyWith(cx: obj.cx + dx, cy: obj.cy + dy);
  if (obj is LineObject) {
    return obj.copyWith(
      x1: obj.x1 + dx,
      y1: obj.y1 + dy,
      x2: obj.x2 + dx,
      y2: obj.y2 + dy,
    );
  }
  if (obj is ConnectorObject) {
    return obj.copyWith(
      x1: obj.x1 + dx,
      y1: obj.y1 + dy,
      x2: obj.x2 + dx,
      y2: obj.y2 + dy,
    );
  }
  if (obj is GroupObject) return obj;
  final path = obj as PathObject;
  final spiral = path.spiral;
  SpiralMeta? shiftedSpiral;
  if (spiral != null) {
    shiftedSpiral = spiral.copyWith(
      centerX: spiral.centerX + dx,
      centerY: spiral.centerY + dy,
    );
  }
  List<AnchorNode> shift(List<AnchorNode> nodes) => nodes
      .map((n) => n.copyWith(x: n.x + dx, y: n.y + dy))
      .toList();
  return path.copyWith(
    nodes: shift(path.nodes),
    subpaths: path.subpaths
        .map((sp) => sp.copyWith(nodes: shift(sp.nodes)))
        .toList(),
    spiral: shiftedSpiral,
    clearSpiral: spiral == null,
  );
}

VectorObject scaleObjectInBounds(
  VectorObject obj,
  BoundingBox oldBounds,
  BoundingBox newBounds,
) {
  if (obj is GroupObject) return obj;
  final sx = oldBounds.width > 0.001 ? newBounds.width / oldBounds.width : 1.0;
  final sy = oldBounds.height > 0.001 ? newBounds.height / oldBounds.height : 1.0;
  Point mapPt(Point p) => Point(
        newBounds.x + (p.x - oldBounds.x) * sx,
        newBounds.y + (p.y - oldBounds.y) * sy,
      );

  final perspective = obj.style.perspectiveCorners;
  if (perspective != null && perspective.length == 4) {
    final base = obj.copyBase(
      style: obj.style.copyWith(clearPerspective: true),
    );
    final baseBounds = getObjectBounds(base);
    final baseCorners = rectCorners(baseBounds).map(mapPt).toList();
    final minX = baseCorners.map((p) => p.x).reduce(math.min);
    final minY = baseCorners.map((p) => p.y).reduce(math.min);
    final maxX = baseCorners.map((p) => p.x).reduce(math.max);
    final maxY = baseCorners.map((p) => p.y).reduce(math.max);
    final newBaseBounds = BoundingBox(
      minX,
      minY,
      math.max(1, maxX - minX),
      math.max(1, maxY - minY),
    );
    final scaledBase = scaleObjectInBounds(base, baseBounds, newBaseBounds);
    return scaledBase.copyBase(
      style: scaledBase.style.copyWith(
        perspectiveCorners: perspective.map(mapPt).toList(),
      ),
    );
  }

  if (obj is RectObject) {
    if (obj.rotation == 0) {
      return obj.copyWith(
        x: newBounds.x,
        y: newBounds.y,
        width: math.max(2, newBounds.width),
        height: math.max(2, newBounds.height),
      );
    }
    final newCenter = mapPt(Point(obj.x + obj.width / 2, obj.y + obj.height / 2));
    final newW = math.max(2.0, obj.width * sx);
    final newH = math.max(2.0, obj.height * sy);
    return obj.copyWith(
      x: newCenter.x - newW / 2,
      y: newCenter.y - newH / 2,
      width: newW,
      height: newH,
    );
  }

  if (obj is ButtonObject) {
    final newW = math.max(40.0, newBounds.width);
    final newH = math.max(24.0, newBounds.height);
    final nextRadius = math.min(
      obj.cornerRadius,
      math.min(newW, newH) / 2,
    );
    if (obj.rotation == 0 && obj.shear == 0) {
      return obj.copyWith(
        x: newBounds.x,
        y: newBounds.y,
        width: newW,
        height: newH,
        cornerRadius: nextRadius,
      );
    }
    final newCenter = mapPt(Point(obj.x + obj.width / 2, obj.y + obj.height / 2));
    return obj.copyWith(
      x: newCenter.x - newW / 2,
      y: newCenter.y - newH / 2,
      width: newW,
      height: newH,
      cornerRadius: nextRadius,
    );
  }

  if (obj is ImageObject) {
    if (obj.rotation == 0) {
      return obj.copyWith(
        x: newBounds.x,
        y: newBounds.y,
        width: math.max(2, newBounds.width),
        height: math.max(2, newBounds.height),
      );
    }
    final newCenter = mapPt(Point(obj.x + obj.width / 2, obj.y + obj.height / 2));
    final newW = math.max(2.0, obj.width * sx);
    final newH = math.max(2.0, obj.height * sy);
    return obj.copyWith(
      x: newCenter.x - newW / 2,
      y: newCenter.y - newH / 2,
      width: newW,
      height: newH,
    );
  }

  if (obj is EllipseObject) {
    return obj.copyWith(
      cx: newBounds.x + newBounds.width / 2,
      cy: newBounds.y + newBounds.height / 2,
      rx: math.max(1, obj.rx * sx),
      ry: math.max(1, obj.ry * sy),
    );
  }

  if (obj is PolygonObject) {
    final scaleAvg = (sx + sy) / 2;
    return obj.copyWith(
      cx: newBounds.x + newBounds.width / 2,
      cy: newBounds.y + newBounds.height / 2,
      radius: math.max(2, obj.radius * scaleAvg),
      innerRadius: math.max(1, obj.innerRadius * scaleAvg),
    );
  }

  if (obj is LineObject) {
    final p1 = mapPt(Point(obj.x1, obj.y1));
    final p2 = mapPt(Point(obj.x2, obj.y2));
    return obj.copyWith(x1: p1.x, y1: p1.y, x2: p2.x, y2: p2.y);
  }

  if (obj is ConnectorObject) {
    final p1 = mapPt(Point(obj.x1, obj.y1));
    final p2 = mapPt(Point(obj.x2, obj.y2));
    return obj.copyWith(x1: p1.x, y1: p1.y, x2: p2.x, y2: p2.y);
  }

  if (obj is TextObject) {
    if (obj.textMode == TextMode.frame) {
      if (obj.rotation == 0) {
        return obj.copyWith(
          x: newBounds.x,
          y: newBounds.y,
          width: math.max(60, newBounds.width),
          height: math.max(36, newBounds.height),
        );
      }
      final newCenter = mapPt(Point(obj.x + obj.width / 2, obj.y + obj.height / 2));
      final newW = math.max(60.0, obj.width * sx);
      final newH = math.max(36.0, obj.height * sy);
      return obj.copyWith(
        x: newCenter.x - newW / 2,
        y: newCenter.y - newH / 2,
        width: newW,
        height: newH,
      );
    }
    final scaleFactor = (sy - 1).abs() > (sx - 1).abs() ? sy : sx;
    final nextFontSize =
        clampDouble((obj.fontSize * scaleFactor).roundToDouble(), 8, 320);
    return syncTextObjectDimensions(
      obj.copyWith(x: newBounds.x, y: newBounds.y, fontSize: nextFontSize),
    );
  }

  final path = obj as PathObject;
  List<AnchorNode> scaleNodes(List<AnchorNode> nodes) => nodes.map((n) {
        final p = mapPt(n.point);
        return n.copyWith(
          x: p.x,
          y: p.y,
          inHandle: n.inHandle == null
              ? null
              : Point(n.inHandle!.x * sx, n.inHandle!.y * sy),
          outHandle: n.outHandle == null
              ? null
              : Point(n.outHandle!.x * sx, n.outHandle!.y * sy),
        );
      }).toList();
  final spiral = path.spiral;
  final spiralScale = (sx + sy) / 2;
  SpiralMeta? mappedSpiral;
  if (spiral != null) {
    final mappedCenter = mapPt(Point(spiral.centerX, spiral.centerY));
    mappedSpiral = spiral.copyWith(
      centerX: mappedCenter.x,
      centerY: mappedCenter.y,
      radius: math.max(2.0, spiral.radius * spiralScale),
      layerDistance: math.max(1.0, spiral.layerDistance * spiralScale),
    );
  }
  return path.copyWith(
    nodes: scaleNodes(path.nodes),
    subpaths: path.subpaths
        .map((sp) => sp.copyWith(nodes: scaleNodes(sp.nodes)))
        .toList(),
    spiral: mappedSpiral,
    clearSpiral: spiral == null,
  );
}

VectorObject flipObject(VectorObject obj, {required bool horizontal, Point? centerOverride}) {
  if (obj is GroupObject) return obj;
  final b = getObjectBounds(obj);
  final cx = centerOverride?.x ?? b.centerX;
  final cy = centerOverride?.y ?? b.centerY;
  Point flipPt(Point p) => Point(
        horizontal ? cx * 2 - p.x : p.x,
        horizontal ? p.y : cy * 2 - p.y,
      );

  final perspective = obj.style.perspectiveCorners;
  if (perspective != null && perspective.length == 4) {
    final base = obj.copyBase(
      style: obj.style.copyWith(clearPerspective: true),
    );
    final flippedBase = flipObject(
      base,
      horizontal: horizontal,
      centerOverride: Point(cx, cy),
    );
    return flippedBase.copyBase(
      style: flippedBase.style.copyWith(
        perspectiveCorners: perspective.map(flipPt).toList(),
      ),
    );
  }

  if (obj is PathObject) {
    List<AnchorNode> flipNodes(List<AnchorNode> nodes) => nodes.map((n) {
          final p = flipPt(n.point);
          return n.copyWith(
            x: p.x,
            y: p.y,
            inHandle: n.inHandle == null
                ? null
                : Point(horizontal ? -n.inHandle!.x : n.inHandle!.x,
                    horizontal ? n.inHandle!.y : -n.inHandle!.y),
            outHandle: n.outHandle == null
                ? null
                : Point(horizontal ? -n.outHandle!.x : n.outHandle!.x,
                    horizontal ? n.outHandle!.y : -n.outHandle!.y),
          );
        }).toList();
    final spiral = obj.spiral;
    SpiralMeta? flippedSpiral;
    if (spiral != null) {
      final nCenter = flipPt(Point(spiral.centerX, spiral.centerY));
      final nextAngle = horizontal
          ? math.pi - spiral.startAngle
          : -spiral.startAngle;
      flippedSpiral = spiral.copyWith(
        centerX: nCenter.x,
        centerY: nCenter.y,
        startAngle: nextAngle,
        clockwise: !spiral.clockwise,
      );
    }
    return obj.copyWith(
      nodes: flipNodes(obj.nodes),
      subpaths: obj.subpaths
          .map((sp) => sp.copyWith(nodes: flipNodes(sp.nodes)))
          .toList(),
      spiral: flippedSpiral,
      clearSpiral: spiral == null,
    );
  }
  if (obj is LineObject) {
    final p1 = flipPt(Point(obj.x1, obj.y1));
    final p2 = flipPt(Point(obj.x2, obj.y2));
    return obj.copyWith(x1: p1.x, y1: p1.y, x2: p2.x, y2: p2.y);
  }
  if (obj is ConnectorObject) {
    final p1 = flipPt(Point(obj.x1, obj.y1));
    final p2 = flipPt(Point(obj.x2, obj.y2));
    return obj.copyWith(x1: p1.x, y1: p1.y, x2: p2.x, y2: p2.y);
  }
  if (obj is ButtonObject) {
    final nCenter = flipPt(Point(obj.x + obj.width / 2, obj.y + obj.height / 2));
    return obj.copyWith(
      x: nCenter.x - obj.width / 2,
      y: nCenter.y - obj.height / 2,
      rotation: -obj.rotation,
      shear: -obj.shear,
      flipX: horizontal ? !obj.flipX : obj.flipX,
      flipY: horizontal ? obj.flipY : !obj.flipY,
    );
  }
  if (obj is RectObject) {
    final nCenter = flipPt(Point(obj.x + obj.width / 2, obj.y + obj.height / 2));
    return obj.copyWith(
      x: nCenter.x - obj.width / 2,
      y: nCenter.y - obj.height / 2,
      rotation: -obj.rotation,
      shear: -obj.shear,
      flipX: horizontal ? !obj.flipX : obj.flipX,
      flipY: horizontal ? obj.flipY : !obj.flipY,
    );
  }
  if (obj is EllipseObject) {
    final nCenter = flipPt(Point(obj.cx, obj.cy));
    return obj.copyWith(
      cx: nCenter.x,
      cy: nCenter.y,
      rotation: -obj.rotation,
      shear: -obj.shear,
      flipX: horizontal ? !obj.flipX : obj.flipX,
      flipY: horizontal ? obj.flipY : !obj.flipY,
    );
  }
  if (obj is PolygonObject) {
    final nCenter = flipPt(Point(obj.cx, obj.cy));
    return obj.copyWith(
      cx: nCenter.x,
      cy: nCenter.y,
      rotation: -obj.rotation,
      shear: -obj.shear,
      flipX: horizontal ? !obj.flipX : obj.flipX,
      flipY: horizontal ? obj.flipY : !obj.flipY,
    );
  }
  if (obj is TextObject) {
    final layout = layoutTextObject(obj);
    final nCenter = flipPt(
      Point(obj.x + layout.boxWidth / 2, obj.y + layout.boxHeight / 2),
    );
    return obj.copyWith(
      x: nCenter.x - layout.boxWidth / 2,
      y: nCenter.y - layout.boxHeight / 2,
      rotation: -obj.rotation,
      shear: -obj.shear,
      flipX: horizontal ? !obj.flipX : obj.flipX,
      flipY: horizontal ? obj.flipY : !obj.flipY,
    );
  }
  if (obj is ImageObject) {
    final nCenter = flipPt(Point(obj.x + obj.width / 2, obj.y + obj.height / 2));
    return obj.copyWith(
      x: nCenter.x - obj.width / 2,
      y: nCenter.y - obj.height / 2,
      rotation: -obj.rotation,
      shear: -obj.shear,
      flipX: horizontal ? !obj.flipX : obj.flipX,
      flipY: horizontal ? obj.flipY : !obj.flipY,
    );
  }
  return obj;
}

VectorObject rotateObjectBy(VectorObject obj, Point center, double deltaDeg) {
  if (obj is GroupObject) return obj;
  final perspective = obj.style.perspectiveCorners;
  if (perspective != null && perspective.length == 4) {
    final base = obj.copyBase(
      style: obj.style.copyWith(clearPerspective: true),
    );
    final rotatedBase = rotateObjectBy(base, center, deltaDeg);
    return rotatedBase.copyBase(
      style: rotatedBase.style.copyWith(
        perspectiveCorners:
            perspective.map((p) => rotatePoint(p, center, deltaDeg)).toList(),
      ),
    );
  }
  if (obj is ButtonObject) {
    final ocx = obj.x + obj.width / 2;
    final ocy = obj.y + obj.height / 2;
    final nc = rotatePoint(Point(ocx, ocy), center, deltaDeg);
    return obj.copyWith(
      x: nc.x - obj.width / 2,
      y: nc.y - obj.height / 2,
      rotation: obj.rotation + deltaDeg,
    );
  }
  if (obj is RectObject) {
    final ocx = obj.x + obj.width / 2;
    final ocy = obj.y + obj.height / 2;
    final nc = rotatePoint(Point(ocx, ocy), center, deltaDeg);
    return obj.copyWith(
      x: nc.x - obj.width / 2,
      y: nc.y - obj.height / 2,
      rotation: obj.rotation + deltaDeg,
    );
  }
  if (obj is ImageObject) {
    final ocx = obj.x + obj.width / 2;
    final ocy = obj.y + obj.height / 2;
    final nc = rotatePoint(Point(ocx, ocy), center, deltaDeg);
    return obj.copyWith(
      x: nc.x - obj.width / 2,
      y: nc.y - obj.height / 2,
      rotation: obj.rotation + deltaDeg,
    );
  }
  if (obj is TextObject) {
    final layout = layoutTextObject(obj);
    final ocx = obj.x + layout.boxWidth / 2;
    final ocy = obj.y + layout.boxHeight / 2;
    final nc = rotatePoint(Point(ocx, ocy), center, deltaDeg);
    return obj.copyWith(
      x: obj.x + (nc.x - ocx),
      y: obj.y + (nc.y - ocy),
      rotation: obj.rotation + deltaDeg,
    );
  }
  if (obj is EllipseObject) {
    final nc = rotatePoint(Point(obj.cx, obj.cy), center, deltaDeg);
    return obj.copyWith(cx: nc.x, cy: nc.y, rotation: obj.rotation + deltaDeg);
  }
  if (obj is PolygonObject) {
    final nc = rotatePoint(Point(obj.cx, obj.cy), center, deltaDeg);
    return obj.copyWith(cx: nc.x, cy: nc.y, rotation: obj.rotation + deltaDeg);
  }
  if (obj is LineObject) {
    final p1 = rotatePoint(Point(obj.x1, obj.y1), center, deltaDeg);
    final p2 = rotatePoint(Point(obj.x2, obj.y2), center, deltaDeg);
    return obj.copyWith(x1: p1.x, y1: p1.y, x2: p2.x, y2: p2.y);
  }
  if (obj is ConnectorObject) {
    final p1 = rotatePoint(Point(obj.x1, obj.y1), center, deltaDeg);
    final p2 = rotatePoint(Point(obj.x2, obj.y2), center, deltaDeg);
    return obj.copyWith(x1: p1.x, y1: p1.y, x2: p2.x, y2: p2.y);
  }
  final path = obj as PathObject;
  List<AnchorNode> rotateNodes(List<AnchorNode> nodes) => nodes.map((n) {
        final p = rotatePoint(n.point, center, deltaDeg);
        return n.copyWith(
          x: p.x,
          y: p.y,
          inHandle: n.inHandle == null
              ? null
              : rotateVector(n.inHandle!, deltaDeg),
          outHandle: n.outHandle == null
              ? null
              : rotateVector(n.outHandle!, deltaDeg),
        );
      }).toList();
  final spiral = path.spiral;
  SpiralMeta? rotatedSpiral;
  if (spiral != null) {
    final centerPoint = Point(spiral.centerX, spiral.centerY);
    final movedCenter = rotatePoint(centerPoint, center, deltaDeg);
    rotatedSpiral = spiral.copyWith(
      centerX: movedCenter.x,
      centerY: movedCenter.y,
      startAngle: spiral.startAngle + deltaDeg * math.pi / 180,
    );
  }
  return path.copyWith(
    nodes: rotateNodes(path.nodes),
    subpaths: path.subpaths
        .map((sp) => sp.copyWith(nodes: rotateNodes(sp.nodes)))
        .toList(),
    spiral: rotatedSpiral,
    clearSpiral: spiral == null,
  );
}

bool _pointInPolygon(Point pt, List<Point> poly) {
  var inside = false;
  for (var i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    final xi = poly[i].x;
    final yi = poly[i].y;
    final xj = poly[j].x;
    final yj = poly[j].y;
    final intersect = (yi > pt.y) != (yj > pt.y) &&
        pt.x < ((xj - xi) * (pt.y - yi)) / (yj - yi == 0 ? 1e-9 : yj - yi) + xi;
    if (intersect) inside = !inside;
  }
  return inside;
}

double _distanceToSegment(Point p, Point a, Point b) {
  final dx = b.x - a.x;
  final dy = b.y - a.y;
  final lenSq = dx * dx + dy * dy;
  if (lenSq == 0) return dist(p, a);
  final t = clampDouble(((p.x - a.x) * dx + (p.y - a.y) * dy) / lenSq, 0, 1);
  return dist(p, Point(a.x + t * dx, a.y + t * dy));
}

List<Point> _sampleContourPolygon(List<AnchorNode> nodes, bool closed) {
  final poly = <Point>[];
  if (nodes.length < 2) return poly;
  final segCount = closed ? nodes.length : nodes.length - 1;
  for (var i = 0; i < segCount; i++) {
    final pts = getSegmentControlPoints(
      nodes[i],
      nodes[(i + 1) % nodes.length],
    );
    for (var s = 0; s < 10; s++) {
      poly.add(evaluateCubic(pts[0], pts[1], pts[2], pts[3], s / 10));
    }
  }
  if (poly.isEmpty) return poly;
  // Ensure the implicit closing edge is represented for open contours too.
  poly.add(nodes[(segCount) % nodes.length].point);
  return poly;
}

/// Returns true when [pt] falls inside the area that a fill would paint for
/// [obj], even if the object is currently unfilled or its path is open.
bool hitTestFillRegion(
  VectorObject obj,
  Point pt, {
  double hitTolerance = 10,
}) {
  final perspective = obj.style.perspectiveCorners;
  if (perspective != null && perspective.length == 4) {
    final base = obj.copyBase(
      style: obj.style.copyWith(clearPerspective: true),
    );
    final baseBounds = getObjectBounds(base);
    final inverse = PerspectiveTransform.fromQuadToQuad(
      perspective,
      rectCorners(baseBounds),
    );
    if (inverse != null) {
      return hitTestFillRegion(
        base,
        inverse.apply(pt),
        hitTolerance: hitTolerance,
      );
    }
  }
  if (obj is GroupObject || obj is ImageObject || obj is ConnectorObject) {
    return false;
  }
  if (hitTestObject(obj, pt, hitTolerance: hitTolerance)) return true;

  if (obj is ButtonObject) {
    final cx = obj.x + obj.width / 2;
    final cy = obj.y + obj.height / 2;
    final local = inverseObjectTransform(
      pt,
      Point(cx, cy),
      rotation: obj.rotation,
      shear: obj.shear,
      flipX: obj.flipX,
      flipY: obj.flipY,
    );
    return local.x >= obj.x &&
        local.x <= obj.x + obj.width &&
        local.y >= obj.y &&
        local.y <= obj.y + obj.height;
  }
  if (obj is RectObject) {
    final cx = obj.x + obj.width / 2;
    final cy = obj.y + obj.height / 2;
    final local = inverseObjectTransform(
      pt,
      Point(cx, cy),
      rotation: obj.rotation,
      shear: obj.shear,
      flipX: obj.flipX,
      flipY: obj.flipY,
    );
    return local.x >= obj.x &&
        local.x <= obj.x + obj.width &&
        local.y >= obj.y &&
        local.y <= obj.y + obj.height;
  }
  if (obj is EllipseObject) {
    final center = Point(obj.cx, obj.cy);
    final local = inverseObjectTransform(
      pt,
      center,
      rotation: obj.rotation,
      shear: obj.shear,
      flipX: obj.flipX,
      flipY: obj.flipY,
    );
    final rx = math.max(1.0, obj.rx);
    final ry = math.max(1.0, obj.ry);
    final norm = math.sqrt(
      math.pow((local.x - obj.cx) / rx, 2) +
          math.pow((local.y - obj.cy) / ry, 2),
    );
    return norm <= 1.0;
  }
  if (obj is PolygonObject) {
    return _pointInPolygon(pt, getPolygonVertices(obj));
  }
  if (obj is PathObject) {
    final contours = [
      (nodes: obj.nodes, closed: obj.closed),
      ...obj.subpaths.map((s) => (nodes: s.nodes, closed: s.closed)),
    ];
    var insideCount = 0;
    for (final contour in contours) {
      if (contour.nodes.length < 2) continue;
      final poly = _sampleContourPolygon(contour.nodes, contour.closed);
      if (poly.length >= 3 && _pointInPolygon(pt, poly)) insideCount += 1;
    }
    if (insideCount == 0) return false;
    if (obj.fillRule == 'evenodd') return insideCount.isOdd;
    return true;
  }
  // Text is already hit-tested by its bounding box above. Lines and other
  // objects without an enclosed region keep the stroke-only hit behavior.
  return false;
}

bool hitTestObject(VectorObject obj, Point pt, {double hitTolerance = 10}) {
  if (obj is GroupObject) return false;
  final perspective = obj.style.perspectiveCorners;
  if (perspective != null && perspective.length == 4) {
    final base = obj.copyBase(
      style: obj.style.copyWith(clearPerspective: true),
    );
    final baseBounds = getObjectBounds(base);
    final inverse = PerspectiveTransform.fromQuadToQuad(
      perspective,
      rectCorners(baseBounds),
    );
    if (inverse != null) {
      return hitTestObject(
        base,
        inverse.apply(pt),
        hitTolerance: hitTolerance,
      );
    }
  }
  final style = obj.style;
  final strokeTol = math.max(
    hitTolerance,
    style.strokeEnabled ? style.strokeWidth / 2 + hitTolerance * 0.6 : hitTolerance,
  );

  if (obj is RectObject) {
    final cx = obj.x + obj.width / 2;
    final cy = obj.y + obj.height / 2;
    final center = Point(cx, cy);
    final local = inverseObjectTransform(
      pt,
      center,
      rotation: obj.rotation,
      shear: obj.shear,
      flipX: obj.flipX,
      flipY: obj.flipY,
    );
    final inX = local.x >= obj.x - strokeTol && local.x <= obj.x + obj.width + strokeTol;
    final inY = local.y >= obj.y - strokeTol && local.y <= obj.y + obj.height + strokeTol;
    if (!inX || !inY) return false;
    if (style.fillEnabled) return true;
    final nearLeft = (local.x - obj.x).abs() <= strokeTol;
    final nearRight = (local.x - (obj.x + obj.width)).abs() <= strokeTol;
    final nearTop = (local.y - obj.y).abs() <= strokeTol;
    final nearBottom = (local.y - (obj.y + obj.height)).abs() <= strokeTol;
    return nearLeft || nearRight || nearTop || nearBottom;
  }

  if (obj is EllipseObject) {
    final center = Point(obj.cx, obj.cy);
    final local = inverseObjectTransform(
      pt,
      center,
      rotation: obj.rotation,
      shear: obj.shear,
      flipX: obj.flipX,
      flipY: obj.flipY,
    );
    final rx = math.max(1.0, obj.rx);
    final ry = math.max(1.0, obj.ry);
    final norm = math.sqrt(
      math.pow((local.x - obj.cx) / rx, 2) + math.pow((local.y - obj.cy) / ry, 2),
    );
    if (style.fillEnabled) {
      final tolNorm = 1 + strokeTol / math.min(rx, ry);
      return norm <= tolNorm;
    }
    final edgeDist = (norm - 1).abs() * math.min(rx, ry);
    return edgeDist <= strokeTol;
  }

  if (obj is PolygonObject) {
    final pts = getPolygonVertices(obj);
    if (style.fillEnabled && _pointInPolygon(pt, pts)) return true;
    for (var i = 0; i < pts.length; i++) {
      if (_distanceToSegment(pt, pts[i], pts[(i + 1) % pts.length]) <= strokeTol) {
        return true;
      }
    }
    return false;
  }

  if (obj is LineObject) {
    return _distanceToSegment(pt, Point(obj.x1, obj.y1), Point(obj.x2, obj.y2)) <= strokeTol;
  }

  if (obj is ConnectorObject) {
    final points = sampleConnectorPath(obj);
    final tol = math.max(strokeTol, obj.tipSize * 0.35);
    if (points.length == 1) return dist(pt, points.first) <= tol;
    for (var i = 0; i < points.length - 1; i++) {
      if (_distanceToSegment(pt, points[i], points[i + 1]) <= tol) {
        return true;
      }
    }
    return false;
  }

  if (obj is ButtonObject) {
    final cx = obj.x + obj.width / 2;
    final cy = obj.y + obj.height / 2;
    final local = inverseObjectTransform(
      pt,
      Point(cx, cy),
      rotation: obj.rotation,
      shear: obj.shear,
      flipX: obj.flipX,
      flipY: obj.flipY,
    );
    return local.x >= obj.x - strokeTol &&
        local.x <= obj.x + obj.width + strokeTol &&
        local.y >= obj.y - strokeTol &&
        local.y <= obj.y + obj.height + strokeTol;
  }

  if (obj is TextObject) {
    final layout = layoutTextObject(obj);
    final cx = obj.x + layout.boxWidth / 2;
    final cy = obj.y + layout.boxHeight / 2;
    final local = inverseObjectTransform(
      pt,
      Point(cx, cy),
      rotation: obj.rotation,
      shear: obj.shear,
      flipX: obj.flipX,
      flipY: obj.flipY,
    );
    return local.x >= obj.x - hitTolerance &&
        local.x <= obj.x + layout.boxWidth + hitTolerance &&
        local.y >= obj.y - hitTolerance &&
        local.y <= obj.y + layout.boxHeight + hitTolerance;
  }

  if (obj is ImageObject) {
    final cx = obj.x + obj.width / 2;
    final cy = obj.y + obj.height / 2;
    final local = inverseObjectTransform(
      pt,
      Point(cx, cy),
      rotation: obj.rotation,
      shear: obj.shear,
      flipX: obj.flipX,
      flipY: obj.flipY,
    );
    return local.x >= obj.x - strokeTol &&
        local.x <= obj.x + obj.width + strokeTol &&
        local.y >= obj.y - strokeTol &&
        local.y <= obj.y + obj.height + strokeTol;
  }

  final path = obj as PathObject;
  final contours = [
    (nodes: path.nodes, closed: path.closed),
    ...path.subpaths.map((s) => (nodes: s.nodes, closed: s.closed)),
  ];
  for (final contour in contours) {
    if (contour.nodes.isEmpty) continue;
    if (contour.nodes.length == 1) {
      if (dist(pt, contour.nodes[0].point) <= strokeTol + 4) return true;
      continue;
    }
    final closest = closestPointOnPath(contour.nodes, contour.closed, pt);
    if (closest != null && closest.distance <= strokeTol) return true;
  }

  if (style.fillEnabled) {
    var insideCount = 0;
    for (final contour in contours) {
      if (contour.nodes.length < 2) continue;
      final poly = _sampleContourPolygon(contour.nodes, contour.closed);
      if (poly.length >= 3 && _pointInPolygon(pt, poly)) insideCount += 1;
    }
    if (path.fillRule == 'evenodd') return insideCount.isOdd;
    return insideCount > 0;
  }
  return false;
}
