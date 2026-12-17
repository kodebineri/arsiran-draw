import 'dart:math' as math;
import 'dart:ui';

import '../models/vector.dart';
import 'geometry.dart';
import 'ids.dart';
import 'renderer.dart';

bool isBooleanEligibleObject(VectorObject obj) =>
    obj is RectObject || obj is EllipseObject || obj is PolygonObject || obj is PathObject;

bool canApplyBoolean(List<VectorObject> selected) =>
    selected.length >= 2 &&
    selected.every((o) => isBooleanEligibleObject(o) && !o.locked);

class BooleanResult {
  const BooleanResult({this.object, this.emptyReason});

  final PathObject? object;
  final String? emptyReason;
}

List<SubPath> _contoursFromPath(Path path, Set<String> usedIds) {
  final contours = <SubPath>[];
  for (final metric in path.computeMetrics()) {
    if (metric.length < 0.5) continue;
    final count = math.max(6, math.min(96, (metric.length / 22).round()));
    final pts = <Point>[];
    for (var i = 0; i < count; i++) {
      final d = metric.length * i / count;
      if (!metric.isClosed && i == count) continue;
      final tangent = metric.getTangentForOffset(d);
      if (tangent == null) continue;
      final pos = tangent.position;
      pts.add(Point(pos.dx, pos.dy));
    }
    if (pts.length < 2) continue;
    final anchors = <AnchorNode>[];
    for (var i = 0; i < pts.length; i++) {
      final prev = pts[(i - 1 + pts.length) % pts.length];
      final next = pts[(i + 1) % pts.length];
      final tx = next.x - prev.x;
      final ty = next.y - prev.y;
      final len = math.sqrt(tx * tx + ty * ty);
      final safeLen = len < 1e-6 ? 1.0 : len;
      final ux = tx / safeLen;
      final uy = ty / safeLen;
      final inLen = dist(prev, pts[i]) / 3;
      final outLen = dist(pts[i], next) / 3;
      anchors.add(
        AnchorNode(
          id: uid('n'),
          x: pts[i].x,
          y: pts[i].y,
          inHandle: Point(-ux * inLen, -uy * inLen),
          outHandle: Point(ux * outLen, uy * outLen),
          mode: NodeHandleMode.smooth,
        ),
      );
    }
    contours.add(SubPath(nodes: anchors, closed: metric.isClosed));
  }
  return contours;
}

BooleanResult performBooleanOperation(
  List<VectorObject> orderedSelected,
  BooleanOpType op,
) {
  if (!canApplyBoolean(orderedSelected)) {
    return const BooleanResult(
      emptyReason: 'Select 2 or more unlocked vector shapes or paths',
    );
  }
  try {
    var acc = buildObjectClipPath(orderedSelected[0]);
    for (var i = 1; i < orderedSelected.length; i++) {
      final next = buildObjectClipPath(orderedSelected[i]);
      final operation = switch (op) {
        BooleanOpType.union => PathOperation.union,
        BooleanOpType.subtract => PathOperation.difference,
        BooleanOpType.intersect => PathOperation.intersect,
        BooleanOpType.exclude => PathOperation.xor,
      };
      acc = Path.combine(operation, acc, next);
    }
    final contours = _contoursFromPath(acc, {});
    if (contours.isEmpty) {
      return BooleanResult(
        emptyReason: op == BooleanOpType.intersect
            ? 'Selected shapes do not overlap'
            : 'Boolean result is empty',
      );
    }
    final styleSource = op == BooleanOpType.subtract
        ? orderedSelected.first
        : orderedSelected.last;
    final labels = {
      BooleanOpType.union: 'Union',
      BooleanOpType.subtract: 'Subtracted',
      BooleanOpType.intersect: 'Intersected',
      BooleanOpType.exclude: 'Excluded',
    };
    final primary = contours.first;
    final rest = contours.sublist(1);
    final resultObj = PathObject(
      id: uid('bool'),
      name: '${labels[op]} Path',
      layerId: styleSource.layerId,
      visible: true,
      locked: false,
      style: styleSource.style.copyWith(
        fillGradient: styleSource.style.fillGradient == null
            ? null
            : cloneGradient(styleSource.style.fillGradient!),
      ),
      nodes: primary.nodes,
      closed: primary.closed,
      subpaths: rest,
      fillRule: rest.isEmpty ? null : 'evenodd',
    );
    return BooleanResult(object: resultObj);
  } catch (error) {
    return BooleanResult(emptyReason: 'Boolean operation failed: $error');
  }
}
