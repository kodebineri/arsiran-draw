import 'dart:math' as math;

import '../models/vector.dart';
import 'geometry.dart';
import 'ids.dart';
import 'text_layout.dart';
import 'vector_import_result.dart';

class _PsMatrix {
  const _PsMatrix(this.a, this.b, this.c, this.d, this.e, this.f);
  static const identity = _PsMatrix(1, 0, 0, 1, 0, 0);
  final double a;
  final double b;
  final double c;
  final double d;
  final double e;
  final double f;

  _PsMatrix combine(_PsMatrix other) => _PsMatrix(
        a * other.a + c * other.b,
        b * other.a + d * other.b,
        a * other.c + c * other.d,
        b * other.c + d * other.d,
        a * other.e + c * other.f + e,
        b * other.e + d * other.f + f,
      );

  Point apply(Point p) =>
      Point(a * p.x + c * p.y + e, b * p.x + d * p.y + f);

  double get scale => math.sqrt((a * a + b * b + c * c + d * d) / 2);
}

class _PsName {
  const _PsName(this.name);
  final String name;
}

class _PsString {
  const _PsString(this.value);
  final String value;
}

class _PsProc {
  const _PsProc(this.tokens);
  final List<dynamic> tokens;
}

class _PsArray {
  const _PsArray(this.values);
  final List<dynamic> values;
}

class _PsFont {
  const _PsFont(this.name, this.size);
  final String name;
  final double size;
}

class _PsContour {
  _PsContour(this.nodes) : closed = false;
  final List<AnchorNode> nodes;
  bool closed;
}

class _PsState {
  _PsState({_PsMatrix? ctm})
      : ctm = ctm ?? _PsMatrix.identity;

  _PsMatrix ctm;
  double r = 0;
  double g = 0;
  double b = 0;
  double lineWidth = 1;
  StrokeCapType cap = StrokeCapType.butt;
  StrokeJoinType join = StrokeJoinType.miter;
  Point currentPoint = const Point(0, 0);
  final List<_PsContour> contours = [];
  _PsContour? currentContour;
  _PsFont font = const _PsFont('Helvetica', 12);
  String? requestedFont;

  _PsState clone() => _PsState(ctm: ctm)
    ..r = r
    ..g = g
    ..b = b
    ..lineWidth = lineWidth
    ..cap = cap
    ..join = join
    ..currentPoint = currentPoint
    ..font = font
    ..requestedFont = requestedFont;

  void copyFrom(_PsState other) {
    ctm = other.ctm;
    r = other.r;
    g = other.g;
    b = other.b;
    lineWidth = other.lineWidth;
    cap = other.cap;
    join = other.join;
    currentPoint = other.currentPoint;
    font = other.font;
    requestedFont = other.requestedFont;
  }
}

String _hexFromUnitColor(double r, double g, double b) {
  int c(double v) => (v.clamp(0.0, 1.0) * 255).round();
  final value =
      (0xFF << 24) | (c(r) << 16) | (c(g) << 8) | c(b);
  return '#${value.toRadixString(16).substring(2).toUpperCase()}';
}

String _cleanPsFamily(String raw) {
  final withoutSubset = raw.split('+').last;
  final parts = withoutSubset.split('-');
  const suffixes = {
    'bold',
    'italic',
    'oblique',
    'bolditalic',
    'roman',
    'regular',
    'light',
    'medium',
    'semibold',
    'condensed',
    'narrow',
  };
  if (parts.length > 1 &&
      suffixes.any((suffix) => parts.last.toLowerCase().startsWith(suffix))) {
    return parts.sublist(0, parts.length - 1).join('-');
  }
  return withoutSubset;
}

bool _isItalicPsName(String name) {
  final lower = name.toLowerCase();
  return lower.contains('italic') || lower.contains('oblique');
}

String _weightFromPsName(String name) {
  final lower = name.toLowerCase();
  if (lower.contains('black') || lower.contains('heavy')) return '700';
  if (lower.contains('bold') || lower.contains('demi')) return '600';
  if (lower.contains('light') || lower.contains('thin')) return '400';
  return '400';
}

List<dynamic> _tokenizePs(String source, {int maxTokens = 300000}) {
  final tokens = <dynamic>[];
  var i = 0;
  final n = source.length;
  while (i < n && tokens.length < maxTokens) {
    final code = source.codeUnitAt(i);
    if (code == 0x09 || code == 0x0A || code == 0x0D || code == 0x20) {
      i++;
      continue;
    }
    if (code == 0x25) {
      // comment
      while (i < n && source.codeUnitAt(i) != 0x0A && source.codeUnitAt(i) != 0x0D) {
        i++;
      }
      continue;
    }
    if (code == 0x28) {
      // (string)
      i++;
      final buffer = StringBuffer();
      var depth = 1;
      while (i < n && depth > 0) {
        final ch = source[i];
        i++;
        if (ch == '\\' && i < n) {
          final next = source[i];
          i++;
          switch (next) {
            case 'n':
              buffer.write('\n');
            case 'r':
              buffer.write('\r');
            case 't':
              buffer.write('\t');
            case 'b':
              buffer.write('\b');
            case 'f':
              buffer.write('\f');
            case '(':
            case ')':
            case '\\':
              buffer.write(next);
            case '\r':
              if (i < n && source[i] == '\n') i++;
            case '\n':
              break;
            default:
              if (RegExp(r'[0-7]').hasMatch(next)) {
                var digits = next;
                for (var k = 0; k < 2 && i < n; k++) {
                  final c = source[i];
                  if (!RegExp(r'[0-7]').hasMatch(c)) break;
                  digits += c;
                  i++;
                }
                final value = int.tryParse(digits, radix: 8) ?? 0;
                buffer.writeCharCode(value);
              } else {
                buffer.write(next);
              }
          }
          continue;
        }
        if (ch == '(') {
          depth++;
          buffer.write(ch);
        } else if (ch == ')') {
          depth--;
          if (depth > 0) buffer.write(ch);
        } else {
          buffer.write(ch);
        }
      }
      tokens.add(_PsString(buffer.toString()));
      continue;
    }
    if (code == 0x3C) {
      // <hex string>
      final close = source.indexOf('>', i + 1);
      if (close > i) {
        final hex = source.substring(i + 1, close).replaceAll(RegExp(r'\s+'), '');
        final bytes = <int>[];
        for (var k = 0; k + 1 < hex.length; k += 2) {
          final v = int.tryParse(hex.substring(k, k + 2), radix: 16);
          if (v != null) bytes.add(v);
        }
        tokens.add(_PsString(String.fromCharCodes(bytes)));
        i = close + 1;
        continue;
      }
    }
    if (code == 0x7B) {
      // procedure { ... }
      i++;
      final innerStart = i;
      var depth = 1;
      while (i < n && depth > 0) {
        final ch = source.codeUnitAt(i);
        if (ch == 0x7B) depth++;
        if (ch == 0x7D) depth--;
        i++;
      }
      final inner = source.substring(innerStart, math.max(innerStart, i - 1));
      tokens.add(_PsProc(_tokenizePs(inner, maxTokens: 20000)));
      continue;
    }
    if (code == 0x5B) {
      // array [ ... ]
      i++;
      final list = <dynamic>[];
      while (i < n) {
        final ch = source.codeUnitAt(i);
        if (ch == 0x09 || ch == 0x0A || ch == 0x0D || ch == 0x20 || ch == 0x25) {
          if (ch == 0x25) {
            while (i < n &&
                source.codeUnitAt(i) != 0x0A &&
                source.codeUnitAt(i) != 0x0D) {
              i++;
            }
          } else {
            i++;
          }
          continue;
        }
        if (ch == 0x5D) {
          i++;
          break;
        }
        if (ch == 0x28) {
          final start = i;
          var depth = 0;
          while (i < n) {
            if (source[i] == '(') depth++;
            if (source[i] == ')') {
              depth--;
              if (depth == 0) {
                i++;
                break;
              }
            }
            i++;
          }
          final quoted = _tokenizePs(source.substring(start, i));
          list.addAll(quoted);
          continue;
        }
        final start = i;
        while (i < n) {
          final c = source.codeUnitAt(i);
          if (c == 0x09 || c == 0x0A || c == 0x0D || c == 0x20 || c == 0x5D) {
            break;
          }
          i++;
        }
        final word = source.substring(start, i);
        final num = double.tryParse(word);
        list.add(num ?? _PsName(word));
      }
      tokens.add(_PsArray(list));
      continue;
    }
    if (code == 0x5D || code == 0x7D) {
      i++;
      continue;
    }
    if (code == 0x2F) {
      // /Name
      i++;
      final start = i;
      while (i < n) {
        final c = source.codeUnitAt(i);
        if (c == 0x09 || c == 0x0A || c == 0x0D || c == 0x20 || c == 0x28 ||
            c == 0x29 || c == 0x3C || c == 0x3E || c == 0x5B || c == 0x5D ||
            c == 0x7B || c == 0x7D || c == 0x2F || c == 0x25) {
          break;
        }
        i++;
      }
      tokens.add(_PsName(source.substring(start, i)));
      continue;
    }
    final start = i;
    while (i < n) {
      final c = source.codeUnitAt(i);
      if (c == 0x09 || c == 0x0A || c == 0x0D || c == 0x20 || c == 0x28 ||
          c == 0x29 || c == 0x3C || c == 0x3E || c == 0x5B || c == 0x5D ||
          c == 0x7B || c == 0x7D || c == 0x2F || c == 0x25) {
        break;
      }
      i++;
    }
    final word = source.substring(start, i);
    final num = double.tryParse(word);
    tokens.add(num ?? word);
  }
  return tokens;
}

/// Parses common EPS/PostScript drawing operators into editable Arsiran
/// objects. Supports a practical subset: paths, fills/strokes, colors, line
/// styles, transforms, save/restore, and simple text/font operators.
VectorImportResult epsToImportVector(
  String source, {
  required String name,
  required String layerId,
  required ObjectStyle baseStyle,
  required String defaultFontFamily,
  Map<String, String> fontReplacements = const {},
}) {
  final objects = <VectorObject>[];
  final referencedFonts = <String>[];
  final seenFonts = <String>{};
  final bboxMatch = RegExp(
    r'%%(?:HiRes)?BoundingBox:\s*(-?[\d.]+)\s+(-?[\d.]+)\s+(-?[\d.]+)\s+(-?[\d.]+)',
  ).firstMatch(source);
  var bboxTop = 0.0;
  if (bboxMatch != null) {
    final upperY = double.tryParse(bboxMatch.group(4)!);
    if (upperY != null && upperY.isFinite) bboxTop = upperY;
  }
  var postScript = source;
  final eofIndex = postScript.indexOf('%%EOF');
  if (eofIndex >= 0) postScript = postScript.substring(0, eofIndex);
  final pageSetupIndex = postScript.indexOf('%%EndPageSetup');
  if (pageSetupIndex >= 0) {
    postScript = postScript.substring(pageSetupIndex + 14);
  } else {
    final trailerIndex = postScript.indexOf('%%Trailer');
    if (trailerIndex >= 0) postScript = postScript.substring(0, trailerIndex);
  }
  final state = _PsState(
    ctm: _PsMatrix(1, 0, 0, -1, 0, bboxTop),
  );
  final stack = <dynamic>[];
  final saved = <_PsState>[];
  final variables = <String, dynamic>{};
  var opBudget = 0;

  double popNum() {
    if (stack.isEmpty) return 0;
    final v = stack.removeLast();
    if (v is num) return v.toDouble();
    if (v is _PsName) return double.tryParse(v.name) ?? 0;
    return 0;
  }

  dynamic popValue() => stack.isEmpty ? null : stack.removeLast();

  void pushPathContour(Point p) {
    final contour = _PsContour([
      AnchorNode(id: uid('n'), x: p.x, y: p.y),
    ]);
    state.contours.add(contour);
    state.currentContour = contour;
  }

  void paintPath({required bool fill, required bool stroke}) {
    if (state.contours.isEmpty) return;
    final contours = <_PsContour>[];
    for (final contour in state.contours) {
      if (contour.nodes.length < 2) continue;
      if (fill) contour.closed = true;
      contours.add(contour);
    }
    if (contours.isNotEmpty) {
      final colorHex = _hexFromUnitColor(state.r, state.g, state.b);
      final main = contours.first;
      final style = baseStyle.copyWith(
        fillEnabled: fill,
        fillType: FillType.solid,
        fillColor: colorHex,
        fillOpacity: 1,
        fillGradient: null,
        clearGradient: true,
        strokeEnabled: stroke,
        strokeColor: colorHex,
        strokeWidth: math.max(0.25, state.lineWidth),
        strokeOpacity: 1,
        strokeCap: state.cap,
        strokeJoin: state.join,
        strokeDash: StrokeDashType.solid,
        opacity: 1,
        blendMode: BlendModeType.normal,
        clearPerspective: true,
      );
      objects.add(PathObject(
        id: uid('eps'),
        name: name,
        layerId: layerId,
        visible: true,
        locked: false,
        nodes: main.nodes,
        closed: main.closed,
        subpaths: contours.length > 1
            ? contours
                .sublist(1)
                .map((c) => SubPath(nodes: c.nodes, closed: c.closed))
                .toList()
            : const [],
        style: style,
      ));
    }
    state.contours.clear();
    state.currentContour = null;
  }

  void addText(String content) {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;
    final fontName = state.font.name;
    final familyRaw = _cleanPsFamily(fontName);
    final familyLower = familyRaw.toLowerCase();
    if (familyLower.isNotEmpty) {
      if (seenFonts.add(familyLower)) referencedFonts.add(familyRaw);
    }
    String mappedFamily = familyRaw;
    if (fontReplacements.containsKey(familyRaw)) {
      mappedFamily = fontReplacements[familyRaw]!;
    } else {
      for (final entry in fontReplacements.entries) {
        if (entry.key.toLowerCase() == familyLower) {
          mappedFamily = entry.value;
          break;
        }
      }
    }
    if (mappedFamily.isEmpty) mappedFamily = defaultFontFamily;
    mappedFamily = cleanFontFamily(mappedFamily).trim();
    final point = state.ctm.apply(state.currentPoint);
    final fontSize =
        (state.font.size * state.ctm.scale).clamp(1.0, 1000.0).toDouble();
    final style = baseStyle.copyWith(
      fillEnabled: true,
      fillType: FillType.solid,
      fillColor: _hexFromUnitColor(state.r, state.g, state.b),
      fillOpacity: 1,
      fillGradient: null,
      clearGradient: true,
      strokeEnabled: false,
      strokeWidth: 0,
      opacity: 1,
      blendMode: BlendModeType.normal,
      clearPerspective: true,
    );
    final text = TextObject(
      id: uid('text'),
      name: trimmed.length > 20 ? trimmed.substring(0, 20) : trimmed,
      layerId: layerId,
      visible: true,
      locked: false,
      style: style,
      textMode: TextMode.point,
      x: point.x,
      y: point.y - fontSize * 0.88,
      width: 140,
      height: math.max(24, fontSize * 1.2),
      content: trimmed,
      fontFamily: mappedFamily,
      fontSize: fontSize,
      fontWeight: _weightFromPsName(fontName),
      fontStyle: _isItalicPsName(fontName)
          ? TextFontStyle.italic
          : TextFontStyle.normal,
      textAlign: TextAlignType.left,
      lineHeight: 1.2,
      letterSpacing: 0,
      padding: 0,
      frameFillEnabled: false,
      frameFillColor: '#000000',
      frameFillOpacity: 0,
      frameStrokeEnabled: false,
      frameStrokeColor: '#000000',
      frameStrokeWidth: 0,
      frameRadius: 0,
    );
    objects.add(syncTextObjectDimensions(text));
  }

  bool executeTokens(List<dynamic> tokens, {int depth = 0}) {
    if (depth > 24) return false;
    for (final token in tokens) {
      if (opBudget++ > 2000000) return false;
      if (token is num || token is _PsString || token is _PsArray ||
          token is _PsProc) {
        stack.add(token);
        continue;
      }
      if (token is _PsName) {
        final remembered = variables[token.name.toLowerCase()];
        if (remembered != null) {
          if (remembered is _PsProc) {
            if (!executeTokens(remembered.tokens, depth: depth + 1)) {
              return false;
            }
          } else {
            stack.add(remembered);
          }
        } else {
          stack.add(token);
        }
        continue;
      }
      if (token is! String) continue;
      final variable = variables[token.toLowerCase()];
      if (variable != null) {
        if (variable is _PsProc) {
          if (!executeTokens(variable.tokens, depth: depth + 1)) {
            return false;
          }
        } else {
          stack.add(variable);
        }
        continue;
      }
      final command = switch (token) {
        'mo' => 'moveto',
        'li' => 'lineto',
        'cv' => 'curveto',
        'cp' => 'closepath',
        'np' || 'clp' || 'eclp' || 'nclp' => 'newpath',
        'f' => 'fill',
        'ef' => 'eofill',
        '@' => 'stroke',
        'lw' => 'setlinewidth',
        'lc' => 'setlinecap',
        'lj' => 'setlinejoin',
        'gry' => 'setgray',
        'rgb' => 'setrgbcolor',
        'cmyk' => 'setcmykcolor',
        'ct' => 'concat',
        'pgsv' => 'gsave',
        'pgrs' => 'grestore',
        _ => token,
      };
      switch (command) {
        case 'def':
          final value = popValue();
          final key = popValue();
          if (key is _PsName && value != null) {
            variables[key.name.toLowerCase()] = value;
          }
        case 'bind':
        case 'readonly':
          break;
        case 'dup':
          if (stack.isNotEmpty) stack.add(stack.last);
        case 'pop':
          if (stack.isNotEmpty) stack.removeLast();
        case 'exch':
          if (stack.length >= 2) {
            final a = stack.removeLast();
            final b = stack.removeLast();
            stack
              ..add(a)
              ..add(b);
          }
        case 'copy':
          final count = popNum().round().clamp(0, 64);
          if (stack.length >= count) {
            final slice = stack.sublist(stack.length - count);
            stack.addAll(slice);
          }
        case 'add':
          final b = popNum();
          final a = popNum();
          stack.add(a + b);
        case 'sub':
          final b = popNum();
          final a = popNum();
          stack.add(a - b);
        case 'mul':
          final b = popNum();
          final a = popNum();
          stack.add(a * b);
        case 'div':
          final b = popNum();
          final a = popNum();
          stack.add(b == 0 ? 0.0 : a / b);
        case 'neg':
          stack.add(-popNum());
        case 'abs':
          stack.add(popNum().abs());
        case 'if':
          final proc = popValue();
          final cond = popValue();
          if (cond is num && cond != 0 && proc is _PsProc) {
            if (!executeTokens(proc.tokens, depth: depth + 1)) return false;
          }
        case 'ifelse':
          final procFalse = popValue();
          final procTrue = popValue();
          final cond = popValue();
          final chosen = (cond is num && cond != 0) ? procTrue : procFalse;
          if (chosen is _PsProc) {
            if (!executeTokens(chosen.tokens, depth: depth + 1)) return false;
          }
        case 'exec':
          final proc = popValue();
          if (proc is _PsProc) {
            if (!executeTokens(proc.tokens, depth: depth + 1)) return false;
          }
        case 'load':
          final key = popValue();
          if (key is _PsName) {
            final value = variables[key.name.toLowerCase()];
            if (value != null) stack.add(value);
          }
        case 'gsave':
          saved.add(state.clone());
        case 'grestore':
          if (saved.isNotEmpty) state.copyFrom(saved.removeLast());
        case 'translate':
          final ty = popNum();
          final tx = popNum();
          state.ctm = state.ctm.combine(_PsMatrix(1, 0, 0, 1, tx, ty));
        case 'scale':
          final sy = popNum();
          final sx = popNum();
          state.ctm = state.ctm.combine(_PsMatrix(sx, 0, 0, sy, 0, 0));
        case 'rotate':
          final angle = popNum() * math.pi / 180;
          final cs = math.cos(angle);
          final sn = math.sin(angle);
          state.ctm = state.ctm.combine(_PsMatrix(cs, sn, -sn, cs, 0, 0));
        case 'concat':
          final top = popValue();
          if (top is _PsArray && top.values.length >= 6) {
            final vals = top.values
                .take(6)
                .map((v) => v is num ? v.toDouble() : 0.0)
                .toList();
            state.ctm = state.ctm.combine(
              _PsMatrix(vals[0], vals[1], vals[2], vals[3], vals[4], vals[5]),
            );
          } else if (top is num) {
            final a = top.toDouble();
            final b = popNum();
            final c = popNum();
            final d = popNum();
            final e = popNum();
            final f = popNum();
            state.ctm = state.ctm.combine(_PsMatrix(a, b, c, d, e, f));
          }
        case 'moveto':
          final y = popNum();
          final x = popNum();
          state.currentPoint = Point(x, y);
          pushPathContour(state.ctm.apply(state.currentPoint));
        case 'rmoveto':
          final dy = popNum();
          final dx = popNum();
          state.currentPoint = Point(
            state.currentPoint.x + dx,
            state.currentPoint.y + dy,
          );
          pushPathContour(state.ctm.apply(state.currentPoint));
        case 'lineto':
          final y = popNum();
          final x = popNum();
          state.currentPoint = Point(x, y);
          final p = state.ctm.apply(state.currentPoint);
          state.currentContour ??= _PsContour([]);
          if (state.contours.isEmpty) state.contours.add(state.currentContour!);
          state.currentContour!.nodes.add(AnchorNode(id: uid('n'), x: p.x, y: p.y));
        case 'rlineto':
          final dy = popNum();
          final dx = popNum();
          state.currentPoint = Point(
            state.currentPoint.x + dx,
            state.currentPoint.y + dy,
          );
          final p = state.ctm.apply(state.currentPoint);
          state.currentContour ??= _PsContour([]);
          if (state.contours.isEmpty) state.contours.add(state.currentContour!);
          state.currentContour!.nodes.add(AnchorNode(id: uid('n'), x: p.x, y: p.y));
        case 'curveto':
          final y3 = popNum();
          final x3 = popNum();
          final y2 = popNum();
          final x2 = popNum();
          final y1 = popNum();
          final x1 = popNum();
          final p1 = state.ctm.apply(Point(x1, y1));
          final p2 = state.ctm.apply(Point(x2, y2));
          final p3 = state.ctm.apply(Point(x3, y3));
          state.currentContour ??= _PsContour([]);
          if (state.contours.isEmpty) state.contours.add(state.currentContour!);
          final contour = state.currentContour!;
          if (contour.nodes.isEmpty) {
            contour.nodes.add(AnchorNode(
              id: uid('n'),
              x: state.ctm.apply(state.currentPoint).x,
              y: state.ctm.apply(state.currentPoint).y,
            ));
          }
          final last = contour.nodes.removeLast();
          contour.nodes.add(last.copyWith(
            outHandle: Point(p1.x - last.x, p1.y - last.y),
          ));
          contour.nodes.add(AnchorNode(
            id: uid('n'),
            x: p3.x,
            y: p3.y,
            inHandle: Point(p2.x - p3.x, p2.y - p3.y),
          ));
          state.currentPoint = Point(x3, y3);
        case 'closepath':
          state.currentContour?.closed = true;
        case 'newpath':
          state.contours.clear();
          state.currentContour = null;
        case 'fill':
        case 'eofill':
          paintPath(fill: true, stroke: false);
        case 'stroke':
          paintPath(fill: false, stroke: true);
        case 'fillstroke':
        case 'closefillstroke':
          paintPath(fill: true, stroke: true);
        case 'setrgbcolor':
          final b = popNum();
          final g = popNum();
          final r = popNum();
          state
            ..r = r
            ..g = g
            ..b = b;
        case 'setgray':
          final v = popNum();
          state
            ..r = v
            ..g = v
            ..b = v;
        case 'setcmykcolor':
          final k = popNum();
          final y = popNum();
          final m = popNum();
          final c = popNum();
          state
            ..r = (1 - c) * (1 - k)
            ..g = (1 - m) * (1 - k)
            ..b = (1 - y) * (1 - k);
        case 'setlinewidth':
          state.lineWidth = popNum();
        case 'setlinecap':
          final cap = popNum().round();
          state.cap = switch (cap) {
            1 => StrokeCapType.round,
            2 => StrokeCapType.square,
            _ => StrokeCapType.butt,
          };
        case 'setlinejoin':
          final join = popNum().round();
          state.join = switch (join) {
            1 => StrokeJoinType.round,
            2 => StrokeJoinType.bevel,
            _ => StrokeJoinType.miter,
          };
        case 'findfont':
          final fontName = popValue();
          final fontRaw = fontName is _PsName ? fontName.name : 'Helvetica';
          stack.add(_PsFont(fontRaw, state.font.size));
        case 'scalefont':
          final size = popNum();
          final font = popValue();
          final fontName = font is _PsFont
              ? font.name
              : (font is _PsName ? font.name : state.font.name);
          stack.add(_PsFont(fontName, size));
        case 'setfont':
          final font = popValue();
          if (font is _PsFont) state.font = font;
        case 'show':
          final value = popValue();
          if (value is _PsString) addText(value.value);
        case 'TJ':
          final value = popValue();
          if (value is _PsArray) {
            final buffer = StringBuffer();
            for (final part in value.values) {
              if (part is _PsString) buffer.write(part.value);
            }
            addText(buffer.toString());
          }
        case 'Tj':
          final value = popValue();
          if (value is _PsString) addText(value.value);
        case 'showpage':
          return true;
        default:
          // Ignore unsupported operators safely.
          break;
      }
    }
    return true;
  }

  executeTokens(_tokenizePs(postScript));
  if (state.contours.isNotEmpty) paintPath(fill: false, stroke: true);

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
  return VectorImportResult(
    objects: objects,
    referencedFonts: referencedFonts,
    width: minX.isFinite ? math.max(1.0, maxX - minX) : 1.0,
    height: minY.isFinite ? math.max(1.0, maxY - minY) : 1.0,
  );
}
