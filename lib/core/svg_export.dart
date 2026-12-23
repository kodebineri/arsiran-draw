import 'dart:math' as math;
import 'dart:ui' show Rect;

import '../models/vector.dart';
import 'connector.dart';
import 'fill_svg.dart';
import 'geometry.dart';
import 'group_mask.dart';
import '../pro/core/pattern_fills.dart';
import 'renderer.dart' show resolvedGradient;
import 'sanitize.dart';
import 'text_layout.dart';
import 'units.dart';

String escapeXml(String str) => str
    .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), '')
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

String renderObjectSvgString(
  VectorObject obj, {
  List<VectorObject>? allObjects,
}) {
  if (!obj.visible || obj is GroupObject) return '';
  final safeId = sanitizeExportId(obj.id);
  final style = obj.style;
  final fillType = style.fillType;
  final fill = !style.fillEnabled
      ? 'none'
      : fillType == FillType.solid
          ? sanitizeColor(style.fillColor)
          : fillType == FillType.image
              ? 'url(#imgfill_$safeId)'
              : fillType == FillType.pattern
                  ? 'url(#pat_$safeId)'
                  : 'url(#grad_$safeId)';
  final fillOpacity = style.fillEnabled ? style.fillOpacity : 1;
  final stroke = style.strokeEnabled
      ? sanitizeColor(style.strokeColor, fallback: '#0F172A')
      : 'none';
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
    if (style.effects.isNotEmpty) 'filter="url(#fx_$safeId)"',
  ].join(' ');

  if (obj is RectObject) {
    final cx = obj.x + obj.width / 2;
    final cy = obj.y + obj.height / 2;
    final transforms = <String>[];
    if (obj.rotation != 0) transforms.add('rotate(${obj.rotation} $cx $cy)');
    if (obj.shear != 0) {
      transforms.add(
          'translate($cx $cy) skewX(${obj.shear}) translate(${-cx} ${-cy})');
    }
    if (obj.flipX || obj.flipY) {
      final fx = obj.flipX ? -1 : 1;
      final fy = obj.flipY ? -1 : 1;
      transforms.add(
        'translate($cx $cy) scale($fx $fy) translate(${-cx} ${-cy})',
      );
    }
    final transform = transforms.isNotEmpty
        ? ' transform="${transforms.join(' ')}"'
        : '';
    return '<rect x="${obj.x}" y="${obj.y}" width="${obj.width}" height="${obj.height}" rx="${obj.rx}" $commonAttrs$transform />';
  }
  if (obj is EllipseObject) {
    final transforms = <String>[];
    if (obj.rotation != 0) {
      transforms.add('rotate(${obj.rotation} ${obj.cx} ${obj.cy})');
    }
    if (obj.shear != 0) {
      transforms.add(
        'translate(${obj.cx} ${obj.cy}) skewX(${obj.shear}) translate(${-obj.cx} ${-obj.cy})',
      );
    }
    if (obj.flipX || obj.flipY) {
      final fx = obj.flipX ? -1 : 1;
      final fy = obj.flipY ? -1 : 1;
      transforms.add(
        'translate(${obj.cx} ${obj.cy}) scale($fx $fy) translate(${-obj.cx} ${-obj.cy})',
      );
    }
    final transform = transforms.isNotEmpty
        ? ' transform="${transforms.join(' ')}"'
        : '';
    return '<ellipse cx="${obj.cx}" cy="${obj.cy}" rx="${obj.rx}" ry="${obj.ry}" $commonAttrs$transform />';
  }
  if (obj is PolygonObject) {
    return '<path d="${polygonToSvgPath(obj)}" $commonAttrs />';
  }
  if (obj is ConnectorObject) {
    if (!style.strokeEnabled) return '';
    final layout = layoutConnector(obj);
    final blendStyle = style.blendMode != BlendModeType.normal
        ? ' style="mix-blend-mode:${style.blendMode.name}"'
        : '';
    final shadowAttr = style.effects.isNotEmpty
        ? ' filter="url(#fx_$safeId)"'
        : '';
    final lineAttrs = [
      'd="${connectorPathData(obj)}"',
      'fill="none"',
      'stroke="$stroke"',
      'stroke-opacity="$strokeOpacity"',
      'stroke-width="$strokeWidth"',
      'stroke-linecap="${style.strokeCap.name}"',
      'stroke-linejoin="${style.strokeJoin.name}"',
      if (dash != null) 'stroke-dasharray="$dash"',
    ].join(' ');
    final tips = StringBuffer();
    for (final atStart in const [true, false]) {
      final head = connectorArrowHead(obj, atStart: atStart, layout: layout);
      if (head == null) continue;
      if (head.isCircle && head.circleCenter != null) {
        tips.write(
          '<circle cx="${head.circleCenter!.x.toStringAsFixed(2)}" '
          'cy="${head.circleCenter!.y.toStringAsFixed(2)}" '
          'r="${head.circleRadius.toStringAsFixed(2)}" '
          'fill="$stroke" fill-opacity="$strokeOpacity" stroke="none" />',
        );
      } else {
        final tipPath = connectorTipPathData(head);
        if (tipPath.isNotEmpty) {
          tips.write(
            '<path d="$tipPath" fill="$stroke" '
            'fill-opacity="$strokeOpacity" stroke="none" />',
          );
        }
      }
    }
    return '<g opacity="${style.opacity}"$blendStyle$shadowAttr>'
        '<path $lineAttrs />$tips</g>';
  }
  if (obj is LineObject) {
    return '<line x1="${obj.x1}" y1="${obj.y1}" x2="${obj.x2}" y2="${obj.y2}" $commonAttrs />';
  }
  if (obj is TextObject) {
    if (obj.followPathId != null && allObjects != null) {
      final target =
          allObjects.where((o) => o.id == obj.followPathId).firstOrNull;
      if (target != null &&
          target is! GroupObject &&
          target is! ImageObject &&
          target is! TextObject) {
        final targetPath = shapeToPathObject(target);
        final d = pathObjectToSvgPath(targetPath);
        final targetPathId = 'textfollow_$safeId';
        final offsetPct =
            (obj.followPathOffset.clamp(0, 1) * 100).toStringAsFixed(1);
        final blendStyle = style.blendMode != BlendModeType.normal
            ? ' style="mix-blend-mode:${style.blendMode.name}"'
            : '';
        final shadowAttr = style.effects.isNotEmpty
            ? ' filter="url(#fx_$safeId)"'
            : '';
        final textAttrs = [
          'font-family="${escapeXml(sanitizeFontFamily(obj.fontFamily))}"',
          'font-size="${obj.fontSize}"',
          'font-weight="${sanitizeFontWeight(obj.fontWeight)}"',
          'font-style="${obj.fontStyle.name}"',
          if (obj.letterSpacing != 0) 'letter-spacing="${obj.letterSpacing}"',
          'fill="$fill"',
          'fill-opacity="$fillOpacity"',
          if (style.strokeEnabled)
            'stroke="$stroke" stroke-opacity="$strokeOpacity" stroke-width="$strokeWidth"'
          else
            'stroke="none"',
          'xml:space="preserve"',
        ].join(' ');
        final content =
            escapeXml(obj.content.replaceAll(RegExp(r'\r?\n'), ' '));
        return '<g opacity="${style.opacity}"$blendStyle$shadowAttr>'
            '<defs><path id="$targetPathId" d="$d" /></defs>'
            '<text $textAttrs><textPath href="#$targetPathId" startOffset="$offsetPct%">$content</textPath></text>'
            '</g>';
      }
    }
    final layout = layoutTextObject(obj);
    final cx = obj.x + layout.boxWidth / 2;
    final cy = obj.y + layout.boxHeight / 2;
    final transforms = <String>[];
    if (obj.rotation != 0) transforms.add('rotate(${obj.rotation} $cx $cy)');
    if (obj.shear != 0) {
      transforms.add(
          'translate($cx $cy) skewX(${obj.shear}) translate(${-cx} ${-cy})');
    }
    if (obj.flipX || obj.flipY) {
      final fx = obj.flipX ? -1 : 1;
      final fy = obj.flipY ? -1 : 1;
      transforms.add(
        'translate($cx $cy) scale($fx $fy) translate(${-cx} ${-cy})',
      );
    }
    final transform = transforms.isNotEmpty
        ? ' transform="${transforms.join(' ')}"'
        : '';
    final blendStyle = style.blendMode != BlendModeType.normal
        ? ' style="mix-blend-mode:${style.blendMode.name}"'
        : '';
    final shadowAttr = style.effects.isNotEmpty
        ? ' filter="url(#fx_$safeId)"'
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
        ? '<rect x="${obj.x}" y="${obj.y}" width="${layout.boxWidth}" height="${layout.boxHeight}" rx="${obj.frameRadius}" fill="${obj.frameFillEnabled ? sanitizeColor(obj.frameFillColor, fallback: '#1E293B') : 'none'}" fill-opacity="${obj.frameFillEnabled ? obj.frameFillOpacity : 0}" stroke="${obj.frameStrokeEnabled ? sanitizeColor(obj.frameStrokeColor) : 'none'}" stroke-width="${obj.frameStrokeEnabled ? obj.frameStrokeWidth : 0}" />'
        : '';
    final clipId = 'clip_$safeId';
    final clipDefs = obj.textMode == TextMode.frame
        ? '<defs><clipPath id="$clipId"><rect x="${obj.x}" y="${obj.y}" width="${layout.boxWidth}" height="${layout.boxHeight}" rx="${obj.frameRadius}" /></clipPath></defs>'
        : '';
    final tspans = layout.lines.asMap().entries.map((entry) {
      final line = entry.value;
      final y = (baseY + entry.key * layout.lineHeightPx).toStringAsFixed(2);
      return '<tspan x="$textX" y="$y">${line.isNotEmpty ? escapeXml(line) : '&#160;'}</tspan>';
    }).join();

    final textAttrs = [
      'font-family="${escapeXml(sanitizeFontFamily(obj.fontFamily))}"',
      'font-size="${obj.fontSize}"',
      'font-weight="${sanitizeFontWeight(obj.fontWeight)}"',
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
    return '<g opacity="${style.opacity}"$blendStyle$shadowAttr$transform>$clipDefs$frameRectMarkup<text $textAttrs>$tspans</text></g>';
  }
  if (obj is ButtonObject) {
    final layout = layoutButtonObject(obj);
    final cx = obj.x + obj.width / 2;
    final cy = obj.y + obj.height / 2;
    final transforms = <String>[];
    if (obj.rotation != 0) transforms.add('rotate(${obj.rotation} $cx $cy)');
    if (obj.shear != 0) {
      transforms.add(
          'translate($cx $cy) skewX(${obj.shear}) translate(${-cx} ${-cy})');
    }
    if (obj.flipX || obj.flipY) {
      final fx = obj.flipX ? -1 : 1;
      final fy = obj.flipY ? -1 : 1;
      transforms.add(
        'translate($cx $cy) scale($fx $fy) translate(${-cx} ${-cy})',
      );
    }
    final transform = transforms.isNotEmpty
        ? ' transform="${transforms.join(' ')}"'
        : '';
    final blendStyle = style.blendMode != BlendModeType.normal
        ? ' style="mix-blend-mode:${style.blendMode.name}"'
        : '';
    final shadowAttr = style.effects.isNotEmpty
        ? ' filter="url(#fx_$safeId)"'
        : '';
    final radius = math.max(
      0.0,
      math.min(
        obj.cornerRadius.abs(),
        math.min(obj.width.abs(), obj.height.abs()) / 2,
      ),
    );
    final clipId = 'button_clip_$safeId';
    final clipDefs =
        '<defs><clipPath id="$clipId"><rect x="${obj.x}" y="${obj.y}" width="${obj.width}" height="${obj.height}" rx="$radius" /></clipPath></defs>';
    final bgAttrs = [
      'fill="$fill"',
      'fill-opacity="$fillOpacity"',
      'stroke="$stroke"',
      'stroke-opacity="$strokeOpacity"',
      'stroke-width="$strokeWidth"',
      'stroke-linecap="${style.strokeCap.name}"',
      'stroke-linejoin="${style.strokeJoin.name}"',
      if (dash != null) 'stroke-dasharray="$dash"',
    ].join(' ');
    final pad = obj.padding.clamp(0.0, double.infinity).toDouble();
    final textX = obj.textAlign == TextAlignType.center
        ? obj.x + obj.width / 2
        : obj.textAlign == TextAlignType.right
            ? obj.x + obj.width - pad
            : obj.x + pad;
    final textAnchor = obj.textAlign == TextAlignType.center
        ? 'middle'
        : obj.textAlign == TextAlignType.right
            ? 'end'
            : 'start';
    final contentHeight = layout.contentHeight;
    final centeredTop = obj.y + (obj.height - contentHeight) / 2;
    final textTop = math.max(obj.y + pad, centeredTop);
    final baseY = textTop + layout.ascent;
    final tspans = layout.lines.asMap().entries.map((entry) {
      final y = (baseY + entry.key * layout.lineHeightPx).toStringAsFixed(2);
      final line = entry.value;
      return '<tspan x="$textX" y="$y">${line.isNotEmpty ? escapeXml(line) : '&#160;'}</tspan>';
    }).join();
    final textFill = sanitizeColor(obj.textColor, fallback: '#FFFFFF');
    final textAttrs = [
      'font-family="${escapeXml(sanitizeFontFamily(obj.fontFamily))}"',
      'font-size="${obj.fontSize}"',
      'font-weight="${sanitizeFontWeight(obj.fontWeight)}"',
      'font-style="${obj.fontStyle.name}"',
      if (obj.letterSpacing != 0) 'letter-spacing="${obj.letterSpacing}"',
      'text-anchor="$textAnchor"',
      'fill="$textFill"',
      'clip-path="url(#$clipId)"',
      'xml:space="preserve"',
    ].join(' ');
    return '<g opacity="${style.opacity}"$blendStyle$shadowAttr$transform>'
        '$clipDefs<rect x="${obj.x}" y="${obj.y}" width="${obj.width}" height="${obj.height}" rx="$radius" $bgAttrs />'
        '<text $textAttrs>$tspans</text></g>';
  }
  if (obj is ImageObject) {
    final cx = obj.x + obj.width / 2;
    final cy = obj.y + obj.height / 2;
    final transforms = <String>[];
    if (obj.rotation != 0) transforms.add('rotate(${obj.rotation} $cx $cy)');
    if (obj.shear != 0) {
      transforms.add(
          'translate($cx $cy) skewX(${obj.shear}) translate(${-cx} ${-cy})');
    }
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
    final clipId = 'clip_$safeId';
    final hasClip = obj.cornerRadius > 0;
    final clipDef = hasClip
        ? '<defs><clipPath id="$clipId"><rect x="${obj.x}" y="${obj.y}" width="${obj.width}" height="${obj.height}" rx="${obj.cornerRadius}" /></clipPath></defs>'
        : '';
    final preserve = svgPreserveAspectRatio(obj.fitMode);
    final safeSrc = sanitizeImageSrc(obj.src);
    final imgMarkup =
        '<image href="${escapeXml(safeSrc)}" x="${obj.x}" y="${obj.y}" width="${obj.width}" height="${obj.height}" preserveAspectRatio="$preserve"${hasClip ? ' clip-path="url(#$clipId)"' : ''} />';
    final borderMarkup = style.strokeEnabled
        ? '<rect x="${obj.x}" y="${obj.y}" width="${obj.width}" height="${obj.height}" rx="${obj.cornerRadius}" fill="none" stroke="$stroke" stroke-opacity="$strokeOpacity" stroke-width="$strokeWidth"${dash != null ? ' stroke-dasharray="$dash"' : ''} />'
        : '';
    final shadowAttr = style.effects.isNotEmpty
        ? ' filter="url(#fx_$safeId)"'
        : '';
    return '<g opacity="${style.opacity}"$blendStyle$shadowAttr$transformAttr>$clipDef$imgMarkup$borderMarkup</g>';
  }

  final path = obj as PathObject;
  final d = pathObjectToSvgPath(path);
  final fillRuleValue = sanitizeFillRule(path.fillRule);
  final fillRule = fillRuleValue != null ? ' fill-rule="$fillRuleValue"' : '';
  return '<path d="$d"$fillRule $commonAttrs />';
}

String renderClipGeometrySvgString(VectorObject obj) {
  if (obj is RectObject) {
    final cx = obj.x + obj.width / 2;
    final cy = obj.y + obj.height / 2;
    final transforms = <String>[];
    if (obj.rotation != 0) transforms.add('rotate(${obj.rotation} $cx $cy)');
    if (obj.shear != 0) {
      transforms.add(
          'translate($cx $cy) skewX(${obj.shear}) translate(${-cx} ${-cy})');
    }
    if (obj.flipX || obj.flipY) {
      final fx = obj.flipX ? -1 : 1;
      final fy = obj.flipY ? -1 : 1;
      transforms.add(
        'translate($cx $cy) scale($fx $fy) translate(${-cx} ${-cy})',
      );
    }
    final transform = transforms.isNotEmpty
        ? ' transform="${transforms.join(' ')}"'
        : '';
    return '<rect x="${obj.x}" y="${obj.y}" width="${obj.width}" height="${obj.height}" rx="${obj.rx}"$transform />';
  }
  if (obj is ButtonObject) {
    final cx = obj.x + obj.width / 2;
    final cy = obj.y + obj.height / 2;
    final transforms = <String>[];
    if (obj.rotation != 0) transforms.add('rotate(${obj.rotation} $cx $cy)');
    if (obj.shear != 0) {
      transforms.add(
          'translate($cx $cy) skewX(${obj.shear}) translate(${-cx} ${-cy})');
    }
    if (obj.flipX || obj.flipY) {
      final fx = obj.flipX ? -1 : 1;
      final fy = obj.flipY ? -1 : 1;
      transforms.add(
        'translate($cx $cy) scale($fx $fy) translate(${-cx} ${-cy})',
      );
    }
    final transform = transforms.isNotEmpty
        ? ' transform="${transforms.join(' ')}"'
        : '';
    final radius = math.max(
      0.0,
      math.min(
        obj.cornerRadius.abs(),
        math.min(obj.width.abs(), obj.height.abs()) / 2,
      ),
    );
    return '<rect x="${obj.x}" y="${obj.y}" width="${obj.width}" height="${obj.height}" rx="$radius"$transform />';
  }
  if (obj is EllipseObject) {
    final transforms = <String>[];
    if (obj.rotation != 0) {
      transforms.add('rotate(${obj.rotation} ${obj.cx} ${obj.cy})');
    }
    if (obj.shear != 0) {
      transforms.add(
        'translate(${obj.cx} ${obj.cy}) skewX(${obj.shear}) translate(${-obj.cx} ${-obj.cy})',
      );
    }
    if (obj.flipX || obj.flipY) {
      transforms.add(
        'translate(${obj.cx} ${obj.cy}) scale(${obj.flipX ? -1 : 1} ${obj.flipY ? -1 : 1}) translate(${-obj.cx} ${-obj.cy})',
      );
    }
    final transform = transforms.isNotEmpty
        ? ' transform="${transforms.join(' ')}"'
        : '';
    return '<ellipse cx="${obj.cx}" cy="${obj.cy}" rx="${obj.rx}" ry="${obj.ry}"$transform />';
  }
  if (obj is PolygonObject) {
    return '<path d="${polygonToSvgPath(obj)}" />';
  }
  if (obj is PathObject) {
    final d = pathObjectToSvgPath(obj);
    final clipRuleValue = sanitizeFillRule(obj.fillRule);
    final clipRule = clipRuleValue != null ? ' clip-rule="$clipRuleValue"' : '';
    return '<path d="$d"$clipRule />';
  }
  if (obj is TextObject) {
    final layout = layoutTextObject(obj);
    final cx = obj.x + layout.boxWidth / 2;
    final cy = obj.y + layout.boxHeight / 2;
    final transforms = <String>[];
    if (obj.rotation != 0) transforms.add('rotate(${obj.rotation} $cx $cy)');
    if (obj.shear != 0) {
      transforms.add(
          'translate($cx $cy) skewX(${obj.shear}) translate(${-cx} ${-cy})');
    }
    if (obj.flipX || obj.flipY) {
      final fx = obj.flipX ? -1 : 1;
      final fy = obj.flipY ? -1 : 1;
      transforms.add(
        'translate($cx $cy) scale($fx $fy) translate(${-cx} ${-cy})',
      );
    }
    final transform = transforms.isNotEmpty
        ? ' transform="${transforms.join(' ')}"'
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
    final tspans = layout.lines.asMap().entries.map((entry) {
      final line = entry.value;
      final y = (baseY + entry.key * layout.lineHeightPx).toStringAsFixed(2);
      return '<tspan x="$textX" y="$y">${line.isNotEmpty ? escapeXml(line) : '&#160;'}</tspan>';
    }).join();
    return '<text font-family="${escapeXml(sanitizeFontFamily(obj.fontFamily))}" font-size="${obj.fontSize}" font-weight="${sanitizeFontWeight(obj.fontWeight)}" font-style="${obj.fontStyle.name}"${obj.letterSpacing != 0 ? ' letter-spacing="${obj.letterSpacing}"' : ''} text-anchor="$textAnchor"$transform>$tspans</text>';
  }
  return '';
}

String serializeDocumentToSvg(
  VectorDocument doc, {
  double? exportDpi,
  bool clean = false,
  bool minify = false,
  int? outputWidth,
  int? outputHeight,
}) {
  final width = doc.artboard.width;
  final height = doc.artboard.height;
  final dims = resolveExportPixelDimensions(
    doc.artboard,
    exportDpi,
    outputWidth: outputWidth,
    outputHeight: outputHeight,
  );
  final svgWidth = formatDimensionValue(dims.width.toDouble());
  final svgHeight = formatDimensionValue(dims.height.toDouble());
  final gradDefs = doc.objects
      .where((o) =>
          o.visible &&
          o is! GroupObject &&
          o.style.fillEnabled &&
          o.style.fillType != FillType.solid &&
          o.style.fillType != FillType.image &&
          o.style.fillType != FillType.pattern)
      .map((o) {
        final safeId = sanitizeExportId(o.id);
        return renderSvgGradientDef(
          'grad_$safeId',
          o.style,
          resolvedGradient(o.style),
        );
      })
      .where((s) => s.isNotEmpty)
      .toList();
  final imageFillDefs = doc.objects
      .where((o) =>
          o.visible &&
          o is! GroupObject &&
          o.style.fillEnabled &&
          o.style.fillType == FillType.image &&
          (o.style.fillImageSrc?.isNotEmpty ?? false))
      .map((o) {
        final safeId = sanitizeExportId(o.id);
        final safeSrc = sanitizeImageSrc(o.style.fillImageSrc);
        if (safeSrc.isEmpty) return '';
        final s = o.style;
        final bounds = getObjectBounds(o);
        final bw = math.max(1.0, bounds.width);
        final bh = math.max(1.0, bounds.height);
        final iw = math.max(1.0, s.fillImageNaturalWidth);
        final ih = math.max(1.0, s.fillImageNaturalHeight);
        final scale = s.fillImageScale.clamp(0.05, 10.0).toDouble();
        double patX = bounds.x;
        double patY = bounds.y;
        double patW = bw;
        double patH = bh;
        double imgX;
        double imgY;
        double imgW;
        double imgH;
        switch (s.fillImageMode) {
          case ImageFillMode.tile:
            imgW = iw * scale;
            imgH = ih * scale;
            patW = imgW;
            patH = imgH;
            imgX = patX;
            imgY = patY;
            break;
          case ImageFillMode.cover:
            final cover =
                math.max(bw / iw, bh / ih) * scale;
            imgW = iw * cover;
            imgH = ih * cover;
            imgX = patX + (bw - imgW) / 2;
            imgY = patY + (bh - imgH) / 2;
            break;
          case ImageFillMode.contain:
            final contain =
                math.min(bw / iw, bh / ih) * scale;
            imgW = iw * contain;
            imgH = ih * contain;
            imgX = patX + (bw - imgW) / 2;
            imgY = patY + (bh - imgH) / 2;
            break;
          case ImageFillMode.stretch:
            imgW = bw * scale;
            imgH = bh * scale;
            imgX = patX + (bw - imgW) / 2;
            imgY = patY + (bh - imgH) / 2;
            break;
        }
        final cx = bounds.centerX;
        final cy = bounds.centerY;
        final transform = s.fillImageRotation != 0
            ? ' patternTransform="rotate(${s.fillImageRotation} $cx $cy)"'
            : '';
        return '<pattern id="imgfill_$safeId" patternUnits="userSpaceOnUse" x="$patX" y="$patY" width="$patW" height="$patH"$transform>'
            '<image href="${escapeXml(safeSrc)}" x="$imgX" y="$imgY" width="$imgW" height="$imgH" preserveAspectRatio="none" />'
            '</pattern>';
      })
      .where((s) => s.isNotEmpty)
      .toList();
  final patternFillDefs = doc.objects
      .where((o) =>
          o.visible &&
          o is! GroupObject &&
          o.style.fillEnabled &&
          o.style.fillType == FillType.pattern)
      .map((o) {
        final bounds = getObjectBounds(o);
        return renderPatternSvgDef(
          sanitizeExportId(o.id),
          o.style,
          Rect.fromLTWH(bounds.x, bounds.y, bounds.width, bounds.height),
        );
      })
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
        return geom.isNotEmpty ? '<clipPath id="mask_clip_${sanitizeExportId(o.id)}">$geom</clipPath>' : '';
      })
      .where((s) => s.isNotEmpty)
      .toList();

  final shadowDefs = doc.objects
      .where((o) => o.visible && o is! GroupObject && o.style.effects.isNotEmpty)
      .map((o) {
    final safeId = sanitizeExportId(o.id);
    final primitives = <String>[];
    var input = 'SourceGraphic';
    var index = 0;
    for (final effect in o.style.effects) {
      final resultId = 'fx_${safeId}_$index';
      final sigma = (effect.radius / 2).clamp(0.05, 100.0);
      if (effect.kind == EffectKind.blurGaussian) {
        primitives.add(
          '<feGaussianBlur in="$input" stdDeviation="$sigma" result="$resultId" />',
        );
        input = resultId;
      } else if (effect.kind == EffectKind.blurMotion) {
        primitives.add(
          '<feGaussianBlur in="$input" stdDeviation="$sigma ${sigma * 0.15}" result="$resultId" />',
        );
        input = resultId;
      } else {
        final hex = sanitizeColor(effect.color, fallback: '#000000');
        primitives.add(
          '<feDropShadow in="$input" dx="${effect.offsetX}" dy="${effect.offsetY}" stdDeviation="$sigma" flood-color="$hex" flood-opacity="${effect.opacity.clamp(0, 1)}" result="$resultId" />',
        );
        input = resultId;
      }
      index++;
    }
    if (primitives.isEmpty) return '';
    return '<filter id="fx_$safeId" x="-60%" y="-60%" width="220%" height="220%" color-interpolation-filters="sRGB">${primitives.join()}</filter>';
  }).where((s) => s.isNotEmpty).toList();
  final allDefs = [
    ...gradDefs,
    ...imageFillDefs,
    ...patternFillDefs,
    ...shadowDefs,
    ...maskDefs,
  ].join('\n');
  final defsBlock = allDefs.isNotEmpty ? '  <defs>\n$allDefs\n  </defs>\n' : '';
  final bgRect = doc.artboard.transparentBackground
      ? ''
      : '  <rect x="0" y="0" width="$width" height="$height" fill="${sanitizeColor(doc.artboard.backgroundColor, fallback: '#FFFFFF')}" />\n';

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
        return '    <g id="${sanitizeExportId(obj.id)}" data-name="${escapeXml(obj.name)}" opacity="${obj.style.opacity}"$blendStyle>\n$memberMarkup\n    </g>';
      }
      final rawSelf = renderObjectSvgString(obj, allObjects: layerAllObjs);
      final perspective = perspectiveTransformFor(obj);
      final self = perspective == null || perspective.isIdentity
          ? '    $rawSelf'
          : '    <g style="transform: ${perspective.cssMatrix3d()}; '
              'transform-origin: 0px 0px; transform-box: view-box;">'
              '$rawSelf</g>';
      final children = layerAllObjs
          .where((c) => c.visible && getValidClipParent(layerAllObjs, c)?.id == obj.id)
          .toList();
      if (children.isEmpty) return self;
      final childMarkup = children.map(renderNode).where((s) => s.isNotEmpty).join('\n');
      return '$self\n    <g clip-path="url(#mask_clip_${sanitizeExportId(obj.id)})">\n$childMarkup\n    </g>';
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
    return '  <g id="${sanitizeExportId(layer.id)}" data-name="${escapeXml(layer.name)}" opacity="${layer.opacity}"$blendStyle>\n$layerObjs\n  </g>';
  }).join('\n');

  final source =
      '<?xml version="1.0" encoding="UTF-8"?>\n<svg xmlns="http://www.w3.org/2000/svg" width="$svgWidth" height="$svgHeight" viewBox="0 0 $width $height">\n$defsBlock$bgRect$layerMarkup\n</svg>';
  if (!clean && !minify) return source;
  var processed = clean ? cleanSvgMarkup(source) : source;
  if (minify) processed = minifySvgMarkup(processed);
  return processed;
}

/// Removes presentation attributes that match SVG defaults, redundant
/// `stroke="none"` declarations, and empty groups. Keeps readable formatting.
String cleanSvgMarkup(String source) {
  var output = source;
  final emptyGroup = RegExp(r'<g\b[^>]*>\s*</g>');
  while (emptyGroup.hasMatch(output)) {
    output = output.replaceAll(emptyGroup, '');
  }
  output = output
      .replaceAll(RegExp(r'\s+(fill|stroke)-opacity="1(?:\.0+)?"'), '')
      .replaceAll(RegExp(r'\s+opacity="1(?:\.0+)?"'), '')
      .replaceAll(RegExp(r'\s+stroke="none"'), '')
      .replaceAll(RegExp(r'\s+stroke-linecap="butt"'), '')
      .replaceAll(RegExp(r'\s+stroke-linejoin="miter"'), '')
      .replaceAll(RegExp(r'\n\s*\n+'), '\n');
  return output;
}

/// Produces a compact SVG without the XML declaration or inter-tag
/// indentation/newlines. Inline text content is left untouched.
String minifySvgMarkup(String source) {
  var output = source.trim();
  output = output.replaceFirst(RegExp(r'^<\?xml[^>]*\?>\s*'), '');
  output = output.replaceAll(RegExp(r'>\s*\n\s*<'), '><');
  output = output.replaceAll(RegExp(r'>\s*\n+'), '>');
  output = output.replaceAll(RegExp(r'\n+\s*<'), '<');
  return output.trim();
}
