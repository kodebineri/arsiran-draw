import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/vector.dart';

class StudioFontOption {
  const StudioFontOption(this.label, this.family);

  final String label;
  final String family;
}

const studioFonts = [
  StudioFontOption('Plus Jakarta Sans', '"Plus Jakarta Sans", sans-serif'),
  StudioFontOption('Inter', '"Inter", sans-serif'),
  StudioFontOption('Poppins', '"Poppins", sans-serif'),
  StudioFontOption('Montserrat', '"Montserrat", sans-serif'),
  StudioFontOption('DM Sans', '"DM Sans", sans-serif'),
  StudioFontOption('Space Grotesk', '"Space Grotesk", sans-serif'),
  StudioFontOption('Playfair Display', '"Playfair Display", serif'),
  StudioFontOption('Oswald', '"Oswald", sans-serif'),
  StudioFontOption('Lora', '"Lora", serif'),
  StudioFontOption('Merriweather', '"Merriweather", serif'),
  StudioFontOption('Libre Baskerville', '"Libre Baskerville", serif'),
  StudioFontOption('Cormorant Garamond', '"Cormorant Garamond", serif'),
  StudioFontOption('Bebas Neue', '"Bebas Neue", sans-serif'),
  StudioFontOption('Caveat', '"Caveat", cursive'),
  StudioFontOption('JetBrains Mono', '"JetBrains Mono", monospace'),
];

TextDefaults get defaultTextSettings => const TextDefaults(
      fontFamily: '"Plus Jakarta Sans", sans-serif',
      fontSize: 44,
      fontWeight: '600',
      fontStyle: TextFontStyle.normal,
      textAlign: TextAlignType.left,
      lineHeight: 1.25,
      letterSpacing: 0,
      padding: 16,
      frameFillEnabled: true,
      frameFillColor: '#1E293B',
      frameFillOpacity: 0.72,
      frameStrokeEnabled: true,
      frameStrokeColor: '#4F7DF3',
      frameStrokeWidth: 2,
      frameRadius: 12,
    );

class TextDefaults {
  const TextDefaults({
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
  });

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
}

String cleanFontFamily(String family) {
  final first = family.split(',').first.trim();
  return first.replaceAll('"', '').replaceAll("'", '');
}

FontWeight resolveFontWeight(String value) {
  switch (value) {
    case '500':
      return FontWeight.w500;
    case '600':
      return FontWeight.w600;
    case '700':
      return FontWeight.w700;
    default:
      return FontWeight.w400;
  }
}

FontStyle resolveFontStyle(TextFontStyle style) =>
    style == TextFontStyle.italic ? FontStyle.italic : FontStyle.normal;

TextStyle textObjectTextStyle(
  TextObject obj, {
  Color? color,
  double? heightFactor,
}) =>
    TextStyle(
      fontFamily: cleanFontFamily(obj.fontFamily),
      fontSize: obj.fontSize,
      fontWeight: resolveFontWeight(obj.fontWeight),
      fontStyle: resolveFontStyle(obj.fontStyle),
      letterSpacing: obj.letterSpacing,
      height: heightFactor,
      color: color ?? Colors.white,
    );

double _measureLineWidth(
  String text,
  TextStyle style,
  double fontSize,
  double letterSpacing,
) {
  if (text.isEmpty) return 0;
  try {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style.copyWith(fontSize: fontSize)),
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.noScaling,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width > 0 ? width : text.length * fontSize * 0.56;
  } catch (_) {
    return text.length * fontSize * 0.56;
  }
}

class TextLayoutMetrics {
  const TextLayoutMetrics({
    required this.lines,
    required this.boxWidth,
    required this.boxHeight,
    required this.contentWidth,
    required this.contentHeight,
    required this.lineHeightPx,
    required this.ascent,
    required this.padding,
  });

  final List<String> lines;
  final double boxWidth;
  final double boxHeight;
  final double contentWidth;
  final double contentHeight;
  final double lineHeightPx;
  final double ascent;
  final double padding;
}

TextLayoutMetrics layoutTextObject(TextObject obj) {
  final padding = obj.textMode == TextMode.frame ? (obj.padding > 0 ? obj.padding : 0.0) : 0.0;
  final lineHeightPx = math.max(8.0, obj.fontSize * obj.lineHeight);
  final ascent = obj.fontSize * 0.88;
  final rawText = obj.content.isNotEmpty ? obj.content : ' ';
  final paragraphs = rawText.split(RegExp(r'\r?\n'));
  final style = textObjectTextStyle(obj);

  if (obj.textMode == TextMode.point) {
    final lines = paragraphs;
    var maxW = 0.0;
    for (final line in lines) {
      final w = _measureLineWidth(line, style, obj.fontSize, obj.letterSpacing);
      if (w > maxW) maxW = w;
    }
    final contentWidth = math.max(math.max(24.0, obj.fontSize * 0.65), maxW);
    final contentHeight = math.max(lineHeightPx, lines.length * lineHeightPx);
    return TextLayoutMetrics(
      lines: lines,
      boxWidth: contentWidth,
      boxHeight: contentHeight,
      contentWidth: contentWidth,
      contentHeight: contentHeight,
      lineHeightPx: lineHeightPx,
      ascent: ascent,
      padding: 0,
    );
  }

  final maxContentWidth = math.max(20.0, obj.width - padding * 2);
  final wrappedLines = <String>[];

  for (final para in paragraphs) {
    if (para.isEmpty) {
      wrappedLines.add('');
      continue;
    }
    final tokens = RegExp(r'\s+|\S+')
        .allMatches(para)
        .map((m) => m.group(0)!)
        .toList();
    var currentLine = '';

    for (final token in tokens) {
      final candidate = currentLine + token;
      final candidateWidth = _measureLineWidth(
        candidate.trimRight(),
        style,
        obj.fontSize,
        obj.letterSpacing,
      );

      if (candidateWidth <= maxContentWidth || currentLine.isEmpty) {
        if (currentLine.isEmpty &&
            token.trim().length > 1 &&
            _measureLineWidth(token, style, obj.fontSize, obj.letterSpacing) >
                maxContentWidth) {
          var chunk = '';
          for (final ch in token.split('')) {
            if (chunk.isNotEmpty &&
                _measureLineWidth(chunk + ch, style, obj.fontSize, obj.letterSpacing) >
                    maxContentWidth) {
              wrappedLines.add(chunk);
              chunk = ch;
            } else {
              chunk += ch;
            }
          }
          currentLine = chunk;
        } else {
          currentLine = candidate;
        }
      } else {
        wrappedLines.add(currentLine.trimRight());
        currentLine = token.trimLeft();
      }
    }
    wrappedLines.add(currentLine.trimRight());
  }

  var measuredW = 0.0;
  for (final l in wrappedLines) {
    final lw = _measureLineWidth(l, style, obj.fontSize, obj.letterSpacing);
    if (lw > measuredW) measuredW = lw;
  }

  final contentHeight = math.max(lineHeightPx, wrappedLines.length * lineHeightPx);
  return TextLayoutMetrics(
    lines: wrappedLines.isNotEmpty ? wrappedLines : [''],
    boxWidth: math.max(40.0, obj.width),
    boxHeight: math.max(32.0, obj.height),
    contentWidth: measuredW,
    contentHeight: contentHeight,
    lineHeightPx: lineHeightPx,
    ascent: ascent,
    padding: padding,
  );
}

TextObject syncTextObjectDimensions(TextObject obj) {
  final metrics = layoutTextObject(obj);
  if (obj.textMode == TextMode.point) {
    return obj.copyWith(width: metrics.boxWidth, height: metrics.boxHeight);
  }
  return obj.copyWith(
    width: math.max(60.0, obj.width),
    height: math.max(36.0, obj.height),
  );
}

TextObject switchTextObjectMode(TextObject obj, TextMode nextMode) {
  if (obj.textMode == nextMode) return obj;
  if (nextMode == TextMode.frame) {
    final current = layoutTextObject(obj);
    final pad = math.max(12.0, obj.padding > 0 ? obj.padding : defaultTextSettings.padding);
    return obj.copyWith(
      textMode: TextMode.frame,
      name: obj.name == 'Text' ? 'Framed Text' : obj.name,
      padding: pad,
      width: math.max(180.0, current.boxWidth + pad * 2 + 16),
      height: math.max(88.0, current.boxHeight + pad * 2 + 8),
    );
  }

  final nextObj = obj.copyWith(
    textMode: TextMode.point,
    name: obj.name == 'Framed Text' ? 'Text' : obj.name,
    padding: 0,
  );
  return syncTextObjectDimensions(nextObj);
}

ButtonObject createButtonObject({
  required String id,
  required String layerId,
  required double x,
  required double y,
  double width = 180,
  double height = 64,
  String content = 'Button',
  ObjectStyle? style,
}) {
  final defaults = defaultTextSettings;
  return ButtonObject(
    id: id,
    name: content.trim().isEmpty ? 'Button' : content.trim(),
    layerId: layerId,
    visible: true,
    locked: false,
    style: style ??
        ObjectStyle(
          fillEnabled: true,
          fillType: FillType.solid,
          fillColor: '#4F7DF3',
          fillOpacity: 1,
          strokeEnabled: true,
          strokeColor: '#2F5FD0',
          strokeWidth: 1.5,
          strokeOpacity: 1,
          opacity: 1,
          blendMode: BlendModeType.normal,
        ),
    x: x,
    y: y,
    width: width,
    height: height,
    content: content,
    fontFamily: defaults.fontFamily,
    fontSize: 18,
    fontWeight: '600',
    fontStyle: TextFontStyle.normal,
    textAlign: TextAlignType.center,
    lineHeight: 1.2,
    letterSpacing: 0,
    padding: 20,
    cornerRadius: 12,
    textColor: '#FFFFFF',
  );
}

TextObject _buttonAsTextObject(ButtonObject obj) => TextObject(
      id: obj.id,
      name: obj.name,
      layerId: obj.layerId,
      visible: obj.visible,
      locked: obj.locked,
      clipParentId: obj.clipParentId,
      groupParentId: obj.groupParentId,
      style: obj.style,
      textMode: TextMode.frame,
      x: obj.x,
      y: obj.y,
      width: obj.width,
      height: obj.height,
      content: obj.content,
      fontFamily: obj.fontFamily,
      fontSize: obj.fontSize,
      fontWeight: obj.fontWeight,
      fontStyle: obj.fontStyle,
      textAlign: obj.textAlign,
      lineHeight: obj.lineHeight,
      letterSpacing: obj.letterSpacing,
      padding: obj.padding,
      frameFillEnabled: false,
      frameFillColor: '#000000',
      frameFillOpacity: 0,
      frameStrokeEnabled: false,
      frameStrokeColor: '#000000',
      frameStrokeWidth: 0,
      frameRadius: obj.cornerRadius,
    );

TextLayoutMetrics layoutButtonObject(ButtonObject obj) =>
    layoutTextObject(_buttonAsTextObject(obj));

/// Applies a new scalar padding value while keeping the label's content box
/// fixed: the button's width and height grow or shrink by twice the padding
/// delta so all four edges adjust together. The box also grows when needed so
/// the label always keeps at least the requested padding on every side.
/// Applies a new scalar padding value to framed text while keeping its text
/// content box fixed: width and height grow/shrink by twice the padding delta
/// so top/left and bottom/right insets adjust together, and the frame grows
/// when needed to keep the text fully padded instead of clipping.
TextObject applyTextPadding(TextObject obj, double padding) {
  if (obj.textMode != TextMode.frame) return obj;
  final nextPadding = padding.clamp(0.0, 400.0).toDouble();
  final delta = nextPadding - obj.padding;
  if (delta.abs() < 0.0001) return obj.copyWith(padding: nextPadding);
  final layout = layoutTextObject(obj);
  final nextWidth = math.max(
    math.max(60.0, layout.contentWidth + nextPadding * 2),
    obj.width + delta * 2,
  );
  final nextHeight = math.max(
    math.max(36.0, layout.contentHeight + nextPadding * 2),
    obj.height + delta * 2,
  );
  return obj.copyWith(
    padding: nextPadding,
    width: nextWidth,
    height: nextHeight,
  );
}

ButtonObject applyButtonPadding(ButtonObject obj, double padding) {
  final nextPadding = padding.clamp(0.0, 400.0).toDouble();
  final delta = nextPadding - obj.padding;
  if (delta.abs() < 0.0001) return obj.copyWith(padding: nextPadding);
  final layout = layoutButtonObject(obj);
  final nextWidth = math.max(
    math.max(40.0, layout.contentWidth + nextPadding * 2),
    obj.width + delta * 2,
  );
  final nextHeight = math.max(
    math.max(24.0, layout.contentHeight + nextPadding * 2),
    obj.height + delta * 2,
  );
  return obj.copyWith(
    padding: nextPadding,
    width: nextWidth,
    height: nextHeight,
  );
}

TextObject createTextObject({
  required String id,
  required String layerId,
  required TextMode textMode,
  required double x,
  required double y,
  double? width,
  double? height,
  String content = '',
  FillType fillType = FillType.solid,
  required String fillColor,
  required double fillOpacity,
  GradientConfig? fillGradient,
  String? fillImageSrc,
  double fillImageNaturalWidth = 100,
  double fillImageNaturalHeight = 100,
  double fillImageScale = 1,
  double fillImageRotation = 0,
  ImageFillMode fillImageMode = ImageFillMode.tile,
  String fillPatternId = 'halftone-dots',
  double fillPatternScale = 1,
  double fillPatternRotation = 0,
  required double opacity,
  required BlendModeType blendMode,
}) {
  final isFrame = textMode == TextMode.frame;
  final defaults = defaultTextSettings;
  return TextObject(
    id: id,
    name: isFrame ? 'Framed Text' : 'Text',
    layerId: layerId,
    visible: true,
    locked: false,
    textMode: textMode,
    x: x,
    y: y,
    width: isFrame ? math.max(120, width ?? 280) : 140,
    height: isFrame ? math.max(60, height ?? 120) : 56,
    rotation: 0,
    content: content,
    fontFamily: defaults.fontFamily,
    fontSize: defaults.fontSize,
    fontWeight: defaults.fontWeight,
    fontStyle: defaults.fontStyle,
    textAlign: defaults.textAlign,
    lineHeight: defaults.lineHeight,
    letterSpacing: defaults.letterSpacing,
    padding: isFrame ? defaults.padding : 0,
    frameFillEnabled: defaults.frameFillEnabled,
    frameFillColor: defaults.frameFillColor,
    frameFillOpacity: defaults.frameFillOpacity,
    frameStrokeEnabled: defaults.frameStrokeEnabled,
    frameStrokeColor: defaults.frameStrokeColor,
    frameStrokeWidth: defaults.frameStrokeWidth,
    frameRadius: defaults.frameRadius,
    style: ObjectStyle(
      fillEnabled: true,
      fillType: fillType,
      fillColor: fillColor,
      fillOpacity: fillOpacity,
      fillGradient: fillGradient,
      fillImageSrc: fillImageSrc,
      fillImageNaturalWidth: fillImageNaturalWidth,
      fillImageNaturalHeight: fillImageNaturalHeight,
      fillImageScale: fillImageScale,
      fillImageRotation: fillImageRotation,
      fillImageMode: fillImageMode,
      fillPatternId: fillPatternId,
      fillPatternScale: fillPatternScale,
      fillPatternRotation: fillPatternRotation,
      strokeEnabled: false,
      strokeWidth: 1.5,
      strokeOpacity: 1,
      opacity: opacity,
      blendMode: blendMode,
    ),
  );
}
