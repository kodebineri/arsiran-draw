import 'dart:math' as math;

import '../core/sanitize.dart';

class Point {
  const Point(this.x, this.y);

  final double x;
  final double y;

  Point operator +(Point other) => Point(x + other.x, y + other.y);
  Point operator -(Point other) => Point(x - other.x, y - other.y);
  Point operator *(double scale) => Point(x * scale, y * scale);

  double distanceTo(Point other) => math.sqrt(
        math.pow(x - other.x, 2) + math.pow(y - other.y, 2),
      );

  Map<String, dynamic> toJson() => {'x': x, 'y': y};
}

Point pointFromJson(dynamic value) => Point(
      (value['x'] as num).toDouble(),
      (value['y'] as num).toDouble(),
    );

Point? nullablePointFromJson(dynamic value) =>
    value == null ? null : pointFromJson(value);

class BoundingBox {
  const BoundingBox(this.x, this.y, this.width, this.height);

  final double x;
  final double y;
  final double width;
  final double height;

  double get right => x + width;
  double get bottom => y + height;
  double get centerX => x + width / 2;
  double get centerY => y + height / 2;
  Point get center => Point(centerX, centerY);
  Point get topLeft => Point(x, y);
  Point get bottomRight => Point(right, bottom);
}

enum NodeHandleMode { corner, smooth, symmetric }

const nodeHandleModeNames = {
  NodeHandleMode.corner: 'corner',
  NodeHandleMode.smooth: 'smooth',
  NodeHandleMode.symmetric: 'symmetric',
};

NodeHandleMode parseNodeHandleMode(String? value) =>
    NodeHandleMode.values.firstWhere(
      (m) => nodeHandleModeNames[m] == value,
      orElse: () => NodeHandleMode.corner,
    );

class AnchorNode {
  const AnchorNode({
    required this.id,
    required this.x,
    required this.y,
    this.inHandle,
    this.outHandle,
    this.mode = NodeHandleMode.corner,
  });

  final String id;
  final double x;
  final double y;
  final Point? inHandle;
  final Point? outHandle;
  final NodeHandleMode mode;

  Point get point => Point(x, y);

  AnchorNode copyWith({
    String? id,
    double? x,
    double? y,
    Point? inHandle,
    Point? outHandle,
    NodeHandleMode? mode,
    bool clearInHandle = false,
    bool clearOutHandle = false,
  }) {
    return AnchorNode(
      id: id ?? this.id,
      x: x ?? this.x,
      y: y ?? this.y,
      inHandle: clearInHandle ? null : (inHandle ?? this.inHandle),
      outHandle: clearOutHandle ? null : (outHandle ?? this.outHandle),
      mode: mode ?? this.mode,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'x': x,
        'y': y,
        'inHandle': inHandle?.toJson(),
        'outHandle': outHandle?.toJson(),
        'mode': nodeHandleModeNames[mode],
      };

  factory AnchorNode.fromJson(Map<String, dynamic> json) => AnchorNode(
        id: sanitizeExportId(json['id'] as String? ?? ''),
        x: (json['x'] as num).toDouble(),
        y: (json['y'] as num).toDouble(),
        inHandle: nullablePointFromJson(json['inHandle']),
        outHandle: nullablePointFromJson(json['outHandle']),
        mode: parseNodeHandleMode(json['mode'] as String?),
      );
}

enum BlendModeType { normal, multiply, screen, overlay }

const blendModeNames = {
  BlendModeType.normal: 'normal',
  BlendModeType.multiply: 'multiply',
  BlendModeType.screen: 'screen',
  BlendModeType.overlay: 'overlay',
};

BlendModeType parseBlendMode(String? value) => BlendModeType.values.firstWhere(
      (m) => blendModeNames[m] == value,
      orElse: () => BlendModeType.normal,
    );

enum StrokeCapType { butt, round, square }

enum StrokeJoinType { miter, round, bevel }

enum StrokeDashType { solid, dashed, dotted }

enum FillType { solid, linear, radial, reflect, image, pattern }

enum ImageFillMode { tile, cover, contain, stretch }

enum TransformAnchor {
  topLeft,
  topCenter,
  topRight,
  centerLeft,
  center,
  centerRight,
  bottomLeft,
  bottomCenter,
  bottomRight,
}

double anchorFractionX(TransformAnchor anchor) => switch (anchor) {
      TransformAnchor.topLeft ||
      TransformAnchor.centerLeft ||
      TransformAnchor.bottomLeft =>
        0,
      TransformAnchor.topCenter ||
      TransformAnchor.center ||
      TransformAnchor.bottomCenter =>
        0.5,
      TransformAnchor.topRight ||
      TransformAnchor.centerRight ||
      TransformAnchor.bottomRight =>
        1,
    };

double anchorFractionY(TransformAnchor anchor) => switch (anchor) {
      TransformAnchor.topLeft ||
      TransformAnchor.topCenter ||
      TransformAnchor.topRight =>
        0,
      TransformAnchor.centerLeft ||
      TransformAnchor.center ||
      TransformAnchor.centerRight =>
        0.5,
      TransformAnchor.bottomLeft ||
      TransformAnchor.bottomCenter ||
      TransformAnchor.bottomRight =>
        1,
    };

const imageFillModeNames = {
  ImageFillMode.tile: 'tile',
  ImageFillMode.cover: 'cover',
  ImageFillMode.contain: 'contain',
  ImageFillMode.stretch: 'stretch',
};

ImageFillMode parseImageFillMode(String? value) =>
    ImageFillMode.values.firstWhere(
      (m) => imageFillModeNames[m] == value,
      orElse: () => ImageFillMode.tile,
    );

enum BooleanOpType { union, subtract, intersect, exclude }

enum TextMode { point, frame }

enum TextAlignType { left, center, right }

enum TextFontStyle { normal, italic }

enum ImageFitMode { cover, contain, fill }

enum ConnectorRoute { straight, elbow, curved }

enum ConnectorDirection { end, start, both, none }

enum ConnectorTip { arrow, triangle, circle, diamond, none }

enum BrushType {
  ink,
  marker,
  highlighter,
  calligraphy,
  taper,
  chalk,
  watercolor,
  dotted,
  custom,
}

enum ToolId {
  select,
  node,
  perspective,
  pen,
  pencil,
  brush,
  rect,
  ellipse,
  polygon,
  star,
  spiral,
  line,
  text,
  fill,
  eyedropper,
  pan,
}

class GradientStop {
  const GradientStop({
    required this.id,
    required this.offset,
    required this.color,
    required this.opacity,
  });

  final String id;
  final double offset;
  final String color;
  final double opacity;

  GradientStop copyWith({double? offset, String? color, double? opacity}) =>
      GradientStop(
        id: id,
        offset: offset ?? this.offset,
        color: color ?? this.color,
        opacity: opacity ?? this.opacity,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'offset': offset,
        'color': color,
        'opacity': opacity,
      };

  factory GradientStop.fromJson(Map<String, dynamic> json) => GradientStop(
        id: sanitizeExportId(json['id'] as String? ?? ''),
        offset: (json['offset'] as num?)?.toDouble() ?? 0,
        color: sanitizeColor(json['color'] as String?, fallback: '#4F7DF3'),
        opacity: (json['opacity'] as num?)?.toDouble() ?? 1,
      );
}

class GradientConfig {
  const GradientConfig({
    required this.angle,
    required this.cx,
    required this.cy,
    required this.r,
    required this.stops,
  });

  final double angle;
  final double cx;
  final double cy;
  final double r;
  final List<GradientStop> stops;

  GradientConfig copyWith({
    double? angle,
    double? cx,
    double? cy,
    double? r,
    List<GradientStop>? stops,
  }) =>
      GradientConfig(
        angle: angle ?? this.angle,
        cx: cx ?? this.cx,
        cy: cy ?? this.cy,
        r: r ?? this.r,
        stops: stops ?? this.stops,
      );

  Map<String, dynamic> toJson() => {
        'angle': angle,
        'cx': cx,
        'cy': cy,
        'r': r,
        'stops': stops.map((s) => s.toJson()).toList(),
      };

  factory GradientConfig.fromJson(Map<String, dynamic> json) =>
      GradientConfig(
        angle: (json['angle'] as num?)?.toDouble() ?? 135,
        cx: (json['cx'] as num?)?.toDouble() ?? 0.5,
        cy: (json['cy'] as num?)?.toDouble() ?? 0.5,
        r: (json['r'] as num?)?.toDouble() ?? 0.65,
        stops: ((json['stops'] as List?) ?? const [])
            .map((e) => GradientStop.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

enum EffectKind {
  glowOuter,
  glowInner,
  shadowOuter,
  shadowInner,
  blurGaussian,
  blurMotion,
}

const effectKindNames = {
  EffectKind.glowOuter: 'glowOuter',
  EffectKind.glowInner: 'glowInner',
  EffectKind.shadowOuter: 'shadowOuter',
  EffectKind.shadowInner: 'shadowInner',
  EffectKind.blurGaussian: 'blurGaussian',
  EffectKind.blurMotion: 'blurMotion',
};

EffectKind parseEffectKind(String? value) => EffectKind.values.firstWhere(
      (k) => effectKindNames[k] == value,
      orElse: () => EffectKind.glowOuter,
    );

class ObjectEffect {
  const ObjectEffect({
    required this.id,
    required this.kind,
    this.color = '#FFFFFF',
    this.opacity = 0.6,
    this.radius = 12,
    this.offsetX = 0,
    this.offsetY = 0,
    this.angle = 0,
  });

  final String id;
  final EffectKind kind;
  final String color;
  final double opacity;
  final double radius;
  final double offsetX;
  final double offsetY;
  final double angle;

  bool get isOuter =>
      kind == EffectKind.glowOuter || kind == EffectKind.shadowOuter;
  bool get isInner =>
      kind == EffectKind.glowInner || kind == EffectKind.shadowInner;
  bool get isBlur =>
      kind == EffectKind.blurGaussian || kind == EffectKind.blurMotion;
  bool get isGlow =>
      kind == EffectKind.glowOuter || kind == EffectKind.glowInner;

  ObjectEffect copyWith({
    String? id,
    EffectKind? kind,
    String? color,
    double? opacity,
    double? radius,
    double? offsetX,
    double? offsetY,
    double? angle,
  }) =>
      ObjectEffect(
        id: id ?? this.id,
        kind: kind ?? this.kind,
        color: color ?? this.color,
        opacity: opacity ?? this.opacity,
        radius: radius ?? this.radius,
        offsetX: offsetX ?? this.offsetX,
        offsetY: offsetY ?? this.offsetY,
        angle: angle ?? this.angle,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': effectKindNames[kind],
        'color': color,
        'opacity': opacity,
        'radius': radius,
        'offsetX': offsetX,
        'offsetY': offsetY,
        'angle': angle,
      };

  factory ObjectEffect.fromJson(Map<String, dynamic> json) => ObjectEffect(
        id: sanitizeExportId(json['id'] as String? ?? ''),
        kind: parseEffectKind(json['kind'] as String?),
        color: sanitizeColor(json['color'] as String?, fallback: '#FFFFFF'),
        opacity: (json['opacity'] as num?)?.toDouble() ?? 0.6,
        radius: (json['radius'] as num?)?.toDouble() ?? 12,
        offsetX: (json['offsetX'] as num?)?.toDouble() ?? 0,
        offsetY: (json['offsetY'] as num?)?.toDouble() ?? 0,
        angle: (json['angle'] as num?)?.toDouble() ?? 0,
      );
}

class ObjectStyle {
  const ObjectStyle({
    this.fillEnabled = true,
    this.fillType = FillType.solid,
    this.fillColor = '#4F7DF3',
    this.fillOpacity = 0.9,
    this.fillGradient,
    this.fillImageSrc,
    this.fillImageNaturalWidth = 100,
    this.fillImageNaturalHeight = 100,
    this.fillImageScale = 1,
    this.fillImageRotation = 0,
    this.fillImageMode = ImageFillMode.tile,
    this.fillPatternId = 'halftone-dots',
    this.fillPatternScale = 1,
    this.fillPatternRotation = 0,
    this.strokeEnabled = true,
    this.strokeColor = '#0F172A',
    this.strokeWidth = 3,
    this.strokeOpacity = 1,
    this.strokeCap = StrokeCapType.round,
    this.strokeJoin = StrokeJoinType.round,
    this.strokeDash = StrokeDashType.solid,
    this.opacity = 1,
    this.blendMode = BlendModeType.normal,
    this.shadowEnabled = false,
    this.shadowColor = '#000000',
    this.shadowOpacity = 0.35,
    this.shadowBlur = 12,
    this.shadowOffsetX = 4,
    this.shadowOffsetY = 6,
    this.effects = const [],
    this.perspectiveCorners,
  });

  final bool fillEnabled;
  final FillType fillType;
  final String fillColor;
  final double fillOpacity;
  final GradientConfig? fillGradient;
  final String? fillImageSrc;
  final double fillImageNaturalWidth;
  final double fillImageNaturalHeight;
  final double fillImageScale;
  final double fillImageRotation;
  final ImageFillMode fillImageMode;
  final String fillPatternId;
  final double fillPatternScale;
  final double fillPatternRotation;
  final bool strokeEnabled;
  final String strokeColor;
  final double strokeWidth;
  final double strokeOpacity;
  final StrokeCapType strokeCap;
  final StrokeJoinType strokeJoin;
  final StrokeDashType strokeDash;
  final double opacity;
  final BlendModeType blendMode;
  final bool shadowEnabled;
  final String shadowColor;
  final double shadowOpacity;
  final double shadowBlur;
  final double shadowOffsetX;
  final double shadowOffsetY;
  final List<ObjectEffect> effects;

  /// Optional four absolute artboard points (top-left, top-right, bottom-right,
  /// bottom-left order) that warp the object's unwarped bounds into a
  /// perspective quad.
  final List<Point>? perspectiveCorners;

  ObjectStyle copyWith({
    bool? fillEnabled,
    FillType? fillType,
    String? fillColor,
    double? fillOpacity,
    GradientConfig? fillGradient,
    bool clearGradient = false,
    String? fillImageSrc,
    double? fillImageNaturalWidth,
    double? fillImageNaturalHeight,
    double? fillImageScale,
    double? fillImageRotation,
    ImageFillMode? fillImageMode,
    bool clearFillImage = false,
    String? fillPatternId,
    double? fillPatternScale,
    double? fillPatternRotation,
    bool? strokeEnabled,
    String? strokeColor,
    double? strokeWidth,
    double? strokeOpacity,
    StrokeCapType? strokeCap,
    StrokeJoinType? strokeJoin,
    StrokeDashType? strokeDash,
    double? opacity,
    BlendModeType? blendMode,
    bool? shadowEnabled,
    String? shadowColor,
    double? shadowOpacity,
    double? shadowBlur,
    double? shadowOffsetX,
    double? shadowOffsetY,
    List<ObjectEffect>? effects,
    List<Point>? perspectiveCorners,
    bool clearPerspective = false,
  }) =>
      ObjectStyle(
        fillEnabled: fillEnabled ?? this.fillEnabled,
        fillType: fillType ?? this.fillType,
        fillColor: fillColor ?? this.fillColor,
        fillOpacity: fillOpacity ?? this.fillOpacity,
        fillGradient:
            clearGradient ? null : (fillGradient ?? this.fillGradient),
        fillImageSrc:
            clearFillImage ? null : (fillImageSrc ?? this.fillImageSrc),
        fillImageNaturalWidth:
            fillImageNaturalWidth ?? this.fillImageNaturalWidth,
        fillImageNaturalHeight:
            fillImageNaturalHeight ?? this.fillImageNaturalHeight,
        fillImageScale: fillImageScale ?? this.fillImageScale,
        fillImageRotation: fillImageRotation ?? this.fillImageRotation,
        fillImageMode: fillImageMode ?? this.fillImageMode,
        fillPatternId: fillPatternId ?? this.fillPatternId,
        fillPatternScale: fillPatternScale ?? this.fillPatternScale,
        fillPatternRotation: fillPatternRotation ?? this.fillPatternRotation,
        strokeEnabled: strokeEnabled ?? this.strokeEnabled,
        strokeColor: strokeColor ?? this.strokeColor,
        strokeWidth: strokeWidth ?? this.strokeWidth,
        strokeOpacity: strokeOpacity ?? this.strokeOpacity,
        strokeCap: strokeCap ?? this.strokeCap,
        strokeJoin: strokeJoin ?? this.strokeJoin,
        strokeDash: strokeDash ?? this.strokeDash,
        opacity: opacity ?? this.opacity,
        blendMode: blendMode ?? this.blendMode,
        shadowEnabled: shadowEnabled ?? this.shadowEnabled,
        shadowColor: shadowColor ?? this.shadowColor,
        shadowOpacity: shadowOpacity ?? this.shadowOpacity,
        shadowBlur: shadowBlur ?? this.shadowBlur,
        shadowOffsetX: shadowOffsetX ?? this.shadowOffsetX,
        shadowOffsetY: shadowOffsetY ?? this.shadowOffsetY,
        effects: effects ?? this.effects,
        perspectiveCorners: clearPerspective
            ? null
            : (perspectiveCorners ?? this.perspectiveCorners),
      );

  Map<String, dynamic> toJson() => {
        'fillEnabled': fillEnabled,
        'fillType': fillType.name,
        'fillColor': fillColor,
        'fillOpacity': fillOpacity,
        if (fillGradient != null) 'fillGradient': fillGradient!.toJson(),
        if (fillImageSrc != null) ...{
          'fillImageSrc': fillImageSrc,
          'fillImageNaturalWidth': fillImageNaturalWidth,
          'fillImageNaturalHeight': fillImageNaturalHeight,
          'fillImageScale': fillImageScale,
          'fillImageRotation': fillImageRotation,
          'fillImageMode': imageFillModeNames[fillImageMode],
        },
        'fillPatternId': fillPatternId,
        'fillPatternScale': fillPatternScale,
        'fillPatternRotation': fillPatternRotation,
        'strokeEnabled': strokeEnabled,
        'strokeColor': strokeColor,
        'strokeWidth': strokeWidth,
        'strokeOpacity': strokeOpacity,
        'strokeCap': strokeCap.name,
        'strokeJoin': strokeJoin.name,
        'strokeDash': strokeDash.name,
        'opacity': opacity,
        'blendMode': blendModeNames[blendMode],
        'shadowEnabled': shadowEnabled,
        'shadowColor': shadowColor,
        'shadowOpacity': shadowOpacity,
        'shadowBlur': shadowBlur,
        'shadowOffsetX': shadowOffsetX,
        'shadowOffsetY': shadowOffsetY,
        if (effects.isNotEmpty)
          'effects': effects.map((e) => e.toJson()).toList(),
        if (perspectiveCorners != null && perspectiveCorners!.length == 4)
          'perspectiveCorners': perspectiveCorners!.map((p) => p.toJson()).toList(),
      };

  factory ObjectStyle.fromJson(Map<String, dynamic> json) {
    final parsedEffects = ((json['effects'] as List?) ?? const [])
        .map((e) => ObjectEffect.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final rawPerspective = json['perspectiveCorners'];
    List<Point>? perspectiveCorners;
    if (rawPerspective is List && rawPerspective.length == 4) {
      final parsed = <Point>[];
      for (final entry in rawPerspective) {
        if (entry is! Map) {
          parsed.clear();
          break;
        }
        final x = entry['x'];
        final y = entry['y'];
        if (x is! num || y is! num || !x.isFinite || !y.isFinite) {
          parsed.clear();
          break;
        }
        parsed.add(Point(
          x.toDouble().clamp(-1000000, 1000000).toDouble(),
          y.toDouble().clamp(-1000000, 1000000).toDouble(),
        ));
      }
      if (parsed.length == 4) perspectiveCorners = parsed;
    }
    final legacyShadowEnabled = json['shadowEnabled'] as bool? ?? false;
    if (parsedEffects.isEmpty && legacyShadowEnabled) {
      parsedEffects.add(ObjectEffect(
        id: 'legacy_shadow',
        kind: EffectKind.shadowOuter,
        color: sanitizeColor(json['shadowColor'] as String?, fallback: '#000000'),
        opacity: (json['shadowOpacity'] as num?)?.toDouble() ?? 0.35,
        radius: (json['shadowBlur'] as num?)?.toDouble() ?? 12,
        offsetX: (json['shadowOffsetX'] as num?)?.toDouble() ?? 4,
        offsetY: (json['shadowOffsetY'] as num?)?.toDouble() ?? 6,
      ));
    }
    return ObjectStyle(
        fillEnabled: json['fillEnabled'] as bool? ?? true,
        fillType: FillType.values.firstWhere(
          (f) => f.name == json['fillType'],
          orElse: () => FillType.solid,
        ),
        fillColor: sanitizeColor(json['fillColor'] as String?, fallback: '#4F7DF3'),
        fillOpacity: (json['fillOpacity'] as num?)?.toDouble() ?? 0.9,
        fillGradient: json['fillGradient'] == null
            ? null
            : GradientConfig.fromJson(
                Map<String, dynamic>.from(json['fillGradient'])),
        fillImageSrc: sanitizeOptionalImageSrc(json['fillImageSrc'] as String?),
        fillImageNaturalWidth:
            (json['fillImageNaturalWidth'] as num?)?.toDouble() ?? 100,
        fillImageNaturalHeight:
            (json['fillImageNaturalHeight'] as num?)?.toDouble() ?? 100,
        fillImageScale: (json['fillImageScale'] as num?)?.toDouble() ?? 1,
        fillImageRotation:
            (json['fillImageRotation'] as num?)?.toDouble() ?? 0,
        fillImageMode: parseImageFillMode(json['fillImageMode'] as String?),
        fillPatternId: sanitizePatternId(json['fillPatternId'] as String?),
        fillPatternScale:
            ((json['fillPatternScale'] as num?)?.toDouble() ?? 1)
                .clamp(0.25, 4.0)
                .toDouble(),
        fillPatternRotation:
            ((json['fillPatternRotation'] as num?)?.toDouble() ?? 0) % 360,
        strokeEnabled: json['strokeEnabled'] as bool? ?? true,
        strokeColor: sanitizeColor(json['strokeColor'] as String?, fallback: '#0F172A'),
        strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 3,
        strokeOpacity: (json['strokeOpacity'] as num?)?.toDouble() ?? 1,
        strokeCap: StrokeCapType.values.firstWhere(
          (c) => c.name == json['strokeCap'],
          orElse: () => StrokeCapType.round,
        ),
        strokeJoin: StrokeJoinType.values.firstWhere(
          (j) => j.name == json['strokeJoin'],
          orElse: () => StrokeJoinType.round,
        ),
        strokeDash: StrokeDashType.values.firstWhere(
          (d) => d.name == json['strokeDash'],
          orElse: () => StrokeDashType.solid,
        ),
        opacity: (json['opacity'] as num?)?.toDouble() ?? 1,
        blendMode: parseBlendMode(json['blendMode'] as String?),
        shadowEnabled: json['shadowEnabled'] as bool? ?? false,
        shadowColor: sanitizeColor(json['shadowColor'] as String?, fallback: '#000000'),
        shadowOpacity: (json['shadowOpacity'] as num?)?.toDouble() ?? 0.35,
        shadowBlur: (json['shadowBlur'] as num?)?.toDouble() ?? 12,
        shadowOffsetX: (json['shadowOffsetX'] as num?)?.toDouble() ?? 4,
        shadowOffsetY: (json['shadowOffsetY'] as num?)?.toDouble() ?? 6,
        effects: parsedEffects,
        perspectiveCorners: perspectiveCorners,
      );
  }
}

abstract class VectorObject {
  const VectorObject({
    required this.id,
    required this.name,
    required this.layerId,
    required this.visible,
    required this.locked,
    this.clipParentId,
    this.groupParentId,
    required this.style,
  });

  final String id;
  final String name;
  final String layerId;
  final bool visible;
  final bool locked;
  final String? clipParentId;
  final String? groupParentId;
  final ObjectStyle style;

  String get type;

  VectorObject copyBase({
    String? id,
    String? name,
    String? layerId,
    bool? visible,
    bool? locked,
    String? clipParentId,
    String? groupParentId,
    bool clearClipParent = false,
    bool clearGroupParent = false,
    ObjectStyle? style,
  });

  Map<String, dynamic> baseJson() => {
        'id': id,
        'type': type,
        'name': name,
        'layerId': layerId,
        'visible': visible,
        'locked': locked,
        if (clipParentId != null) 'clipParentId': clipParentId,
        if (groupParentId != null) 'groupParentId': groupParentId,
        'style': style.toJson(),
      };

  Map<String, dynamic> toJson();

  static VectorObject fromJson(Map<String, dynamic> json) {
    switch (json['type']) {
      case 'rect':
        return RectObject.fromJson(json);
      case 'ellipse':
        return EllipseObject.fromJson(json);
      case 'polygon':
        return PolygonObject.fromJson(json);
      case 'line':
        return LineObject.fromJson(json);
      case 'text':
        return TextObject.fromJson(json);
      case 'button':
        return ButtonObject.fromJson(json);
      case 'connector':
        return ConnectorObject.fromJson(json);
      case 'image':
        return ImageObject.fromJson(json);
      case 'group':
        return GroupObject.fromJson(json);
      case 'path':
      default:
        return PathObject.fromJson(json);
    }
  }
}

class SubPath {
  const SubPath({required this.nodes, required this.closed});

  final List<AnchorNode> nodes;
  final bool closed;

  SubPath copyWith({List<AnchorNode>? nodes, bool? closed}) =>
      SubPath(nodes: nodes ?? this.nodes, closed: closed ?? this.closed);

  Map<String, dynamic> toJson() => {
        'nodes': nodes.map((n) => n.toJson()).toList(),
        'closed': closed,
      };

  factory SubPath.fromJson(Map<String, dynamic> json) => SubPath(
        nodes: ((json['nodes'] as List?) ?? const [])
            .map((n) => AnchorNode.fromJson(Map<String, dynamic>.from(n)))
            .toList(),
        closed: json['closed'] as bool? ?? false,
      );
}

class SpiralMeta {
  const SpiralMeta({
    required this.centerX,
    required this.centerY,
    required this.radius,
    required this.startAngle,
    required this.turns,
    required this.innerRatio,
    required this.layers,
    required this.layerDistance,
    required this.clockwise,
  });

  final double centerX;
  final double centerY;
  final double radius;
  final double startAngle;
  final double turns;
  final double innerRatio;
  final int layers;
  final double layerDistance;
  final bool clockwise;

  SpiralMeta copyWith({
    double? centerX,
    double? centerY,
    double? radius,
    double? startAngle,
    double? turns,
    double? innerRatio,
    int? layers,
    double? layerDistance,
    bool? clockwise,
  }) =>
      SpiralMeta(
        centerX: centerX ?? this.centerX,
        centerY: centerY ?? this.centerY,
        radius: radius ?? this.radius,
        startAngle: startAngle ?? this.startAngle,
        turns: turns ?? this.turns,
        innerRatio: innerRatio ?? this.innerRatio,
        layers: layers ?? this.layers,
        layerDistance: layerDistance ?? this.layerDistance,
        clockwise: clockwise ?? this.clockwise,
      );

  Map<String, dynamic> toJson() => {
        'centerX': centerX,
        'centerY': centerY,
        'radius': radius,
        'startAngle': startAngle,
        'turns': turns,
        'innerRatio': innerRatio,
        'layers': layers,
        'layerDistance': layerDistance,
        'clockwise': clockwise,
      };

  factory SpiralMeta.fromJson(Map<String, dynamic> json) => SpiralMeta(
        centerX: (json['centerX'] as num?)?.toDouble() ?? 0,
        centerY: (json['centerY'] as num?)?.toDouble() ?? 0,
        radius: (json['radius'] as num?)?.toDouble() ?? 2,
        startAngle: (json['startAngle'] as num?)?.toDouble() ?? 0,
        turns: (json['turns'] as num?)?.toDouble() ?? 3,
        innerRatio: (json['innerRatio'] as num?)?.toDouble() ?? 0.08,
        layers: (json['layers'] as num?)?.toInt() ?? 1,
        layerDistance: (json['layerDistance'] as num?)?.toDouble() ?? 12,
        clockwise: json['clockwise'] as bool? ?? true,
      );
}

class PathObject extends VectorObject {
  const PathObject({
    required super.id,
    required super.name,
    required super.layerId,
    required super.visible,
    required super.locked,
    super.clipParentId,
    super.groupParentId,
    required super.style,
    required this.nodes,
    required this.closed,
    this.subpaths = const [],
    this.fillRule,
    this.spiral,
  });

  final List<AnchorNode> nodes;
  final bool closed;
  final List<SubPath> subpaths;
  final String? fillRule;
  final SpiralMeta? spiral;

  @override
  String get type => 'path';

  @override
  PathObject copyBase({
    String? id,
    String? name,
    String? layerId,
    bool? visible,
    bool? locked,
    String? clipParentId,
    String? groupParentId,
    bool clearClipParent = false,
    bool clearGroupParent = false,
    ObjectStyle? style,
  }) =>
      copyWith(
        id: id,
        name: name,
        layerId: layerId,
        visible: visible,
        locked: locked,
        clipParentId: clipParentId,
        groupParentId: groupParentId,
        clearClipParent: clearClipParent,
        clearGroupParent: clearGroupParent,
        style: style,
      );

  PathObject copyWith({
    String? id,
    String? name,
    String? layerId,
    bool? visible,
    bool? locked,
    String? clipParentId,
    String? groupParentId,
    bool clearClipParent = false,
    bool clearGroupParent = false,
    ObjectStyle? style,
    List<AnchorNode>? nodes,
    bool? closed,
    List<SubPath>? subpaths,
    String? fillRule,
    bool clearFillRule = false,
    SpiralMeta? spiral,
    bool clearSpiral = false,
  }) =>
      PathObject(
        id: id ?? this.id,
        name: name ?? this.name,
        layerId: layerId ?? this.layerId,
        visible: visible ?? this.visible,
        locked: locked ?? this.locked,
        clipParentId:
            clearClipParent ? null : (clipParentId ?? this.clipParentId),
        groupParentId:
            clearGroupParent ? null : (groupParentId ?? this.groupParentId),
        style: style ?? this.style,
        nodes: nodes ?? this.nodes,
        closed: closed ?? this.closed,
        subpaths: subpaths ?? this.subpaths,
        fillRule: clearFillRule ? null : (fillRule ?? this.fillRule),
        spiral: clearSpiral ? null : (spiral ?? this.spiral),
      );

  @override
  Map<String, dynamic> toJson() => {
        ...baseJson(),
        'nodes': nodes.map((n) => n.toJson()).toList(),
        'closed': closed,
        if (subpaths.isNotEmpty)
          'subpaths': subpaths.map((s) => s.toJson()).toList(),
        if (fillRule != null) 'fillRule': fillRule,
        if (spiral != null) 'spiral': spiral!.toJson(),
      };

  factory PathObject.fromJson(Map<String, dynamic> json) => PathObject(
        id: sanitizeExportId(json['id'] as String? ?? ''),
        name: json['name'] as String? ?? 'Path',
        layerId: sanitizeExportId(json['layerId'] as String? ?? ''),
        visible: json['visible'] as bool? ?? true,
        locked: json['locked'] as bool? ?? false,
        clipParentId: sanitizeOptionalId(json['clipParentId'] as String?),
        groupParentId: sanitizeOptionalId(json['groupParentId'] as String?),
        style: ObjectStyle.fromJson(
            Map<String, dynamic>.from(json['style'] ?? const {})),
        nodes: ((json['nodes'] as List?) ?? const [])
            .map((n) => AnchorNode.fromJson(Map<String, dynamic>.from(n)))
            .toList(),
        closed: json['closed'] as bool? ?? false,
        subpaths: ((json['subpaths'] as List?) ?? const [])
            .map((s) => SubPath.fromJson(Map<String, dynamic>.from(s)))
            .toList(),
        fillRule: sanitizeFillRule(json['fillRule'] as String?),
        spiral: json['spiral'] == null
            ? null
            : SpiralMeta.fromJson(
                Map<String, dynamic>.from(json['spiral'])),
      );
}

class RectObject extends VectorObject {
  const RectObject({
    required super.id,
    required super.name,
    required super.layerId,
    required super.visible,
    required super.locked,
    super.clipParentId,
    super.groupParentId,
    required super.style,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.rx = 0,
    this.rotation = 0,
    this.shear = 0,
    this.flipX = false,
    this.flipY = false,
  });

  final double x;
  final double y;
  final double width;
  final double height;
  final double rx;
  final double rotation;
  final double shear;
  final bool flipX;
  final bool flipY;

  @override
  String get type => 'rect';

  @override
  RectObject copyBase({
    String? id,
    String? name,
    String? layerId,
    bool? visible,
    bool? locked,
    String? clipParentId,
    String? groupParentId,
    bool clearClipParent = false,
    bool clearGroupParent = false,
    ObjectStyle? style,
  }) =>
      copyWith(
        id: id,
        name: name,
        layerId: layerId,
        visible: visible,
        locked: locked,
        clipParentId: clipParentId,
        groupParentId: groupParentId,
        clearClipParent: clearClipParent,
        clearGroupParent: clearGroupParent,
        style: style,
      );

  RectObject copyWith({
    String? id,
    String? name,
    String? layerId,
    bool? visible,
    bool? locked,
    String? clipParentId,
    String? groupParentId,
    bool clearClipParent = false,
    bool clearGroupParent = false,
    ObjectStyle? style,
    double? x,
    double? y,
    double? width,
    double? height,
    double? rx,
    double? rotation,
    double? shear,
    bool? flipX,
    bool? flipY,
  }) =>
      RectObject(
        id: id ?? this.id,
        name: name ?? this.name,
        layerId: layerId ?? this.layerId,
        visible: visible ?? this.visible,
        locked: locked ?? this.locked,
        clipParentId:
            clearClipParent ? null : (clipParentId ?? this.clipParentId),
        groupParentId:
            clearGroupParent ? null : (groupParentId ?? this.groupParentId),
        style: style ?? this.style,
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        rx: rx ?? this.rx,
        rotation: rotation ?? this.rotation,
        shear: shear ?? this.shear,
        flipX: flipX ?? this.flipX,
        flipY: flipY ?? this.flipY,
      );

  @override
  Map<String, dynamic> toJson() => {
        ...baseJson(),
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'rx': rx,
        'rotation': rotation,
        'shear': shear,
        if (flipX) 'flipX': flipX,
        if (flipY) 'flipY': flipY,
      };

  factory RectObject.fromJson(Map<String, dynamic> json) => RectObject(
        id: sanitizeExportId(json['id'] as String? ?? ''),
        name: json['name'] as String? ?? 'Rectangle',
        layerId: sanitizeExportId(json['layerId'] as String? ?? ''),
        visible: json['visible'] as bool? ?? true,
        locked: json['locked'] as bool? ?? false,
        clipParentId: sanitizeOptionalId(json['clipParentId'] as String?),
        groupParentId: sanitizeOptionalId(json['groupParentId'] as String?),
        style: ObjectStyle.fromJson(
            Map<String, dynamic>.from(json['style'] ?? const {})),
        x: (json['x'] as num?)?.toDouble() ?? 0,
        y: (json['y'] as num?)?.toDouble() ?? 0,
        width: (json['width'] as num?)?.toDouble() ?? 100,
        height: (json['height'] as num?)?.toDouble() ?? 100,
        rx: (json['rx'] as num?)?.toDouble() ?? 0,
        rotation: (json['rotation'] as num?)?.toDouble() ?? 0,
        shear: (json['shear'] as num?)?.toDouble() ?? 0,
        flipX: json['flipX'] as bool? ?? false,
        flipY: json['flipY'] as bool? ?? false,
      );
}

class EllipseObject extends VectorObject {
  const EllipseObject({
    required super.id,
    required super.name,
    required super.layerId,
    required super.visible,
    required super.locked,
    super.clipParentId,
    super.groupParentId,
    required super.style,
    required this.cx,
    required this.cy,
    required this.rx,
    required this.ry,
    this.rotation = 0,
    this.shear = 0,
    this.flipX = false,
    this.flipY = false,
  });

  final double cx;
  final double cy;
  final double rx;
  final double ry;
  final double rotation;
  final double shear;
  final bool flipX;
  final bool flipY;

  @override
  String get type => 'ellipse';

  @override
  EllipseObject copyBase({
    String? id,
    String? name,
    String? layerId,
    bool? visible,
    bool? locked,
    String? clipParentId,
    String? groupParentId,
    bool clearClipParent = false,
    bool clearGroupParent = false,
    ObjectStyle? style,
  }) =>
      copyWith(
        id: id,
        name: name,
        layerId: layerId,
        visible: visible,
        locked: locked,
        clipParentId: clipParentId,
        groupParentId: groupParentId,
        clearClipParent: clearClipParent,
        clearGroupParent: clearGroupParent,
        style: style,
      );

  EllipseObject copyWith({
    String? id,
    String? name,
    String? layerId,
    bool? visible,
    bool? locked,
    String? clipParentId,
    String? groupParentId,
    bool clearClipParent = false,
    bool clearGroupParent = false,
    ObjectStyle? style,
    double? cx,
    double? cy,
    double? rx,
    double? ry,
    double? rotation,
    double? shear,
    bool? flipX,
    bool? flipY,
  }) =>
      EllipseObject(
        id: id ?? this.id,
        name: name ?? this.name,
        layerId: layerId ?? this.layerId,
        visible: visible ?? this.visible,
        locked: locked ?? this.locked,
        clipParentId:
            clearClipParent ? null : (clipParentId ?? this.clipParentId),
        groupParentId:
            clearGroupParent ? null : (groupParentId ?? this.groupParentId),
        style: style ?? this.style,
        cx: cx ?? this.cx,
        cy: cy ?? this.cy,
        rx: rx ?? this.rx,
        ry: ry ?? this.ry,
        rotation: rotation ?? this.rotation,
        shear: shear ?? this.shear,
        flipX: flipX ?? this.flipX,
        flipY: flipY ?? this.flipY,
      );

  @override
  Map<String, dynamic> toJson() => {
        ...baseJson(),
        'cx': cx,
        'cy': cy,
        'rx': rx,
        'ry': ry,
        'rotation': rotation,
        'shear': shear,
        if (flipX) 'flipX': flipX,
        if (flipY) 'flipY': flipY,
      };

  factory EllipseObject.fromJson(Map<String, dynamic> json) =>
      EllipseObject(
        id: sanitizeExportId(json['id'] as String? ?? ''),
        name: json['name'] as String? ?? 'Ellipse',
        layerId: sanitizeExportId(json['layerId'] as String? ?? ''),
        visible: json['visible'] as bool? ?? true,
        locked: json['locked'] as bool? ?? false,
        clipParentId: sanitizeOptionalId(json['clipParentId'] as String?),
        groupParentId: sanitizeOptionalId(json['groupParentId'] as String?),
        style: ObjectStyle.fromJson(
            Map<String, dynamic>.from(json['style'] ?? const {})),
        cx: (json['cx'] as num?)?.toDouble() ?? 0,
        cy: (json['cy'] as num?)?.toDouble() ?? 0,
        rx: (json['rx'] as num?)?.toDouble() ?? 50,
        ry: (json['ry'] as num?)?.toDouble() ?? 50,
        rotation: (json['rotation'] as num?)?.toDouble() ?? 0,
        shear: (json['shear'] as num?)?.toDouble() ?? 0,
        flipX: json['flipX'] as bool? ?? false,
        flipY: json['flipY'] as bool? ?? false,
      );
}

class PolygonObject extends VectorObject {
  const PolygonObject({
    required super.id,
    required super.name,
    required super.layerId,
    required super.visible,
    required super.locked,
    super.clipParentId,
    super.groupParentId,
    required super.style,
    required this.cx,
    required this.cy,
    required this.radius,
    required this.innerRadius,
    required this.sides,
    required this.isStar,
    this.rotation = 0,
    this.shear = 0,
    this.flipX = false,
    this.flipY = false,
  });

  final double cx;
  final double cy;
  final double radius;
  final double innerRadius;
  final int sides;
  final bool isStar;
  final double rotation;
  final double shear;
  final bool flipX;
  final bool flipY;

  @override
  String get type => 'polygon';

  @override
  PolygonObject copyBase({
    String? id,
    String? name,
    String? layerId,
    bool? visible,
    bool? locked,
    String? clipParentId,
    String? groupParentId,
    bool clearClipParent = false,
    bool clearGroupParent = false,
    ObjectStyle? style,
  }) =>
      copyWith(
        id: id,
        name: name,
        layerId: layerId,
        visible: visible,
        locked: locked,
        clipParentId: clipParentId,
        groupParentId: groupParentId,
        clearClipParent: clearClipParent,
        clearGroupParent: clearGroupParent,
        style: style,
      );

  PolygonObject copyWith({
    String? id,
    String? name,
    String? layerId,
    bool? visible,
    bool? locked,
    String? clipParentId,
    String? groupParentId,
    bool clearClipParent = false,
    bool clearGroupParent = false,
    ObjectStyle? style,
    double? cx,
    double? cy,
    double? radius,
    double? innerRadius,
    int? sides,
    bool? isStar,
    double? rotation,
    double? shear,
    bool? flipX,
    bool? flipY,
  }) =>
      PolygonObject(
        id: id ?? this.id,
        name: name ?? this.name,
        layerId: layerId ?? this.layerId,
        visible: visible ?? this.visible,
        locked: locked ?? this.locked,
        clipParentId:
            clearClipParent ? null : (clipParentId ?? this.clipParentId),
        groupParentId:
            clearGroupParent ? null : (groupParentId ?? this.groupParentId),
        style: style ?? this.style,
        cx: cx ?? this.cx,
        cy: cy ?? this.cy,
        radius: radius ?? this.radius,
        innerRadius: innerRadius ?? this.innerRadius,
        sides: sides ?? this.sides,
        isStar: isStar ?? this.isStar,
        rotation: rotation ?? this.rotation,
        shear: shear ?? this.shear,
        flipX: flipX ?? this.flipX,
        flipY: flipY ?? this.flipY,
      );

  @override
  Map<String, dynamic> toJson() => {
        ...baseJson(),
        'cx': cx,
        'cy': cy,
        'radius': radius,
        'innerRadius': innerRadius,
        'sides': sides,
        'isStar': isStar,
        'rotation': rotation,
        'shear': shear,
        if (flipX) 'flipX': flipX,
        if (flipY) 'flipY': flipY,
      };

  factory PolygonObject.fromJson(Map<String, dynamic> json) => PolygonObject(
        id: sanitizeExportId(json['id'] as String? ?? ''),
        name: json['name'] as String? ?? 'Polygon',
        layerId: sanitizeExportId(json['layerId'] as String? ?? ''),
        visible: json['visible'] as bool? ?? true,
        locked: json['locked'] as bool? ?? false,
        clipParentId: sanitizeOptionalId(json['clipParentId'] as String?),
        groupParentId: sanitizeOptionalId(json['groupParentId'] as String?),
        style: ObjectStyle.fromJson(
            Map<String, dynamic>.from(json['style'] ?? const {})),
        cx: (json['cx'] as num?)?.toDouble() ?? 0,
        cy: (json['cy'] as num?)?.toDouble() ?? 0,
        radius: (json['radius'] as num?)?.toDouble() ?? 50,
        innerRadius: (json['innerRadius'] as num?)?.toDouble() ?? 25,
        sides: (json['sides'] as num?)?.toInt() ?? 5,
        isStar: json['isStar'] as bool? ?? false,
        rotation: (json['rotation'] as num?)?.toDouble() ?? 0,
        shear: (json['shear'] as num?)?.toDouble() ?? 0,
        flipX: json['flipX'] as bool? ?? false,
        flipY: json['flipY'] as bool? ?? false,
      );
}

class LineObject extends VectorObject {
  const LineObject({
    required super.id,
    required super.name,
    required super.layerId,
    required super.visible,
    required super.locked,
    super.clipParentId,
    super.groupParentId,
    required super.style,
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
  });

  final double x1;
  final double y1;
  final double x2;
  final double y2;

  @override
  String get type => 'line';

  @override
  LineObject copyBase({
    String? id,
    String? name,
    String? layerId,
    bool? visible,
    bool? locked,
    String? clipParentId,
    String? groupParentId,
    bool clearClipParent = false,
    bool clearGroupParent = false,
    ObjectStyle? style,
  }) =>
      copyWith(
        id: id,
        name: name,
        layerId: layerId,
        visible: visible,
        locked: locked,
        clipParentId: clipParentId,
        groupParentId: groupParentId,
        clearClipParent: clearClipParent,
        clearGroupParent: clearGroupParent,
        style: style,
      );

  LineObject copyWith({
    String? id,
    String? name,
    String? layerId,
    bool? visible,
    bool? locked,
    String? clipParentId,
    String? groupParentId,
    bool clearClipParent = false,
    bool clearGroupParent = false,
    ObjectStyle? style,
    double? x1,
    double? y1,
    double? x2,
    double? y2,
  }) =>
      LineObject(
        id: id ?? this.id,
        name: name ?? this.name,
        layerId: layerId ?? this.layerId,
        visible: visible ?? this.visible,
        locked: locked ?? this.locked,
        clipParentId:
            clearClipParent ? null : (clipParentId ?? this.clipParentId),
        groupParentId:
            clearGroupParent ? null : (groupParentId ?? this.groupParentId),
        style: style ?? this.style,
        x1: x1 ?? this.x1,
        y1: y1 ?? this.y1,
        x2: x2 ?? this.x2,
        y2: y2 ?? this.y2,
      );

  @override
  Map<String, dynamic> toJson() => {
        ...baseJson(),
        'x1': x1,
        'y1': y1,
        'x2': x2,
        'y2': y2,
      };

  factory LineObject.fromJson(Map<String, dynamic> json) => LineObject(
        id: sanitizeExportId(json['id'] as String? ?? ''),
        name: json['name'] as String? ?? 'Line',
        layerId: sanitizeExportId(json['layerId'] as String? ?? ''),
        visible: json['visible'] as bool? ?? true,
        locked: json['locked'] as bool? ?? false,
        clipParentId: sanitizeOptionalId(json['clipParentId'] as String?),
        groupParentId: sanitizeOptionalId(json['groupParentId'] as String?),
        style: ObjectStyle.fromJson(
            Map<String, dynamic>.from(json['style'] ?? const {})),
        x1: (json['x1'] as num?)?.toDouble() ?? 0,
        y1: (json['y1'] as num?)?.toDouble() ?? 0,
        x2: (json['x2'] as num?)?.toDouble() ?? 100,
        y2: (json['y2'] as num?)?.toDouble() ?? 0,
      );
}

class TextObject extends VectorObject {
  const TextObject({
    required super.id,
    required super.name,
    required super.layerId,
    required super.visible,
    required super.locked,
    super.clipParentId,
    super.groupParentId,
    required super.style,
    required this.textMode,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.rotation = 0,
    required this.content,
    required this.fontFamily,
    required this.fontSize,
    required this.fontWeight,
    required this.fontStyle,
    required this.textAlign,
    required this.lineHeight,
    required this.letterSpacing,
    required this.padding,
    required this.frameFillEnabled,
    required this.frameFillColor,
    required this.frameFillOpacity,
    required this.frameStrokeEnabled,
    required this.frameStrokeColor,
    required this.frameStrokeWidth,
    required this.frameRadius,
    this.shear = 0,
    this.flipX = false,
    this.flipY = false,
    this.followPathId,
    this.followPathOffset = 0,
  });

  final TextMode textMode;
  final double x;
  final double y;
  final double width;
  final double height;
  final double rotation;
  final double shear;
  final bool flipX;
  final bool flipY;
  final String? followPathId;
  final double followPathOffset;
  final String content;
  final String fontFamily;
  final double fontSize;
  final String fontWeight;
  final TextFontStyle fontStyle;
  final TextAlignType textAlign;
  final double lineHeight;
  final double letterSpacing;
  final double padding;
  final bool frameFillEnabled;
  final String frameFillColor;
  final double frameFillOpacity;
  final bool frameStrokeEnabled;
  final String frameStrokeColor;
  final double frameStrokeWidth;
  final double frameRadius;

  @override
  String get type => 'text';

  @override
  TextObject copyBase({
    String? id,
    String? name,
    String? layerId,
    bool? visible,
    bool? locked,
    String? clipParentId,
    String? groupParentId,
    bool clearClipParent = false,
    bool clearGroupParent = false,
    ObjectStyle? style,
  }) =>
      copyWith(
        id: id,
        name: name,
        layerId: layerId,
        visible: visible,
        locked: locked,
        clipParentId: clipParentId,
        groupParentId: groupParentId,
        clearClipParent: clearClipParent,
        clearGroupParent: clearGroupParent,
        style: style,
      );

  TextObject copyWith({
    String? id,
    String? name,
    String? layerId,
    bool? visible,
    bool? locked,
    String? clipParentId,
    String? groupParentId,
    bool clearClipParent = false,
    bool clearGroupParent = false,
    ObjectStyle? style,
    TextMode? textMode,
    double? x,
    double? y,
    double? width,
    double? height,
    double? rotation,
    String? content,
    String? fontFamily,
    double? fontSize,
    String? fontWeight,
    TextFontStyle? fontStyle,
    TextAlignType? textAlign,
    double? lineHeight,
    double? letterSpacing,
    double? padding,
    bool? frameFillEnabled,
    String? frameFillColor,
    double? frameFillOpacity,
    bool? frameStrokeEnabled,
    String? frameStrokeColor,
    double? frameStrokeWidth,
    double? frameRadius,
    double? shear,
    bool? flipX,
    bool? flipY,
    String? followPathId,
    double? followPathOffset,
    bool clearFollowPath = false,
  }) =>
      TextObject(
        id: id ?? this.id,
        name: name ?? this.name,
        layerId: layerId ?? this.layerId,
        visible: visible ?? this.visible,
        locked: locked ?? this.locked,
        clipParentId:
            clearClipParent ? null : (clipParentId ?? this.clipParentId),
        groupParentId:
            clearGroupParent ? null : (groupParentId ?? this.groupParentId),
        style: style ?? this.style,
        textMode: textMode ?? this.textMode,
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        rotation: rotation ?? this.rotation,
        shear: shear ?? this.shear,
        flipX: flipX ?? this.flipX,
        flipY: flipY ?? this.flipY,
        followPathId: clearFollowPath
            ? null
            : (followPathId ?? this.followPathId),
        followPathOffset: followPathOffset ?? this.followPathOffset,
        content: content ?? this.content,
        fontFamily: fontFamily ?? this.fontFamily,
        fontSize: fontSize ?? this.fontSize,
        fontWeight: fontWeight ?? this.fontWeight,
        fontStyle: fontStyle ?? this.fontStyle,
        textAlign: textAlign ?? this.textAlign,
        lineHeight: lineHeight ?? this.lineHeight,
        letterSpacing: letterSpacing ?? this.letterSpacing,
        padding: padding ?? this.padding,
        frameFillEnabled: frameFillEnabled ?? this.frameFillEnabled,
        frameFillColor: frameFillColor ?? this.frameFillColor,
        frameFillOpacity: frameFillOpacity ?? this.frameFillOpacity,
        frameStrokeEnabled: frameStrokeEnabled ?? this.frameStrokeEnabled,
        frameStrokeColor: frameStrokeColor ?? this.frameStrokeColor,
        frameStrokeWidth: frameStrokeWidth ?? this.frameStrokeWidth,
        frameRadius: frameRadius ?? this.frameRadius,
      );

  @override
  Map<String, dynamic> toJson() => {
        ...baseJson(),
        'textMode': textMode.name,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'rotation': rotation,
        'content': content,
        'fontFamily': fontFamily,
        'fontSize': fontSize,
        'fontWeight': fontWeight,
        'fontStyle': fontStyle.name,
        'textAlign': textAlign.name,
        'lineHeight': lineHeight,
        'letterSpacing': letterSpacing,
        'padding': padding,
        'frameFillEnabled': frameFillEnabled,
        'frameFillColor': frameFillColor,
        'frameFillOpacity': frameFillOpacity,
        'frameStrokeEnabled': frameStrokeEnabled,
        'frameStrokeColor': frameStrokeColor,
        'frameStrokeWidth': frameStrokeWidth,
        'frameRadius': frameRadius,
        'shear': shear,
        if (flipX) 'flipX': flipX,
        if (flipY) 'flipY': flipY,
        if (followPathId != null) ...{
          'followPathId': followPathId,
          'followPathOffset': followPathOffset,
        },
      };

  factory TextObject.fromJson(Map<String, dynamic> json) => TextObject(
        id: sanitizeExportId(json['id'] as String? ?? ''),
        name: json['name'] as String? ?? 'Text',
        layerId: sanitizeExportId(json['layerId'] as String? ?? ''),
        visible: json['visible'] as bool? ?? true,
        locked: json['locked'] as bool? ?? false,
        clipParentId: sanitizeOptionalId(json['clipParentId'] as String?),
        groupParentId: sanitizeOptionalId(json['groupParentId'] as String?),
        style: ObjectStyle.fromJson(
            Map<String, dynamic>.from(json['style'] ?? const {})),
        textMode: json['textMode'] == 'frame' ? TextMode.frame : TextMode.point,
        x: (json['x'] as num?)?.toDouble() ?? 0,
        y: (json['y'] as num?)?.toDouble() ?? 0,
        width: (json['width'] as num?)?.toDouble() ?? 200,
        height: (json['height'] as num?)?.toDouble() ?? 80,
        rotation: (json['rotation'] as num?)?.toDouble() ?? 0,
        content: json['content'] as String? ?? '',
        fontFamily: sanitizeFontFamily(json['fontFamily'] as String?),
        fontSize: (json['fontSize'] as num?)?.toDouble() ?? 44,
        fontWeight: sanitizeFontWeight(json['fontWeight'] as String?),
        fontStyle: json['fontStyle'] == 'italic'
            ? TextFontStyle.italic
            : TextFontStyle.normal,
        textAlign: TextAlignType.values.firstWhere(
          (a) => a.name == json['textAlign'],
          orElse: () => TextAlignType.left,
        ),
        lineHeight: (json['lineHeight'] as num?)?.toDouble() ?? 1.25,
        letterSpacing: (json['letterSpacing'] as num?)?.toDouble() ?? 0,
        padding: (json['padding'] as num?)?.toDouble() ?? 16,
        frameFillEnabled: json['frameFillEnabled'] as bool? ?? true,
        frameFillColor: sanitizeColor(json['frameFillColor'] as String?, fallback: '#1E293B'),
        frameFillOpacity: (json['frameFillOpacity'] as num?)?.toDouble() ?? 0.72,
        frameStrokeEnabled: json['frameStrokeEnabled'] as bool? ?? true,
        frameStrokeColor: sanitizeColor(json['frameStrokeColor'] as String?, fallback: '#4F7DF3'),
        frameStrokeWidth: (json['frameStrokeWidth'] as num?)?.toDouble() ?? 2,
        frameRadius: (json['frameRadius'] as num?)?.toDouble() ?? 12,
        shear: (json['shear'] as num?)?.toDouble() ?? 0,
        flipX: json['flipX'] as bool? ?? false,
        flipY: json['flipY'] as bool? ?? false,
        followPathId: sanitizeOptionalId(json['followPathId'] as String?),
        followPathOffset: (json['followPathOffset'] as num?)?.toDouble() ?? 0,
      );
}

class ButtonObject extends VectorObject {
  const ButtonObject({
    required super.id,
    required super.name,
    required super.layerId,
    required super.visible,
    required super.locked,
    super.clipParentId,
    super.groupParentId,
    required super.style,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.rotation = 0,
    this.shear = 0,
    this.flipX = false,
    this.flipY = false,
    this.content = 'Button',
    this.fontFamily = '"Plus Jakarta Sans", sans-serif',
    this.fontSize = 18,
    this.fontWeight = '600',
    this.fontStyle = TextFontStyle.normal,
    this.textAlign = TextAlignType.center,
    this.lineHeight = 1.2,
    this.letterSpacing = 0,
    this.padding = 20,
    this.cornerRadius = 12,
    this.textColor = '#FFFFFF',
  });

  final double x;
  final double y;
  final double width;
  final double height;
  final double rotation;
  final double shear;
  final bool flipX;
  final bool flipY;
  final String content;
  final String fontFamily;
  final double fontSize;
  final String fontWeight;
  final TextFontStyle fontStyle;
  final TextAlignType textAlign;
  final double lineHeight;
  final double letterSpacing;
  final double padding;
  final double cornerRadius;
  final String textColor;

  @override
  String get type => 'button';

  @override
  ButtonObject copyBase({
    String? id,
    String? name,
    String? layerId,
    bool? visible,
    bool? locked,
    String? clipParentId,
    String? groupParentId,
    bool clearClipParent = false,
    bool clearGroupParent = false,
    ObjectStyle? style,
  }) =>
      copyWith(
        id: id,
        name: name,
        layerId: layerId,
        visible: visible,
        locked: locked,
        clipParentId: clipParentId,
        groupParentId: groupParentId,
        clearClipParent: clearClipParent,
        clearGroupParent: clearGroupParent,
        style: style,
      );

  ButtonObject copyWith({
    String? id,
    String? name,
    String? layerId,
    bool? visible,
    bool? locked,
    String? clipParentId,
    String? groupParentId,
    bool clearClipParent = false,
    bool clearGroupParent = false,
    ObjectStyle? style,
    double? x,
    double? y,
    double? width,
    double? height,
    double? rotation,
    double? shear,
    bool? flipX,
    bool? flipY,
    String? content,
    String? fontFamily,
    double? fontSize,
    String? fontWeight,
    TextFontStyle? fontStyle,
    TextAlignType? textAlign,
    double? lineHeight,
    double? letterSpacing,
    double? padding,
    double? cornerRadius,
    String? textColor,
  }) =>
      ButtonObject(
        id: id ?? this.id,
        name: name ?? this.name,
        layerId: layerId ?? this.layerId,
        visible: visible ?? this.visible,
        locked: locked ?? this.locked,
        clipParentId:
            clearClipParent ? null : (clipParentId ?? this.clipParentId),
        groupParentId:
            clearGroupParent ? null : (groupParentId ?? this.groupParentId),
        style: style ?? this.style,
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        rotation: rotation ?? this.rotation,
        shear: shear ?? this.shear,
        flipX: flipX ?? this.flipX,
        flipY: flipY ?? this.flipY,
        content: content ?? this.content,
        fontFamily: fontFamily ?? this.fontFamily,
        fontSize: fontSize ?? this.fontSize,
        fontWeight: fontWeight ?? this.fontWeight,
        fontStyle: fontStyle ?? this.fontStyle,
        textAlign: textAlign ?? this.textAlign,
        lineHeight: lineHeight ?? this.lineHeight,
        letterSpacing: letterSpacing ?? this.letterSpacing,
        padding: padding ?? this.padding,
        cornerRadius: cornerRadius ?? this.cornerRadius,
        textColor: textColor ?? this.textColor,
      );

  @override
  Map<String, dynamic> toJson() => {
        ...baseJson(),
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'rotation': rotation,
        'shear': shear,
        if (flipX) 'flipX': flipX,
        if (flipY) 'flipY': flipY,
        'content': content,
        'fontFamily': fontFamily,
        'fontSize': fontSize,
        'fontWeight': fontWeight,
        'fontStyle': fontStyle.name,
        'textAlign': textAlign.name,
        'lineHeight': lineHeight,
        'letterSpacing': letterSpacing,
        'padding': padding,
        'cornerRadius': cornerRadius,
        'textColor': textColor,
      };

  factory ButtonObject.fromJson(Map<String, dynamic> json) => ButtonObject(
        id: sanitizeExportId(json['id'] as String? ?? ''),
        name: json['name'] as String? ?? 'Button',
        layerId: sanitizeExportId(json['layerId'] as String? ?? ''),
        visible: json['visible'] as bool? ?? true,
        locked: json['locked'] as bool? ?? false,
        clipParentId: sanitizeOptionalId(json['clipParentId'] as String?),
        groupParentId: sanitizeOptionalId(json['groupParentId'] as String?),
        style: ObjectStyle.fromJson(
          Map<String, dynamic>.from(json['style'] ?? const {}),
        ),
        x: (json['x'] as num?)?.toDouble() ?? 0,
        y: (json['y'] as num?)?.toDouble() ?? 0,
        width: (json['width'] as num?)?.toDouble() ?? 180,
        height: (json['height'] as num?)?.toDouble() ?? 64,
        rotation: (json['rotation'] as num?)?.toDouble() ?? 0,
        shear: (json['shear'] as num?)?.toDouble() ?? 0,
        flipX: json['flipX'] as bool? ?? false,
        flipY: json['flipY'] as bool? ?? false,
        content: json['content'] as String? ?? 'Button',
        fontFamily: sanitizeFontFamily(json['fontFamily'] as String?),
        fontSize: (json['fontSize'] as num?)?.toDouble() ?? 18,
        fontWeight: sanitizeFontWeight(json['fontWeight'] as String?),
        fontStyle: json['fontStyle'] == 'italic'
            ? TextFontStyle.italic
            : TextFontStyle.normal,
        textAlign: TextAlignType.values.firstWhere(
          (a) => a.name == json['textAlign'],
          orElse: () => TextAlignType.center,
        ),
        lineHeight: (json['lineHeight'] as num?)?.toDouble() ?? 1.2,
        letterSpacing: (json['letterSpacing'] as num?)?.toDouble() ?? 0,
        padding: (json['padding'] as num?)?.toDouble() ?? 20,
        cornerRadius: (json['cornerRadius'] as num?)?.toDouble() ?? 12,
        textColor: sanitizeColor(
          json['textColor'] as String?,
          fallback: '#FFFFFF',
        ),
      );
}

class ConnectorObject extends VectorObject {
  const ConnectorObject({
    required super.id,
    required super.name,
    required super.layerId,
    required super.visible,
    required super.locked,
    super.clipParentId,
    super.groupParentId,
    required super.style,
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    this.route = ConnectorRoute.straight,
    this.direction = ConnectorDirection.end,
    this.tip = ConnectorTip.arrow,
    this.tipSize = 16,
    this.cornerRadius = 18,
  });

  final double x1;
  final double y1;
  final double x2;
  final double y2;
  final ConnectorRoute route;
  final ConnectorDirection direction;
  final ConnectorTip tip;
  final double tipSize;
  final double cornerRadius;

  @override
  String get type => 'connector';

  @override
  ConnectorObject copyBase({
    String? id,
    String? name,
    String? layerId,
    bool? visible,
    bool? locked,
    String? clipParentId,
    String? groupParentId,
    bool clearClipParent = false,
    bool clearGroupParent = false,
    ObjectStyle? style,
  }) =>
      copyWith(
        id: id,
        name: name,
        layerId: layerId,
        visible: visible,
        locked: locked,
        clipParentId: clipParentId,
        groupParentId: groupParentId,
        clearClipParent: clearClipParent,
        clearGroupParent: clearGroupParent,
        style: style,
      );

  ConnectorObject copyWith({
    String? id,
    String? name,
    String? layerId,
    bool? visible,
    bool? locked,
    String? clipParentId,
    String? groupParentId,
    bool clearClipParent = false,
    bool clearGroupParent = false,
    ObjectStyle? style,
    double? x1,
    double? y1,
    double? x2,
    double? y2,
    ConnectorRoute? route,
    ConnectorDirection? direction,
    ConnectorTip? tip,
    double? tipSize,
    double? cornerRadius,
  }) =>
      ConnectorObject(
        id: id ?? this.id,
        name: name ?? this.name,
        layerId: layerId ?? this.layerId,
        visible: visible ?? this.visible,
        locked: locked ?? this.locked,
        clipParentId:
            clearClipParent ? null : (clipParentId ?? this.clipParentId),
        groupParentId:
            clearGroupParent ? null : (groupParentId ?? this.groupParentId),
        style: style ?? this.style,
        x1: x1 ?? this.x1,
        y1: y1 ?? this.y1,
        x2: x2 ?? this.x2,
        y2: y2 ?? this.y2,
        route: route ?? this.route,
        direction: direction ?? this.direction,
        tip: tip ?? this.tip,
        tipSize: tipSize ?? this.tipSize,
        cornerRadius: cornerRadius ?? this.cornerRadius,
      );

  @override
  Map<String, dynamic> toJson() => {
        ...baseJson(),
        'x1': x1,
        'y1': y1,
        'x2': x2,
        'y2': y2,
        'route': route.name,
        'direction': direction.name,
        'tip': tip.name,
        'tipSize': tipSize,
        'cornerRadius': cornerRadius,
      };

  factory ConnectorObject.fromJson(Map<String, dynamic> json) =>
      ConnectorObject(
        id: sanitizeExportId(json['id'] as String? ?? ''),
        name: json['name'] as String? ?? 'Connector Arrow',
        layerId: sanitizeExportId(json['layerId'] as String? ?? ''),
        visible: json['visible'] as bool? ?? true,
        locked: json['locked'] as bool? ?? false,
        clipParentId: sanitizeOptionalId(json['clipParentId'] as String?),
        groupParentId: sanitizeOptionalId(json['groupParentId'] as String?),
        style: ObjectStyle.fromJson(
          Map<String, dynamic>.from(json['style'] ?? const {}),
        ),
        x1: (json['x1'] as num?)?.toDouble() ?? 0,
        y1: (json['y1'] as num?)?.toDouble() ?? 0,
        x2: (json['x2'] as num?)?.toDouble() ?? 100,
        y2: (json['y2'] as num?)?.toDouble() ?? 0,
        route: ConnectorRoute.values.firstWhere(
          (r) => r.name == json['route'],
          orElse: () => ConnectorRoute.straight,
        ),
        direction: ConnectorDirection.values.firstWhere(
          (d) => d.name == json['direction'],
          orElse: () => ConnectorDirection.end,
        ),
        tip: ConnectorTip.values.firstWhere(
          (t) => t.name == json['tip'],
          orElse: () => ConnectorTip.arrow,
        ),
        tipSize: (json['tipSize'] as num?)?.toDouble() ?? 16,
        cornerRadius: (json['cornerRadius'] as num?)?.toDouble() ?? 18,
      );
}

class ImageObject extends VectorObject {
  const ImageObject({
    required super.id,
    required super.name,
    required super.layerId,
    required super.visible,
    required super.locked,
    super.clipParentId,
    super.groupParentId,
    required super.style,
    required this.src,
    required this.naturalWidth,
    required this.naturalHeight,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.rotation = 0,
    this.shear = 0,
    this.cornerRadius = 0,
    this.aspectLocked = true,
    this.fitMode = ImageFitMode.contain,
    this.flipX = false,
    this.flipY = false,
  });

  final String src;
  final double naturalWidth;
  final double naturalHeight;
  final double x;
  final double y;
  final double width;
  final double height;
  final double rotation;
  final double shear;
  final double cornerRadius;
  final bool aspectLocked;
  final ImageFitMode fitMode;
  final bool flipX;
  final bool flipY;

  @override
  String get type => 'image';

  @override
  ImageObject copyBase({
    String? id,
    String? name,
    String? layerId,
    bool? visible,
    bool? locked,
    String? clipParentId,
    String? groupParentId,
    bool clearClipParent = false,
    bool clearGroupParent = false,
    ObjectStyle? style,
  }) =>
      copyWith(
        id: id,
        name: name,
        layerId: layerId,
        visible: visible,
        locked: locked,
        clipParentId: clipParentId,
        groupParentId: groupParentId,
        clearClipParent: clearClipParent,
        clearGroupParent: clearGroupParent,
        style: style,
      );

  ImageObject copyWith({
    String? id,
    String? name,
    String? layerId,
    bool? visible,
    bool? locked,
    String? clipParentId,
    String? groupParentId,
    bool clearClipParent = false,
    bool clearGroupParent = false,
    ObjectStyle? style,
    String? src,
    double? naturalWidth,
    double? naturalHeight,
    double? x,
    double? y,
    double? width,
    double? height,
    double? rotation,
    double? shear,
    double? cornerRadius,
    bool? aspectLocked,
    ImageFitMode? fitMode,
    bool? flipX,
    bool? flipY,
  }) =>
      ImageObject(
        id: id ?? this.id,
        name: name ?? this.name,
        layerId: layerId ?? this.layerId,
        visible: visible ?? this.visible,
        locked: locked ?? this.locked,
        clipParentId:
            clearClipParent ? null : (clipParentId ?? this.clipParentId),
        groupParentId:
            clearGroupParent ? null : (groupParentId ?? this.groupParentId),
        style: style ?? this.style,
        src: src ?? this.src,
        naturalWidth: naturalWidth ?? this.naturalWidth,
        naturalHeight: naturalHeight ?? this.naturalHeight,
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        rotation: rotation ?? this.rotation,
        shear: shear ?? this.shear,
        cornerRadius: cornerRadius ?? this.cornerRadius,
        aspectLocked: aspectLocked ?? this.aspectLocked,
        fitMode: fitMode ?? this.fitMode,
        flipX: flipX ?? this.flipX,
        flipY: flipY ?? this.flipY,
      );

  @override
  Map<String, dynamic> toJson() => {
        ...baseJson(),
        'src': src,
        'naturalWidth': naturalWidth,
        'naturalHeight': naturalHeight,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'rotation': rotation,
        'shear': shear,
        'cornerRadius': cornerRadius,
        'aspectLocked': aspectLocked,
        'fitMode': fitMode.name,
        if (flipX) 'flipX': flipX,
        if (flipY) 'flipY': flipY,
      };

  factory ImageObject.fromJson(Map<String, dynamic> json) => ImageObject(
        id: sanitizeExportId(json['id'] as String? ?? ''),
        name: json['name'] as String? ?? 'Image',
        layerId: sanitizeExportId(json['layerId'] as String? ?? ''),
        visible: json['visible'] as bool? ?? true,
        locked: json['locked'] as bool? ?? false,
        clipParentId: sanitizeOptionalId(json['clipParentId'] as String?),
        groupParentId: sanitizeOptionalId(json['groupParentId'] as String?),
        style: ObjectStyle.fromJson(
            Map<String, dynamic>.from(json['style'] ?? const {})),
        src: sanitizeImageSrc(json['src'] as String?),
        naturalWidth: (json['naturalWidth'] as num?)?.toDouble() ?? 100,
        naturalHeight: (json['naturalHeight'] as num?)?.toDouble() ?? 100,
        x: (json['x'] as num?)?.toDouble() ?? 0,
        y: (json['y'] as num?)?.toDouble() ?? 0,
        width: (json['width'] as num?)?.toDouble() ?? 100,
        height: (json['height'] as num?)?.toDouble() ?? 100,
        rotation: (json['rotation'] as num?)?.toDouble() ?? 0,
        shear: (json['shear'] as num?)?.toDouble() ?? 0,
        cornerRadius: (json['cornerRadius'] as num?)?.toDouble() ?? 0,
        aspectLocked: json['aspectLocked'] as bool? ?? true,
        fitMode: ImageFitMode.values.firstWhere(
          (f) => f.name == json['fitMode'],
          orElse: () => ImageFitMode.contain,
        ),
        flipX: json['flipX'] as bool? ?? false,
        flipY: json['flipY'] as bool? ?? false,
      );
}

class GroupObject extends VectorObject {
  const GroupObject({
    required super.id,
    required super.name,
    required super.layerId,
    required super.visible,
    required super.locked,
    super.clipParentId,
    super.groupParentId,
    required super.style,
  });

  @override
  String get type => 'group';

  @override
  GroupObject copyBase({
    String? id,
    String? name,
    String? layerId,
    bool? visible,
    bool? locked,
    String? clipParentId,
    String? groupParentId,
    bool clearClipParent = false,
    bool clearGroupParent = false,
    ObjectStyle? style,
  }) =>
      GroupObject(
        id: id ?? this.id,
        name: name ?? this.name,
        layerId: layerId ?? this.layerId,
        visible: visible ?? this.visible,
        locked: locked ?? this.locked,
        clipParentId:
            clearClipParent ? null : (clipParentId ?? this.clipParentId),
        groupParentId:
            clearGroupParent ? null : (groupParentId ?? this.groupParentId),
        style: style ?? this.style,
      );

  @override
  Map<String, dynamic> toJson() => baseJson();

  factory GroupObject.fromJson(Map<String, dynamic> json) => GroupObject(
        id: sanitizeExportId(json['id'] as String? ?? ''),
        name: json['name'] as String? ?? 'Group',
        layerId: sanitizeExportId(json['layerId'] as String? ?? ''),
        visible: json['visible'] as bool? ?? true,
        locked: json['locked'] as bool? ?? false,
        clipParentId: sanitizeOptionalId(json['clipParentId'] as String?),
        groupParentId: sanitizeOptionalId(json['groupParentId'] as String?),
        style: ObjectStyle.fromJson(
            Map<String, dynamic>.from(json['style'] ?? const {})),
      );
}

class Layer {
  const Layer({
    required this.id,
    required this.name,
    this.visible = true,
    this.locked = false,
    this.opacity = 1,
    this.blendMode = BlendModeType.normal,
  });

  final String id;
  final String name;
  final bool visible;
  final bool locked;
  final double opacity;
  final BlendModeType blendMode;

  Layer copyWith({
    String? id,
    String? name,
    bool? visible,
    bool? locked,
    double? opacity,
    BlendModeType? blendMode,
  }) =>
      Layer(
        id: id ?? this.id,
        name: name ?? this.name,
        visible: visible ?? this.visible,
        locked: locked ?? this.locked,
        opacity: opacity ?? this.opacity,
        blendMode: blendMode ?? this.blendMode,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'visible': visible,
        'locked': locked,
        'opacity': opacity,
        'blendMode': blendModeNames[blendMode],
      };

  factory Layer.fromJson(Map<String, dynamic> json) => Layer(
        id: sanitizeExportId(json['id'] as String? ?? ''),
        name: json['name'] as String? ?? 'Layer',
        visible: json['visible'] as bool? ?? true,
        locked: json['locked'] as bool? ?? false,
        opacity: (json['opacity'] as num?)?.toDouble() ?? 1,
        blendMode: parseBlendMode(json['blendMode'] as String?),
      );
}

enum LengthUnit { px, dp, cm, mm, inch }

enum RotationUnit { deg, rad }

class Artboard {
  const Artboard({
    required this.width,
    required this.height,
    required this.backgroundColor,
    required this.transparentBackground,
    this.unit = LengthUnit.px,
    this.dpi = 300,
    this.rotationUnit = RotationUnit.deg,
  });

  final double width;
  final double height;
  final String backgroundColor;
  final bool transparentBackground;
  final LengthUnit unit;
  final double dpi;
  final RotationUnit rotationUnit;

  Artboard copyWith({
    double? width,
    double? height,
    String? backgroundColor,
    bool? transparentBackground,
    LengthUnit? unit,
    double? dpi,
    RotationUnit? rotationUnit,
  }) =>
      Artboard(
        width: width ?? this.width,
        height: height ?? this.height,
        backgroundColor: backgroundColor ?? this.backgroundColor,
        transparentBackground:
            transparentBackground ?? this.transparentBackground,
        unit: unit ?? this.unit,
        dpi: dpi ?? this.dpi,
        rotationUnit: rotationUnit ?? this.rotationUnit,
      );

  Map<String, dynamic> toJson() => {
        'width': width,
        'height': height,
        'backgroundColor': backgroundColor,
        'transparentBackground': transparentBackground,
        'unit': switch (unit) {
          LengthUnit.inch => 'in',
          _ => unit.name,
        },
        'dpi': dpi,
        'rotationUnit': rotationUnit.name,
      };

  factory Artboard.fromJson(Map<String, dynamic> json) => Artboard(
        width: (json['width'] as num?)?.toDouble() ?? 1080,
        height: (json['height'] as num?)?.toDouble() ?? 760,
        backgroundColor: sanitizeColor(json['backgroundColor'] as String?, fallback: '#FFFFFF'),
        transparentBackground: json['transparentBackground'] as bool? ?? false,
        unit: parseLengthUnit(json['unit'] as String?),
        dpi: (json['dpi'] as num?)?.toDouble() ?? 300,
        rotationUnit: parseRotationUnit(json['rotationUnit'] as String?),
      );
}

LengthUnit parseLengthUnit(String? value) {
  switch (value) {
    case 'dp':
      return LengthUnit.dp;
    case 'cm':
      return LengthUnit.cm;
    case 'mm':
      return LengthUnit.mm;
    case 'in':
    case 'inch':
      return LengthUnit.inch;
    case 'px':
    default:
      return LengthUnit.px;
  }
}

RotationUnit parseRotationUnit(String? value) {
  switch (value) {
    case 'rad':
    case 'radian':
    case 'radians':
      return RotationUnit.rad;
    case 'deg':
    case 'degree':
    case 'degrees':
    default:
      return RotationUnit.deg;
  }
}

class Guide {
  const Guide({
    required this.id,
    required this.position,
    required this.vertical,
  });

  final String id;
  final double position;
  final bool vertical;

  Guide copyWith({String? id, double? position, bool? vertical}) => Guide(
        id: id ?? this.id,
        position: position ?? this.position,
        vertical: vertical ?? this.vertical,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'position': position,
        'vertical': vertical,
      };

  factory Guide.fromJson(Map<String, dynamic> json) => Guide(
        id: sanitizeExportId(json['id'] as String? ?? ''),
        position: (json['position'] as num?)?.toDouble() ?? 0,
        vertical: json['vertical'] as bool? ?? true,
      );
}

class ColorPalette {
  const ColorPalette({
    required this.id,
    required this.name,
    required this.preset,
    required this.baseColor,
    required this.colors,
  });

  final String id;
  final String name;
  final String preset;
  final String baseColor;
  final List<String> colors;

  ColorPalette copyWith({
    String? id,
    String? name,
    String? preset,
    String? baseColor,
    List<String>? colors,
  }) =>
      ColorPalette(
        id: id ?? this.id,
        name: name ?? this.name,
        preset: preset ?? this.preset,
        baseColor: baseColor ?? this.baseColor,
        colors: colors ?? this.colors,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'preset': preset,
        'baseColor': baseColor,
        'colors': colors,
      };

  factory ColorPalette.fromJson(Map<String, dynamic> json) => ColorPalette(
        id: sanitizeExportId(json['id'] as String? ?? ''),
        name: json['name'] as String? ?? 'Palette',
        preset: json['preset'] as String? ?? 'custom',
        baseColor: sanitizeColor(json['baseColor'] as String?, fallback: '#4F7DF3'),
        colors: ((json['colors'] as List?) ?? const [])
            .whereType<String>()
            .map((color) => sanitizeColor(color))
            .toList(),
      );
}

class AssetAttribution {
  const AssetAttribution({
    required this.id,
    required this.creditLine,
    this.title = '',
    this.creator = '',
    this.license = '',
    this.licenseUrl = '',
    this.sourceUrl = '',
    this.kind = 'asset',
    this.pageId,
    this.objectId,
  });

  final String id;
  final String creditLine;
  final String title;
  final String creator;
  final String license;
  final String licenseUrl;
  final String sourceUrl;
  final String kind;
  final String? pageId;
  final String? objectId;

  AssetAttribution copyWith({
    String? id,
    String? creditLine,
    String? title,
    String? creator,
    String? license,
    String? licenseUrl,
    String? sourceUrl,
    String? kind,
    String? pageId,
    String? objectId,
  }) =>
      AssetAttribution(
        id: id ?? this.id,
        creditLine: creditLine ?? this.creditLine,
        title: title ?? this.title,
        creator: creator ?? this.creator,
        license: license ?? this.license,
        licenseUrl: licenseUrl ?? this.licenseUrl,
        sourceUrl: sourceUrl ?? this.sourceUrl,
        kind: kind ?? this.kind,
        pageId: pageId ?? this.pageId,
        objectId: objectId ?? this.objectId,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'creditLine': creditLine,
        'title': title,
        'creator': creator,
        'license': license,
        'licenseUrl': licenseUrl,
        'sourceUrl': sourceUrl,
        'kind': kind,
        if (pageId != null) 'pageId': pageId,
        if (objectId != null) 'objectId': objectId,
      };

  factory AssetAttribution.fromJson(Map<String, dynamic> json) =>
      AssetAttribution(
        id: sanitizeExportId(json['id'] as String? ?? ''),
        creditLine: json['creditLine'] as String? ?? '',
        title: json['title'] as String? ?? '',
        creator: json['creator'] as String? ?? '',
        license: json['license'] as String? ?? '',
        licenseUrl: _sanitizeAttributionUrl(json['licenseUrl'] as String?),
        sourceUrl: _sanitizeAttributionUrl(json['sourceUrl'] as String?),
        kind: json['kind'] as String? ?? 'asset',
        pageId: sanitizeOptionalId(json['pageId'] as String?),
        objectId: sanitizeOptionalId(json['objectId'] as String?),
      );
}

String _sanitizeAttributionUrl(String? raw) {
  final value = raw?.trim() ?? '';
  if (value.isEmpty) return '';
  final uri = Uri.tryParse(value);
  if (uri == null || uri.scheme.toLowerCase() != 'https' && uri.scheme.toLowerCase() != 'http') {
    return '';
  }
  return value;
}

class DocumentPage {
  const DocumentPage({
    required this.id,
    required this.name,
    required this.artboard,
    required this.layers,
    required this.objects,
    this.guides = const [],
  });

  final String id;
  final String name;
  final Artboard artboard;
  final List<Layer> layers;
  final List<VectorObject> objects;
  final List<Guide> guides;

  DocumentPage copyWith({
    String? id,
    String? name,
    Artboard? artboard,
    List<Layer>? layers,
    List<VectorObject>? objects,
    List<Guide>? guides,
  }) =>
      DocumentPage(
        id: id ?? this.id,
        name: name ?? this.name,
        artboard: artboard ?? this.artboard,
        layers: layers ?? this.layers,
        objects: objects ?? this.objects,
        guides: guides ?? this.guides,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'artboard': artboard.toJson(),
        'layers': layers.map((l) => l.toJson()).toList(),
        'objects': objects.map((o) => o.toJson()).toList(),
        if (guides.isNotEmpty)
          'guides': guides.map((g) => g.toJson()).toList(),
      };

  factory DocumentPage.fromJson(Map<String, dynamic> json) => DocumentPage(
        id: sanitizeExportId(json['id'] as String? ?? 'page-1'),
        name: json['name'] as String? ?? 'Page 1',
        artboard: Artboard.fromJson(
          Map<String, dynamic>.from(json['artboard'] ?? const {}),
        ),
        layers: ((json['layers'] as List?) ?? const [])
            .map((l) => Layer.fromJson(Map<String, dynamic>.from(l)))
            .toList(),
        objects: ((json['objects'] as List?) ?? const [])
            .map((o) => VectorObject.fromJson(Map<String, dynamic>.from(o)))
            .toList(),
        guides: ((json['guides'] as List?) ?? const [])
            .map((g) => Guide.fromJson(Map<String, dynamic>.from(g)))
            .toList(),
      );
}

class VectorDocument {
  factory VectorDocument({
    required String id,
    required String name,
    required Artboard artboard,
    required List<Layer> layers,
    required List<VectorObject> objects,
    List<Guide> guides = const [],
    List<ColorPalette> palettes = const [],
    List<AssetAttribution> attributions = const [],
    List<DocumentPage>? pages,
    int activePageIndex = 0,
  }) {
    if (pages != null && pages.isNotEmpty) {
      final index = activePageIndex.clamp(0, pages.length - 1);
      final active = pages[index];
      return VectorDocument._(
        id: id,
        name: name,
        artboard: active.artboard,
        layers: active.layers,
        objects: active.objects,
        guides: active.guides,
        palettes: palettes,
        attributions: attributions,
        pages: pages,
        activePageIndex: index,
      );
    }
    final page = DocumentPage(
      id: 'page-1',
      name: 'Page 1',
      artboard: artboard,
      layers: layers,
      objects: objects,
      guides: guides,
    );
    return VectorDocument._(
      id: id,
      name: name,
      artboard: artboard,
      layers: layers,
      objects: objects,
      guides: guides,
      palettes: palettes,
      attributions: attributions,
      pages: [page],
      activePageIndex: 0,
    );
  }

  const VectorDocument._({
    required this.id,
    required this.name,
    required this.artboard,
    required this.layers,
    required this.objects,
    required this.guides,
    required this.palettes,
    required this.attributions,
    required this.pages,
    required this.activePageIndex,
  });

  final String id;
  final String name;
  final Artboard artboard;
  final List<Layer> layers;
  final List<VectorObject> objects;
  final List<Guide> guides;
  final List<ColorPalette> palettes;
  final List<AssetAttribution> attributions;
  final List<DocumentPage> pages;
  final int activePageIndex;

  DocumentPage get activePage => pages[activePageIndex];

  /// Keeps the serialized page list in sync with the currently edited page.
  VectorDocument syncActivePage() {
    final basePages = pages.isEmpty
        ? [
            DocumentPage(
              id: 'page-1',
              name: 'Page 1',
              artboard: artboard,
              layers: layers,
              objects: objects,
              guides: guides,
            ),
          ]
        : List<DocumentPage>.from(pages);
    final index = activePageIndex.clamp(0, basePages.length - 1);
    basePages[index] = basePages[index].copyWith(
      artboard: artboard,
      layers: layers,
      objects: objects,
      guides: guides,
    );
    return VectorDocument._(
      id: id,
      name: name,
      artboard: artboard,
      layers: layers,
      objects: objects,
      guides: guides,
      palettes: palettes,
      attributions: attributions,
      pages: basePages,
      activePageIndex: index,
    );
  }

  VectorDocument documentForPage(int index) {
    final synced = syncActivePage();
    final safeIndex = index.clamp(0, synced.pages.length - 1).toInt();
    if (safeIndex == synced.activePageIndex) {
      final active = synced.activePage;
      return VectorDocument._(
        id: synced.id,
        name: synced.name,
        artboard: active.artboard,
        layers: active.layers,
        objects: active.objects,
        guides: active.guides,
        palettes: synced.palettes,
        attributions: synced.attributions,
        pages: synced.pages,
        activePageIndex: safeIndex,
      );
    }
    final page = synced.pages[safeIndex];
    return VectorDocument._(
      id: synced.id,
      name: synced.name,
      artboard: page.artboard,
      layers: page.layers,
      objects: page.objects,
      guides: page.guides,
      palettes: synced.palettes,
      attributions: synced.attributions,
      pages: synced.pages,
      activePageIndex: safeIndex,
    );
  }

  VectorDocument copyWith({
    String? id,
    String? name,
    Artboard? artboard,
    List<Layer>? layers,
    List<VectorObject>? objects,
    List<Guide>? guides,
    List<ColorPalette>? palettes,
    List<AssetAttribution>? attributions,
    List<DocumentPage>? pages,
    int? activePageIndex,
  }) {
    final changingPage = pages != null || activePageIndex != null;
    final basePages = pages != null && pages.isNotEmpty
        ? List<DocumentPage>.from(pages)
        : (pages == null && this.pages.isNotEmpty
            ? List<DocumentPage>.from(this.pages)
            : <DocumentPage>[]);
    final nextIndex = (activePageIndex ?? this.activePageIndex);
    final resolvedIndex = basePages.isEmpty
        ? 0
        : nextIndex.clamp(0, basePages.length - 1).toInt();
    final activeFromPages =
        basePages.isNotEmpty ? basePages[resolvedIndex] : null;
    final nextArtboard = artboard ??
        (changingPage && activeFromPages != null
            ? activeFromPages.artboard
            : this.artboard);
    final nextLayers = layers ??
        (changingPage && activeFromPages != null
            ? activeFromPages.layers
            : this.layers);
    final nextObjects = objects ??
        (changingPage && activeFromPages != null
            ? activeFromPages.objects
            : this.objects);
    final nextGuides = guides ??
        (changingPage && activeFromPages != null
            ? activeFromPages.guides
            : this.guides);
    final nextPages = basePages.isEmpty
        ? [
            DocumentPage(
              id: 'page-1',
              name: 'Page 1',
              artboard: nextArtboard,
              layers: nextLayers,
              objects: nextObjects,
              guides: nextGuides,
            ),
          ]
        : basePages.map((page) {
            if (page != basePages[resolvedIndex]) return page;
            return page.copyWith(
              artboard: nextArtboard,
              layers: nextLayers,
              objects: nextObjects,
              guides: nextGuides,
            );
          }).toList();
    return VectorDocument._(
      id: id ?? this.id,
      name: name ?? this.name,
      artboard: nextArtboard,
      layers: nextLayers,
      objects: nextObjects,
      guides: nextGuides,
      palettes: palettes ?? this.palettes,
      attributions: attributions ?? this.attributions,
      pages: nextPages,
      activePageIndex: resolvedIndex,
    );
  }

  Map<String, dynamic> toJson() {
    final synced = syncActivePage();
    return {
      'id': id,
      'name': name,
      'artboard': synced.artboard.toJson(),
      'layers': synced.layers.map((l) => l.toJson()).toList(),
      'objects': synced.objects.map((o) => o.toJson()).toList(),
      if (synced.guides.isNotEmpty)
        'guides': synced.guides.map((g) => g.toJson()).toList(),
      if (synced.palettes.isNotEmpty)
        'palettes': synced.palettes.map((p) => p.toJson()).toList(),
      if (synced.attributions.isNotEmpty)
        'attributions':
            synced.attributions.map((a) => a.toJson()).toList(),
      'pages': synced.pages.map((p) => p.toJson()).toList(),
      'activePageIndex': synced.activePageIndex,
    };
  }

  factory VectorDocument.fromJson(Map<String, dynamic> json) {
    final artboard = Artboard.fromJson(
      Map<String, dynamic>.from(json['artboard'] ?? const {}),
    );
    final layers = ((json['layers'] as List?) ?? const [])
        .map((l) => Layer.fromJson(Map<String, dynamic>.from(l)))
        .toList();
    final objects = ((json['objects'] as List?) ?? const [])
        .map((o) => VectorObject.fromJson(Map<String, dynamic>.from(o)))
        .toList();
    final guides = ((json['guides'] as List?) ?? const [])
        .map((g) => Guide.fromJson(Map<String, dynamic>.from(g)))
        .toList();
    final palettes = ((json['palettes'] as List?) ?? const [])
        .map((p) => ColorPalette.fromJson(Map<String, dynamic>.from(p)))
        .toList();
    final attributions = ((json['attributions'] as List?) ?? const [])
        .whereType<Map>()
        .map((a) => AssetAttribution.fromJson(Map<String, dynamic>.from(a)))
        .toList();
    final parsedPages = ((json['pages'] as List?) ?? const [])
        .map((p) => DocumentPage.fromJson(Map<String, dynamic>.from(p)))
        .toList();
    if (parsedPages.isEmpty) {
      final page = DocumentPage(
        id: 'page-1',
        name: 'Page 1',
        artboard: artboard,
        layers: layers,
        objects: objects,
        guides: guides,
      );
      return VectorDocument._(
        id: sanitizeExportId(json['id'] as String? ?? ''),
        name: json['name'] as String? ?? 'Untitled Artwork',
        artboard: artboard,
        layers: layers,
        objects: objects,
        guides: guides,
        palettes: palettes,
        attributions: attributions,
        pages: [page],
        activePageIndex: 0,
      );
    }
    final index = ((json['activePageIndex'] as num?)?.toInt() ?? 0)
        .clamp(0, parsedPages.length - 1)
        .toInt();
    final active = parsedPages[index];
    return VectorDocument._(
      id: sanitizeExportId(json['id'] as String? ?? ''),
      name: json['name'] as String? ?? 'Untitled Artwork',
      artboard: active.artboard,
      layers: active.layers,
      objects: active.objects,
      guides: active.guides,
      palettes: palettes,
      attributions: attributions,
      pages: parsedPages,
      activePageIndex: index,
    );
  }
}

class SavedProject {
  const SavedProject({
    required this.id,
    required this.doc,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final VectorDocument doc;
  final int createdAt;
  final int updatedAt;

  SavedProject copyWith({
    String? id,
    VectorDocument? doc,
    int? createdAt,
    int? updatedAt,
  }) =>
      SavedProject(
        id: id ?? this.id,
        doc: doc ?? this.doc,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'doc': doc.toJson(),
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  factory SavedProject.fromJson(Map<String, dynamic> json) => SavedProject(
        id: sanitizeExportId(json['id'] as String? ?? ''),
        doc: VectorDocument.fromJson(
            Map<String, dynamic>.from(json['doc'] ?? const {})),
        createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
        updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
      );
}

class ViewportState {
  const ViewportState({
    required this.panX,
    required this.panY,
    required this.zoom,
    this.rotation = 0,
  });

  final double panX;
  final double panY;
  final double zoom;

  /// View rotation in radians around the canvas origin translation, applied
  /// after zoom and before [panX]/[panY]. Positive values rotate clockwise on
  /// screen (matching [Canvas.rotate] / Flutter's y-down coordinates).
  final double rotation;

  bool get hasRotation => rotation.abs() > 1e-6;

  /// Maps a local screen-space point to document world space.
  Point screenToWorld(Point screen) {
    final dx = screen.x - panX;
    final dy = screen.y - panY;
    final cos = math.cos(rotation);
    final sin = math.sin(rotation);
    return Point(
      (dx * cos + dy * sin) / zoom,
      (-dx * sin + dy * cos) / zoom,
    );
  }

  /// Maps a document world-space point to local screen space.
  Point worldToScreen(Point world) {
    final sx = world.x * zoom;
    final sy = world.y * zoom;
    final cos = math.cos(rotation);
    final sin = math.sin(rotation);
    return Point(
      panX + sx * cos - sy * sin,
      panY + sx * sin + sy * cos,
    );
  }

  ViewportState copyWith({
    double? panX,
    double? panY,
    double? zoom,
    double? rotation,
  }) =>
      ViewportState(
        panX: panX ?? this.panX,
        panY: panY ?? this.panY,
        zoom: zoom ?? this.zoom,
        rotation: rotation ?? this.rotation,
      );
}
