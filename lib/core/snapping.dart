import 'dart:math' as math;

import '../models/vector.dart';
import 'group_mask.dart';

enum SnapTargetKind { pageEdge, pageCenter, objectEdge, objectCenter }

class SnapLineTarget {
  const SnapLineTarget({
    required this.axis,
    required this.value,
    required this.kind,
    required this.spanStart,
    required this.spanEnd,
    this.sourceId,
  });

  final String axis;
  final double value;
  final SnapTargetKind kind;
  final double spanStart;
  final double spanEnd;
  final String? sourceId;
}

class SnapGuide {
  const SnapGuide({
    required this.id,
    required this.axis,
    required this.value,
    required this.kind,
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    required this.anchorPoints,
    required this.label,
  });

  final String id;
  final String axis;
  final double value;
  final SnapTargetKind kind;
  final double x1;
  final double y1;
  final double x2;
  final double y2;
  final List<Point> anchorPoints;
  final String label;
}

class SnapTargets {
  const SnapTargets({required this.xTargets, required this.yTargets});

  final List<SnapLineTarget> xTargets;
  final List<SnapLineTarget> yTargets;
}

SnapTargets buildSnapTargets(
  VectorDocument doc, {
  Set<String>? excludeObjectIds,
  Set<String>? excludeGuideIds,
}) {
  final width = doc.artboard.width;
  final height = doc.artboard.height;
  final visibleLayerIds = doc.layers.where((l) => l.visible).map((l) => l.id).toSet();
  final xTargets = <SnapLineTarget>[
    SnapLineTarget(axis: 'x', value: 0, kind: SnapTargetKind.pageEdge, spanStart: 0, spanEnd: height),
    SnapLineTarget(axis: 'x', value: width / 2, kind: SnapTargetKind.pageCenter, spanStart: 0, spanEnd: height),
    SnapLineTarget(axis: 'x', value: width, kind: SnapTargetKind.pageEdge, spanStart: 0, spanEnd: height),
  ];
  final yTargets = <SnapLineTarget>[
    SnapLineTarget(axis: 'y', value: 0, kind: SnapTargetKind.pageEdge, spanStart: 0, spanEnd: width),
    SnapLineTarget(axis: 'y', value: height / 2, kind: SnapTargetKind.pageCenter, spanStart: 0, spanEnd: width),
    SnapLineTarget(axis: 'y', value: height, kind: SnapTargetKind.pageEdge, spanStart: 0, spanEnd: width),
  ];

  for (final obj in doc.objects) {
    if (!obj.visible || !visibleLayerIds.contains(obj.layerId)) continue;
    if (excludeObjectIds != null && excludeObjectIds.contains(obj.id)) continue;
    if (getValidGroupParent(doc.objects, obj) != null) continue;
    final b = getEffectiveObjectBounds(obj, doc.objects);
    xTargets.addAll([
      SnapLineTarget(axis: 'x', value: b.x, kind: SnapTargetKind.objectEdge, spanStart: b.y, spanEnd: b.bottom, sourceId: obj.id),
      SnapLineTarget(axis: 'x', value: b.centerX, kind: SnapTargetKind.objectCenter, spanStart: b.y, spanEnd: b.bottom, sourceId: obj.id),
      SnapLineTarget(axis: 'x', value: b.right, kind: SnapTargetKind.objectEdge, spanStart: b.y, spanEnd: b.bottom, sourceId: obj.id),
    ]);
    yTargets.addAll([
      SnapLineTarget(axis: 'y', value: b.y, kind: SnapTargetKind.objectEdge, spanStart: b.x, spanEnd: b.right, sourceId: obj.id),
      SnapLineTarget(axis: 'y', value: b.centerY, kind: SnapTargetKind.objectCenter, spanStart: b.x, spanEnd: b.right, sourceId: obj.id),
      SnapLineTarget(axis: 'y', value: b.bottom, kind: SnapTargetKind.objectEdge, spanStart: b.x, spanEnd: b.right, sourceId: obj.id),
    ]);
  }
  for (final guide in doc.guides) {
    if (excludeGuideIds != null && excludeGuideIds.contains(guide.id)) {
      continue;
    }
    if (guide.vertical) {
      xTargets.add(SnapLineTarget(
        axis: 'x',
        value: guide.position,
        kind: SnapTargetKind.objectEdge,
        spanStart: 0,
        spanEnd: height,
        sourceId: guide.id,
      ));
    } else {
      yTargets.add(SnapLineTarget(
        axis: 'y',
        value: guide.position,
        kind: SnapTargetKind.objectEdge,
        spanStart: 0,
        spanEnd: width,
        sourceId: guide.id,
      ));
    }
  }

  return SnapTargets(xTargets: xTargets, yTargets: yTargets);
}

String _labelForKind(SnapTargetKind kind) {
  switch (kind) {
    case SnapTargetKind.pageCenter:
      return 'Page Center';
    case SnapTargetKind.pageEdge:
      return 'Page Edge';
    case SnapTargetKind.objectCenter:
      return 'Center';
    case SnapTargetKind.objectEdge:
      return 'Edge';
  }
}

int _priorityForKind(SnapTargetKind kind) {
  switch (kind) {
    case SnapTargetKind.pageCenter:
      return 3;
    case SnapTargetKind.objectCenter:
      return 2;
    case SnapTargetKind.pageEdge:
      return 1;
    case SnapTargetKind.objectEdge:
      return 0;
  }
}

({Point point, List<SnapGuide> guides}) snapPointToTargets(
  Point pt,
  SnapTargets targets,
  Artboard artboard,
  double threshold, {
  bool snapToGrid = false,
  double gridSize = 20,
}) {
  SnapLineTarget? bestX;
  var bestXDist = double.infinity;
  for (final t in targets.xTargets) {
    final d = (pt.x - t.value).abs();
    if (d <= threshold &&
        (d < bestXDist - 0.5 ||
            ((d - bestXDist).abs() <= 0.5 &&
                (bestX == null || _priorityForKind(t.kind) > _priorityForKind(bestX.kind))))) {
      bestX = t;
      bestXDist = d;
    }
  }
  SnapLineTarget? bestY;
  var bestYDist = double.infinity;
  for (final t in targets.yTargets) {
    final d = (pt.y - t.value).abs();
    if (d <= threshold &&
        (d < bestYDist - 0.5 ||
            ((d - bestYDist).abs() <= 0.5 &&
                (bestY == null || _priorityForKind(t.kind) > _priorityForKind(bestY.kind))))) {
      bestY = t;
      bestYDist = d;
    }
  }

  var snappedX = pt.x;
  var snappedY = pt.y;
  final guides = <SnapGuide>[];
  if (bestX != null) {
    snappedX = bestX.value;
    final isPage = bestX.kind == SnapTargetKind.pageEdge || bestX.kind == SnapTargetKind.pageCenter;
    final minY = isPage ? math.min(0.0, pt.y) : math.min(bestX.spanStart, pt.y) - 16;
    final maxY = isPage ? math.max(artboard.height, pt.y) : math.max(bestX.spanEnd, pt.y) + 16;
    guides.add(SnapGuide(
      id: 'x-${bestX.kind.name}-${(snappedX * 10).round()}',
      axis: 'x',
      value: snappedX,
      kind: bestX.kind,
      x1: snappedX,
      y1: minY,
      x2: snappedX,
      y2: maxY,
      anchorPoints: [Point(snappedX, pt.y)],
      label: _labelForKind(bestX.kind),
    ));
  } else if (snapToGrid) {
    snappedX = (pt.x / gridSize).round() * gridSize;
  }

  if (bestY != null) {
    snappedY = bestY.value;
    final isPage = bestY.kind == SnapTargetKind.pageEdge || bestY.kind == SnapTargetKind.pageCenter;
    final minX = isPage ? math.min(0.0, pt.x) : math.min(bestY.spanStart, pt.x) - 16;
    final maxX = isPage ? math.max(artboard.width, pt.x) : math.max(bestY.spanEnd, pt.x) + 16;
    guides.add(SnapGuide(
      id: 'y-${bestY.kind.name}-${(snappedY * 10).round()}',
      axis: 'y',
      value: snappedY,
      kind: bestY.kind,
      x1: minX,
      y1: snappedY,
      x2: maxX,
      y2: snappedY,
      anchorPoints: [Point(snappedX, snappedY)],
      label: _labelForKind(bestY.kind),
    ));
  } else if (snapToGrid) {
    snappedY = (pt.y / gridSize).round() * gridSize;
  }
  return (point: Point(snappedX, snappedY), guides: guides);
}

({double dx, double dy, List<SnapGuide> guides}) snapBoundsMove(
  BoundingBox bounds,
  SnapTargets targets,
  Artboard artboard,
  double threshold, {
  bool snapToGrid = false,
  double gridSize = 20,
}) {
  final xAnchors = [bounds.x, bounds.centerX, bounds.right];
  final yAnchors = [bounds.y, bounds.centerY, bounds.bottom];
  ({double delta, double absDist, SnapTargetKind kind})? bestX;
  for (final ax in xAnchors) {
    for (final t in targets.xTargets) {
      final delta = t.value - ax;
      final absDist = delta.abs();
      if (absDist <= threshold &&
          (bestX == null ||
              absDist < bestX.absDist - 0.5 ||
              ((absDist - bestX.absDist).abs() <= 0.5 &&
                  _priorityForKind(t.kind) > _priorityForKind(bestX.kind)))) {
        bestX = (delta: delta, absDist: absDist, kind: t.kind);
      }
    }
  }
  ({double delta, double absDist, SnapTargetKind kind})? bestY;
  for (final ay in yAnchors) {
    for (final t in targets.yTargets) {
      final delta = t.value - ay;
      final absDist = delta.abs();
      if (absDist <= threshold &&
          (bestY == null ||
              absDist < bestY.absDist - 0.5 ||
              ((absDist - bestY.absDist).abs() <= 0.5 &&
                  _priorityForKind(t.kind) > _priorityForKind(bestY.kind)))) {
        bestY = (delta: delta, absDist: absDist, kind: t.kind);
      }
    }
  }
  var dx = 0.0;
  var dy = 0.0;
  if (bestX != null) {
    dx = bestX.delta;
  } else if (snapToGrid) {
    dx = (bounds.x / gridSize).round() * gridSize - bounds.x;
  }
  if (bestY != null) {
    dy = bestY.delta;
  } else if (snapToGrid) {
    dy = (bounds.y / gridSize).round() * gridSize - bounds.y;
  }

  final movedBounds = BoundingBox(bounds.x + dx, bounds.y + dy, bounds.width, bounds.height);
  return (
    dx: dx,
    dy: dy,
    guides: _buildBoundsSnapGuides(movedBounds, targets, artboard),
  );
}

({BoundingBox bounds, List<SnapGuide> guides}) snapBoundsResize(
  BoundingBox initial,
  BoundingBox proposed,
  SnapTargets targets,
  Artboard artboard,
  double threshold, {
  required bool moveLeft,
  required bool moveRight,
  required bool moveTop,
  required bool moveBottom,
  bool preserveRatio = false,
  bool snapToGrid = false,
  double gridSize = 20,
}) {
  var left = proposed.x;
  var top = proposed.y;
  var right = proposed.right;
  var bottom = proposed.bottom;

  ({double value, double dist, SnapTargetKind kind})? findSnap(
    double edge,
    List<SnapLineTarget> list,
  ) {
    ({double value, double dist, SnapTargetKind kind})? best;
    for (final t in list) {
      final d = (edge - t.value).abs();
      if (d > threshold) continue;
      if (best == null ||
          d < best.dist - 0.5 ||
          ((d - best.dist).abs() <= 0.5 &&
              _priorityForKind(t.kind) > _priorityForKind(best.kind))) {
        best = (value: t.value, dist: d, kind: t.kind);
      }
    }
    return best;
  }

  double? gridSnap(double edge) {
    if (!snapToGrid || gridSize <= 0) return null;
    return (edge / gridSize).round() * gridSize;
  }

  final hasX = moveLeft || moveRight;
  final xEdge = moveLeft ? left : right;
  final xTarget = hasX
      ? findSnap(
          xEdge,
          targets.xTargets
              .where((t) => moveLeft
                  ? t.value <= proposed.right - 2
                  : t.value >= proposed.x + 2)
              .toList(),
        )
      : null;
  final xGrid = xTarget == null && hasX ? gridSnap(xEdge) : null;
  final snappedX = xTarget?.value ?? xGrid;

  final hasY = moveTop || moveBottom;
  final yEdge = moveTop ? top : bottom;
  final yTarget = hasY
      ? findSnap(
          yEdge,
          targets.yTargets
              .where((t) => moveTop
                  ? t.value <= proposed.bottom - 2
                  : t.value >= proposed.y + 2)
              .toList(),
        )
      : null;
  final yGrid = yTarget == null && hasY ? gridSnap(yEdge) : null;
  final snappedY = yTarget?.value ?? yGrid;

  final ratio = initial.width > 0 && initial.height > 0
      ? initial.width / initial.height
      : 1.0;
  if (preserveRatio && initial.width > 0 && initial.height > 0) {
    final xDist = xTarget?.dist ??
        (xGrid != null ? (xGrid - xEdge).abs() : double.infinity);
    final yDist = yTarget?.dist ??
        (yGrid != null ? (yGrid - yEdge).abs() : double.infinity);
    final preferX =
        snappedX != null && (snappedY == null || xDist <= yDist);
    if (preferX) {
      final fixedX = moveLeft ? proposed.right : proposed.x;
      var width = moveLeft ? fixedX - snappedX : snappedX - fixedX;
      if (width < 2) width = proposed.width;
      if (moveLeft) {
        left = fixedX - width;
        right = fixedX;
      } else {
        left = fixedX;
        right = fixedX + width;
      }
      final height = width / ratio;
      if (moveTop && !moveBottom) {
        bottom = proposed.bottom;
        top = bottom - height;
      } else if (moveBottom && !moveTop) {
        top = proposed.y;
        bottom = top + height;
      } else if (!moveTop && !moveBottom) {
        top = proposed.y;
        bottom = top + height;
      } else {
        bottom = proposed.bottom;
        top = bottom - height;
      }
    } else if (snappedY != null) {
      final fixedY = moveTop ? proposed.bottom : proposed.y;
      var height = moveTop ? fixedY - snappedY : snappedY - fixedY;
      if (height < 2) height = proposed.height;
      if (moveTop) {
        top = fixedY - height;
        bottom = fixedY;
      } else {
        top = fixedY;
        bottom = fixedY + height;
      }
      final width = height * ratio;
      final fixedX = moveLeft ? proposed.right : proposed.x;
      if (moveLeft) {
        right = fixedX;
        left = fixedX - width;
      } else {
        left = fixedX;
        right = fixedX + width;
      }
    }
  } else {
    if (snappedX != null) {
      if (moveLeft) {
        left = snappedX;
      } else if (moveRight) {
        right = snappedX;
      }
    }
    if (snappedY != null) {
      if (moveTop) {
        top = snappedY;
      } else if (moveBottom) {
        bottom = snappedY;
      }
    }
    if (right - left < 2) {
      if (moveLeft) {
        left = right - 2;
      } else {
        right = left + 2;
      }
    }
    if (bottom - top < 2) {
      if (moveTop) {
        top = bottom - 2;
      } else {
        bottom = top + 2;
      }
    }
  }

  final nextBounds = BoundingBox(left, top, right - left, bottom - top);
  return (
    bounds: nextBounds,
    guides: _buildBoundsSnapGuides(nextBounds, targets, artboard),
  );
}

List<SnapGuide> _buildBoundsSnapGuides(
  BoundingBox bounds,
  SnapTargets targets,
  Artboard artboard,
) {
  final guides = <SnapGuide>[];
  final finalXAnchors = [bounds.x, bounds.centerX, bounds.right];
  final finalYAnchors = [bounds.y, bounds.centerY, bounds.bottom];
  final seenX = <String>{};
  for (final ax in finalXAnchors) {
    final matching = targets.xTargets.where((t) => (t.value - ax).abs() < 0.75).toList();
    if (matching.isEmpty) continue;
    final primary = matching.reduce((a, b) =>
        _priorityForKind(b.kind) > _priorityForKind(a.kind) ? b : a);
    final key = '${primary.kind.name}-${(primary.value * 10).round()}';
    if (!seenX.add(key)) continue;
    final isPage = primary.kind == SnapTargetKind.pageEdge || primary.kind == SnapTargetKind.pageCenter;
    var minY = isPage ? 0.0 : bounds.y;
    var maxY = isPage ? artboard.height : bounds.bottom;
    for (final m in matching) {
      minY = math.min(minY, m.spanStart);
      maxY = math.max(maxY, m.spanEnd);
    }
    if (!isPage) {
      minY -= 14;
      maxY += 14;
    }
    guides.add(SnapGuide(
      id: 'x-$key',
      axis: 'x',
      value: primary.value,
      kind: primary.kind,
      x1: primary.value,
      y1: minY,
      x2: primary.value,
      y2: maxY,
      anchorPoints: [Point(primary.value, bounds.centerY)],
      label: _labelForKind(primary.kind),
    ));
  }
  final seenY = <String>{};
  for (final ay in finalYAnchors) {
    final matching = targets.yTargets.where((t) => (t.value - ay).abs() < 0.75).toList();
    if (matching.isEmpty) continue;
    final primary = matching.reduce((a, b) =>
        _priorityForKind(b.kind) > _priorityForKind(a.kind) ? b : a);
    final key = '${primary.kind.name}-${(primary.value * 10).round()}';
    if (!seenY.add(key)) continue;
    final isPage = primary.kind == SnapTargetKind.pageEdge || primary.kind == SnapTargetKind.pageCenter;
    var minX = isPage ? 0.0 : bounds.x;
    var maxX = isPage ? artboard.width : bounds.right;
    for (final m in matching) {
      minX = math.min(minX, m.spanStart);
      maxX = math.max(maxX, m.spanEnd);
    }
    if (!isPage) {
      minX -= 14;
      maxX += 14;
    }
    guides.add(SnapGuide(
      id: 'y-$key',
      axis: 'y',
      value: primary.value,
      kind: primary.kind,
      x1: minX,
      y1: primary.value,
      x2: maxX,
      y2: primary.value,
      anchorPoints: [Point(bounds.centerX, primary.value)],
      label: _labelForKind(primary.kind),
    ));
  }
  return guides;
}
