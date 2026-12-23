import 'dart:math' as math;

import '../models/vector.dart';
import 'connector.dart';
import 'geometry.dart';
import 'group_mask.dart';
import 'renderer.dart' show parseColor;
import 'sanitize.dart';
import 'svg_export.dart'
    show escapeXml, serializeDocumentToSvg, strokeDashArray, svgPreserveAspectRatio;
import 'text_layout.dart';
import 'units.dart';

String _safeId(String id) => sanitizeExportId(id);

String _cssColor(String value) {
  final color = parseColor(value);
  final rgb = color.toARGB32() & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0')}';
}

String _cssRgba(String value, double opacity) {
  final color = parseColor(value);
  final argb = color.toARGB32();
  final r = (argb >> 16) & 0xFF;
  final g = (argb >> 8) & 0xFF;
  final b = argb & 0xFF;
  return 'rgba($r, $g, $b, ${opacity.clamp(0.0, 1.0).toStringAsFixed(3)})';
}

String _cleanCssFont(String family) => sanitizeFontFamily(family);

String _transformAttr(
  double cx,
  double cy, {
  double rotation = 0,
  double shear = 0,
  bool flipX = false,
  bool flipY = false,
}) {
  final transforms = <String>[];
  if (rotation != 0) transforms.add('rotate($rotation $cx $cy)');
  if (shear != 0) {
    transforms.add(
      'translate($cx $cy) skewX($shear) translate(-$cx -$cy)',
    );
  }
  if (flipX || flipY) {
    final fx = flipX ? -1 : 1;
    final fy = flipY ? -1 : 1;
    transforms.add(
      'translate($cx $cy) scale($fx $fy) translate(-$cx -$cy)',
    );
  }
  return transforms.isEmpty ? '' : ' transform="${transforms.join(' ')}"';
}

String _cssFilterFor(VectorObject obj) {
  final effects = obj.style.effects;
  if (effects.isEmpty) return '';
  final needsSvgFilter = effects.any(
    (e) => e.isInner || e.kind == EffectKind.blurMotion,
  );
  if (needsSvgFilter) return ' filter: url(#fx_${_safeId(obj.id)});';
  final parts = <String>[];
  for (final effect in effects) {
    final sigma = (effect.radius / 2).clamp(0.05, 100.0);
    if (effect.kind == EffectKind.blurGaussian) {
      parts.add('blur(${sigma.toStringAsFixed(2)}px)');
    } else if (effect.isOuter) {
      parts.add(
        'drop-shadow(${effect.offsetX.toStringAsFixed(2)}px '
        '${effect.offsetY.toStringAsFixed(2)}px '
        '${sigma.toStringAsFixed(2)}px '
        '${_cssRgba(effect.color, effect.opacity)})',
      );
    }
  }
  return parts.isEmpty ? '' : ' filter: ${parts.join(' ')};';
}

String serializeDocumentToHtml(
  VectorDocument doc, {
  double? exportDpi,
  int? outputWidth,
  int? outputHeight,
}) {
  final svgSource = serializeDocumentToSvg(
    doc,
    exportDpi: exportDpi,
    outputWidth: outputWidth,
    outputHeight: outputHeight,
  );
  final defsMatch = RegExp(
    r'^  <defs>\n([\s\S]*?)\n  </defs>\n',
    multiLine: true,
  ).firstMatch(svgSource);
  final sharedDefs = defsMatch?.group(1) ?? '';
  final dims = resolveExportPixelDimensions(
    doc.artboard,
    exportDpi,
    outputWidth: outputWidth,
    outputHeight: outputHeight,
  );
  final artboard = doc.artboard;
  final css = <String>[];
  final extraDefs = <String>[];

  String objectClass(VectorObject obj) => 'k-o-${_safeId(obj.id)}';

  void addObjectCss(VectorObject obj) {
    final style = obj.style;
    final safe = _safeId(obj.id);
    final className = objectClass(obj);
    final fill = !style.fillEnabled
        ? 'none'
        : style.fillType == FillType.solid
            ? _cssColor(style.fillColor)
            : style.fillType == FillType.image
                ? 'url(#imgfill_$safe)'
                : style.fillType == FillType.pattern
                    ? 'url(#pat_$safe)'
                    : 'url(#grad_$safe)';
    final stroke = style.strokeEnabled ? _cssColor(style.strokeColor) : 'none';
    final strokeWidth = style.strokeEnabled ? style.strokeWidth : 0.0;
    final dash = style.strokeEnabled
        ? strokeDashArray(style.strokeDash, style.strokeWidth)
        : null;
    final buffer = StringBuffer()
      ..write('.$className {')
      ..write('fill: $fill;')
      ..write('fill-opacity: ${style.fillEnabled ? style.fillOpacity : 1.0};')
      ..write('stroke: $stroke;')
      ..write('stroke-opacity: ${style.strokeEnabled ? style.strokeOpacity : 1.0};')
      ..write('stroke-width: ${strokeWidth}px;')
      ..write('stroke-linecap: ${style.strokeCap.name};')
      ..write('stroke-linejoin: ${style.strokeJoin.name};');
    if (dash != null) buffer.write('stroke-dasharray: $dash;');
    buffer
      ..write('opacity: ${style.opacity};')
      ..write(_cssFilterFor(obj));
    if (style.blendMode != BlendModeType.normal) {
      buffer.write('mix-blend-mode: ${style.blendMode.name};');
    }
    final perspective = perspectiveTransformFor(obj);
    if (perspective != null) {
      buffer
        ..write('transform: ${perspective.cssMatrix3d()};')
        ..write('transform-origin: 0px 0px;')
        ..write('transform-box: view-box;');
    }
    if (obj is TextObject) {
      final anchor = switch (obj.textAlign) {
        TextAlignType.center => 'middle',
        TextAlignType.right => 'end',
        TextAlignType.left => 'start',
      };
      buffer
        ..write('font-family: ${_cleanCssFont(obj.fontFamily)};')
        ..write('font-size: ${obj.fontSize}px;')
        ..write('font-weight: ${sanitizeFontWeight(obj.fontWeight)};')
        ..write('font-style: ${obj.fontStyle.name};')
        ..write('letter-spacing: ${obj.letterSpacing}px;')
        ..write('text-anchor: $anchor;')
        ..write('white-space: pre;');
    }
    buffer.writeln('}');
    css.add(buffer.toString());
  }

  String renderNode(
    VectorObject obj,
    List<VectorObject> layerObjs,
    List<VectorObject> allObjects,
  ) {
    if (!obj.visible) return '';
    if (obj is GroupObject) {
      final safe = _safeId(obj.id);
      css.add(
        '.k-g-$safe { opacity: ${obj.style.opacity}; '
        '${obj.style.blendMode != BlendModeType.normal ? 'mix-blend-mode: ${obj.style.blendMode.name};' : ''} }',
      );
      final members = layerObjs
          .where((c) =>
              c.visible &&
              getValidGroupParent(layerObjs, c)?.id == obj.id &&
              getValidClipParent(layerObjs, c) == null)
          .toList();
      if (members.isEmpty) return '';
      final memberMarkup = members
          .map((m) => renderNode(m, layerObjs, allObjects))
          .where((s) => s.isNotEmpty)
          .join('\n');
      return '<g class="k-g-$safe" data-name="${escapeXml(obj.name)}">\n$memberMarkup\n</g>';
    }

    final style = obj.style;
    final safe = _safeId(obj.id);
    final className = objectClass(obj);
    addObjectCss(obj);
    final parts = <String>[];

    if (obj is TextObject) {
      final layout = layoutTextObject(obj);
      final cx = obj.x + layout.boxWidth / 2;
      final cy = obj.y + layout.boxHeight / 2;
      final transform = _transformAttr(
        cx,
        cy,
        rotation: obj.rotation,
        shear: obj.shear,
        flipX: obj.flipX,
        flipY: obj.flipY,
      );
      final followPathId = obj.followPathId;
      if (followPathId != null) {
        final target =
            allObjects.where((o) => o.id == followPathId).firstOrNull;
        if (target != null &&
            target is! GroupObject &&
            target is! ImageObject &&
            target is! TextObject) {
          final d = pathObjectToSvgPath(shapeToPathObject(target));
          final pathId = 'html_textpath_$safe';
          extraDefs.add('<path id="$pathId" d="$d" />');
          final offsetPct =
              (obj.followPathOffset.clamp(0, 1) * 100).toStringAsFixed(1);
          parts.add(
            '<text><textPath href="#$pathId" startOffset="$offsetPct%">'
            '${escapeXml(obj.content.replaceAll(RegExp(r'\r?\n'), ' '))}'
            '</textPath></text>',
          );
          final inner = '<g$transform>${parts.join('\n')}</g>';
          return '<g class="$className" data-name="${escapeXml(obj.name)}">\n$inner\n</g>';
        }
      }
      if (obj.textMode == TextMode.frame) {
        final clipId = 'html_frame_clip_$safe';
        extraDefs.add(
          '<clipPath id="$clipId"><rect x="${obj.x}" y="${obj.y}" '
          'width="${layout.boxWidth}" height="${layout.boxHeight}" '
          'rx="${obj.frameRadius}" /></clipPath>',
        );
      }
      final frameEnabled = obj.textMode == TextMode.frame &&
          (obj.frameFillEnabled || obj.frameStrokeEnabled);
      if (frameEnabled) {
        final frameClass = 'k-frame-$safe';
        css.add(
          '.$frameClass { '
          'fill: ${obj.frameFillEnabled ? _cssColor(obj.frameFillColor) : 'none'}; '
          'fill-opacity: ${obj.frameFillEnabled ? obj.frameFillOpacity : 0}; '
          'stroke: ${obj.frameStrokeEnabled ? _cssColor(obj.frameStrokeColor) : 'none'}; '
          'stroke-opacity: ${obj.frameStrokeEnabled ? 1 : 0}; '
          'stroke-width: ${obj.frameStrokeEnabled ? obj.frameStrokeWidth : 0}px; }',
        );
        parts.add(
          '<rect class="$frameClass" x="${obj.x}" y="${obj.y}" '
          'width="${layout.boxWidth}" height="${layout.boxHeight}" '
          'rx="${obj.frameRadius}" />',
        );
      }
      final clipAttr = obj.textMode == TextMode.frame
          ? ' clip-path="url(#html_frame_clip_$safe)"'
          : '';
      final pad = layout.padding;
      final textX = obj.textAlign == TextAlignType.center
          ? obj.x + layout.boxWidth / 2
          : obj.textAlign == TextAlignType.right
              ? obj.x + layout.boxWidth - pad
              : obj.x + pad;
      final baseY = obj.y + pad + layout.ascent;
      final tspans = layout.lines.asMap().entries.map((entry) {
        final y = (baseY + entry.key * layout.lineHeightPx).toStringAsFixed(2);
        final line = entry.value;
        return '<tspan x="$textX" y="$y">'
            '${line.isNotEmpty ? escapeXml(line) : '&#160;'}</tspan>';
      }).join();
      parts.add('<text$clipAttr>$tspans</text>');
      return '<g class="$className" data-name="${escapeXml(obj.name)}">\n'
          '<g$transform>${parts.join('\n')}</g>\n</g>';
    }

    if (obj is ButtonObject) {
      final layout = layoutButtonObject(obj);
      final cx = obj.x + obj.width / 2;
      final cy = obj.y + obj.height / 2;
      final transform = _transformAttr(
        cx,
        cy,
        rotation: obj.rotation,
        shear: obj.shear,
        flipX: obj.flipX,
        flipY: obj.flipY,
      );
      final radius = math.max(
        0.0,
        math.min(
          obj.cornerRadius.abs(),
          math.min(obj.width.abs(), obj.height.abs()) / 2,
        ),
      );
      final clipId = 'html_btn_clip_$safe';
      extraDefs.add(
        '<clipPath id="$clipId"><rect x="${obj.x}" y="${obj.y}" '
        'width="${obj.width}" height="${obj.height}" '
        'rx="$radius" /></clipPath>',
      );
      final textClass = 'k-btn-text-$safe';
      final anchor = switch (obj.textAlign) {
        TextAlignType.center => 'middle',
        TextAlignType.right => 'end',
        TextAlignType.left => 'start',
      };
      css.add(
        '.$textClass { '
        'fill: ${_cssColor(obj.textColor)}; fill-opacity: 1; stroke: none; '
        'font-family: ${_cleanCssFont(obj.fontFamily)}; '
        'font-size: ${obj.fontSize}px; '
        'font-weight: ${sanitizeFontWeight(obj.fontWeight)}; '
        'font-style: ${obj.fontStyle.name}; '
        'letter-spacing: ${obj.letterSpacing}px; '
        'text-anchor: $anchor; white-space: pre; }',
      );
      final pad = obj.padding.clamp(0.0, double.infinity).toDouble();
      final textX = obj.textAlign == TextAlignType.center
          ? obj.x + obj.width / 2
          : obj.textAlign == TextAlignType.right
              ? obj.x + obj.width - pad
              : obj.x + pad;
      final centeredTop = obj.y + (obj.height - layout.contentHeight) / 2;
      final textTop = math.max(obj.y + pad, centeredTop);
      final baseY = textTop + layout.ascent;
      final tspans = layout.lines.asMap().entries.map((entry) {
        final y = (baseY + entry.key * layout.lineHeightPx).toStringAsFixed(2);
        final line = entry.value;
        return '<tspan x="$textX" y="$y">'
            '${line.isNotEmpty ? escapeXml(line) : '&#160;'}</tspan>';
      }).join();
      final rectMarkup =
          '<rect x="${obj.x}" y="${obj.y}" width="${obj.width}" '
          'height="${obj.height}" rx="$radius" />';
      final textMarkup =
          '<text class="$textClass" clip-path="url(#$clipId)">$tspans</text>';
      return '<g class="$className" data-name="${escapeXml(obj.name)}">\n'
          '<g$transform>$rectMarkup$textMarkup</g>\n</g>';
    }

    if (obj is ImageObject) {
      final cx = obj.x + obj.width / 2;
      final cy = obj.y + obj.height / 2;
      final transform = _transformAttr(
        cx,
        cy,
        rotation: obj.rotation,
        shear: obj.shear,
        flipX: obj.flipX,
        flipY: obj.flipY,
      );
      var clipAttr = '';
      if (obj.cornerRadius > 0) {
        final clipId = 'html_img_clip_$safe';
        extraDefs.add(
          '<clipPath id="$clipId"><rect x="${obj.x}" y="${obj.y}" '
          'width="${obj.width}" height="${obj.height}" '
          'rx="${obj.cornerRadius}" /></clipPath>',
        );
        clipAttr = ' clip-path="url(#$clipId)"';
      }
      final preserve = svgPreserveAspectRatio(obj.fitMode);
      final imageMarkup =
          '<image href="${escapeXml(sanitizeImageSrc(obj.src))}" x="${obj.x}" y="${obj.y}" '
          'width="${obj.width}" height="${obj.height}" '
          'preserveAspectRatio="$preserve"$clipAttr />';
      String borderMarkup = '';
      if (style.strokeEnabled) {
        final borderClass = 'k-border-$safe';
        css.add('.$borderClass { fill: none; }');
        borderMarkup =
            '<rect class="$borderClass" x="${obj.x}" y="${obj.y}" '
            'width="${obj.width}" height="${obj.height}" '
            'rx="${obj.cornerRadius}" />';
      }
      return '<g class="$className" data-name="${escapeXml(obj.name)}">\n'
          '<g$transform>$imageMarkup$borderMarkup</g>\n</g>';
    }

    if (obj is ConnectorObject) {
      if (!style.strokeEnabled) return '';
      final layout = layoutConnector(obj);
      final tipClass = 'k-conn-tip-$safe';
      css.add(
        '.$tipClass { fill: ${_cssColor(style.strokeColor)}; '
        'fill-opacity: ${style.strokeOpacity}; stroke: none; }',
      );
      final parts = <String>[
        '<path d="${connectorPathData(obj)}" fill="none" />',
      ];
      for (final atStart in const [true, false]) {
        final head = connectorArrowHead(
          obj,
          atStart: atStart,
          layout: layout,
        );
        if (head == null) continue;
        if (head.isCircle && head.circleCenter != null) {
          parts.add(
            '<circle class="$tipClass" '
            'cx="${head.circleCenter!.x.toStringAsFixed(2)}" '
            'cy="${head.circleCenter!.y.toStringAsFixed(2)}" '
            'r="${head.circleRadius.toStringAsFixed(2)}" />',
          );
        } else {
          final tipPath = connectorTipPathData(head);
          if (tipPath.isNotEmpty) {
            parts.add('<path class="$tipClass" d="$tipPath" />');
          }
        }
      }
      return '<g class="$className" data-name="${escapeXml(obj.name)}">\n'
          '${parts.join('\n')}\n</g>';
    }

    String markup;
    if (obj is RectObject) {
      final cx = obj.x + obj.width / 2;
      final cy = obj.y + obj.height / 2;
      final transform = _transformAttr(
        cx,
        cy,
        rotation: obj.rotation,
        shear: obj.shear,
        flipX: obj.flipX,
        flipY: obj.flipY,
      );
      markup = '<rect x="${obj.x}" y="${obj.y}" width="${obj.width}" '
          'height="${obj.height}" rx="${obj.rx}"$transform />';
    } else if (obj is EllipseObject) {
      final transform = _transformAttr(
        obj.cx,
        obj.cy,
        rotation: obj.rotation,
        shear: obj.shear,
        flipX: obj.flipX,
        flipY: obj.flipY,
      );
      markup = '<ellipse cx="${obj.cx}" cy="${obj.cy}" rx="${obj.rx}" '
          'ry="${obj.ry}"$transform />';
    } else if (obj is PolygonObject) {
      markup = '<path d="${polygonToSvgPath(obj)}" />';
    } else if (obj is LineObject) {
      markup = '<line x1="${obj.x1}" y1="${obj.y1}" x2="${obj.x2}" '
          'y2="${obj.y2}" />';
    } else if (obj is PathObject) {
      final ruleValue = sanitizeFillRule(obj.fillRule);
      final rule = ruleValue != null ? ' fill-rule="$ruleValue"' : '';
      markup = '<path d="${pathObjectToSvgPath(obj)}"$rule />';
    } else {
      return '';
    }

    final self =
        '<g class="$className" data-name="${escapeXml(obj.name)}">\n$markup\n</g>';
    final children = layerObjs
        .where((c) => c.visible && getValidClipParent(layerObjs, c)?.id == obj.id)
        .toList();
    if (children.isEmpty) return self;
    final childMarkup = children
        .map((child) => renderNode(child, layerObjs, allObjects))
        .where((s) => s.isNotEmpty)
        .join('\n');
    return '$self\n<g clip-path="url(#mask_clip_${_safeId(obj.id)})">\n$childMarkup\n</g>';
  }

  final layerMarkup = doc.layers.where((l) => l.visible).map((layer) {
    final safe = _safeId(layer.id);
    css.add(
      '.k-l-$safe { opacity: ${layer.opacity}; '
      '${layer.blendMode != BlendModeType.normal ? 'mix-blend-mode: ${layer.blendMode.name};' : ''} }',
    );
    final layerObjs = doc.objects.where((o) => o.layerId == layer.id).toList();
    final topLevel = layerObjs
        .where((o) =>
            o.visible &&
            getValidClipParent(layerObjs, o) == null &&
            getValidGroupParent(layerObjs, o) == null)
        .toList();
    final content = topLevel
        .map((obj) => renderNode(obj, layerObjs, doc.objects))
        .where((s) => s.isNotEmpty)
        .join('\n');
    return '<g class="k-l-$safe" data-name="${escapeXml(layer.name)}">\n'
        '$content\n</g>';
  }).join('\n');

  final allDefs = [sharedDefs, ...extraDefs]
      .where((s) => s.trim().isNotEmpty)
      .join('\n');
  final defsBlock = allDefs.isNotEmpty ? '<defs>\n$allDefs\n</defs>\n' : '';
  final artboardCss = artboard.transparentBackground
      ? ''
      : '--artboard-bg: ${_cssColor(artboard.backgroundColor)};\n';
  final checkerClass =
      artboard.transparentBackground ? ' is-transparent' : '';

  final cssBase = '''
:root {
  color-scheme: dark light;
  --page-bg: #111317;
  --panel-text: #E2E8F0;
  $artboardCss
  --artboard-w: ${dims.width}px;
  --artboard-h: ${dims.height}px;
}
* { box-sizing: border-box; }
html, body { margin: 0; min-height: 100%; }
body {
  min-height: 100vh;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 32px;
  background:
    radial-gradient(circle at 50% 0%, #1B2130 0%, #111317 58%, #0B0D11 100%);
  color: var(--panel-text);
  font-family: system-ui, -apple-system, "Segoe UI", sans-serif;
  overflow: auto;
}
.arsiran-artboard {
  position: relative;
  flex: 0 0 auto;
  width: var(--artboard-w);
  height: var(--artboard-h);
  max-width: 100%;
  background-color: var(--artboard-bg, transparent);
  border-radius: 4px;
  overflow: hidden;
  box-shadow:
    0 26px 70px rgba(0, 0, 0, 0.55),
    0 2px 0 rgba(255, 255, 255, 0.06) inset;
}
.arsiran-artboard.is-transparent {
  background-color: transparent;
  background-image:
    repeating-conic-gradient(#1E222A 0% 25%, #272C36 0% 50%);
  background-size: 24px 24px;
  background-position: 0 0;
}
.arsiran-artboard svg {
  display: block;
  width: 100%;
  height: 100%;
  overflow: visible;
}
.arsiran-artboard text { text-rendering: geometricPrecision; }
@media (max-width: 720px) {
  body { padding: 12px; align-items: flex-start; }
  .arsiran-artboard { max-width: 100%; }
}
''';

  final html = StringBuffer()
    ..writeln('<!DOCTYPE html>')
    ..writeln('<html lang="en">')
    ..writeln('<head>')
    ..writeln('  <meta charset="utf-8">')
    ..writeln('  <meta name="viewport" content="width=device-width, initial-scale=1">')
    ..writeln('  <title>${escapeXml(doc.name)}</title>')
    ..writeln('  <style>')
    ..writeln(cssBase)
    ..writeln(css.join('\n'))
    ..writeln('  </style>')
    ..writeln('</head>')
    ..writeln('<body>')
    ..writeln(
      '  <main class="arsiran-artboard$checkerClass" role="img" '
      'aria-label="${escapeXml(doc.name)}">',
    )
    ..writeln(
      '    <svg xmlns="http://www.w3.org/2000/svg" '
      'viewBox="0 0 ${doc.artboard.width} ${doc.artboard.height}" '
      'role="img" aria-label="${escapeXml(doc.name)}">',
    );
  if (defsBlock.isNotEmpty) {
    html.writeln(defsBlock);
  }
  html
    ..writeln(layerMarkup)
    ..writeln('    </svg>')
    ..writeln('  </main>')
    ..writeln('</body>')
    ..writeln('</html>');
  return html.toString();
}
