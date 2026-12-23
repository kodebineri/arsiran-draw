import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/vector.dart';
import 'sanitize.dart';

/// Categories used by the Pro pattern fill picker.
enum PatternCategory { halftone, hatching, geometric, botanical }

extension PatternCategoryLabel on PatternCategory {
  String get label => switch (this) {
        PatternCategory.halftone => 'Halftone',
        PatternCategory.hatching => 'Hatching',
        PatternCategory.geometric => 'Geometric',
        PatternCategory.botanical => 'Botanical',
      };
}

/// One vector mark inside a 48x48 repeating pattern tile.
sealed class PatternMark {
  const PatternMark({required this.opacity});

  final double opacity;
}

/// A filled or stroked SVG path using M/L/Q/C/Z absolute commands.
class PatternPathMark extends PatternMark {
  const PatternPathMark(
    this.pathData, {
    required this.filled,
    this.strokeWidth = 1.6,
    super.opacity = 1,
  });

  final String pathData;
  final bool filled;
  final double strokeWidth;
}

/// A vector circle inside the repeating tile.
class PatternCircleMark extends PatternMark {
  const PatternCircleMark(
    this.cx,
    this.cy,
    this.radius, {
    required this.filled,
    this.strokeWidth = 1.6,
    super.opacity = 1,
  });

  final double cx;
  final double cy;
  final double radius;
  final bool filled;
  final double strokeWidth;
}

class VectorPatternPreset {
  const VectorPatternPreset({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.marks,
  });

  final String id;
  final String name;
  final PatternCategory category;
  final String description;
  final List<PatternMark> marks;
}

const double patternTileSize = 48;

String _n(double value) {
  final rounded = (value * 100).round() / 100;
  if (rounded == rounded.roundToDouble()) return rounded.round().toString();
  return rounded.toString();
}

PatternPathMark _fill(String data, {double opacity = 1}) =>
    PatternPathMark(data, filled: true, opacity: opacity);

PatternPathMark _stroke(
  String data, {
  double width = 1.7,
  double opacity = 1,
}) =>
    PatternPathMark(data, filled: false, strokeWidth: width, opacity: opacity);

PatternCircleMark _dot(
  double x,
  double y,
  double r, {
  bool filled = true,
  double strokeWidth = 1.5,
  double opacity = 1,
}) =>
    PatternCircleMark(
      x,
      y,
      r,
      filled: filled,
      strokeWidth: strokeWidth,
      opacity: opacity,
    );

String _slashHatch({double spacing = 12}) {
  final parts = <String>[];
  for (var c = 0.0; c <= 96.0; c += spacing) {
    parts.add('M${_n(c)} 0 L${_n(c - 48)} 48');
  }
  return parts.join(' ');
}

String _backslashHatch({double spacing = 12}) {
  final parts = <String>[];
  for (var c = -48.0; c <= 48.0; c += spacing) {
    parts.add('M0 ${_n(c)} L48 ${_n(c + 48)}');
  }
  return parts.join(' ');
}

String _leafPath(
  double bx,
  double by,
  double tx,
  double ty,
  double width, {
  double bend = 0,
}) {
  final dx = tx - bx;
  final dy = ty - by;
  final len = math.sqrt(dx * dx + dy * dy);
  if (len < 0.001) return '';
  final px = -dy / len * width;
  final py = dx / len * width;
  final bx0 = bx + bend * -dy / len;
  final by0 = by + bend * dx / len;
  final tx0 = tx + bend * -dy / len;
  final ty0 = ty + bend * dx / len;
  final c1x = bx0 + dx * 0.25 + px;
  final c1y = by0 + dy * 0.25 + py;
  final c2x = bx0 + dx * 0.75 + px;
  final c2y = by0 + dy * 0.75 + py;
  final c3x = bx0 + dx * 0.75 - px;
  final c3y = by0 + dy * 0.75 - py;
  final c4x = bx0 + dx * 0.25 - px;
  final c4y = by0 + dy * 0.25 - py;
  return 'M${_n(bx0)} ${_n(by0)} '
      'C${_n(c1x)} ${_n(c1y)} ${_n(c2x)} ${_n(c2y)} ${_n(tx0)} ${_n(ty0)} '
      'C${_n(c3x)} ${_n(c3y)} ${_n(c4x)} ${_n(c4y)} ${_n(bx0)} ${_n(by0)} Z';
}

String _diamondPath(double cx, double cy, double rx, double ry) {
  final l = _n(cx - rx);
  final r = _n(cx + rx);
  final t = _n(cy - ry);
  final b = _n(cy + ry);
  return 'M${_n(cx)} $t L$r ${_n(cy)} L${_n(cx)} $b L$l ${_n(cy)} Z';
}

List<PatternCircleMark> _flower({
  required double cx,
  required double cy,
  required double petalDistance,
  required double petalRadius,
  required double centerRadius,
  double petalOpacity = 0.72,
  int petals = 5,
}) {
  final marks = <PatternCircleMark>[];
  for (var i = 0; i < petals; i++) {
    final a = -math.pi / 2 + i * math.pi * 2 / petals;
    marks.add(
      _dot(
        cx + math.cos(a) * petalDistance,
        cy + math.sin(a) * petalDistance,
        petalRadius,
        opacity: petalOpacity,
      ),
    );
  }
  marks.add(_dot(cx, cy, centerRadius, opacity: 1));
  return marks;
}

List<PatternMark> _fernMarks() {
  final marks = <PatternMark>[];
  void frond(double x0, double y0, double x1, double y1, double x2, double y2,
      double side) {
    final stem = 'M${_n(x0)} ${_n(y0)} Q${_n(x1)} ${_n(y1)} ${_n(x2)} ${_n(y2)}';
    marks.add(_stroke(stem, width: 1.6));
    for (var i = 1; i <= 8; i++) {
      final t = i / 9;
      final mt = 1 - t;
      final x = mt * mt * x0 + 2 * mt * t * x1 + t * t * x2;
      final y = mt * mt * y0 + 2 * mt * t * y1 + t * t * y2;
      final tx = 2 * mt * (x1 - x0) + 2 * t * (x2 - x1);
      final ty = 2 * mt * (y1 - y0) + 2 * t * (y2 - y1);
      final len = math.sqrt(tx * tx + ty * ty);
      if (len < 0.001) continue;
      final nx = -ty / len * side;
      final ny = tx / len * side;
      final leafLen = 10.5 * (1 - t * 0.65);
      final perpX = nx * 6.5 + tx / len * 2.5;
      final perpY = ny * 6.5 + ty / len * 2.5;
      final leaf = _leafPath(x, y, x + perpX, y + perpY, leafLen * 0.48);
      if (leaf.isNotEmpty) marks.add(_fill(leaf, opacity: 0.9));
    }
  }

  frond(11, 45, 7, 24, 23, 4, 1);
  frond(37, 45, 41, 28, 30, 10, -1);
  return marks;
}

final List<VectorPatternPreset> vectorPatternPresets = [
  // ---------------------------------------------------------------- Halftone
  VectorPatternPreset(
    id: 'halftone-dots',
    name: 'Halftone Dots',
    category: PatternCategory.halftone,
    description: 'Classic comic-book dot screen.',
    marks: [
      for (var row = 0; row < 4; row++)
        for (var col = 0; col < 4; col++)
          _dot(6 + col * 12, 6 + row * 12, 2.75, opacity: 0.95),
    ],
  ),
  VectorPatternPreset(
    id: 'halftone-rings',
    name: 'Halftone Rings',
    category: PatternCategory.halftone,
    description: 'Open rings with a pin-dot centre.',
    marks: [
      for (final cx in const [12.0, 36.0])
        for (final cy in const [12.0, 36.0]) ...[
          _dot(cx, cy, 5.4, filled: false, strokeWidth: 2.2),
          _dot(cx, cy, 1.15),
        ],
    ],
  ),
  VectorPatternPreset(
    id: 'micro-screen',
    name: 'Micro Screen',
    category: PatternCategory.halftone,
    description: 'Fine, light screen for subtle texture.',
    marks: [
      for (var row = 0; row < 6; row++)
        for (var col = 0; col < 6; col++)
          _dot(4 + col * 8, 4 + row * 8, 1.2, opacity: 0.82),
    ],
  ),
  VectorPatternPreset(
    id: 'diamond-screen',
    name: 'Diamond Screen',
    category: PatternCategory.halftone,
    description: 'Angular halftone diamonds.',
    marks: [
      for (final spec in const [
        (12.0, 12.0),
        (36.0, 36.0),
        (36.0, 12.0),
        (12.0, 36.0),
      ])
        _fill(_diamondPath(spec.$1, spec.$2, 4.8, 6.2), opacity: 0.9),
    ],
  ),
  // ---------------------------------------------------------------- Hatching
  VectorPatternPreset(
    id: 'pinstripe',
    name: 'Pinstripe',
    category: PatternCategory.hatching,
    description: 'Confident vertical fashion stripes.',
    marks: [
      _stroke(
        [for (var x = 6.0; x <= 42.0; x += 12) 'M${_n(x)} -4 L${_n(x)} 52']
            .join(' '),
        width: 1.9,
      ),
    ],
  ),
  VectorPatternPreset(
    id: 'diagonal-hatch',
    name: 'Diagonal Hatch',
    category: PatternCategory.hatching,
    description: 'Clean 45-degree technical hatching.',
    marks: [_stroke(_slashHatch(spacing: 12), width: 1.7)],
  ),
  VectorPatternPreset(
    id: 'crosshatch',
    name: 'Crosshatch',
    category: PatternCategory.hatching,
    description: 'Layered sketchbook crosshatching.',
    marks: [
      _stroke(_slashHatch(spacing: 12), width: 1.25),
      _stroke(_backslashHatch(spacing: 12), width: 1.25),
    ],
  ),
  VectorPatternPreset(
    id: 'herringbone',
    name: 'Herringbone Hatch',
    category: PatternCategory.hatching,
    description: 'Interlocking zig-zag weave.',
    marks: [
      _stroke(
        'M0 16 L12 4 L24 16 L36 4 L48 16 '
        'M0 40 L12 28 L24 40 L36 28 L48 40',
        width: 1.65,
      ),
      _stroke(
        'M0 28 L12 16 L24 28 L36 16 L48 28 '
        'M0 52 L12 40 L24 52 L36 40 L48 52',
        width: 1.0,
        opacity: 0.55,
      ),
    ],
  ),
  // ---------------------------------------------------------------- Geometric
  VectorPatternPreset(
    id: 'checkerboard',
    name: 'Checkerboard',
    category: PatternCategory.geometric,
    description: 'Bold 4x4 checker tiles.',
    marks: [
      _fill(
        [
          for (var row = 0; row < 4; row++)
            for (var col = 0; col < 4; col++)
              if ((row + col).isEven)
                'M${_n(col * 12)} ${_n(row * 12)} '
                    'L${_n(col * 12 + 12)} ${_n(row * 12)} '
                    'L${_n(col * 12 + 12)} ${_n(row * 12 + 12)} '
                    'L${_n(col * 12)} ${_n(row * 12 + 12)} Z',
        ].join(' '),
        opacity: 0.93,
      ),
      _stroke(
        [
          for (var row = 0; row < 4; row++)
            for (var col = 0; col < 4; col++)
              if ((row + col).isOdd)
                'M${_n(col * 12)} ${_n(row * 12)} '
                    'L${_n(col * 12 + 12)} ${_n(row * 12)} '
                    'L${_n(col * 12 + 12)} ${_n(row * 12 + 12)} '
                    'L${_n(col * 12)} ${_n(row * 12 + 12)} Z',
        ].join(' '),
        width: 1.2,
        opacity: 0.8,
      ),
    ],
  ),
  VectorPatternPreset(
    id: 'triangle-tiles',
    name: 'Triangle Tiles',
    category: PatternCategory.geometric,
    description: 'Pinwheel triangles with open linework.',
    marks: [
      _fill(
        'M0 0 L24 0 L24 24 Z M48 0 L48 24 L24 24 Z '
        'M0 48 L0 24 L24 24 Z M48 48 L24 48 L24 24 Z',
        opacity: 0.9,
      ),
      _stroke(
        'M0 0 L24 0 L24 24 L0 24 Z M24 0 L48 0 L48 24 L24 24 Z '
        'M0 24 L24 24 L24 48 L0 48 Z M24 24 L48 24 L48 48 L24 48 Z',
        width: 1.35,
      ),
    ],
  ),
  VectorPatternPreset(
    id: 'retro-arcs',
    name: 'Retro Arcs',
    category: PatternCategory.geometric,
    description: '70s quarter-circle arcs and pin-dots.',
    marks: [
      _stroke(
        'M24 0 Q24 24 0 24 M48 24 Q24 24 24 48 '
        'M24 48 Q24 24 48 24 M0 24 Q24 24 24 0',
        width: 2.3,
      ),
      _stroke(
        'M16 8 Q16 16 8 16 M40 8 Q40 16 32 16 '
        'M16 40 Q16 32 8 32 M40 40 Q40 32 32 32',
        width: 1.45,
        opacity: 0.78,
      ),
      _dot(24, 24, 2.4),
    ],
  ),
  VectorPatternPreset(
    id: 'brick-grid',
    name: 'Brick Grid',
    category: PatternCategory.geometric,
    description: 'Offset architectural brick joints.',
    marks: [
      _stroke(
        'M0 4 L48 4 M0 16 L48 16 M0 28 L48 28 M0 40 L48 40',
        width: 1.55,
      ),
      _stroke(
        'M12 4 L12 16 M36 4 L36 16 '
        'M0 16 L0 28 M24 16 L24 28 M48 16 L48 28 '
        'M12 28 L12 40 M36 28 L36 40 '
        'M0 40 L0 52 M24 40 L24 52 M48 40 L48 52',
        width: 1.55,
      ),
    ],
  ),
  // ---------------------------------------------------------------- Botanical
  VectorPatternPreset(
    id: 'botanical-leaf',
    name: 'Botanical Leaf',
    category: PatternCategory.botanical,
    description: 'Block-print sprig with paired leaves.',
    marks: [
      _stroke('M23 47 Q21 29 29 4', width: 1.7),
      _fill(_leafPath(23, 37, 7, 22, 5.0)),
      _fill(_leafPath(25, 37, 41, 22, 5.0)),
      _fill(_leafPath(25, 25, 14, 10, 3.8)),
      _fill(_leafPath(27, 25, 38, 10, 3.8)),
      _fill(_leafPath(28, 13, 24, 4, 2.8)),
      _fill(_leafPath(29, 13, 34, 4, 2.8)),
    ],
  ),
  VectorPatternPreset(
    id: 'wildflower',
    name: 'Wildflower Meadow',
    category: PatternCategory.botanical,
    description: 'Scattered five-petal wildflowers.',
    marks: [
      ..._flower(
        cx: 12,
        cy: 14,
        petalDistance: 5.3,
        petalRadius: 2.7,
        centerRadius: 2.1,
      ),
      ..._flower(
        cx: 36,
        cy: 36,
        petalDistance: 6.0,
        petalRadius: 3.0,
        centerRadius: 2.3,
      ),
      _stroke('M12 19 Q13 28 8 36', width: 1.2, opacity: 0.75),
      _stroke('M36 42 Q37 46 34 54', width: 1.2, opacity: 0.75),
      _fill(_leafPath(11, 28, 16, 24, 1.9), opacity: 0.8),
      _fill(_leafPath(36, 45, 41, 43, 1.9), opacity: 0.8),
      _dot(28, 10, 1.3, opacity: 0.8),
      _dot(44, 22, 1.1, opacity: 0.7),
      _dot(4, 27, 1.1, opacity: 0.7),
    ],
  ),
  VectorPatternPreset(
    id: 'fern-frond',
    name: 'Fern Frond',
    category: PatternCategory.botanical,
    description: 'Delicate curling fern leaves.',
    marks: _fernMarks(),
  ),
  VectorPatternPreset(
    id: 'petal-scatter',
    name: 'Petal Scatter',
    category: PatternCategory.botanical,
    description: 'Floating curved petals with seed dots.',
    marks: [
      _fill(_leafPath(9, 13, 21, 7, 3.2, bend: 1.2), opacity: 0.9),
      _fill(_leafPath(35, 11, 43, 21, 2.8, bend: -1.2), opacity: 0.88),
      _fill(_leafPath(24, 26, 20, 38, 3.0, bend: 1.4), opacity: 0.9),
      _fill(_leafPath(39, 35, 46, 44, 2.7, bend: -1.0), opacity: 0.86),
      _fill(_leafPath(7, 36, 15, 43, 2.5, bend: 1.0), opacity: 0.84),
      _fill(_leafPath(30, 25, 34, 15, 2.3, bend: -1.4), opacity: 0.8),
      _dot(28, 44, 1.4, opacity: 0.82),
      _dot(16, 23, 1.15, opacity: 0.75),
      _dot(41, 5, 1.0, opacity: 0.75),
      _dot(4, 25, 1.25, opacity: 0.75),
    ],
  ),
];

VectorPatternPreset vectorPatternPresetById(String? id) {
  for (final preset in vectorPatternPresets) {
    if (preset.id == id) return preset;
  }
  return vectorPatternPresets.first;
}

/// Parses the small absolute M/L/Q/C/Z subset used by pattern definitions.
Path parsePatternPath(String data) {
  final path = Path();
  final tokens = RegExp(r'[MLCQZ]|[-+]?(?:\d*\.\d+|\d+\.?)(?:[eE][-+]?\d+)?')
      .allMatches(data)
      .map((m) => m.group(0)!)
      .toList();
  var index = 0;
  String? command;
  double read() => double.parse(tokens[index++]);

  while (index < tokens.length) {
    final token = tokens[index];
    if (RegExp(r'^[MLCQZ]$').hasMatch(token)) {
      command = token;
      index++;
      if (command == 'Z') {
        path.close();
        command = null;
      }
      continue;
    }
    if (command == null) {
      index++;
      continue;
    }
    switch (command) {
      case 'M':
        path.moveTo(read(), read());
        command = 'L';
      case 'L':
        path.lineTo(read(), read());
      case 'Q':
        final cx = read();
        final cy = read();
        final x = read();
        final y = read();
        path.quadraticBezierTo(cx, cy, x, y);
      case 'C':
        final c1x = read();
        final c1y = read();
        final c2x = read();
        final c2y = read();
        final x = read();
        final y = read();
        path.cubicTo(c1x, c1y, c2x, c2y, x, y);
      default:
        index++;
    }
  }
  return path;
}

/// Draws one normalized 48x48 pattern tile scaled to [size] on [canvas].
void paintPatternTile(
  Canvas canvas, {
  required VectorPatternPreset preset,
  required double size,
  required Color color,
}) {
  canvas.save();
  canvas.scale(size / patternTileSize);
  for (final mark in preset.marks) {
    final paint = Paint()
      ..isAntiAlias = true
      ..color = color.withValues(
        alpha: (color.a * mark.opacity.clamp(0.0, 1.0)).clamp(0.0, 1.0),
      );
    switch (mark) {
      case PatternPathMark():
        final path = parsePatternPath(mark.pathData);
        if (mark.filled) {
          paint.style = PaintingStyle.fill;
          canvas.drawPath(path, paint);
        } else {
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = mark.strokeWidth
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round;
          canvas.drawPath(path, paint);
        }
      case PatternCircleMark():
        if (mark.filled) {
          paint.style = PaintingStyle.fill;
          canvas.drawCircle(Offset(mark.cx, mark.cy), mark.radius, paint);
        } else {
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = mark.strokeWidth;
          canvas.drawCircle(Offset(mark.cx, mark.cy), mark.radius, paint);
        }
    }
  }
  canvas.restore();
}

String _patternTileSvg(VectorPatternPreset preset, String ink) {
  final buffer = StringBuffer();
  for (final mark in preset.marks) {
    final opacity = mark.opacity.clamp(0.0, 1.0);
    final opacityAttr =
        opacity < 0.999 ? ' opacity="${_n(opacity)}"' : '';
    switch (mark) {
      case PatternPathMark():
        if (mark.filled) {
          buffer.write(
            '<path d="${mark.pathData}" fill="$ink" stroke="none"$opacityAttr />',
          );
        } else {
          buffer.write(
            '<path d="${mark.pathData}" fill="none" stroke="$ink" '
            'stroke-width="${_n(mark.strokeWidth)}" stroke-linecap="round" '
            'stroke-linejoin="round"$opacityAttr />',
          );
        }
      case PatternCircleMark():
        if (mark.filled) {
          buffer.write(
            '<circle cx="${_n(mark.cx)}" cy="${_n(mark.cy)}" '
            'r="${_n(mark.radius)}" fill="$ink" stroke="none"$opacityAttr />',
          );
        } else {
          buffer.write(
            '<circle cx="${_n(mark.cx)}" cy="${_n(mark.cy)}" '
            'r="${_n(mark.radius)}" fill="none" stroke="$ink" '
            'stroke-width="${_n(mark.strokeWidth)}"$opacityAttr />',
          );
        }
    }
  }
  return buffer.toString();
}

/// Builds the `<pattern>` definition used by SVG and HTML export.
String renderPatternSvgDef(
  String safeId,
  ObjectStyle style,
  Rect bounds,
) {
  if (!style.fillEnabled || style.fillType != FillType.pattern) return '';
  final preset = vectorPatternPresetById(style.fillPatternId);
  final ink = sanitizeColor(style.fillColor, fallback: '#4F7DF3');
  final scale = style.fillPatternScale.clamp(0.25, 4.0).toDouble();
  final tile = patternTileSize * scale;
  final cx = bounds.center.dx;
  final cy = bounds.center.dy;
  final left = cx - tile / 2;
  final top = cy - tile / 2;
  final rotation = style.fillPatternRotation;
  final transform = rotation % 360 != 0
      ? ' patternTransform="rotate(${_n(rotation)} ${_n(cx)} ${_n(cy)})"'
      : '';
  final tileScale = tile / patternTileSize;
  return '<pattern id="pat_$safeId" patternUnits="userSpaceOnUse" '
      'x="${_n(left)}" y="${_n(top)}" width="${_n(tile)}" height="${_n(tile)}"$transform>'
      '<g transform="scale(${_n(tileScale)})">${_patternTileSvg(preset, ink)}</g>'
      '</pattern>';
}
