import 'dart:math' as math;

import '../models/vector.dart';
import 'geometry.dart';
import 'ids.dart';
import 'text_layout.dart';
import 'vector_import_result.dart';

/// Converts a (typically monochrome) SVG icon into editable Arsiran path
/// objects, scaled to [targetSize] and centered on [center].
List<VectorObject> svgToVectorObjects(
  String svg, {
  required String name,
  required String layerId,
  required ObjectStyle baseStyle,
  required double targetSize,
  required Point center,
}) {
  final parsed = _parseSvg(svg, baseStyle.fillColor);
  if (parsed.shapes.isEmpty) return [];

  var minX = double.infinity;
  var minY = double.infinity;
  var maxX = -double.infinity;
  var maxY = -double.infinity;
  for (final shape in parsed.shapes) {
    for (final sp in shape.subpaths) {
      for (final n in sp.nodes) {
        if (n.x < minX) minX = n.x;
        if (n.y < minY) minY = n.y;
        if (n.x > maxX) maxX = n.x;
        if (n.y > maxY) maxY = n.y;
      }
    }
  }
  if (!minX.isFinite || !minY.isFinite) return [];
  final width = math.max(0.001, maxX - minX);
  final height = math.max(0.001, maxY - minY);
  final scale = targetSize / math.max(width, height);
  final offsetX = center.x - (minX + maxX) / 2 * scale;
  final offsetY = center.y - (minY + maxY) / 2 * scale;

  List<AnchorNode> mapNodes(List<AnchorNode> nodes) => nodes
      .map((n) => n.copyWith(
            x: n.x * scale + offsetX,
            y: n.y * scale + offsetY,
            inHandle: n.inHandle == null
                ? null
                : Point(n.inHandle!.x * scale, n.inHandle!.y * scale),
            outHandle: n.outHandle == null
                ? null
                : Point(n.outHandle!.x * scale, n.outHandle!.y * scale),
          ))
      .toList();

  final objects = <VectorObject>[];
  final iconColor = baseStyle.fillColor;
  for (final shape in parsed.shapes) {
    final mapped = shape.subpaths
        .map((sp) => SubPath(nodes: mapNodes(sp.nodes), closed: sp.closed))
        .where((sp) => sp.nodes.isNotEmpty)
        .toList();
    if (mapped.isEmpty) continue;
    final style = baseStyle.copyWith(
      fillEnabled: shape.fillEnabled,
      fillType: FillType.solid,
      fillColor: shape.fillColor ?? iconColor,
      fillGradient: null,
      clearGradient: true,
      strokeEnabled: shape.strokeEnabled,
      strokeColor: shape.strokeColor ?? iconColor,
      strokeWidth: math.max(0.5, shape.strokeWidth * scale),
      strokeCap: shape.strokeCap ?? baseStyle.strokeCap,
      strokeJoin: shape.strokeJoin ?? baseStyle.strokeJoin,
      strokeDash: StrokeDashType.solid,
      opacity: (baseStyle.opacity * shape.opacity).clamp(0.0, 1.0),
      blendMode: baseStyle.blendMode,
    );
    final main = mapped.first;
    objects.add(
      PathObject(
        id: uid('icon'),
        name: name,
        layerId: layerId,
        visible: true,
        locked: false,
        nodes: main.nodes,
        closed: main.closed,
        subpaths: mapped.length > 1 ? mapped.sublist(1) : const [],
        fillRule: shape.fillRule,
        style: style,
      ),
    );
  }
  return objects;
}

/// Returns explicit font families referenced by SVG `<text>` elements.
List<String> svgImportReferencedFonts(String svg) {
  final parsed = _parseSvg(svg, '#000000');
  final seen = <String>{};
  final result = <String>[];
  for (final text in parsed.texts) {
    final family = _svgRequestedFontFamily(text.attrs);
    if (family.isEmpty || _isGenericFontFamily(family)) continue;
    if (seen.add(family.toLowerCase())) result.add(family);
  }
  return result;
}

/// Parses an SVG document (shapes and text) into editable objects at source
/// coordinates. [fontReplacements] maps missing source families to an
/// available replacement family.
VectorImportResult svgToImportVector(
  String svg, {
  required String name,
  required String layerId,
  required ObjectStyle baseStyle,
  String defaultFontFamily = 'Plus Jakarta Sans',
  Map<String, String> fontReplacements = const {},
}) {
  final parsed = _parseSvg(svg, baseStyle.fillColor);
  final objects = <VectorObject>[];
  final referencedFonts = <String>[];
  final seenFonts = <String>{};

  String replacementFor(String family) {
    if (family.isEmpty || _isGenericFontFamily(family)) {
      return cleanFontFamily(defaultFontFamily).trim();
    }
    final direct = fontReplacements[family];
    if (direct != null && direct.isNotEmpty) {
      return cleanFontFamily(direct).trim();
    }
    final lower = family.toLowerCase();
    for (final entry in fontReplacements.entries) {
      if (cleanFontFamily(entry.key).toLowerCase() == lower) {
        return cleanFontFamily(entry.value).trim();
      }
    }
    return cleanFontFamily(family).trim();
  }

  for (final shape in parsed.shapes) {
    final mapped = shape.subpaths
        .map((sp) => SubPath(nodes: sp.nodes, closed: sp.closed))
        .where((sp) => sp.nodes.isNotEmpty)
        .toList();
    if (mapped.isEmpty) continue;
    final style = baseStyle.copyWith(
      fillEnabled: shape.fillEnabled,
      fillType: FillType.solid,
      fillColor: shape.fillColor ?? baseStyle.fillColor,
      fillGradient: null,
      clearGradient: true,
      strokeEnabled: shape.strokeEnabled,
      strokeColor: shape.strokeColor ?? baseStyle.strokeColor,
      strokeWidth: math.max(0.25, shape.strokeWidth),
      strokeCap: shape.strokeCap ?? baseStyle.strokeCap,
      strokeJoin: shape.strokeJoin ?? baseStyle.strokeJoin,
      strokeDash: StrokeDashType.solid,
      opacity: (baseStyle.opacity * shape.opacity).clamp(0.0, 1.0),
      blendMode: baseStyle.blendMode,
    );
    final main = mapped.first;
    objects.add(
      PathObject(
        id: uid('svg'),
        name: name,
        layerId: layerId,
        visible: true,
        locked: false,
        nodes: main.nodes,
        closed: main.closed,
        subpaths: mapped.length > 1 ? mapped.sublist(1) : const [],
        fillRule: shape.fillRule,
        style: style,
      ),
    );
  }

  for (final text in parsed.texts) {
    final rawFamily = _svgRequestedFontFamily(text.attrs);
    if (rawFamily.isNotEmpty && !_isGenericFontFamily(rawFamily)) {
      if (seenFonts.add(rawFamily.toLowerCase())) {
        referencedFonts.add(rawFamily);
      }
    }
    final family = replacementFor(rawFamily);
    double numberAttr(String key, double fallback) =>
        double.tryParse((text.attrs[key] ?? '').split(RegExp(r'[\s,]+')).first) ??
        fallback;
    final x = numberAttr('x', 0);
    final y = numberAttr('y', 0);
    final rawFontSize = numberAttr('font-size', 16).clamp(1.0, 1000.0);
    final scaleX = math.sqrt(
      text.matrix.a * text.matrix.a + text.matrix.b * text.matrix.b,
    );
    final scaleY = math.sqrt(
      text.matrix.c * text.matrix.c + text.matrix.d * text.matrix.d,
    );
    final matrixScale = ((scaleX + scaleY) / 2).abs();
    final fontSize =
        rawFontSize * (matrixScale <= 0.0001 ? 1.0 : matrixScale);
    final baseline = text.matrix.apply(x, y);
    final rotation =
        math.atan2(text.matrix.b, text.matrix.a) * 180 / math.pi;
    final weightRaw = (text.attrs['font-weight'] ?? '400').trim().toLowerCase();
    final fontWeight = switch (weightRaw) {
      'bold' || 'bolder' => '700',
      'lighter' => '400',
      _ => int.tryParse(weightRaw) != null
          ? (int.parse(weightRaw).clamp(100, 900)).toString()
          : '400',
    };
    final fontStyleRaw = (text.attrs['font-style'] ?? '').trim().toLowerCase();
    final alignRaw = (text.attrs['text-anchor'] ?? 'start').trim().toLowerCase();
    final align = switch (alignRaw) {
      'middle' => TextAlignType.center,
      'end' => TextAlignType.right,
      _ => TextAlignType.left,
    };
    final fillRaw = (text.attrs['fill'] ?? '').trim();
    final fillLower = fillRaw.toLowerCase();
    final fillEnabled = fillLower != 'none' && fillLower != 'transparent';
    final fillColor = _resolveColor(
          text.attrs['fill'],
          baseStyle.fillColor,
          fallbackToCurrent: fillRaw.isEmpty || fillLower == 'currentcolor',
        ) ??
        baseStyle.fillColor;
    final fillOpacity =
        (double.tryParse(text.attrs['fill-opacity'] ?? '') ?? 1.0)
            .clamp(0.0, 1.0);
    final textOpacity =
        (double.tryParse(text.attrs['opacity'] ?? '') ?? 1.0).clamp(0.0, 1.0);
    final letterSpacing =
        double.tryParse(text.attrs['letter-spacing'] ?? '') ?? 0;
    final style = baseStyle.copyWith(
      fillEnabled: fillEnabled,
      fillType: FillType.solid,
      fillColor: fillColor,
      fillOpacity: fillOpacity,
      fillGradient: null,
      clearGradient: true,
      strokeEnabled: false,
      strokeWidth: 0,
      opacity: (baseStyle.opacity * textOpacity).clamp(0.0, 1.0),
      blendMode: baseStyle.blendMode,
      clearPerspective: true,
    );
    final baseText = TextObject(
      id: uid('text'),
      name: text.content.length > 20 ? text.content.substring(0, 20) : text.content,
      layerId: layerId,
      visible: true,
      locked: false,
      style: style,
      textMode: TextMode.point,
      x: baseline.x,
      y: baseline.y - fontSize * 0.88,
      width: 140,
      height: math.max(24, fontSize * 1.2),
      content: text.content,
      fontFamily: family,
      fontSize: fontSize.clamp(1.0, 1000.0).toDouble(),
      fontWeight: fontWeight,
      fontStyle:
          fontStyleRaw.contains('italic') || fontStyleRaw.contains('oblique')
              ? TextFontStyle.italic
              : TextFontStyle.normal,
      textAlign: align,
      lineHeight: 1.2,
      letterSpacing: letterSpacing * matrixScale,
      padding: 0,
      frameFillEnabled: false,
      frameFillColor: '#000000',
      frameFillOpacity: 0,
      frameStrokeEnabled: false,
      frameStrokeColor: '#000000',
      frameStrokeWidth: 0,
      frameRadius: 0,
      rotation: rotation.abs() < 0.01 ? 0 : rotation,
    );
    final sized = syncTextObjectDimensions(baseText);
    double drawX = baseline.x;
    if (align == TextAlignType.center) {
      drawX = baseline.x - sized.width / 2;
    } else if (align == TextAlignType.right) {
      drawX = baseline.x - sized.width;
    }
    objects.add(sized.copyWith(x: drawX));
  }

  var minX = double.infinity;
  var minY = double.infinity;
  var maxX = -double.infinity;
  var maxY = -double.infinity;
  for (final obj in objects) {
    final b = getObjectBounds(obj);
    if (b.x < minX) minX = b.x;
    if (b.y < minY) minY = b.y;
    if (b.right > maxX) maxX = b.right;
    if (b.bottom > maxY) maxY = b.bottom;
  }
  final width = minX.isFinite ? math.max(1.0, maxX - minX) : 1.0;
  final height = minY.isFinite ? math.max(1.0, maxY - minY) : 1.0;
  return VectorImportResult(
    objects: objects,
    referencedFonts: referencedFonts,
    width: width,
    height: height,
  );
}

class _ParsedSvg {
  const _ParsedSvg(this.shapes, [this.texts = const []]);
  final List<_PaintedShape> shapes;
  final List<_ParsedSvgText> texts;
}

class _ParsedSvgText {
  const _ParsedSvgText({
    required this.content,
    required this.attrs,
    required this.matrix,
  });

  final String content;
  final Map<String, String> attrs;
  final _Matrix matrix;
}

class _PaintedShape {
  const _PaintedShape({
    required this.subpaths,
    required this.fillEnabled,
    required this.fillColor,
    required this.strokeEnabled,
    required this.strokeColor,
    required this.strokeWidth,
    required this.fillRule,
    required this.strokeCap,
    required this.strokeJoin,
    required this.opacity,
  });

  final List<_SubPathData> subpaths;
  final bool fillEnabled;
  final String? fillColor;
  final bool strokeEnabled;
  final String? strokeColor;
  final double strokeWidth;
  final String? fillRule;
  final StrokeCapType? strokeCap;
  final StrokeJoinType? strokeJoin;
  final double opacity;
}

class _SubPathData {
  _SubPathData({required this.nodes, required this.closed});
  final List<AnchorNode> nodes;
  bool closed;
}

class _AttrScope {
  _AttrScope({
    required this.tag,
    required this.attrs,
    required this.matrix,
    required this.skip,
    this.textBuffer,
  });
  final String tag;
  final Map<String, String> attrs;
  final _Matrix matrix;
  final bool skip;
  final StringBuffer? textBuffer;
}

class _Matrix {
  const _Matrix(this.a, this.b, this.c, this.d, this.e, this.f);
  static const identity = _Matrix(1, 0, 0, 1, 0, 0);
  final double a, b, c, d, e, f;

  _Matrix combine(_Matrix other) => _Matrix(
        a * other.a + c * other.b,
        b * other.a + d * other.b,
        a * other.c + c * other.d,
        b * other.c + d * other.d,
        a * other.e + c * other.f + e,
        b * other.e + d * other.f + f,
      );

  Point apply(double x, double y) => Point(a * x + c * y + e, b * x + d * y + f);

  Point applyVector(double x, double y) => Point(a * x + c * y, b * x + d * y);
}

List<AnchorNode> _transformNodes(List<AnchorNode> nodes, _Matrix m) => nodes
    .map((n) => n.copyWith(
          x: m.apply(n.x, n.y).x,
          y: m.apply(n.x, n.y).y,
          inHandle: n.inHandle == null
              ? null
              : m.applyVector(n.inHandle!.x, n.inHandle!.y),
          outHandle: n.outHandle == null
              ? null
              : m.applyVector(n.outHandle!.x, n.outHandle!.y),
        ))
    .toList();

_ParsedSvg _parseSvg(String svg, String currentColor) {
  final shapes = <_PaintedShape>[];
  final texts = <_ParsedSvgText>[];
  if (svg.trim().isEmpty) return const _ParsedSvg([]);
  final tagReg = RegExp(r'<\s*(/?)\s*([A-Za-z0-9:_-]+)([^>]*)>', multiLine: true, dotAll: true);
  final stack = <_AttrScope>[];
  var skipDepth = 0;
  var lastEnd = 0;

  _AttrScope? parentScope() => stack.isEmpty ? null : stack.last;

  StringBuffer? nearestTextBuffer() {
    for (var i = stack.length - 1; i >= 0; i--) {
      if (stack[i].textBuffer != null) return stack[i].textBuffer;
    }
    return null;
  }

  for (final match in tagReg.allMatches(svg)) {
    if (match.start > lastEnd && stack.isNotEmpty) {
      final between = svg.substring(lastEnd, match.start);
      final buffer = nearestTextBuffer();
      if (buffer != null && between.isNotEmpty) {
        buffer.write(_decodeXmlEntities(between));
      }
    }
    lastEnd = match.end;
    final isClosing = match.group(1) == '/';
    final rawTag = (match.group(2) ?? '').toLowerCase();
    final rawAttrs = match.group(3) ?? '';
    final tag = rawTag.contains(':') ? rawTag.split(':').last : rawTag;
    if (tag == 'svg') continue;

    if (isClosing) {
      if (stack.isEmpty) continue;
      final popped = stack.removeLast();
      if (popped.skip && skipDepth > 0) skipDepth--;
      if (popped.tag == 'text' &&
          popped.textBuffer != null &&
          !popped.skip) {
        final content = popped.textBuffer!
            .toString()
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        if (content.isNotEmpty) {
          texts.add(_ParsedSvgText(
            content: content,
            attrs: Map<String, String>.from(popped.attrs),
            matrix: popped.matrix,
          ));
        }
      }
      continue;
    }

    final selfClosing = rawAttrs.trimRight().endsWith('/');
    final attrs = _parseAttrs(rawAttrs);
    final parent = parentScope();
    final inherited = <String, String>{
      if (parent != null && !parent.skip) ...parent.attrs,
      ...attrs,
    };
    final matrix = (parent?.matrix ?? _Matrix.identity).combine(
      _parseTransform(attrs['transform'] ?? ''),
    );
    final skip = (parent?.skip ?? false) ||
        tag == 'defs' ||
        tag == 'mask' ||
        tag == 'clippath' ||
        tag == 'symbol' ||
        tag == 'pattern' ||
        tag == 'lineargradient' ||
        tag == 'radialgradient';
    if (!selfClosing) {
      final StringBuffer? textBuffer = tag == 'text'
          ? StringBuffer()
          : (tag == 'tspan' ? nearestTextBuffer() : null);
      stack.add(_AttrScope(
        tag: tag,
        attrs: Map<String, String>.from(inherited),
        matrix: matrix,
        skip: skip,
        textBuffer: textBuffer,
      ));
      if (skip) skipDepth++;
    }
    if (skip || skipDepth > 0) continue;

    final subpaths = _shapeSubpaths(tag, inherited);
    if (subpaths.isEmpty) continue;
    final transformed = subpaths
        .map((sp) => _SubPathData(
              nodes: _transformNodes(sp.nodes, matrix),
              closed: sp.closed,
            ))
        .where((sp) => sp.nodes.isNotEmpty)
        .toList();
    if (transformed.isEmpty) continue;

    final effectiveFill = inherited['fill'];
    final fillRaw = (effectiveFill ?? '').trim().toLowerCase();
    final hasExplicitFill = effectiveFill != null;
    final fillEnabled = fillRaw == 'none' || fillRaw == 'transparent'
        ? false
        : fillRaw.isNotEmpty || !inherited.containsKey('fill')
            ? true
            : true;
    final resolvedFill = _resolveColor(
      effectiveFill,
      currentColor,
      fallbackToCurrent: !hasExplicitFill || fillRaw == 'currentcolor',
    );
    final strokeRaw = (inherited['stroke'] ?? '').trim().toLowerCase();
    final strokeEnabled = strokeRaw.isNotEmpty &&
        strokeRaw != 'none' &&
        strokeRaw != 'transparent';
    final resolvedStroke = strokeEnabled
        ? _resolveColor(inherited['stroke'], currentColor, fallbackToCurrent: true)
        : null;
    final strokeWidth =
        double.tryParse((inherited['stroke-width'] ?? '').trim()) ?? 1.0;
    final opacity = (double.tryParse((inherited['opacity'] ?? '').trim()) ?? 1.0)
        .clamp(0.0, 1.0);
    final fillRule = (inherited['fill-rule'] ?? '').trim().toLowerCase();
    final capRaw = (inherited['stroke-linecap'] ?? '').trim().toLowerCase();
    final joinRaw = (inherited['stroke-linejoin'] ?? '').trim().toLowerCase();

    shapes.add(_PaintedShape(
      subpaths: transformed,
      fillEnabled: fillEnabled && resolvedFill != null,
      fillColor: resolvedFill,
      strokeEnabled: strokeEnabled && resolvedStroke != null,
      strokeColor: resolvedStroke,
      strokeWidth: strokeWidth > 0 ? strokeWidth : 1.0,
      fillRule: fillRule == 'evenodd' ? 'evenodd' : null,
      strokeCap: switch (capRaw) {
        'round' => StrokeCapType.round,
        'square' => StrokeCapType.square,
        'butt' => StrokeCapType.butt,
        _ => null,
      },
      strokeJoin: switch (joinRaw) {
        'round' => StrokeJoinType.round,
        'bevel' => StrokeJoinType.bevel,
        'miter' => StrokeJoinType.miter,
        _ => null,
      },
      opacity: opacity,
    ));
  }
  return _ParsedSvg(shapes, texts);
}

String _decodeXmlEntities(String raw) {
  return raw
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAllMapped(
        RegExp(r'&#(x?[0-9A-Fa-f]+);'),
        (match) {
          final value = match.group(1)!;
          final code = value.startsWith('x') || value.startsWith('X')
              ? int.tryParse(value.substring(1), radix: 16)
              : int.tryParse(value);
          return code == null ? match.group(0)! : String.fromCharCode(code);
        },
      );
}

bool _isGenericFontFamily(String family) {
  final lower = family.trim().toLowerCase();
  return lower.isEmpty ||
      const {
        'sans-serif',
        'serif',
        'monospace',
        'cursive',
        'fantasy',
        'system-ui',
        'ui-sans-serif',
        'ui-serif',
        'ui-monospace',
      }.contains(lower);
}

String _svgRequestedFontFamily(Map<String, String> attrs) {
  final raw = (attrs['font-family'] ?? '').trim();
  if (raw.isEmpty) return '';
  final cleaned = cleanFontFamily(raw).trim();
  return cleaned;
}

Map<String, String> _parseAttrs(String raw) {
  final result = <String, String>{};
  final cleaned = raw.replaceAll(RegExp(r'/\s*$'), '');
  final attrReg = RegExp(
    r'''([A-Za-z_:][-A-Za-z0-9_:.]*)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))''',
  );
  for (final m in attrReg.allMatches(cleaned)) {
    final key = (m.group(1) ?? '').toLowerCase();
    final value = m.group(2) ?? m.group(3) ?? m.group(4) ?? '';
    if (key == 'style') {
      for (final part in value.split(';')) {
        final idx = part.indexOf(':');
        if (idx <= 0) continue;
        result[part.substring(0, idx).trim().toLowerCase()] =
            part.substring(idx + 1).trim();
      }
    } else {
      result[key] = value.trim();
    }
  }
  return result;
}

String? _resolveColor(
  String? raw,
  String currentColor, {
  required bool fallbackToCurrent,
}) {
  final value = (raw ?? '').trim();
  if (value.isEmpty) return fallbackToCurrent ? currentColor : null;
  final lower = value.toLowerCase();
  if (lower == 'none' || lower == 'transparent') return null;
  if (lower == 'currentcolor') return currentColor;
  if (lower.startsWith('#') || lower.startsWith('rgb')) return value;
  const named = <String, String>{
    'white': '#FFFFFF',
    'black': '#000000',
    'red': '#FF0000',
    'green': '#008000',
    'blue': '#0000FF',
    'gray': '#808080',
    'grey': '#808080',
  };
  return named[lower] ?? currentColor;
}

_Matrix _parseTransform(String raw) {
  var result = _Matrix.identity;
  final reg = RegExp(r'([A-Za-z]+)\s*\(([^)]*)\)');
  for (final m in reg.allMatches(raw)) {
    final name = (m.group(1) ?? '').toLowerCase();
    final nums = (m.group(2) ?? '')
        .split(RegExp(r'[\s,]+'))
        .where((s) => s.isNotEmpty)
        .map(double.tryParse)
        .whereType<double>()
        .toList();
    _Matrix next = _Matrix.identity;
    if (name == 'translate' && nums.isNotEmpty) {
      next = _Matrix(1, 0, 0, 1, nums[0], nums.length > 1 ? nums[1] : 0);
    } else if (name == 'scale' && nums.isNotEmpty) {
      final sx = nums[0];
      final sy = nums.length > 1 ? nums[1] : sx;
      next = _Matrix(sx, 0, 0, sy, 0, 0);
    } else if (name == 'rotate' && nums.isNotEmpty) {
      final rad = nums[0] * math.pi / 180;
      final cosV = math.cos(rad);
      final sinV = math.sin(rad);
      final rot = _Matrix(cosV, sinV, -sinV, cosV, 0, 0);
      if (nums.length >= 3) {
        final cx = nums[1];
        final cy = nums[2];
        next = _Matrix(1, 0, 0, 1, cx, cy)
            .combine(rot)
            .combine(_Matrix(1, 0, 0, 1, -cx, -cy));
      } else {
        next = rot;
      }
    } else if (name == 'matrix' && nums.length >= 6) {
      next = _Matrix(nums[0], nums[1], nums[2], nums[3], nums[4], nums[5]);
    } else if (name == 'skewx' && nums.isNotEmpty) {
      next = _Matrix(1, 0, math.tan(nums[0] * math.pi / 180), 1, 0, 0);
    } else if (name == 'skewy' && nums.isNotEmpty) {
      next = _Matrix(1, math.tan(nums[0] * math.pi / 180), 0, 1, 0, 0);
    }
    result = result.combine(next);
  }
  return result;
}

List<_SubPathData> _shapeSubpaths(String tag, Map<String, String> attrs) {
  double numAttr(String key, [double fallback = 0]) =>
      double.tryParse((attrs[key] ?? '').trim()) ?? fallback;

  switch (tag) {
    case 'path':
      final d = attrs['d'];
      if (d == null || d.trim().isEmpty) return const [];
      return _SvgPathParser(d).parse();
    case 'circle':
      final cx = numAttr('cx');
      final cy = numAttr('cy');
      final r = numAttr('r');
      if (r <= 0) return const [];
      return [_ellipseSubpath(cx, cy, r, r)];
    case 'ellipse':
      final cx = numAttr('cx');
      final cy = numAttr('cy');
      final rx = numAttr('rx');
      final ry = numAttr('ry');
      if (rx <= 0 || ry <= 0) return const [];
      return [_ellipseSubpath(cx, cy, rx, ry)];
    case 'rect':
      final x = numAttr('x');
      final y = numAttr('y');
      final w = numAttr('width');
      final h = numAttr('height');
      if (w <= 0 || h <= 0) return const [];
      var rx = numAttr('rx', 0);
      var ry = numAttr('ry', rx);
      if (rx <= 0 && ry > 0) rx = ry;
      if (ry <= 0 && rx > 0) ry = rx;
      rx = rx.clamp(0, w / 2).toDouble();
      ry = ry.clamp(0, h / 2).toDouble();
      final d = rx > 0 && ry > 0
          ? 'M ${x + rx} $y H ${x + w - rx} A $rx $ry 0 0 1 ${x + w} ${y + ry} '
              'V ${y + h - ry} A $rx $ry 0 0 1 ${x + w - rx} ${y + h} '
              'H ${x + rx} A $rx $ry 0 0 1 $x ${y + h - ry} '
              'V ${y + ry} A $rx $ry 0 0 1 ${x + rx} $y Z'
          : 'M $x $y H ${x + w} V ${y + h} H $x Z';
      return _SvgPathParser(d).parse();
    case 'line':
      return [
        _SubPathData(
          nodes: [
            AnchorNode(id: uid('n'), x: numAttr('x1'), y: numAttr('y1')),
            AnchorNode(id: uid('n'), x: numAttr('x2'), y: numAttr('y2')),
          ],
          closed: false,
        ),
      ];
    case 'polyline':
    case 'polygon':
      final nums = (attrs['points'] ?? '')
          .split(RegExp(r'[\s,]+'))
          .where((s) => s.isNotEmpty)
          .map(double.tryParse)
          .whereType<double>()
          .toList();
      if (nums.length < 4) return const [];
      final nodes = <AnchorNode>[];
      for (var i = 0; i + 1 < nums.length; i += 2) {
        nodes.add(AnchorNode(id: uid('n'), x: nums[i], y: nums[i + 1]));
      }
      return [_SubPathData(nodes: nodes, closed: tag == 'polygon')];
    default:
      return const [];
  }
}

_SubPathData _ellipseSubpath(double cx, double cy, double rx, double ry) {
  const kappa = 0.5522847498307936;
  final kx = rx * kappa;
  final ky = ry * kappa;
  return _SubPathData(
    closed: true,
    nodes: [
      AnchorNode(
        id: uid('n'),
        x: cx + rx,
        y: cy,
        inHandle: Point(0, -ky),
        outHandle: Point(0, ky),
      ),
      AnchorNode(
        id: uid('n'),
        x: cx,
        y: cy + ry,
        inHandle: Point(kx, 0),
        outHandle: Point(-kx, 0),
      ),
      AnchorNode(
        id: uid('n'),
        x: cx - rx,
        y: cy,
        inHandle: Point(0, ky),
        outHandle: Point(0, -ky),
      ),
      AnchorNode(
        id: uid('n'),
        x: cx,
        y: cy - ry,
        inHandle: Point(-kx, 0),
        outHandle: Point(kx, 0),
      ),
    ],
  );
}

class _SvgPathParser {
  _SvgPathParser(this.source);

  final String source;
  final List<String> _tokens = [];
  int _index = 0;

  List<_SubPathData> parse() {
    _tokenize();
    final subpaths = <_SubPathData>[];
    _Builder? current;
    var curX = 0.0;
    var curY = 0.0;
    var startX = 0.0;
    var startY = 0.0;
    double? lastCubicCp2X;
    double? lastCubicCp2Y;
    double? lastQuadCpx;
    double? lastQuadCpy;
    String? previousCommand;
    String? command;

    double readNumber() {
      if (_index >= _tokens.length) return 0;
      final v = double.tryParse(_tokens[_index]) ?? 0;
      _index++;
      return v;
    }

    bool hasNumber() =>
        _index < _tokens.length && !_isCommandToken(_tokens[_index]);

    void ensureBuilder() {
      if (current == null || current!.closed) {
        current = _Builder(curX, curY);
        subpaths.add(current!.data);
      }
    }

    void lineTo(double x, double y) {
      ensureBuilder();
      current!.addNode(
        AnchorNode(id: uid('n'), x: x, y: y),
      );
      curX = x;
      curY = y;
    }

    void cubicTo(
      double cp1x,
      double cp1y,
      double cp2x,
      double cp2y,
      double x,
      double y,
    ) {
      ensureBuilder();
      current!.setLastOut(Point(cp1x - curX, cp1y - curY));
      current!.addNode(
        AnchorNode(
          id: uid('n'),
          x: x,
          y: y,
          inHandle: Point(cp2x - x, cp2y - y),
        ),
      );
      curX = x;
      curY = y;
    }

    while (_index < _tokens.length) {
      final token = _tokens[_index];
      if (_isCommandToken(token)) {
        command = token;
        _index++;
      } else if (command == null) {
        break;
      }
      final upper = command.toUpperCase();
      final relative = command != upper;
      switch (upper) {
        case 'M':
          var first = true;
          while (hasNumber()) {
            final x = readNumber() + (relative ? curX : 0);
            final y = readNumber() + (relative ? curY : 0);
            if (first) {
              current = _Builder(x, y);
              subpaths.add(current!.data);
              startX = x;
              startY = y;
              curX = x;
              curY = y;
              first = false;
            } else {
              lineTo(x, y);
            }
          }
          if (first) {
            // No coordinates supplied.
          }
          lastCubicCp2X = null;
          lastCubicCp2Y = null;
          lastQuadCpx = null;
          lastQuadCpy = null;
          command = relative ? 'l' : 'L';
          break;
        case 'L':
          while (hasNumber()) {
            final x = readNumber() + (relative ? curX : 0);
            final y = readNumber() + (relative ? curY : 0);
            lineTo(x, y);
          }
          lastCubicCp2X = null;
          lastCubicCp2Y = null;
          lastQuadCpx = null;
          lastQuadCpy = null;
          break;
        case 'H':
          while (hasNumber()) {
            final x = readNumber() + (relative ? curX : 0);
            lineTo(x, curY);
          }
          lastCubicCp2X = null;
          lastCubicCp2Y = null;
          lastQuadCpx = null;
          lastQuadCpy = null;
          break;
        case 'V':
          while (hasNumber()) {
            final y = readNumber() + (relative ? curY : 0);
            lineTo(curX, y);
          }
          lastCubicCp2X = null;
          lastCubicCp2Y = null;
          lastQuadCpx = null;
          lastQuadCpy = null;
          break;
        case 'C':
          while (hasNumber()) {
            final x1 = readNumber() + (relative ? curX : 0);
            final y1 = readNumber() + (relative ? curY : 0);
            final x2 = readNumber() + (relative ? curX : 0);
            final y2 = readNumber() + (relative ? curY : 0);
            final x = readNumber() + (relative ? curX : 0);
            final y = readNumber() + (relative ? curY : 0);
            cubicTo(x1, y1, x2, y2, x, y);
            lastCubicCp2X = x2;
            lastCubicCp2Y = y2;
            lastQuadCpx = null;
            lastQuadCpy = null;
          }
          break;
        case 'S':
          while (hasNumber()) {
            final prevWasCubic = previousCommand == 'C' ||
                previousCommand == 'S' ||
                previousCommand == 'c' ||
                previousCommand == 's';
            final x1 = prevWasCubic && lastCubicCp2X != null
                ? 2 * curX - lastCubicCp2X
                : curX;
            final y1 = prevWasCubic && lastCubicCp2Y != null
                ? 2 * curY - lastCubicCp2Y
                : curY;
            final x2 = readNumber() + (relative ? curX : 0);
            final y2 = readNumber() + (relative ? curY : 0);
            final x = readNumber() + (relative ? curX : 0);
            final y = readNumber() + (relative ? curY : 0);
            cubicTo(x1, y1, x2, y2, x, y);
            lastCubicCp2X = x2;
            lastCubicCp2Y = y2;
            lastQuadCpx = null;
            lastQuadCpy = null;
            previousCommand = command;
          }
          previousCommand = command;
          break;
        case 'Q':
          while (hasNumber()) {
            final qx = readNumber() + (relative ? curX : 0);
            final qy = readNumber() + (relative ? curY : 0);
            final x = readNumber() + (relative ? curX : 0);
            final y = readNumber() + (relative ? curY : 0);
            final cp1x = curX + 2 / 3 * (qx - curX);
            final cp1y = curY + 2 / 3 * (qy - curY);
            final cp2x = x + 2 / 3 * (qx - x);
            final cp2y = y + 2 / 3 * (qy - y);
            cubicTo(cp1x, cp1y, cp2x, cp2y, x, y);
            lastQuadCpx = qx;
            lastQuadCpy = qy;
            lastCubicCp2X = null;
            lastCubicCp2Y = null;
          }
          break;
        case 'T':
          while (hasNumber()) {
            final prevWasQuad = previousCommand == 'Q' ||
                previousCommand == 'T' ||
                previousCommand == 'q' ||
                previousCommand == 't';
            final qx = prevWasQuad && lastQuadCpx != null
                ? 2 * curX - lastQuadCpx
                : curX;
            final qy = prevWasQuad && lastQuadCpy != null
                ? 2 * curY - lastQuadCpy
                : curY;
            final x = readNumber() + (relative ? curX : 0);
            final y = readNumber() + (relative ? curY : 0);
            final cp1x = curX + 2 / 3 * (qx - curX);
            final cp1y = curY + 2 / 3 * (qy - curY);
            final cp2x = x + 2 / 3 * (qx - x);
            final cp2y = y + 2 / 3 * (qy - y);
            cubicTo(cp1x, cp1y, cp2x, cp2y, x, y);
            lastQuadCpx = qx;
            lastQuadCpy = qy;
            lastCubicCp2X = null;
            lastCubicCp2Y = null;
            previousCommand = command;
          }
          previousCommand = command;
          break;
        case 'A':
          while (hasNumber()) {
            final rx = readNumber();
            final ry = readNumber();
            final rotation = readNumber();
            final largeArc = readNumber() != 0;
            final sweep = readNumber() != 0;
            final x = readNumber() + (relative ? curX : 0);
            final y = readNumber() + (relative ? curY : 0);
            final segments = _arcToCubics(
              curX,
              curY,
              rx.abs(),
              ry.abs(),
              rotation,
              largeArc,
              sweep,
              x,
              y,
            );
            if (segments.isEmpty) {
              lineTo(x, y);
            } else {
              for (final seg in segments) {
                cubicTo(seg.$1, seg.$2, seg.$3, seg.$4, seg.$5, seg.$6);
              }
            }
            lastCubicCp2X = null;
            lastCubicCp2Y = null;
            lastQuadCpx = null;
            lastQuadCpy = null;
          }
          break;
        case 'Z':
          if (current != null && !current!.closed) {
            current!.close(startX, startY);
            curX = startX;
            curY = startY;
            current = null;
          }
          lastCubicCp2X = null;
          lastCubicCp2Y = null;
          lastQuadCpx = null;
          lastQuadCpy = null;
          previousCommand = command;
          break;
        default:
          _index++;
          break;
      }
      if (upper != 'Z') previousCommand = command;
    }

    return subpaths
        .where((sp) => sp.nodes.isNotEmpty)
        .map((sp) => sp)
        .toList();
  }

  void _tokenize() {
    var i = 0;
    final len = source.length;
    while (i < len) {
      final ch = source[i];
      if (ch.trim().isEmpty || ch == ',') {
        i++;
        continue;
      }
      if (_isCommandChar(ch)) {
        _tokens.add(ch);
        i++;
        continue;
      }
      final start = i;
      if (ch == '+' || ch == '-') i++;
      var sawDot = false;
      while (i < len) {
        final c = source[i];
        if (c == '.') {
          if (sawDot) break;
          sawDot = true;
          i++;
        } else if (_isDigit(c)) {
          i++;
        } else {
          break;
        }
      }
      if (i < len && (source[i] == 'e' || source[i] == 'E')) {
        final expStart = i;
        i++;
        if (i < len && (source[i] == '+' || source[i] == '-')) i++;
        final digitStart = i;
        while (i < len && _isDigit(source[i])) {
          i++;
        }
        if (i == digitStart) i = expStart;
      }
      if (i == start) {
        i++;
        continue;
      }
      _tokens.add(source.substring(start, i));
    }
  }

  static bool _isDigit(String c) => c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57;

  static bool _isCommandChar(String c) => 'MmZzLlHhVvCcSsQqTtAa'.contains(c);

  static bool _isCommandToken(String t) => t.length == 1 && _isCommandChar(t);
}

class _Builder {
  _Builder(double x, double y)
      : data = _SubPathData(
          nodes: [AnchorNode(id: uid('n'), x: x, y: y)],
          closed: false,
        );

  final _SubPathData data;

  bool get closed => data.closed;

  void addNode(AnchorNode node) => data.nodes.add(node);

  void setLastOut(Point handle) {
    if (data.nodes.isEmpty) return;
    final idx = data.nodes.length - 1;
    data.nodes[idx] = data.nodes[idx].copyWith(outHandle: handle);
  }

  void close(double startX, double startY) {
    final nodes = data.nodes;
    if (nodes.length >= 2) {
      final first = nodes.first;
      final last = nodes.last;
      if ((last.x - first.x).abs() < 1e-5 &&
          (last.y - first.y).abs() < 1e-5) {
        if (last.inHandle != null) {
          nodes[0] = first.copyWith(inHandle: last.inHandle);
        }
        nodes.removeLast();
      }
    }
    data.closed = true;
  }
}

List<(double, double, double, double, double, double)> _arcToCubics(
  double x1,
  double y1,
  double rx,
  double ry,
  double xAxisRotationDeg,
  bool largeArc,
  bool sweep,
  double x2,
  double y2,
) {
  if ((x1 - x2).abs() < 1e-9 && (y1 - y2).abs() < 1e-9) return [];
  if (rx <= 0 || ry <= 0) return [];
  final phi = xAxisRotationDeg * math.pi / 180;
  final cosPhi = math.cos(phi);
  final sinPhi = math.sin(phi);
  final dx = (x1 - x2) / 2;
  final dy = (y1 - y2) / 2;
  final x1p = cosPhi * dx + sinPhi * dy;
  final y1p = -sinPhi * dx + cosPhi * dy;
  var rxSq = rx * rx;
  var rySq = ry * ry;
  final x1pSq = x1p * x1p;
  final y1pSq = y1p * y1p;
  final lambda = x1pSq / rxSq + y1pSq / rySq;
  if (lambda > 1) {
    final scale = math.sqrt(lambda);
    rx *= scale;
    ry *= scale;
    rxSq = rx * rx;
    rySq = ry * ry;
  }
  final numerator = rxSq * rySq - rxSq * y1pSq - rySq * x1pSq;
  final denominator = rxSq * y1pSq + rySq * x1pSq;
  if (denominator == 0) return [];
  final sign = largeArc == sweep ? -1.0 : 1.0;
  final coef = sign * math.sqrt(math.max(0.0, numerator / denominator));
  final cxp = coef * (rx * y1p / ry);
  final cyp = coef * (-ry * x1p / rx);
  final cx = cosPhi * cxp - sinPhi * cyp + (x1 + x2) / 2;
  final cy = sinPhi * cxp + cosPhi * cyp + (y1 + y2) / 2;

  double angleBetween(double ux, double uy, double vx, double vy) =>
      math.atan2(ux * vy - uy * vx, ux * vx + uy * vy);

  final theta1 = angleBetween(
    1,
    0,
    (x1p - cxp) / rx,
    (y1p - cyp) / ry,
  );
  var delta = angleBetween(
    (x1p - cxp) / rx,
    (y1p - cyp) / ry,
    (-x1p - cxp) / rx,
    (-y1p - cyp) / ry,
  );
  if (!sweep && delta > 0) delta -= 2 * math.pi;
  if (sweep && delta < 0) delta += 2 * math.pi;

  final segments = math.max(1, (delta.abs() / (math.pi / 2)).ceil());
  final segDelta = delta / segments;
  final result = <(double, double, double, double, double, double)>[];
  var theta = theta1;
  for (var i = 0; i < segments; i++) {
    final alpha = 4 / 3 * math.tan(segDelta / 4);
    final cos1 = math.cos(theta);
    final sin1 = math.sin(theta);
    final theta2 = theta + segDelta;
    final cos2 = math.cos(theta2);
    final sin2 = math.sin(theta2);
    double px(double c, double s) =>
        cx + cosPhi * rx * c - sinPhi * ry * s;
    double py(double c, double s) =>
        cy + sinPhi * rx * c + cosPhi * ry * s;
    double tangentX(double c, double s) =>
        cosPhi * (-rx * s) - sinPhi * (ry * c);
    double tangentY(double c, double s) =>
        sinPhi * (-rx * s) + cosPhi * (ry * c);
    final p1x = px(cos1, sin1);
    final p1y = py(cos1, sin1);
    final p2x = px(cos2, sin2);
    final p2y = py(cos2, sin2);
    final c1x = p1x + alpha * tangentX(cos1, sin1);
    final c1y = p1y + alpha * tangentY(cos1, sin1);
    final c2x = p2x - alpha * tangentX(cos2, sin2);
    final c2y = p2y - alpha * tangentY(cos2, sin2);
    result.add((c1x, c1y, c2x, c2y, p2x, p2y));
    theta = theta2;
  }
  return result;
}
