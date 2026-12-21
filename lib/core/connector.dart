import 'dart:math' as math;

import '../models/vector.dart';

Point _unit(Point v, {Point fallback = const Point(1, 0)}) {
  final len = math.sqrt(v.x * v.x + v.y * v.y);
  if (len < 0.000001) return fallback;
  return Point(v.x / len, v.y / len);
}

double _distance(Point a, Point b) {
  final dx = b.x - a.x;
  final dy = b.y - a.y;
  return math.sqrt(dx * dx + dy * dy);
}

Point _quad(Point a, Point c, Point b, double t) {
  final mt = 1 - t;
  return Point(
    mt * mt * a.x + 2 * mt * t * c.x + t * t * b.x,
    mt * mt * a.y + 2 * mt * t * c.y + t * t * b.y,
  );
}

Point _cubic(Point a, Point c1, Point c2, Point b, double t) {
  final mt = 1 - t;
  return Point(
    mt * mt * mt * a.x +
        3 * mt * mt * t * c1.x +
        3 * mt * t * t * c2.x +
        t * t * t * b.x,
    mt * mt * mt * a.y +
        3 * mt * mt * t * c1.y +
        3 * mt * t * t * c2.y +
        t * t * t * b.y,
  );
}

class ConnectorLayout {
  const ConnectorLayout({
    required this.start,
    required this.end,
    required this.route,
    required this.startOutward,
    required this.endOutward,
    this.corner,
    this.cornerIn,
    this.cornerOut,
    this.control1,
    this.control2,
  });

  final Point start;
  final Point end;
  final ConnectorRoute route;
  final Point startOutward;
  final Point endOutward;
  final Point? corner;
  final Point? cornerIn;
  final Point? cornerOut;
  final Point? control1;
  final Point? control2;
}

ConnectorLayout layoutConnector(ConnectorObject obj) {
  final a = Point(obj.x1, obj.y1);
  final b = Point(obj.x2, obj.y2);
  final dx = b.x - a.x;
  final dy = b.y - a.y;

  if (obj.route == ConnectorRoute.curved &&
      dx.abs() + dy.abs() > 0.001) {
    Point c1;
    Point c2;
    if (dx.abs() >= dy.abs()) {
      c1 = Point(a.x + dx * 0.5, a.y);
      c2 = Point(b.x - dx * 0.5, b.y);
    } else {
      c1 = Point(a.x, a.y + dy * 0.5);
      c2 = Point(b.x, b.y - dy * 0.5);
    }
    final endOut = _unit(Point(b.x - c2.x, b.y - c2.y),
        fallback: _unit(Point(dx, dy)));
    final startOut = _unit(Point(a.x - c1.x, a.y - c1.y),
        fallback: _unit(Point(-dx, -dy)));
    return ConnectorLayout(
      start: a,
      end: b,
      route: ConnectorRoute.curved,
      startOutward: startOut,
      endOutward: endOut,
      control1: c1,
      control2: c2,
    );
  }

  if (obj.route == ConnectorRoute.elbow &&
      dx.abs() >= 0.5 &&
      dy.abs() >= 0.5) {
    final horizontalFirst = dx.abs() >= dy.abs();
    final corner = horizontalFirst ? Point(b.x, a.y) : Point(a.x, b.y);
    final inDir = _unit(Point(corner.x - a.x, corner.y - a.y),
        fallback: _unit(Point(dx, dy)));
    final outDir = _unit(Point(b.x - corner.x, b.y - corner.y),
        fallback: _unit(Point(dx, dy)));
    final d1 = _distance(a, corner);
    final d2 = _distance(corner, b);
    final radius = math.max(
      0.0,
      math.min(obj.cornerRadius.abs(), math.min(d1, d2) / 2),
    );
    Point? cornerIn;
    Point? cornerOut;
    if (radius > 0.5) {
      cornerIn = Point(
        corner.x - inDir.x * radius,
        corner.y - inDir.y * radius,
      );
      cornerOut = Point(
        corner.x + outDir.x * radius,
        corner.y + outDir.y * radius,
      );
    }
    final startOut = _unit(Point(a.x - corner.x, a.y - corner.y),
        fallback: _unit(Point(-dx, -dy)));
    final endOut = _unit(Point(b.x - corner.x, b.y - corner.y),
        fallback: _unit(Point(dx, dy)));
    return ConnectorLayout(
      start: a,
      end: b,
      route: ConnectorRoute.elbow,
      startOutward: startOut,
      endOutward: endOut,
      corner: corner,
      cornerIn: cornerIn,
      cornerOut: cornerOut,
    );
  }

  final endOut = _unit(Point(dx, dy));
  final startOut = Point(-endOut.x, -endOut.y);
  return ConnectorLayout(
    start: a,
    end: b,
    route: ConnectorRoute.straight,
    startOutward: startOut,
    endOutward: endOut,
  );
}

String connectorPathData(ConnectorObject obj) {
  final layout = layoutConnector(obj);
  String f(Point p) => '${p.x.toStringAsFixed(2)} ${p.y.toStringAsFixed(2)}';
  final start = layout.start;
  final end = layout.end;
  final c1 = layout.control1;
  final c2 = layout.control2;
  if (layout.route == ConnectorRoute.curved && c1 != null && c2 != null) {
    return 'M ${f(start)} C ${f(c1)} ${f(c2)} ${f(end)}';
  }
  final corner = layout.corner;
  if (layout.route == ConnectorRoute.elbow && corner != null) {
    final cornerIn = layout.cornerIn;
    final cornerOut = layout.cornerOut;
    if (cornerIn != null && cornerOut != null) {
      return 'M ${f(start)} L ${f(cornerIn)} Q ${f(corner)} ${f(cornerOut)} L ${f(end)}';
    }
    return 'M ${f(start)} L ${f(corner)} L ${f(end)}';
  }
  return 'M ${f(start)} L ${f(end)}';
}

List<Point> sampleConnectorPath(ConnectorObject obj, {int samples = 24}) {
  final layout = layoutConnector(obj);
  final result = <Point>[layout.start];
  final c1 = layout.control1;
  final c2 = layout.control2;
  if (layout.route == ConnectorRoute.curved && c1 != null && c2 != null) {
    for (var i = 1; i <= samples; i++) {
      result.add(
        _cubic(layout.start, c1, c2, layout.end, i / samples),
      );
    }
    return result;
  }
  final corner = layout.corner;
  if (layout.route == ConnectorRoute.elbow && corner != null) {
    final cornerIn = layout.cornerIn;
    final cornerOut = layout.cornerOut;
    if (cornerIn != null && cornerOut != null) {
      result.add(cornerIn);
      for (var i = 1; i <= 8; i++) {
        result.add(_quad(cornerIn, corner, cornerOut, i / 8));
      }
    } else {
      result.add(corner);
    }
    result.add(layout.end);
    return result;
  }
  result.add(layout.end);
  return result;
}

class ConnectorArrowHead {
  const ConnectorArrowHead({
    required this.style,
    required this.outward,
    this.polygon = const [],
    this.circleCenter,
    this.circleRadius = 0,
  });

  final ConnectorTip style;
  final Point outward;
  final List<Point> polygon;
  final Point? circleCenter;
  final double circleRadius;

  bool get isCircle => style == ConnectorTip.circle;
}

ConnectorArrowHead? connectorArrowHead(
  ConnectorObject obj, {
  required bool atStart,
  ConnectorLayout? layout,
}) {
  final visible = atStart
      ? obj.direction == ConnectorDirection.start ||
          obj.direction == ConnectorDirection.both
      : obj.direction == ConnectorDirection.end ||
          obj.direction == ConnectorDirection.both;
  if (!visible || obj.tip == ConnectorTip.none) return null;
  final l = layout ?? layoutConnector(obj);
  final tip = atStart ? l.start : l.end;
  final out = atStart ? l.startOutward : l.endOutward;
  final perp = Point(-out.y, out.x);
  final size = obj.tipSize.clamp(4.0, 200.0).toDouble();
  switch (obj.tip) {
    case ConnectorTip.arrow:
      return ConnectorArrowHead(
        style: obj.tip,
        outward: out,
        polygon: [
          tip,
          tip - out * size + perp * (size * 0.55),
          tip - out * (size * 0.62),
          tip - out * size - perp * (size * 0.55),
        ],
      );
    case ConnectorTip.triangle:
      return ConnectorArrowHead(
        style: obj.tip,
        outward: out,
        polygon: [
          tip,
          tip - out * size + perp * (size * 0.5),
          tip - out * size - perp * (size * 0.5),
        ],
      );
    case ConnectorTip.diamond:
      return ConnectorArrowHead(
        style: obj.tip,
        outward: out,
        polygon: [
          tip,
          tip - out * (size * 0.5) + perp * (size * 0.45),
          tip - out * size,
          tip - out * (size * 0.5) - perp * (size * 0.45),
        ],
      );
    case ConnectorTip.circle:
      final radius = size * 0.42;
      return ConnectorArrowHead(
        style: obj.tip,
        outward: out,
        circleCenter: tip - out * radius,
        circleRadius: radius,
      );
    case ConnectorTip.none:
      return null;
  }
}

String connectorTipPathData(ConnectorArrowHead head) {
  if (head.polygon.isEmpty) return '';
  String f(Point p) => '${p.x.toStringAsFixed(2)} ${p.y.toStringAsFixed(2)}';
  final buffer = StringBuffer('M ${f(head.polygon.first)}');
  for (final point in head.polygon.skip(1)) {
    buffer.write(' L ${f(point)}');
  }
  buffer.write(' Z');
  return buffer.toString();
}

ConnectorObject createConnectorObject({
  required String id,
  required String layerId,
  required double x1,
  required double y1,
  required double x2,
  required double y2,
  String? name,
  ConnectorRoute route = ConnectorRoute.straight,
  ConnectorDirection direction = ConnectorDirection.end,
  ConnectorTip tip = ConnectorTip.arrow,
  double tipSize = 16,
  double cornerRadius = 18,
  ObjectStyle? style,
}) {
  return ConnectorObject(
    id: id,
    name: name ?? 'Connector Arrow',
    layerId: layerId,
    visible: true,
    locked: false,
    style: style ??
        ObjectStyle(
          fillEnabled: false,
          fillType: FillType.solid,
          fillColor: '#4F7DF3',
          fillOpacity: 0,
          strokeEnabled: true,
          strokeColor: '#334155',
          strokeWidth: 3,
          strokeOpacity: 1,
          strokeCap: StrokeCapType.round,
          strokeJoin: StrokeJoinType.round,
          strokeDash: StrokeDashType.solid,
          opacity: 1,
          blendMode: BlendModeType.normal,
        ),
    x1: x1,
    y1: y1,
    x2: x2,
    y2: y2,
    route: route,
    direction: direction,
    tip: tip,
    tipSize: tipSize,
    cornerRadius: cornerRadius,
  );
}
