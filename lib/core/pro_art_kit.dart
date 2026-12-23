import 'dart:math' as math;

import '../models/vector.dart';
import 'ids.dart';
import 'sample_document.dart';

/// Small authoring kit shared by Pro templates and vector packs. Everything
/// returns regular editable vector objects — no flattened previews.
ObjectStyle proFillStyle(
  String color, {
  double opacity = 1,
  bool stroke = false,
  String strokeColor = '#0F172A',
  double strokeWidth = 2,
  double strokeOpacity = 1,
  StrokeDashType dash = StrokeDashType.solid,
  StrokeCapType cap = StrokeCapType.round,
  BlendModeType blend = BlendModeType.normal,
  double masterOpacity = 1,
}) =>
    defaultStyle.copyWith(
      fillEnabled: true,
      fillType: FillType.solid,
      fillColor: color,
      fillOpacity: opacity,
      clearGradient: true,
      clearFillImage: true,
      strokeEnabled: stroke,
      strokeColor: strokeColor,
      strokeWidth: strokeWidth,
      strokeOpacity: strokeOpacity,
      strokeDash: dash,
      strokeCap: cap,
      strokeJoin: StrokeJoinType.round,
      blendMode: blend,
      opacity: masterOpacity,
    );

ObjectStyle proStrokeStyle(
  String color, {
  double width = 3,
  double opacity = 1,
  StrokeCapType cap = StrokeCapType.round,
  StrokeJoinType join = StrokeJoinType.round,
  StrokeDashType dash = StrokeDashType.solid,
  BlendModeType blend = BlendModeType.normal,
  double masterOpacity = 1,
}) =>
    defaultStyle.copyWith(
      fillEnabled: false,
      clearGradient: true,
      clearFillImage: true,
      strokeEnabled: true,
      strokeColor: color,
      strokeWidth: width,
      strokeOpacity: opacity,
      strokeCap: cap,
      strokeJoin: join,
      strokeDash: dash,
      blendMode: blend,
      opacity: masterOpacity,
    );

ObjectStyle proGradientStyle(
  List<(double, String)> stops, {
  double angle = 135,
  double opacity = 1,
  String strokeColor = '#0F172A',
  bool stroke = false,
  double strokeWidth = 2,
  double strokeOpacity = 1,
  BlendModeType blend = BlendModeType.normal,
  double masterOpacity = 1,
}) =>
    defaultStyle.copyWith(
      fillEnabled: true,
      fillType: FillType.linear,
      fillColor: stops.first.$2,
      fillOpacity: opacity,
      fillGradient: GradientConfig(
        angle: angle,
        cx: 0.5,
        cy: 0.5,
        r: 0.65,
        stops: [
          for (final (offset, color) in stops)
            GradientStop(
              id: uid('stop'),
              offset: offset,
              color: color,
              opacity: 1,
            ),
        ],
      ),
      clearFillImage: true,
      strokeEnabled: stroke,
      strokeColor: strokeColor,
      strokeWidth: strokeWidth,
      strokeOpacity: strokeOpacity,
      blendMode: blend,
      opacity: masterOpacity,
    );

ObjectStyle proPatternStyle(
  String patternId,
  String color, {
  double scale = 1,
  double rotation = 0,
  double opacity = 1,
  String strokeColor = '#0F172A',
  bool stroke = false,
  double strokeWidth = 2,
  BlendModeType blend = BlendModeType.normal,
  double masterOpacity = 1,
}) =>
    defaultStyle.copyWith(
      fillEnabled: true,
      fillType: FillType.pattern,
      fillColor: color,
      fillOpacity: opacity,
      fillPatternId: patternId,
      fillPatternScale: scale,
      fillPatternRotation: rotation,
      clearGradient: true,
      clearFillImage: true,
      strokeEnabled: stroke,
      strokeColor: strokeColor,
      strokeWidth: strokeWidth,
      blendMode: blend,
      opacity: masterOpacity,
    );

RectObject proRect(
  String layer,
  String name,
  double x,
  double y,
  double width,
  double height,
  ObjectStyle style, {
  double rx = 0,
  double rotation = 0,
  double opacity = 1,
}) =>
    RectObject(
      id: uid('obj'),
      name: name,
      layerId: layer,
      visible: true,
      locked: false,
      style: style,
      x: x,
      y: y,
      width: width,
      height: height,
      rx: rx,
      rotation: rotation,
    );

EllipseObject proEllipse(
  String layer,
  String name,
  double cx,
  double cy,
  double rx,
  double ry,
  ObjectStyle style, {
  double rotation = 0,
}) =>
    EllipseObject(
      id: uid('obj'),
      name: name,
      layerId: layer,
      visible: true,
      locked: false,
      style: style,
      cx: cx,
      cy: cy,
      rx: rx,
      ry: ry,
      rotation: rotation,
    );

PolygonObject proPoly(
  String layer,
  String name,
  double cx,
  double cy,
  double radius,
  ObjectStyle style, {
  int sides = 6,
  bool isStar = false,
  double innerRatio = 0.45,
  double rotation = 0,
}) =>
    PolygonObject(
      id: uid('obj'),
      name: name,
      layerId: layer,
      visible: true,
      locked: false,
      style: style,
      cx: cx,
      cy: cy,
      radius: radius,
      innerRadius: radius * innerRatio.clamp(0.05, 0.95),
      sides: sides,
      isStar: isStar,
      rotation: rotation,
    );

AnchorNode _anchorCorner(Point p) => AnchorNode(id: uid('n'), x: p.x, y: p.y);

PathObject proPath(
  String layer,
  String name,
  List<Point> points, {
  ObjectStyle? style,
  bool closed = false,
  bool smooth = false,
}) {
  final nodes = <AnchorNode>[];
  for (var i = 0; i < points.length; i++) {
    final p = points[i];
    if (!smooth || points.length < 2) {
      nodes.add(_anchorCorner(p));
      continue;
    }
    final prev = points[math.max(0, i - 1)];
    final next = points[math.min(points.length - 1, i + 1)];
    final tx = (next.x - prev.x) / 6;
    final ty = (next.y - prev.y) / 6;
    nodes.add(
      AnchorNode(
        id: uid('n'),
        x: p.x,
        y: p.y,
        inHandle: Point(-tx, -ty),
        outHandle: Point(tx, ty),
        mode: NodeHandleMode.symmetric,
      ),
    );
  }
  return PathObject(
    id: uid('obj'),
    name: name,
    layerId: layer,
    visible: true,
    locked: false,
    style: style ?? proFillStyle('#000000'),
    nodes: nodes,
    closed: closed,
    fillRule: 'nonzero',
  );
}

LineObject proLine(
  String layer,
  String name,
  double x1,
  double y1,
  double x2,
  double y2,
  double width,
  String color, {
  double opacity = 1,
  StrokeDashType dash = StrokeDashType.solid,
}) =>
    LineObject(
      id: uid('obj'),
      name: name,
      layerId: layer,
      visible: true,
      locked: false,
      style: proStrokeStyle(
        color,
        width: width,
        opacity: opacity,
        dash: dash,
      ),
      x1: x1,
      y1: y1,
      x2: x2,
      y2: y2,
    );

TextObject proText(
  String layer,
  String name,
  String content,
  double x,
  double y,
  double width,
  double height, {
  String fontFamily = 'Plus Jakarta Sans',
  double fontSize = 32,
  String fontWeight = '600',
  String color = '#0F172A',
  TextAlignType align = TextAlignType.left,
  bool frame = false,
  bool italic = false,
  double lineHeight = 1.2,
  double letterSpacing = 0,
  double padding = 12,
  double rotation = 0,
  double fillOpacity = 1,
  double frameFillOpacity = 0.92,
  String frameFillColor = '#FFFFFF',
  bool frameStroke = false,
  String frameStrokeColor = '#CBD5E1',
  double frameStrokeWidth = 1,
  double frameRadius = 16,
  BlendModeType blend = BlendModeType.normal,
}) =>
    TextObject(
      id: uid('obj'),
      name: name,
      layerId: layer,
      visible: true,
      locked: false,
      style: defaultStyle.copyWith(
        fillEnabled: true,
        fillType: FillType.solid,
        fillColor: color,
        fillOpacity: fillOpacity,
        clearGradient: true,
        clearFillImage: true,
        strokeEnabled: false,
        blendMode: blend,
      ),
      textMode: frame ? TextMode.frame : TextMode.point,
      x: x,
      y: y,
      width: width,
      height: height,
      rotation: rotation,
      content: content,
      fontFamily: fontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      fontStyle: italic ? TextFontStyle.italic : TextFontStyle.normal,
      textAlign: align,
      lineHeight: lineHeight,
      letterSpacing: letterSpacing,
      padding: padding,
      frameFillEnabled: frame,
      frameFillColor: frameFillColor,
      frameFillOpacity: frameFillOpacity,
      frameStrokeEnabled: frame && frameStroke,
      frameStrokeColor: frameStrokeColor,
      frameStrokeWidth: frameStrokeWidth,
      frameRadius: frameRadius,
    );

ButtonObject proButton(
  String layer,
  String name,
  String label,
  double x,
  double y,
  double width,
  double height, {
  String fill = '#4F7DF3',
  String textColor = '#FFFFFF',
  double radius = 24,
  double fontSize = 24,
  String fontFamily = 'Plus Jakarta Sans',
  bool stroke = false,
  String strokeColor = '#0F172A',
  double strokeWidth = 2,
  double opacity = 1,
}) =>
    ButtonObject(
      id: uid('obj'),
      name: name,
      layerId: layer,
      visible: true,
      locked: false,
      style: proFillStyle(
        fill,
        opacity: opacity,
        stroke: stroke,
        strokeColor: strokeColor,
        strokeWidth: strokeWidth,
      ),
      x: x,
      y: y,
      width: width,
      height: height,
      content: label,
      fontFamily: fontFamily,
      fontSize: fontSize,
      fontWeight: '600',
      textAlign: TextAlignType.center,
      cornerRadius: radius,
      textColor: textColor,
      padding: 12,
    );

VectorDocument proDocument(
  String name,
  double width,
  double height, {
  String background = '#FFFFFF',
  bool transparent = false,
  double dpi = 300,
  required List<Layer> layers,
  required List<VectorObject> objects,
  List<Guide> guides = const [],
  List<ColorPalette> palettes = const [],
}) =>
    VectorDocument(
      id: uid('doc'),
      name: name,
      artboard: Artboard(
        width: width,
        height: height,
        backgroundColor: background,
        transparentBackground: transparent,
        dpi: dpi,
      ),
      layers: layers,
      objects: objects,
      guides: guides,
      palettes: palettes,
    );

Guide proGuide(bool vertical, double position) =>
    Guide(id: uid('guide'), position: position, vertical: vertical);

/// Rotates a point around (cx, cy) by [degrees].
Point proRotate(Point p, double cx, double cy, double degrees) {
  final r = degrees * math.pi / 180;
  final dx = p.x - cx;
  final dy = p.y - cy;
  return Point(
    cx + dx * math.cos(r) - dy * math.sin(r),
    cy + dx * math.sin(r) + dy * math.cos(r),
  );
}
