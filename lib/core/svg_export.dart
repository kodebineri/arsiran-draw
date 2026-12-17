import '../models/vector.dart';
import 'fill_svg.dart';
import 'geometry.dart';
import 'group_mask.dart';
import 'renderer.dart' show resolvedGradient;
import 'text_layout.dart';
import 'units.dart';

String escapeXml(String str) => str
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;');

String? strokeDashArray(StrokeDashType dash, double width) {
  if (dash == StrokeDashType.dashed) {
    return '${_maxD(4, width * 3)} ${_maxD(4, width * 2)}';
  }
  if (dash == StrokeDashType.dotted) {
    return '0.1 ${_maxD(4, width * 2.2)}';
  }
  return null;
}

String _maxD(double a, double b) {
  final m = a > b ? a : b;
  return m == m.roundToDouble() ? m.toInt().toString() : m.toString();
}

String svgPreserveAspectRatio(ImageFitMode mode) {
  if (mode == ImageFitMode.fill) return 'none';
  if (mode == ImageFitMode.contain) return 'xMidYMid meet';
  return 'xMidYMid slice';
}

String renderObjectSvgString(VectorObject obj) {
  if (!obj.visible || obj is GroupObject) return '';
  final style = obj.style;
  final fillType = style.fillType;
  final fill = !style.fillEnabled
      ? 'none'
      : fillType == FillType.solid
          ? style.fillColor
          : 'url(#grad_${obj.id})';
  final fillOpacity = style.fillEnabled ? style.fillOpacity : 1;
  final stroke = style.strokeEnabled ? style.strokeColor : 'none';
  final strokeOpacity = style.strokeEnabled ? style.strokeOpacity : 1;
  final double strokeWidth = style.strokeEnabled ? style.strokeWidth : 0;
  final dash = strokeDashArray(style.strokeDash, strokeWidth);
  final commonAttrs = [
    'fill="$fill"',
    'fill-opacity="$fillOpacity"',
    'stroke="$stroke"',
    'stroke-opacity="$strokeOpacity"',
    'stroke-width="$strokeWidth"',
    'stroke-linecap="${style.strokeCap.name}"',
    'stroke-linejoin="${style.strokeJoin.name}"',
    if (dash != null) 'stroke-dasharray="$dash"',
    'opacity="${style.opacity}"',
    if (style.blendMode != BlendModeType.normal)
      'style="mix-blend-mode:${style.blendMode.name}"',
  ].join(' ');

  if (obj is RectObject) {
    final cx = obj.x + obj.width / 2;
    final cy = obj.y + obj.height / 2;
    final transform =
        obj.rotation != 0 ? ' transform="rotate(${obj.rotation} $cx $cy)"' : '';
    return '<rect x="${obj.x}" y="${obj.y}" width="${obj.width}" height="${obj.height}" rx="${obj.rx}" $commonAttrs$transform />';
  }
  if (obj is EllipseObject) {
    final transform = obj.rotation != 0
        ? ' transform="rotate(${obj.rotation} ${obj.cx} ${obj.cy})"'
        : '';
    return '<ellipse cx="${obj.cx}" cy="${obj.cy}" rx="${obj.rx}" ry="${obj.ry}" $commonAttrs$transform />';
  }
  if (obj is PolygonObject) {
    return '<path d="${polygonToSvgPath(obj)}" $commonAttrs />';
  }
  if (obj is LineObject) {
    return '<line x1="${obj.x1}" y1="${obj.y1}" x2="${obj.x2}" y2="${obj.y2}" $commonAttrs />';
  }
  if (obj is TextObject) {
    final layout = layoutTextObject(obj);
    final cx = obj.x + layout.boxWidth / 2;
    final cy = obj.y + layout.boxHeight / 2;
    final transform =
        obj.rotation != 0 ? ' transform="rotate(${obj.rotation} $cx $cy)"' : '';
    final blendStyle = style.blendMode != BlendModeType.normal
        ? ' style="mix-blend-mode:${style.blendMode.name}"'
        : '';
    final pad = layout.padding;
    final textX = obj.textAlign == TextAlignType.center
        ? obj.x + layout.boxWidth / 2
        : obj.textAlign == TextAlignType.right
            ? obj.x + layout.boxWidth - pad
            : obj.x + pad;
    final textAnchor = obj.textAlign == TextAlignType.center
        ? 'middle'
        : obj.textAlign == TextAlignType.right
            ? 'end'
            : 'start';
    final baseY = obj.y + pad + layout.ascent;

    final frameRectMarkup = obj.textMode == TextMode.frame &&
            (obj.frameFillEnabled || obj.frameStrokeEnabled)
        ? '<rect x="${obj.x}" y="${obj.y}" width="${layout.boxWidth}" height="${layout.boxHeight}" rx="${obj.frameRadius}" fill="${obj.frameFillEnabled ? obj.frameFillColor : 'none'}" fill-opacity="${obj.frameFillEnabled ? obj.frameFillOpacity : 0}" stroke="${obj.frameStrokeEnabled ? obj.frameStrokeColor : 'none'}" stroke-width="${obj.frameStrokeEnabled ? obj.frameStrokeWidth : 0}" />'
        : '';
    final clipId = 'clip_${obj.id}';
    final clipDefs = obj.textMode == TextMode.frame
        ? '<defs><clipPath id="$clipId"><rect x="${obj.x}" y="${obj.y}" width="${layout.boxWidth}" height="${layout.boxHeight}" rx="${obj.frameRadius}" /></clipPath></defs>'
        : '';
    final tspans = layout.lines.asMap().entries.map((entry) {
      final line = entry.value;
      final y = (baseY + entry.key * layout.lineHeightPx).toStringAsFixed(2);
      return '<tspan x="$textX" y="$y">${line.isNotEmpty ? escapeXml(line) : '&#160;'}</tspan>';
    }).join();

    final textAttrs = [
      'font-family="${escapeXml(obj.fontFamily)}"',
      'font-size="${obj.fontSize}"',
      'font-weight="${obj.fontWeight}"',
      'font-style="${obj.fontStyle.name}"',
      if (obj.letterSpacing != 0) 'letter-spacing="${obj.letterSpacing}"',
      'text-anchor="$textAnchor"',
      'fill="$fill"',
      'fill-opacity="$fillOpacity"',
      if (style.strokeEnabled)
        'stroke="$stroke" stroke-opacity="$strokeOpacity" stroke-width="$strokeWidth"'
      else
        'stroke="none"',
      if (obj.textMode == TextMode.frame) 'clip-path="url(#$clipId)"',
    ].join(' ');
    return '<g opacity="${style.opacity}"$blendStyle$transform>$clipDefs$frameRectMarkup<text $textAttrs>$tspans</text></g>';
  }
  if (obj is ImageObject) {
    final cx = obj.x + obj.width / 2;
    final cy = obj.y + obj.height / 2;
    final transforms = <String>[];
    if (obj.rotation != 0) transforms.add('rotate(${obj.rotation} $cx $cy)');
    if (obj.flipX || obj.flipY) {
      final fx = obj.flipX ? -1 : 1;
      final fy = obj.flipY ? -1 : 1;
      transforms.add('translate($cx $cy) scale($fx $fy) translate(${-cx} ${-cy})');
    }
    final transformAttr =
        transforms.isNotEmpty ? ' transform="${transforms.join(' ')}"' : '';
    final blendStyle = style.blendMode != BlendModeType.normal
        ? ' style="mix-blend-mode:${style.blendMode.name}"'
        : '';
    final clipId = 'clip_${obj.id}';
    final hasClip = obj.cornerRadius > 0;
    final clipDef = hasClip
        ? '<defs><clipPath id="$clipId"><rect x="${obj.x}" y="${obj.y}" width="${obj.width}" height="${obj.height}" rx="${obj.cornerRadius}" /></clipPath></defs>'
        : '';
    final preserve = svgPreserveAspectRatio(obj.fitMode);
    final imgMarkup =
        '<image href="${escapeXml(obj.src)}" x="${obj.x}" y="${obj.y}" width="${obj.width}" height="${obj.height}" preserveAspectRatio="$preserve"${hasClip ? ' clip-path="url(#$clipId)"' : ''} />';
    final borderMarkup = style.strokeEnabled
        ? '<rect x="${obj.x}" y="${obj.y}" width="${obj.width}" height="${obj.height}" rx="${obj.cornerRadius}" fill="none" stroke="$stroke" stroke-opacity="$strokeOpacity" stroke-width="$strokeWidth"${dash != null ? ' stroke-dasharray="$dash"' : ''} />'
        : '';
    return '<g opacity="${style.opacity}"$blendStyle$transformAttr>$clipDef$imgMarkup$borderMarkup</g>';
  }

  final path = obj as PathObject;
  final d = pathObjectToSvgPath(path);
  final fillRule = path.fillRule != null ? ' fill-rule="${path.fillRule}"' : '';
  return '<path d="$d"$fillRule $commonAttrs />';
}

String renderClipGeometrySvgString(VectorObject obj) {
  if (obj is RectObject) {
    final cx = obj.x + obj.width / 2;
    final cy = obj.y + obj.height / 2;
    final transform =
        obj.rotation != 0 ? ' transform="rotate(${obj.rotation} $cx $cy)"' : '';
    return '<rect x="${obj.x}" y="${obj.y}" width="${obj.width}" height="${obj.height}" rx="${obj.rx}"$transform />';
  }
  if (obj is EllipseObject) {
    final transform = obj.rotation != 0
        ? ' transform="rotate(${obj.rotation} ${obj.cx} ${obj.cy})"'
        : '';
    return '<ellipse cx="${obj.cx}" cy="${obj.cy}" rx="${obj.rx}" ry="${obj.ry}"$transform />';
  }
  if (obj is PolygonObject) {
    return '<path d="${polygonToSvgPath(obj)}" />';
  }
  if (obj is PathObject) {
    final d = pathObjectToSvgPath(obj);
    final clipRule = obj.fillRule != null ? ' clip-rule="${obj.fillRule}"' : '';
    return '<path d="$d"$clipRule />';
  }
  if (obj is TextObject) {
    final layout = layoutTextObject(obj);
    final cx = obj.x + layout.boxWidth / 2;
    final cy = obj.y + layout.boxHeight / 2;
    final transform =
        obj.rotation != 0 ? ' transform="rotate(${obj.rotation} $cx $cy)"' : '';
    final pad = layout.padding;
    final textX = obj.textAlign == TextAlignType.center
        ? obj.x + layout.boxWidth / 2
        : obj.textAlign == TextAlignType.right
            ? obj.x + layout.boxWidth - pad
            : obj.x + pad;
    final textAnchor = obj.textAlign == TextAlignType.center
        ? 'middle'
        : obj.textAlign == TextAlignType.right
            ? 'end'
            : 'start';
    final baseY = obj.y + pad + layout.ascent;
    final tspans = layout.lines.asMap().entries.map((entry) {
      final line = entry.value;
      final y = (baseY + entry.key * layout.lineHeightPx).toStringAsFixed(2);
      return '<tspan x="$textX" y="$y">${line.isNotEmpty ? escapeXml(line) : '&#160;'}</tspan>';
    }).join();
    return '<text font-family="${escapeXml(obj.fontFamily)}" font-size="${obj.fontSize}" font-weight="${obj.fontWeight}" font-style="${obj.fontStyle.name}"${obj.letterSpacing != 0 ? ' letter-spacing="${obj.letterSpacing}"' : ''} text-anchor="$textAnchor"$transform>$tspans</text>';
  }
  return '';
}

String serializeDocumentToSvg(VectorDocument doc, {double? exportDpi}) {
  final width = doc.artboard.width;
  final height = doc.artboard.height;
  final scale = exportScaleForDpi(doc.artboard, exportDpi);
  final outputWidth = formatDimensionValue(width * scale);
  final outputHeight = formatDimensionValue(height * scale);
  final gradDefs = doc.objects
      .where((o) =>
          o.visible &&
          o is! GroupObject &&
          o.style.fillEnabled &&
          o.style.fillType != FillType.solid)
      .map((o) => renderSvgGradientDef('grad_${o.id}', o.style, resolvedGradient(o.style)))
      .where((s) => s.isNotEmpty)
      .toList();

  final maskParentIds = <String>{};
  for (final obj in doc.objects) {
    if (!obj.visible) continue;
    final parent = getValidClipParent(doc.objects, obj);
    if (parent != null && parent.visible) maskParentIds.add(parent.id);
  }
  final maskDefs = doc.objects
      .where((o) => maskParentIds.contains(o.id))
      .map((o) {
        final geom = renderClipGeometrySvgString(o);
        return geom.isNotEmpty ? '<clipPath id="mask_clip_${o.id}">$geom</clipPath>' : '';
      })
      .where((s) => s.isNotEmpty)
      .toList();

  final allDefs = [...gradDefs, ...maskDefs].join('\n');
  final defsBlock = allDefs.isNotEmpty ? '  <defs>\n$allDefs\n  </defs>\n' : '';
  final bgRect = doc.artboard.transparentBackground
      ? ''
      : '  <rect x="0" y="0" width="$width" height="$height" fill="${doc.artboard.backgroundColor}" />\n';

  final layerMarkup = doc.layers.where((l) => l.visible).map((layer) {
    final layerAllObjs = doc.objects.where((o) => o.layerId == layer.id).toList();
    String renderNode(VectorObject obj) {
      if (!obj.visible) return '';
      if (obj is GroupObject) {
        final members = layerAllObjs
            .where((c) =>
                c.visible &&
                getValidGroupParent(layerAllObjs, c)?.id == obj.id &&
                getValidClipParent(layerAllObjs, c) == null)
            .toList();
        if (members.isEmpty) return '';
        final memberMarkup = members.map(renderNode).where((s) => s.isNotEmpty).join('\n');
        final blendStyle = obj.style.blendMode != BlendModeType.normal
            ? ' style="mix-blend-mode:${obj.style.blendMode.name}"'
            : '';
        return '    <g id="${obj.id}" data-name="${escapeXml(obj.name)}" opacity="${obj.style.opacity}"$blendStyle>\n$memberMarkup\n    </g>';
      }
      final self = '    ${renderObjectSvgString(obj)}';
      final children = layerAllObjs
          .where((c) => c.visible && getValidClipParent(layerAllObjs, c)?.id == obj.id)
          .toList();
      if (children.isEmpty) return self;
      final childMarkup = children.map(renderNode).where((s) => s.isNotEmpty).join('\n');
      return '$self\n    <g clip-path="url(#mask_clip_${obj.id})">\n$childMarkup\n    </g>';
    }

    final topLevel = layerAllObjs
        .where((o) =>
            o.visible &&
            getValidClipParent(layerAllObjs, o) == null &&
            getValidGroupParent(layerAllObjs, o) == null)
        .toList();
    final layerObjs = topLevel.map(renderNode).where((s) => s.isNotEmpty).join('\n');
    final blendStyle = layer.blendMode != BlendModeType.normal
        ? ' style="mix-blend-mode:${layer.blendMode.name}"'
        : '';
    return '  <g id="${layer.id}" data-name="${escapeXml(layer.name)}" opacity="${layer.opacity}"$blendStyle>\n$layerObjs\n  </g>';
  }).join('\n');

  return '<?xml version="1.0" encoding="UTF-8"?>\n<svg xmlns="http://www.w3.org/2000/svg" width="$outputWidth" height="$outputHeight" viewBox="0 0 $width $height">\n$defsBlock$bgRect$layerMarkup\n</svg>';
}
