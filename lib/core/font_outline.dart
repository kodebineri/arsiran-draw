import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart' show TtfParser;

import '../models/vector.dart';
import 'font_manager.dart';
import 'ids.dart';
import 'text_layout.dart';

const double _f2Dot14 = 16384.0;
const double _italicSlant = 0.2126;
const double _quadToCubic = 2 / 3;

class _RawPoint {
  const _RawPoint(this.x, this.y, this.onCurve);

  final double x;
  final double y;
  final bool onCurve;
}

class _OutlineNode {
  _OutlineNode(this.x, this.y);

  final double x;
  final double y;
  Point? inHandle;
  Point? outHandle;
}

class _OutlineContour {
  const _OutlineContour(this.nodes);

  final List<_OutlineNode> nodes;
}

class _TtfOutlineParser {
  _TtfOutlineParser(this._parser, this._data);

  final TtfParser _parser;
  final ByteData _data;
  final Map<int, List<_OutlineContour>> _glyphCache = {};

  static _TtfOutlineParser? tryParse(Uint8List bytes) {
    try {
      final data = ByteData.sublistView(bytes);
      final parser = TtfParser(data);
      if (!parser.tableOffsets.containsKey(TtfParser.glyf_table) ||
          !parser.tableOffsets.containsKey(TtfParser.loca_table) ||
          parser.glyphOffsets.isEmpty ||
          parser.unitsPerEm <= 0) {
        return null;
      }
      return _TtfOutlineParser(parser, data);
    } catch (_) {
      // OpenType/CFF fonts have no TrueType glyf outlines; callers fall back
      // to the raster tracer in that case.
      return null;
    }
  }

  int get unitsPerEm => _parser.unitsPerEm;

  int? glyphIdFor(int codePoint) => _parser.charToGlyphIndexMap[codePoint];

  List<_OutlineContour> outlineForGlyph(int glyphId) {
    if (glyphId < 0) return const [];
    return _glyphCache.putIfAbsent(glyphId, () => _readGlyph(glyphId, 0));
  }

  List<_OutlineContour> _readGlyph(int glyphId, int depth) {
    if (depth > 8) return const [];
    if (glyphId >= _parser.glyphOffsets.length) return const [];
    final size = _parser.glyphSizes.length > glyphId
        ? _parser.glyphSizes[glyphId]
        : 0;
    if (size <= 0) return const [];
    final glyfBase = _parser.tableOffsets[TtfParser.glyf_table]!;
    final start = glyfBase + _parser.glyphOffsets[glyphId];
    if (start + 10 > _data.lengthInBytes) return const [];
    final contourCount = _data.getInt16(start);
    if (contourCount >= 0) {
      return _parseSimpleGlyph(start, contourCount);
    }
    return _parseCompoundGlyph(start, depth);
  }

  List<_OutlineContour> _parseSimpleGlyph(int start, int contourCount) {
    if (contourCount == 0) return const [];
    var offset = start + 10;
    if (offset + contourCount * 2 > _data.lengthInBytes) return const [];
    final endPoints = <int>[];
    for (var i = 0; i < contourCount; i++) {
      endPoints.add(_data.getUint16(offset));
      offset += 2;
    }
    final pointCount = endPoints.isEmpty ? 0 : endPoints.last + 1;
    if (offset + 2 > _data.lengthInBytes) return const [];
    final instructionLength = _data.getUint16(offset);
    offset += 2 + instructionLength;
    if (pointCount <= 0 || offset > _data.lengthInBytes) return const [];

    final flags = List<int>.filled(pointCount, 0);
    for (var i = 0; i < pointCount;) {
      if (offset >= _data.lengthInBytes) return const [];
      final flag = _data.getUint8(offset++);
      flags[i++] = flag;
      if (flag & 0x08 != 0) {
        if (offset >= _data.lengthInBytes) return const [];
        var repeat = _data.getUint8(offset++);
        while (repeat-- > 0 && i < pointCount) {
          flags[i++] = flag;
        }
      }
    }

    final xs = List<double>.filled(pointCount, 0);
    final ys = List<double>.filled(pointCount, 0);
    var currentX = 0;
    for (var i = 0; i < pointCount; i++) {
      final flag = flags[i];
      if (flag & 0x02 != 0) {
        if (offset >= _data.lengthInBytes) return const [];
        final delta = _data.getUint8(offset++);
        currentX += flag & 0x10 != 0 ? delta : -delta;
      } else if (flag & 0x10 == 0) {
        if (offset + 2 > _data.lengthInBytes) return const [];
        currentX += _data.getInt16(offset);
        offset += 2;
      }
      xs[i] = currentX.toDouble();
    }
    var currentY = 0;
    for (var i = 0; i < pointCount; i++) {
      final flag = flags[i];
      if (flag & 0x04 != 0) {
        if (offset >= _data.lengthInBytes) return const [];
        final delta = _data.getUint8(offset++);
        currentY += flag & 0x20 != 0 ? delta : -delta;
      } else if (flag & 0x20 == 0) {
        if (offset + 2 > _data.lengthInBytes) return const [];
        currentY += _data.getInt16(offset);
        offset += 2;
      }
      ys[i] = currentY.toDouble();
    }

    final contours = <_OutlineContour>[];
    var contourStart = 0;
    for (final endPoint in endPoints) {
      if (endPoint < contourStart || endPoint >= pointCount) {
        contourStart = endPoint + 1;
        continue;
      }
      final points = <_RawPoint>[];
      for (var i = contourStart; i <= endPoint; i++) {
        points.add(_RawPoint(xs[i], ys[i], flags[i] & 0x01 != 0));
      }
      contours.addAll(_contourToCubic(points));
      contourStart = endPoint + 1;
    }
    return contours;
  }

  List<_OutlineContour> _parseCompoundGlyph(int start, int depth) {
    var offset = start + 10;
    final contours = <_OutlineContour>[];
    var flags = 0x0020;
    var guard = 0;
    while (flags & 0x0020 != 0 && guard++ < 64) {
      if (offset + 4 > _data.lengthInBytes) break;
      flags = _data.getUint16(offset);
      final componentId = _data.getUint16(offset + 2);
      offset += 4;
      var arg1 = 0;
      var arg2 = 0;
      if (flags & 0x0001 != 0) {
        if (offset + 4 > _data.lengthInBytes) break;
        if (flags & 0x0002 != 0) {
          arg1 = _data.getInt16(offset);
          arg2 = _data.getInt16(offset + 2);
        } else {
          arg1 = _data.getUint16(offset);
          arg2 = _data.getUint16(offset + 2);
        }
        offset += 4;
      } else {
        if (offset + 2 > _data.lengthInBytes) break;
        if (flags & 0x0002 != 0) {
          arg1 = _data.getInt8(offset);
          arg2 = _data.getInt8(offset + 1);
        } else {
          arg1 = _data.getUint8(offset);
          arg2 = _data.getUint8(offset + 1);
        }
        offset += 2;
      }

      var a = 1.0;
      var b = 0.0;
      var c = 0.0;
      var d = 1.0;
      if (flags & 0x0008 != 0) {
        if (offset + 2 > _data.lengthInBytes) break;
        final s = _data.getInt16(offset) / _f2Dot14;
        a = s;
        d = s;
        offset += 2;
      } else if (flags & 0x0040 != 0) {
        if (offset + 4 > _data.lengthInBytes) break;
        a = _data.getInt16(offset) / _f2Dot14;
        d = _data.getInt16(offset + 2) / _f2Dot14;
        offset += 4;
      } else if (flags & 0x0080 != 0) {
        if (offset + 8 > _data.lengthInBytes) break;
        a = _data.getInt16(offset) / _f2Dot14;
        b = _data.getInt16(offset + 2) / _f2Dot14;
        c = _data.getInt16(offset + 4) / _f2Dot14;
        d = _data.getInt16(offset + 6) / _f2Dot14;
        offset += 8;
      }

      var dx = 0.0;
      var dy = 0.0;
      if (flags & 0x0002 != 0) {
        dx = arg1.toDouble();
        dy = arg2.toDouble();
        if (flags & 0x0800 != 0) {
          final sx = a * dx + c * dy;
          final sy = b * dx + d * dy;
          dx = sx;
          dy = sy;
        }
      } else {
        // Point-matched components need the already assembled outline to
        // resolve their offset; rare in text faces. Skip the attachment shift.
        dx = 0;
        dy = 0;
      }

      final component = _readGlyph(componentId, depth + 1);
      for (final contour in component) {
        final transformedNodes = <_OutlineNode>[];
        for (final node in contour.nodes) {
          final nx = a * node.x + c * node.y + dx;
          final ny = b * node.x + d * node.y + dy;
          final out = _OutlineNode(nx, ny);
          if (node.inHandle != null) {
            final h = node.inHandle!;
            out.inHandle = Point(a * h.x + c * h.y, b * h.x + d * h.y);
          }
          if (node.outHandle != null) {
            final h = node.outHandle!;
            out.outHandle = Point(a * h.x + c * h.y, b * h.x + d * h.y);
          }
          transformedNodes.add(out);
        }
        if (transformedNodes.length >= 2) {
          contours.add(_OutlineContour(transformedNodes));
        }
      }
    }
    return contours;
  }

  List<_OutlineContour> _contourToCubic(List<_RawPoint> raw) {
    if (raw.length < 2) return const [];
    final points = <_RawPoint>[];
    for (final point in raw) {
      if (points.isNotEmpty) {
        final last = points.last;
        if (last.onCurve == point.onCurve &&
            (last.x - point.x).abs() < 1e-6 &&
            (last.y - point.y).abs() < 1e-6) {
          continue;
        }
      }
      points.add(point);
    }
    if (points.length > 1) {
      final first = points.first;
      final last = points.last;
      if (first.onCurve &&
          last.onCurve &&
          (first.x - last.x).abs() < 1e-6 &&
          (first.y - last.y).abs() < 1e-6) {
        points.removeLast();
      }
    }
    if (points.length < 2) return const [];

    var startIndex = points.indexWhere((point) => point.onCurve);
    var ordered = points;
    if (startIndex == -1) {
      final first = points.first;
      final last = points.last;
      ordered = [
        _RawPoint(
          (first.x + last.x) / 2,
          (first.y + last.y) / 2,
          true,
        ),
        ...points,
      ];
      startIndex = 0;
    } else if (startIndex != 0) {
      ordered = [
        ...points.sublist(startIndex),
        ...points.sublist(0, startIndex),
      ];
    }

    final anchors = <_OutlineNode>[
      _OutlineNode(ordered.first.x, ordered.first.y),
    ];
    var current = anchors.first;
    _RawPoint? control;

    for (var i = 1; i < ordered.length; i++) {
      final point = ordered[i];
      if (point.onCurve) {
        if (control == null) {
          final next = _OutlineNode(point.x, point.y);
          anchors.add(next);
          current = next;
        } else {
          final q = control;
          current.outHandle = Point(
            (q.x - current.x) * _quadToCubic,
            (q.y - current.y) * _quadToCubic,
          );
          final next = _OutlineNode(point.x, point.y);
          next.inHandle = Point(
            (q.x - point.x) * _quadToCubic,
            (q.y - point.y) * _quadToCubic,
          );
          anchors.add(next);
          current = next;
          control = null;
        }
      } else if (control == null) {
        control = point;
      } else {
        final q = control;
        final mx = (q.x + point.x) / 2;
        final my = (q.y + point.y) / 2;
        current.outHandle = Point(
          (q.x - current.x) * _quadToCubic,
          (q.y - current.y) * _quadToCubic,
        );
        final next = _OutlineNode(mx, my);
        next.inHandle = Point(
          (q.x - mx) * _quadToCubic,
          (q.y - my) * _quadToCubic,
        );
        anchors.add(next);
        current = next;
        control = point;
      }
    }

    final closingControl = control;
    if (closingControl != null) {
      current.outHandle = Point(
        (closingControl.x - current.x) * _quadToCubic,
        (closingControl.y - current.y) * _quadToCubic,
      );
      anchors.first.inHandle = Point(
        (closingControl.x - anchors.first.x) * _quadToCubic,
        (closingControl.y - anchors.first.y) * _quadToCubic,
      );
    }
    if (anchors.length < 2) return const [];
    return [_OutlineContour(anchors)];
  }
}

_TtfOutlineParser? _parserForBytes(Uint8List bytes) {
  final existing = _outlineParserCache[bytes];
  if (existing != null) return existing;
  final parsed = _TtfOutlineParser.tryParse(bytes);
  if (parsed != null) _outlineParserCache[bytes] = parsed;
  return parsed;
}

final Expando<_TtfOutlineParser> _outlineParserCache =
    Expando<_TtfOutlineParser>('arsiran.ttfOutlineParser');

int _fontWeightValue(String weight) {
  switch (weight.trim()) {
    case '500':
      return 500;
    case '600':
      return 600;
    case '700':
    case 'bold':
      return 700;
    default:
      return 400;
  }
}

double _measureTextWidth(String text, TextStyle style) {
  if (text.isEmpty) return 0;
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.noScaling,
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// Builds a single compound [PathObject] whose subpaths are the real glyph
/// outlines for [obj]. Returns `null` when the font data is unavailable or is
/// not TrueType (CFF/OpenType), so callers can use the raster fallback.
Future<PathObject?> buildTextOutlinePath(
  TextObject obj, {
  required ObjectStyle style,
}) async {
  if (obj.content.trim().isEmpty) return null;
  if (obj.followPathId != null) return null;
  final weight = _fontWeightValue(obj.fontWeight);
  final fontBytes =
      await FontManager.instance.fontBytesFor(obj.fontFamily, weight);
  if (fontBytes == null) return null;
  final parser = _parserForBytes(fontBytes);
  if (parser == null) return null;

  final layout = layoutTextObject(obj);
  final textStyle = textObjectTextStyle(obj);
  final scale = obj.fontSize / parser.unitsPerEm;
  final italic = obj.fontStyle == TextFontStyle.italic;
  final cx = obj.x + layout.boxWidth / 2;
  final cy = obj.y + layout.boxHeight / 2;
  final shearTan =
      obj.shear == 0 ? 0.0 : math.tan(obj.shear * math.pi / 180);
  final rotation = obj.rotation * math.pi / 180;
  final cosR = math.cos(rotation);
  final sinR = math.sin(rotation);

  Point toWorld(double originX, double baselineY, double gx, double gy) {
    var lx = originX + gx * scale;
    var ly = baselineY - gy * scale;
    if (italic) lx += gy * scale * _italicSlant;
    var dx = lx - cx;
    var dy = ly - cy;
    if (obj.flipX) dx = -dx;
    if (obj.flipY) dy = -dy;
    if (shearTan != 0) dx += shearTan * dy;
    final rx = dx * cosR - dy * sinR;
    final ry = dx * sinR + dy * cosR;
    return Point(rx + cx, ry + cy);
  }

  final subpaths = <SubPath>[];
  for (var lineIndex = 0; lineIndex < layout.lines.length; lineIndex++) {
    final line = layout.lines[lineIndex];
    final lineText = line.isEmpty ? ' ' : line;
    final fullWidth = _measureTextWidth(lineText, textStyle);
    final double drawX;
    if (obj.textAlign == TextAlignType.center) {
      drawX = obj.x + layout.boxWidth / 2 - fullWidth / 2;
    } else if (obj.textAlign == TextAlignType.right) {
      drawX = obj.x + layout.boxWidth - layout.padding - fullWidth;
    } else {
      drawX = obj.x + layout.padding;
    }
    final baselineY =
        obj.y + layout.padding + layout.ascent + lineIndex * layout.lineHeightPx;

    var cursorX = drawX;
    var codeUnitOffset = 0;
    for (final rune in lineText.runes) {
      final glyphId = parser.glyphIdFor(rune);
      if (glyphId == null) return null;
      final blank = rune == 0x20 || rune == 0xA0 || rune == 0x09;
      if (!blank) {
        for (final contour in parser.outlineForGlyph(glyphId)) {
          final nodes = <AnchorNode>[];
          for (final node in contour.nodes) {
            final anchor = toWorld(cursorX, baselineY, node.x, node.y);
            Point? inHandle;
            Point? outHandle;
            if (node.inHandle != null) {
              final h = node.inHandle!;
              final hp = toWorld(
                cursorX,
                baselineY,
                node.x + h.x,
                node.y + h.y,
              );
              inHandle = Point(hp.x - anchor.x, hp.y - anchor.y);
            }
            if (node.outHandle != null) {
              final h = node.outHandle!;
              final hp = toWorld(
                cursorX,
                baselineY,
                node.x + h.x,
                node.y + h.y,
              );
              outHandle = Point(hp.x - anchor.x, hp.y - anchor.y);
            }
            nodes.add(AnchorNode(
              id: uid('n'),
              x: anchor.x,
              y: anchor.y,
              inHandle: inHandle,
              outHandle: outHandle,
              mode: inHandle != null && outHandle != null
                  ? NodeHandleMode.smooth
                  : NodeHandleMode.corner,
            ));
          }
          if (nodes.length >= 2) {
            subpaths.add(SubPath(nodes: nodes, closed: true));
          }
        }
      }
      codeUnitOffset += rune > 0xFFFF ? 2 : 1;
      cursorX = drawX +
          _measureTextWidth(lineText.substring(0, codeUnitOffset), textStyle);
    }
  }

  if (subpaths.isEmpty) return null;
  return PathObject(
    id: uid('trace'),
    name: '${obj.name} (Curve)',
    layerId: obj.layerId,
    visible: true,
    locked: false,
    style: style,
    nodes: subpaths.first.nodes,
    closed: true,
    subpaths: subpaths.length > 1 ? subpaths.sublist(1) : const [],
    fillRule: 'nonzero',
  );
}
