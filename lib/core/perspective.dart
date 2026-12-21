import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' show Matrix4;

import '../models/vector.dart';

/// A 3x3 projective homography stored row-major as
/// `[a b c, d e f, g h i]`, mapping `(x, y)` to
/// `((a x + b y + c) / (g x + h y + i), (d x + e y + f) / (g x + h y + i))`.
class PerspectiveTransform {
  const PerspectiveTransform(this.h);

  final List<double> h;

  double get a => h[0];
  double get b => h[1];
  double get c => h[2];
  double get d => h[3];
  double get e => h[4];
  double get f => h[5];
  double get g => h[6];
  double get hh => h[7];
  double get i => h[8];

  static const PerspectiveTransform identity = PerspectiveTransform([
    1, 0, 0, //
    0, 1, 0, //
    0, 0, 1, //
  ]);

  bool get isIdentity =>
      (a - 1).abs() < 1e-9 &&
      b.abs() < 1e-9 &&
      c.abs() < 1e-9 &&
      d.abs() < 1e-9 &&
      (e - 1).abs() < 1e-9 &&
      f.abs() < 1e-9 &&
      g.abs() < 1e-9 &&
      hh.abs() < 1e-9 &&
      (i - 1).abs() < 1e-9;

  Point apply(Point p) {
    final denom = g * p.x + hh * p.y + i;
    if (denom.abs() < 1e-8) return Point(p.x, p.y);
    return Point(
      (a * p.x + b * p.y + c) / denom,
      (d * p.x + e * p.y + f) / denom,
    );
  }

  PerspectiveTransform? inverse() {
    final det = a * (e * i - f * hh) -
        b * (d * i - f * g) +
        c * (d * hh - e * g);
    if (!det.isFinite || det.abs() < 1e-12) return null;
    final invDet = 1 / det;
    return PerspectiveTransform([
      (e * i - f * hh) * invDet,
      (c * hh - b * i) * invDet,
      (b * f - c * e) * invDet,
      (f * g - d * i) * invDet,
      (a * i - c * g) * invDet,
      (c * d - a * f) * invDet,
      (d * hh - e * g) * invDet,
      (b * g - a * hh) * invDet,
      (a * e - b * d) * invDet,
    ]);
  }

  Matrix4 toMatrix4() {
    final m = Matrix4.identity();
    m.setEntry(0, 0, a);
    m.setEntry(0, 1, b);
    m.setEntry(0, 3, c);
    m.setEntry(1, 0, d);
    m.setEntry(1, 1, e);
    m.setEntry(1, 3, f);
    m.setEntry(3, 0, g);
    m.setEntry(3, 1, hh);
    m.setEntry(3, 3, i);
    return m;
  }

  /// CSS `matrix3d(...)` value using the same projective mapping for a point
  /// on the z=0 plane.
  String cssMatrix3d() {
    String p(double v) {
      if (!v.isFinite) return '0';
      var text = v.toStringAsFixed(8);
      while (text.contains('.') &&
          (text.endsWith('0') || text.endsWith('.'))) {
        text = text.substring(0, text.length - 1);
      }
      return text == '-0' ? '0' : text;
    }

    final values = [
      a, d, 0.0, g,
      b, e, 0.0, hh,
      0.0, 0.0, 1.0, 0.0,
      c, f, 0.0, i,
    ];
    return 'matrix3d(${values.map(p).join(',')})';
  }

  /// Builds the homography mapping four source corners onto four destination
  /// corners. Returns null for degenerate input.
  static PerspectiveTransform? fromQuadToQuad(
    List<Point> src,
    List<Point> dst,
  ) {
    if (src.length != 4 || dst.length != 4) return null;
    final a = List.generate(8, (_) => List<double>.filled(9, 0));
    for (var index = 0; index < 4; index++) {
      final x = src[index].x;
      final y = src[index].y;
      final X = dst[index].x;
      final Y = dst[index].y;
      final row = index * 2;
      a[row] = [x, y, 1, 0, 0, 0, -x * X, -y * X, X];
      a[row + 1] = [0, 0, 0, x, y, 1, -x * Y, -y * Y, Y];
    }
    for (var col = 0; col < 8; col++) {
      var pivot = col;
      var best = a[col][col].abs();
      for (var row = col + 1; row < 8; row++) {
        final value = a[row][col].abs();
        if (value > best) {
          best = value;
          pivot = row;
        }
      }
      if (!best.isFinite || best < 1e-10) return null;
      if (pivot != col) {
        final tmp = a[col];
        a[col] = a[pivot];
        a[pivot] = tmp;
      }
      final pivotValue = a[col][col];
      for (var k = col; k <= 8; k++) {
        a[col][k] /= pivotValue;
      }
      for (var row = 0; row < 8; row++) {
        if (row == col) continue;
        final factor = a[row][col];
        if (factor.abs() < 1e-14) continue;
        for (var k = col; k <= 8; k++) {
          a[row][k] -= factor * a[col][k];
        }
      }
    }
    final solution = [for (var r = 0; r < 8; r++) a[r][8]];
    if (solution.any((v) => !v.isFinite)) return null;
    final homography = [...solution, 1.0];
    if (homography.any((v) => !v.isFinite)) return null;
    return PerspectiveTransform(homography);
  }
}

List<Point> rectCorners(BoundingBox box) => [
      Point(box.x, box.y),
      Point(box.right, box.y),
      Point(box.right, box.bottom),
      Point(box.x, box.bottom),
    ];

/// Convenience helper for tests/tools: returns the four destination points for
/// a perspective warped object, or its unwarped bounding corners.
List<Point> perspectiveCornersForBounds(BoundingBox box) => rectCorners(box);

double lerpAngleDegrees(double a, double b, double t) => a + (b - a) * t;

double signedQuadArea(List<Point> quad) {
  if (quad.length != 4) return 0;
  var total = 0.0;
  for (var index = 0; index < 4; index++) {
    final p = quad[index];
    final q = quad[(index + 1) % 4];
    total += p.x * q.y - q.x * p.y;
  }
  return total / 2;
}

double quadPointDistance(Point a, Point b) => math.sqrt(
      math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2),
    );
