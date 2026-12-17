import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../models/vector.dart';
import 'geometry.dart';
import 'group_mask.dart';
import 'ids.dart';
import 'text_layout.dart';

Color parseColor(String value, {Color fallback = const Color(0xFF4F7DF3)}) {
  final input = value.trim();
  if (input.isEmpty) return fallback;
  if (input.startsWith('#')) {
    var hex = input.substring(1);
    if (hex.length == 3) {
      hex = hex.split('').map((c) => '$c$c').join();
    }
    if (hex.length == 6) hex = 'FF$hex';
    if (hex.length == 8) {
      final parsed = int.tryParse(hex, radix: 16);
      if (parsed != null) return Color(parsed);
    }
    return fallback;
  }
  final rgbaMatch = RegExp(r'rgba?\(([^)]+)\)').firstMatch(input);
  if (rgbaMatch != null) {
    final parts = rgbaMatch.group(1)!.split(',').map((s) => s.trim()).toList();
    if (parts.length >= 3) {
      final r = double.tryParse(parts[0]) ?? 0;
      final g = double.tryParse(parts[1]) ?? 0;
      final b = double.tryParse(parts[2]) ?? 0;
      final a = parts.length >= 4 ? double.tryParse(parts[3]) ?? 1 : 1.0;
      return Color.fromARGB(
        (a.clamp(0, 1) * 255).round(),
        r.round(),
        g.round(),
        b.round(),
      );
    }
  }
  return fallback;
}

Color colorWithOpacity(Color color, double opacity) =>
    color.withValues(alpha: (color.a * opacity.clamp(0, 1)).clamp(0, 1));

BlendMode blendModeFor(BlendModeType mode) {
  switch (mode) {
    case BlendModeType.multiply:
      return BlendMode.multiply;
    case BlendModeType.screen:
      return BlendMode.screen;
    case BlendModeType.overlay:
      return BlendMode.overlay;
    case BlendModeType.normal:
      return BlendMode.srcOver;
  }
}

StrokeCap strokeCapFor(StrokeCapType cap) {
  switch (cap) {
    case StrokeCapType.butt:
      return StrokeCap.butt;
    case StrokeCapType.round:
      return StrokeCap.round;
    case StrokeCapType.square:
      return StrokeCap.square;
  }
}

StrokeJoin strokeJoinFor(StrokeJoinType join) {
  switch (join) {
    case StrokeJoinType.miter:
      return StrokeJoin.miter;
    case StrokeJoinType.round:
      return StrokeJoin.round;
    case StrokeJoinType.bevel:
      return StrokeJoin.bevel;
  }
}

List<double>? dashPatternFor(StrokeDashType dash, double width) {
  if (dash == StrokeDashType.dashed) {
    return [math.max(4, width * 3), math.max(4, width * 2)];
  }
  if (dash == StrokeDashType.dotted) {
    return [0.1, math.max(4, width * 2.2)];
  }
  return null;
}

GradientConfig resolvedGradient(ObjectStyle style) {
  final existing = style.fillGradient;
  if (existing != null && existing.stops.length >= 2) return existing;
  return createDefaultGradient(style.fillColor.isNotEmpty ? style.fillColor : '#4F7DF3');
}

GradientConfig createDefaultGradient(String primaryColor) {
  final secondary = primaryColor.toUpperCase() == '#FFFFFF'
      ? '#94A3B8'
      : primaryColor.toUpperCase() == '#4F7DF3'
          ? '#8B5CF6'
          : '#FFFFFF';
  return GradientConfig(
    angle: 135,
    cx: 0.5,
    cy: 0.5,
    r: 0.65,
    stops: [
      GradientStop(id: uid('stop'), offset: 0, color: primaryColor, opacity: 1),
      GradientStop(id: uid('stop'), offset: 1, color: secondary, opacity: 1),
    ],
  );
}

GradientConfig cloneGradient(GradientConfig grad) => GradientConfig(
      angle: grad.angle,
      cx: grad.cx,
      cy: grad.cy,
      r: grad.r,
      stops: grad.stops.map((s) => GradientStop(
            id: s.id,
            offset: s.offset,
            color: s.color,
            opacity: s.opacity,
          )).toList(),
    );

List<GradientStop> sortedGradientStops(List<GradientStop> stops) =>
    [...stops]..sort((a, b) => a.offset.compareTo(b.offset));

({double x1, double y1, double x2, double y2}) linearGradientCoords(
  double angleDeg,
  bool reflect,
) {
  final rad = (angleDeg - 90) * math.pi / 180;
  final halfSpan = reflect ? 0.25 : 0.5;
  final dx = math.cos(rad) * halfSpan;
  final dy = math.sin(rad) * halfSpan;
  return (
    x1: double.parse((0.5 - dx).toStringAsFixed(4)),
    y1: double.parse((0.5 - dy).toStringAsFixed(4)),
    x2: double.parse((0.5 + dx).toStringAsFixed(4)),
    y2: double.parse((0.5 + dy).toStringAsFixed(4)),
  );
}

Shader? buildGradientShader(
  ObjectStyle style,
  Rect rect, {
  double opacityMultiplier = 1,
}) {
  if (style.fillType == FillType.solid) return null;
  final grad = resolvedGradient(style);
  final stops = sortedGradientStops(grad.stops);
  if (stops.isEmpty) return null;
  final colors = stops
      .map((s) => colorWithOpacity(
            parseColor(s.color),
            s.opacity * opacityMultiplier,
          ))
      .toList();
  final positions = stops.map((s) => s.offset.clamp(0, 1).toDouble()).toList();
  if (style.fillType == FillType.radial || style.fillType == FillType.linear || style.fillType == FillType.reflect) {
    if (style.fillType == FillType.radial) {
      final center = Offset(
        rect.left + rect.width * grad.cx,
        rect.top + rect.height * grad.cy,
      );
      final radius = math.max(1.0, rect.shortestSide * grad.r);
      return ui.Gradient.radial(center, radius, colors, positions);
    }
    final coords = linearGradientCoords(
      grad.angle,
      style.fillType == FillType.reflect,
    );
    final start = Offset(
      rect.left + rect.width * coords.x1,
      rect.top + rect.height * coords.y1,
    );
    final end = Offset(
      rect.left + rect.width * coords.x2,
      rect.top + rect.height * coords.y2,
    );
    return ui.Gradient.linear(start, end, colors, positions);
  }
  return null;
}

Paint _fillPaint(ObjectStyle style, Rect bounds) {
  final paint = Paint()..style = PaintingStyle.fill;
  final shader = buildGradientShader(
    style,
    bounds,
    opacityMultiplier: style.fillOpacity,
  );
  if (shader != null) {
    paint.shader = shader;
    paint.color = Colors.white;
  } else {
    paint.color = colorWithOpacity(parseColor(style.fillColor), style.fillOpacity);
  }
  return paint;
}

Paint _strokePaint(ObjectStyle style) {
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = style.strokeWidth
    ..strokeCap = strokeCapFor(style.strokeCap)
    ..strokeJoin = strokeJoinFor(style.strokeJoin)
    ..color = colorWithOpacity(parseColor(style.strokeColor), style.strokeOpacity);
  return paint;
}

void _drawDashedPath(
  Canvas canvas,
  Path path,
  Paint paint,
  List<double> dashes,
) {
  for (final metric in path.computeMetrics()) {
    var distance = 0.0;
    var index = 0;
    while (distance < metric.length) {
      final len = dashes[index % dashes.length];
      final next = math.min(distance + len, metric.length);
      if (index.isEven) {
        final extract = metric.extractPath(distance, next);
        canvas.drawPath(extract, paint);
      }
      distance = next;
      index++;
    }
  }
}

Path _rectPath(RectObject obj) {
  final path = Path();
  final rect = Rect.fromLTWH(obj.x, obj.y, obj.width, obj.height);
  final r = math.min(obj.rx, math.min(obj.width.abs() / 2, obj.height.abs() / 2));
  if (r > 0.5) {
    path.addRRect(RRect.fromRectAndRadius(rect, Radius.circular(r)));
  } else {
    path.addRect(rect);
  }
  if (obj.rotation != 0) {
    final m = Matrix4.identity()
      ..translateByDouble(obj.x + obj.width / 2, obj.y + obj.height / 2, 0, 1)
      ..rotateZ(obj.rotation * math.pi / 180)
      ..translateByDouble(-(obj.x + obj.width / 2), -(obj.y + obj.height / 2), 0, 1);
    return path.transform(m.storage);
  }
  return path;
}

Path _ellipsePath(EllipseObject obj) {
  final path = Path()
    ..addOval(Rect.fromCenter(
      center: Offset(obj.cx, obj.cy),
      width: obj.rx * 2,
      height: obj.ry * 2,
    ));
  if (obj.rotation != 0) {
    final m = Matrix4.identity()
      ..translateByDouble(obj.cx, obj.cy, 0, 1)
      ..rotateZ(obj.rotation * math.pi / 180)
      ..translateByDouble(-obj.cx, -obj.cy, 0, 1);
    return path.transform(m.storage);
  }
  return path;
}

Path _polygonPath(PolygonObject obj) {
  final pts = getPolygonVertices(obj);
  final path = Path();
  if (pts.isEmpty) return path;
  path.moveTo(pts[0].x, pts[0].y);
  for (var i = 1; i < pts.length; i++) {
    path.lineTo(pts[i].x, pts[i].y);
  }
  path.close();
  return path;
}

Path pathFromNodes(List<AnchorNode> nodes, bool closed) {
  final path = Path();
  if (nodes.isEmpty) return path;
  path.moveTo(nodes[0].x, nodes[0].y);
  if (nodes.length == 1) return path;
  final segCount = closed ? nodes.length : nodes.length - 1;
  for (var i = 0; i < segCount; i++) {
    final a = nodes[i];
    final b = nodes[(i + 1) % nodes.length];
    if (a.outHandle == null && b.inHandle == null) {
      path.lineTo(b.x, b.y);
    } else {
      path.cubicTo(
        a.x + (a.outHandle?.x ?? 0),
        a.y + (a.outHandle?.y ?? 0),
        b.x + (b.inHandle?.x ?? 0),
        b.y + (b.inHandle?.y ?? 0),
        b.x,
        b.y,
      );
    }
  }
  if (closed) path.close();
  return path;
}

Path _pathObjectPath(PathObject obj) {
  final path = Path()..fillType = PathFillType.nonZero;
  // Add each contour as separate path and combine? Path.addPath preserves winding.
  final main = pathFromNodes(obj.nodes, obj.closed);
  path.addPath(main, Offset.zero);
  for (final sp in obj.subpaths) {
    path.addPath(pathFromNodes(sp.nodes, sp.closed), Offset.zero);
  }
  if (obj.fillRule == 'evenodd') path.fillType = PathFillType.evenOdd;
  return path;
}

Path _linePath(LineObject obj) {
  final path = Path()..moveTo(obj.x1, obj.y1)..lineTo(obj.x2, obj.y2);
  if (obj.style.strokeDash != StrokeDashType.solid) {
    // Path itself is returned for metrics; dash handling occurs in paint.
  }
  return path;
}

Path buildObjectClipPath(VectorObject obj) {
  if (obj is RectObject) return _rectPath(obj);
  if (obj is EllipseObject) return _ellipsePath(obj);
  if (obj is PolygonObject) return _polygonPath(obj);
  if (obj is PathObject) return _pathObjectPath(obj);
  if (obj is TextObject) {
    final layout = layoutTextObject(obj);
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(obj.x, obj.y, layout.boxWidth, layout.boxHeight),
        Radius.circular(obj.frameRadius),
      ));
    if (obj.rotation != 0) {
      final m = Matrix4.identity()
        ..translateByDouble(obj.x + layout.boxWidth / 2, obj.y + layout.boxHeight / 2, 0, 1)
        ..rotateZ(obj.rotation * math.pi / 180)
        ..translateByDouble(-(obj.x + layout.boxWidth / 2), -(obj.y + layout.boxHeight / 2), 0, 1);
      return path.transform(m.storage);
    }
    return path;
  }
  return Path();
}

void _paintTextObject(Canvas canvas, TextObject obj) {
  final layout = layoutTextObject(obj);
  final cx = obj.x + layout.boxWidth / 2;
  final cy = obj.y + layout.boxHeight / 2;

  canvas.save();
  if (obj.rotation != 0) {
    canvas.translate(cx, cy);
    canvas.rotate(obj.rotation * math.pi / 180);
    canvas.translate(-cx, -cy);
  }

  final frameRect = RRect.fromRectAndRadius(
    Rect.fromLTWH(obj.x, obj.y, layout.boxWidth, layout.boxHeight),
    Radius.circular(obj.frameRadius),
  );
  if (obj.textMode == TextMode.frame) {
    if (obj.frameFillEnabled) {
      canvas.drawRRect(
        frameRect,
        Paint()
          ..color = colorWithOpacity(
            parseColor(obj.frameFillColor),
            obj.frameFillOpacity,
          ),
      );
    }
    if (obj.frameStrokeEnabled) {
      canvas.drawRRect(
        frameRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = obj.frameStrokeWidth
          ..color = parseColor(obj.frameStrokeColor),
      );
    }
    canvas.save();
    canvas.clipRRect(frameRect, doAntiAlias: true);
  }

  final style = obj.style;
  Paint? fillPaint;
  final textBounds = Rect.fromLTWH(
    obj.x,
    obj.y,
    layout.boxWidth,
    layout.boxHeight,
  );
  if (obj.content.isEmpty) {
    fillPaint = Paint()..color = const Color(0xA694A3B8);
  } else if (style.fillEnabled) {
    if (style.fillType == FillType.solid) {
      fillPaint = Paint()
        ..color = colorWithOpacity(
          parseColor(style.fillColor),
          style.fillOpacity,
        );
    } else {
      final shader = buildGradientShader(
        style,
        textBounds,
        opacityMultiplier: style.fillOpacity,
      );
      if (shader != null) {
        fillPaint = Paint()
          ..shader = shader
          ..color = Colors.white;
      } else {
        fillPaint = Paint()
          ..color = colorWithOpacity(
            parseColor(style.fillColor),
            style.fillOpacity,
          );
      }
    }
  }
  Paint? strokePaint;
  if (obj.content.isNotEmpty && style.strokeEnabled) {
    strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = style.strokeWidth
      ..strokeCap = strokeCapFor(style.strokeCap)
      ..strokeJoin = strokeJoinFor(style.strokeJoin)
      ..color = colorWithOpacity(parseColor(style.strokeColor), style.strokeOpacity);
  }

  TextStyle textStyleFor(Paint paint) => TextStyle(
        fontFamily: cleanFontFamily(obj.fontFamily),
        fontSize: obj.fontSize,
        fontWeight: resolveFontWeight(obj.fontWeight),
        fontStyle: resolveFontStyle(obj.fontStyle),
        letterSpacing: obj.letterSpacing,
        foreground: paint,
      );

  for (var i = 0; i < layout.lines.length; i++) {
    final line = layout.lines[i];
    final baselineY = obj.y + layout.padding + layout.ascent + i * layout.lineHeightPx;

    void paintPass(Paint paint) {
      final painter = TextPainter(
        text: TextSpan(
          text: line.isEmpty ? ' ' : line,
          style: textStyleFor(paint),
        ),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
        maxLines: 1,
      )..layout();
      final baselineOffset =
          painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
      double drawX;
      if (obj.textAlign == TextAlignType.center) {
        drawX = obj.x + layout.boxWidth / 2 - painter.width / 2;
      } else if (obj.textAlign == TextAlignType.right) {
        drawX = obj.x + layout.boxWidth - layout.padding - painter.width;
      } else {
        drawX = obj.x + layout.padding;
      }
      painter.paint(canvas, Offset(drawX, baselineY - baselineOffset));
      painter.dispose();
    }

    if (fillPaint != null) paintPass(fillPaint);
    if (strokePaint != null) paintPass(strokePaint);
  }

  if (obj.textMode == TextMode.frame) {
    canvas.restore();
  }
  canvas.restore();
}

class StudioImageCache {
  StudioImageCache._();

  static final StudioImageCache instance = StudioImageCache._();
  final Map<String, ui.Image> _images = {};
  final Set<String> _loading = {};
  final List<VoidCallback> _listeners = [];

  ui.Image? get(String src) => _images[src];

  void addListener(VoidCallback listener) => _listeners.add(listener);

  void removeListener(VoidCallback listener) => _listeners.remove(listener);

  Future<ui.Image?> ensure(String src) async {
    final existing = _images[src];
    if (existing != null) return existing;
    if (_loading.contains(src)) return null;
    _loading.add(src);
    try {
      Uint8List? bytes;
      if (src.startsWith('data:')) {
        final comma = src.indexOf(',');
        if (comma >= 0) {
          final meta = src.substring(0, comma);
          final data = src.substring(comma + 1);
          bytes = meta.contains(';base64')
              ? base64Decode(data)
              : Uint8List.fromList(utf8.encode(Uri.decodeComponent(data)));
        }
      }
      if (bytes == null) return null;
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      _images[src] = frame.image;
      for (final listener in List<VoidCallback>.from(_listeners)) {
        listener();
      }
      return frame.image;
    } catch (_) {
      return null;
    } finally {
      _loading.remove(src);
    }
  }
}

void _paintImageObject(Canvas canvas, ImageObject obj) {
  final cx = obj.x + obj.width / 2;
  final cy = obj.y + obj.height / 2;
  final img = StudioImageCache.instance.get(obj.src);
  if (img == null) {
    StudioImageCache.instance.ensure(obj.src);
    return;
  }

  canvas.save();
  if (obj.rotation != 0) {
    canvas.translate(cx, cy);
    canvas.rotate(obj.rotation * math.pi / 180);
    canvas.translate(-cx, -cy);
  }
  if (obj.flipX || obj.flipY) {
    canvas.translate(cx, cy);
    canvas.scale(obj.flipX ? -1 : 1, obj.flipY ? -1 : 1);
    canvas.translate(-cx, -cy);
  }

  final destRect = Rect.fromLTWH(obj.x, obj.y, obj.width, obj.height);
  if (obj.cornerRadius > 0) {
    final clip = Path()
      ..addRRect(RRect.fromRectAndRadius(destRect, Radius.circular(obj.cornerRadius)));
    canvas.clipPath(clip);
  }

  final srcSize = Size(obj.naturalWidth, obj.naturalHeight);
  final srcRect = Rect.fromLTWH(0, 0, srcSize.width, srcSize.height);
  Rect srcForMode;
  Rect dstForMode = destRect;
  if (obj.fitMode == ImageFitMode.fill) {
    srcForMode = srcRect;
  } else if (obj.fitMode == ImageFitMode.contain) {
    final scale = math.min(destRect.width / srcSize.width, destRect.height / srcSize.height);
    final w = srcSize.width * scale;
    final h = srcSize.height * scale;
    dstForMode = Rect.fromCenter(center: destRect.center, width: w, height: h);
    srcForMode = srcRect;
  } else {
    // cover
    final destAspect = destRect.width / destRect.height;
    final srcAspect = srcSize.width / srcSize.height;
    if (srcAspect > destAspect) {
      final cropWidth = srcSize.height * destAspect;
      srcForMode = Rect.fromLTWH(
        (srcSize.width - cropWidth) / 2,
        0,
        cropWidth,
        srcSize.height,
      );
    } else {
      final cropHeight = srcSize.width / destAspect;
      srcForMode = Rect.fromLTWH(
        0,
        (srcSize.height - cropHeight) / 2,
        srcSize.width,
        cropHeight,
      );
    }
  }
  canvas.drawImageRect(
    img,
    srcForMode,
    dstForMode,
    Paint()..filterQuality = FilterQuality.medium,
  );
  canvas.restore();

  if (obj.style.strokeEnabled) {
    canvas.save();
    if (obj.rotation != 0) {
      canvas.translate(cx, cy);
      canvas.rotate(obj.rotation * math.pi / 180);
      canvas.translate(-cx, -cy);
    }
    final rect = RRect.fromRectAndRadius(destRect, Radius.circular(obj.cornerRadius));
    canvas.drawRRect(rect, _strokePaint(obj.style));
    canvas.restore();
  }
}

void paintVectorObject(Canvas canvas, VectorObject obj) {
  if (!obj.visible || obj is GroupObject) return;
  final style = obj.style;

  canvas.saveLayer(
    null,
    Paint()
      ..color = colorWithOpacity(Colors.white, style.opacity.clamp(0, 1))
      ..blendMode = blendModeFor(style.blendMode),
  );

  final bounds = getObjectBounds(obj);
  final rect = Rect.fromLTWH(bounds.x, bounds.y, bounds.width, bounds.height);

  if (obj is TextObject) {
    _paintTextObject(canvas, obj);
  } else if (obj is ImageObject) {
    _paintImageObject(canvas, obj);
  } else if (obj is LineObject) {
    if (style.strokeEnabled) {
      final path = _linePath(obj);
      final paint = _strokePaint(style);
      final dash = dashPatternFor(style.strokeDash, style.strokeWidth);
      if (dash != null) {
        _drawDashedPath(canvas, path, paint, dash);
      } else {
        canvas.drawPath(path, paint);
      }
    }
  } else {
    Path? path;
    if (obj is RectObject) path = _rectPath(obj);
    if (obj is EllipseObject) path = _ellipsePath(obj);
    if (obj is PolygonObject) path = _polygonPath(obj);
    if (obj is PathObject) path = _pathObjectPath(obj);

    if (path != null) {
      if (style.fillEnabled) {
        final fill = _fillPaint(style, rect);
        if (obj is PathObject && obj.fillRule == 'evenodd') {
          fill.isAntiAlias = true;
        }
        canvas.drawPath(path, fill);
      }
      if (style.strokeEnabled) {
        final paint = _strokePaint(style);
        final dash = dashPatternFor(style.strokeDash, style.strokeWidth);
        if (dash != null) {
          _drawDashedPath(canvas, path, paint, dash);
        } else {
          canvas.drawPath(path, paint);
        }
      }
    }
  }
  canvas.restore();
}

void _paintObjectTree(
  Canvas canvas,
  VectorObject obj,
  List<VectorObject> layerObjs,
) {
  if (!obj.visible) return;
  if (obj is GroupObject) {
    final members = layerObjs
        .where((c) =>
            c.visible &&
            getValidGroupParent(layerObjs, c)?.id == obj.id &&
            getValidClipParent(layerObjs, c) == null)
        .toList();
    if (members.isEmpty) return;
    canvas.saveLayer(
      null,
      Paint()
        ..color = colorWithOpacity(Colors.white, obj.style.opacity.clamp(0, 1))
        ..blendMode = blendModeFor(obj.style.blendMode),
    );
    for (final member in members) {
      _paintObjectTree(canvas, member, layerObjs);
    }
    canvas.restore();
    return;
  }

  final children = layerObjs
      .where((c) =>
          c.visible && getValidClipParent(layerObjs, c)?.id == obj.id)
      .toList();
  paintVectorObject(canvas, obj);
  if (children.isNotEmpty) {
    canvas.save();
    final clip = buildObjectClipPath(obj);
    canvas.clipPath(clip, doAntiAlias: true);
    for (final child in children) {
      _paintObjectTree(canvas, child, layerObjs);
    }
    canvas.restore();
  }
}

void drawDocumentContent(Canvas canvas, VectorDocument doc) {
  for (final layer in doc.layers) {
    if (!layer.visible) continue;
    final layerObjs = doc.objects.where((o) => o.layerId == layer.id).toList();
    final topLevel = layerObjs
        .where((o) => getHierarchyParent(layerObjs, o) == null)
        .toList();
    canvas.saveLayer(
      null,
      Paint()
        ..color = colorWithOpacity(Colors.white, layer.opacity.clamp(0, 1))
        ..blendMode = blendModeFor(layer.blendMode),
    );
    for (final obj in topLevel) {
      _paintObjectTree(canvas, obj, layerObjs);
    }
    canvas.restore();
  }
}

void drawCheckerboard(Canvas canvas, Rect rect) {
  const cell = 24.0;
  canvas.drawRect(rect, Paint()..color = const Color(0xFF1E222A));
  final light = Paint()..color = const Color(0xFF272C36);
  final cols = (rect.width / cell).ceil();
  final rows = (rect.height / cell).ceil();
  for (var y = 0; y < rows; y++) {
    for (var x = 0; x < cols; x++) {
      if ((x + y).isOdd) {
        canvas.drawRect(
          Rect.fromLTWH(rect.left + x * cell, rect.top + y * cell, cell, cell),
          light,
        );
      }
    }
  }
}

void drawArtboardBackground(Canvas canvas, Artboard artboard) {
  final rect = Rect.fromLTWH(0, 0, artboard.width, artboard.height);
  if (artboard.transparentBackground) {
    drawCheckerboard(canvas, rect);
  } else {
    canvas.drawRect(rect, Paint()..color = parseColor(artboard.backgroundColor));
  }
}

void paintDocumentThumbnail(
  Canvas canvas,
  VectorDocument doc,
  Size size, {
  bool checkerboard = true,
  double padding = 0,
}) {
  final availW = math.max(1.0, size.width - padding * 2);
  final availH = math.max(1.0, size.height - padding * 2);
  final scale = math.min(
    availW / doc.artboard.width,
    availH / doc.artboard.height,
  );
  final drawW = doc.artboard.width * scale;
  final drawH = doc.artboard.height * scale;
  final dx = (size.width - drawW) / 2;
  final dy = (size.height - drawH) / 2;
  canvas.save();
  canvas.translate(dx, dy);
  canvas.scale(scale);
  canvas.drawRect(
    Rect.fromLTWH(8, 14, doc.artboard.width, doc.artboard.height),
    Paint()
      ..color = const Color(0x66000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 28),
  );
  canvas.clipRect(Rect.fromLTWH(0, 0, doc.artboard.width, doc.artboard.height));
  if (doc.artboard.transparentBackground && checkerboard) {
    drawCheckerboard(canvas, Rect.fromLTWH(0, 0, doc.artboard.width, doc.artboard.height));
  } else {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, doc.artboard.width, doc.artboard.height),
      Paint()..color = parseColor(doc.artboard.backgroundColor),
    );
  }
  drawDocumentContent(canvas, doc);
  canvas.restore();
}
