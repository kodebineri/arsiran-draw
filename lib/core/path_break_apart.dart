import 'dart:math' as math;
import 'dart:ui' show Offset, Path, Rect;

import '../models/vector.dart';
import 'geometry.dart';
import 'ids.dart';
import 'renderer.dart' show cloneGradient, pathFromNodes;

class _BreakContour {
  _BreakContour({
    required this.nodes,
    required this.closed,
    required this.path,
    required this.bounds,
    required this.samples,
    required this.area,
  });

  final List<AnchorNode> nodes;
  final bool closed;
  final Path path;
  final Rect bounds;
  final List<Point> samples;
  final double area;
}

class _BreakAnalysis {
  const _BreakAnalysis(this.contours, this.groups);

  final List<_BreakContour> contours;
  final List<List<int>> groups;
}

final Expando<_BreakAnalysis> _analysisCache =
    Expando<_BreakAnalysis>('arsiran.pathBreakApart');

_BreakContour? _buildBreakContour(List<AnchorNode> nodes, bool closed) {
  if (nodes.isEmpty) return null;
  final path = pathFromNodes(nodes, closed);
  final bounds = path.getBounds();
  final samples = _sampleContour(nodes, closed);
  final area = closed && samples.length >= 3
      ? _samplePolygonArea(samples).abs()
      : bounds.width * bounds.height;
  return _BreakContour(
    nodes: nodes,
    closed: closed,
    path: path,
    bounds: bounds,
    samples: samples,
    area: area,
  );
}

List<Point> _sampleContour(List<AnchorNode> nodes, bool closed) {
  final result = <Point>[];
  if (nodes.isEmpty) return result;
  final segCount = closed ? nodes.length : nodes.length - 1;
  for (var i = 0; i < segCount; i++) {
    final a = nodes[i];
    final b = nodes[(i + 1) % nodes.length];
    result.add(Point(a.x, a.y));
    if (a.outHandle != null || b.inHandle != null) {
      final p0 = Point(a.x, a.y);
      final p1 = Point(
        a.x + (a.outHandle?.x ?? 0),
        a.y + (a.outHandle?.y ?? 0),
      );
      final p2 = Point(
        b.x + (b.inHandle?.x ?? 0),
        b.y + (b.inHandle?.y ?? 0),
      );
      final p3 = Point(b.x, b.y);
      for (final t in const [0.2, 0.4, 0.6, 0.8]) {
        result.add(evaluateCubic(p0, p1, p2, p3, t));
      }
    }
  }
  if (!closed) {
    final last = nodes.last;
    result.add(Point(last.x, last.y));
  }
  return result;
}

double _samplePolygonArea(List<Point> points) {
  var area = 0.0;
  for (var i = 0; i < points.length; i++) {
    final a = points[i];
    final b = points[(i + 1) % points.length];
    area += a.x * b.y - b.x * a.y;
  }
  return area / 2;
}

bool _boundsContains(Rect outer, Rect inner) {
  final tolerance = math.max(
    0.01,
    math.max(outer.width, outer.height) * 1e-4,
  );
  return inner.left >= outer.left - tolerance &&
      inner.top >= outer.top - tolerance &&
      inner.right <= outer.right + tolerance &&
      inner.bottom <= outer.bottom + tolerance;
}

bool _contourInside(_BreakContour outer, _BreakContour inner) {
  if (!outer.closed || !inner.closed) return false;
  if (outer.nodes.length < 3 || inner.nodes.length < 3) return false;
  if (inner.area >= outer.area - 1e-4) return false;
  if (!_boundsContains(outer.bounds, inner.bounds)) return false;
  for (final sample in inner.samples) {
    if (!outer.path.contains(Offset(sample.x, sample.y))) return false;
  }
  return true;
}

_BreakAnalysis _analyzePath(PathObject obj) {
  final cached = _analysisCache[obj];
  if (cached != null) return cached;

  final contours = <_BreakContour>[];
  final main = _buildBreakContour(obj.nodes, obj.closed);
  if (main != null) contours.add(main);
  for (final subpath in obj.subpaths) {
    final contour = _buildBreakContour(subpath.nodes, subpath.closed);
    if (contour != null) contours.add(contour);
  }

  final parent = List<int?>.filled(contours.length, null);
  for (var j = 0; j < contours.length; j++) {
    if (!contours[j].closed) continue;
    var bestParent = -1;
    var bestArea = double.infinity;
    for (var i = 0; i < contours.length; i++) {
      if (i == j) continue;
      final outer = contours[i];
      if (!_contourInside(outer, contours[j])) continue;
      if (outer.area < bestArea) {
        bestArea = outer.area;
        bestParent = i;
      }
    }
    if (bestParent >= 0) parent[j] = bestParent;
  }

  final depth = List<int>.filled(contours.length, 0);
  for (var i = 0; i < contours.length; i++) {
    var d = 0;
    var p = parent[i];
    final seen = <int>{i};
    while (p != null && seen.add(p)) {
      d++;
      p = parent[p];
    }
    depth[i] = d;
  }

  final groups = <List<int>>[];
  final groupForRoot = <int, int>{};
  for (var i = 0; i < contours.length; i++) {
    if (depth[i].isEven) {
      groupForRoot[i] = groups.length;
      groups.add([i]);
    }
  }
  for (var i = 0; i < contours.length; i++) {
    if (!depth[i].isOdd) continue;
    final p = parent[i];
    if (p == null) continue;
    final group = groupForRoot[p];
    if (group != null) groups[group].add(i);
  }
  final analysis = _BreakAnalysis(contours, groups);
  _analysisCache[obj] = analysis;
  return analysis;
}

/// Number of separate filled regions in [obj], where each region includes its
/// own holes. A single glyph with a counter counts as one component.
int countBreakApartComponents(PathObject obj) => _analyzePath(obj).groups.length;

String _componentBaseName(String name) {
  const suffix = ' (Curve)';
  return name.endsWith(suffix)
      ? name.substring(0, name.length - suffix.length)
      : name;
}

/// Splits a compound [PathObject] at whitespace into separate paths. Holes are
/// kept with the outer contour that contains them, while nested islands inside
/// holes become their own components.
///
/// Returns a single-item list containing [obj] when there is nothing to split.
List<PathObject> breakApartPathObject(PathObject obj) {
  final analysis = _analyzePath(obj);
  if (analysis.groups.length <= 1) return [obj];
  final contours = analysis.contours;
  final baseName = _componentBaseName(obj.name);
  final pieces = <PathObject>[];
  for (var i = 0; i < analysis.groups.length; i++) {
    final group = analysis.groups[i];
    final root = contours[group.first];
    final holes = <SubPath>[
      for (final index in group.skip(1))
        SubPath(nodes: contours[index].nodes, closed: contours[index].closed),
    ];
    final style = obj.style.copyWith(
      fillGradient: obj.style.fillGradient == null
          ? null
          : cloneGradient(obj.style.fillGradient!),
    );
    pieces.add(PathObject(
      id: uid('path'),
      name: '${baseName.trim().isEmpty ? 'Curve' : baseName.trim()} ${i + 1}',
      layerId: obj.layerId,
      visible: obj.visible,
      locked: obj.locked,
      clipParentId: obj.clipParentId,
      groupParentId: obj.groupParentId,
      style: style,
      nodes: root.nodes,
      closed: root.closed,
      subpaths: holes,
      fillRule: obj.fillRule,
    ));
  }
  return pieces;
}
