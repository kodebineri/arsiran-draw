import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../models/vector.dart';
import 'ids.dart';

class TraceSettings {
  const TraceSettings({
    this.colors = 4,
    this.threshold = 0.35,
    this.detail = 0.65,
  });

  /// 1 = silhouette, 2..8 = posterized color layers.
  final int colors;

  /// Background tolerance / alpha cutoff (0..1).
  final double threshold;

  /// Edge smoothing and path simplification detail (0..1).
  /// Lower values create smoother curves with fewer points; higher values keep
  /// more source detail and small features.
  final double detail;
}

String _rgbHex(num r, num g, num b) {
  String part(num v) =>
      v.round().clamp(0, 255).toRadixString(16).padLeft(2, '0').toUpperCase();
  return '#${part(r)}${part(g)}${part(b)}';
}

List<PathObject> traceImageToPaths(
  img.Image source, {
  required String layerId,
  required String name,
  required ObjectStyle baseStyle,
  required double x,
  required double y,
  required double width,
  required double height,
  TraceSettings settings = const TraceSettings(),
  bool alphaMaskOnly = false,
  bool useAverageColor = false,
  int? maxDimension,
}) {
  if (source.width < 1 || source.height < 1) return const [];
  final detail = settings.detail.clamp(0.0, 1.0);
  final threshold = settings.threshold.clamp(0.0, 1.0);
  final maxDim = maxDimension ?? 384;
  final maxSide = math.max(source.width, source.height);
  final scale = maxSide > maxDim ? maxDim / maxSide : 1.0;
  final w = math.max(1, (source.width * scale).round());
  final h = math.max(1, (source.height * scale).round());
  final small = scale < 1.0
      ? img.copyResize(
          source,
          width: w,
          height: h,
          interpolation: img.Interpolation.average,
        )
      : source;
  final gw = small.width;
  final gh = small.height;

  final rs = List<int>.filled(gw * gh, 0);
  final gs = List<int>.filled(gw * gh, 0);
  final bs = List<int>.filled(gw * gh, 0);
  final alphas = List<int>.filled(gw * gh, 0);
  var hasTransparency = false;
  for (var py = 0; py < gh; py++) {
    for (var px = 0; px < gw; px++) {
      final p = small.getPixel(px, py);
      final idx = py * gw + px;
      rs[idx] = p.r.round();
      gs[idx] = p.g.round();
      bs[idx] = p.b.round();
      alphas[idx] = p.a.round();
      if (alphas[idx] < 250) hasTransparency = true;
    }
  }

  final cellW = width / gw;
  final cellH = height / gh;
  final simplifyTol = ((cellW + cellH) / 2) * (0.35 + (1 - detail) * 1.5);
  final fieldBlurPasses = (1 + (1 - detail) * 1.8).round().clamp(1, 3);
  final maskBlurPasses = (1 + (1 - detail) * 2.5).round().clamp(1, 4);

  PathObject? buildFromField({
    required List<double> field,
    required String fillColor,
    required String label,
    required double level,
    required int blurPasses,
  }) {
    // Blur the scalar field before contouring. This turns binary/aliased pixel
    // boundaries into smooth anti-aliased iso-contours instead of staircase
    // pixel-grid polygons.
    var smoothed = field;
    for (var pass = 0; pass < blurPasses; pass++) {
      smoothed = _blurField(smoothed, gw, gh);
    }
    final loops = _traceFieldLoopsClosed(
      smoothed,
      gw,
      gh,
      level.clamp(0.001, 0.999).toDouble(),
    );
    if (loops.isEmpty) return null;
    final worldLoops = <List<Point>>[];
    for (final loop in loops) {
      final mapped = loop
          .map((v) => Point(x + v.x / gw * width, y + v.y / gh * height))
          .toList();
      final area = _polygonArea(mapped).abs();
      if (area < 0.35) continue;
      final simplified = _simplifyClosed(mapped, simplifyTol);
      if (simplified.length < 3) continue;
      worldLoops.add(simplified);
    }
    if (worldLoops.isEmpty) return null;
    final subpaths = worldLoops
        .map(
          (pts) => SubPath(
            nodes: _smoothClosedNodes(pts, detail: detail),
            closed: true,
          ),
        )
        .toList();
    final main = subpaths.first;
    final style = baseStyle.copyWith(
      fillEnabled: true,
      fillType: FillType.solid,
      fillColor: fillColor,
      fillGradient: null,
      clearGradient: true,
      strokeEnabled: false,
      shadowEnabled: false,
    );
    return PathObject(
      id: uid('trace'),
      name: label,
      layerId: layerId,
      visible: true,
      locked: false,
      style: style,
      nodes: main.nodes,
      closed: true,
      subpaths: subpaths.length > 1 ? subpaths.sublist(1) : const [],
      fillRule: 'evenodd',
    );
  }

  // Build a soft membership field whose 0.5 iso-level tracks [cutoff] in
  // normalized [0, 1] space. Blurring this field smooths boundaries without
  // growing or shrinking the selected area the way thresholding a raw blurred
  // image would.
  double thresholdField(double value, double cutoff) =>
      (0.5 + (value - cutoff) * 4.0).clamp(0.0, 1.0).toDouble();

  if (alphaMaskOnly) {
    final field = List<double>.filled(gw * gh, 0);
    final cutoff = math.max(8.0, threshold * 255);
    final isoCutoff = math
        .max(8.0 / 255.0, threshold)
        .clamp(0.0, 0.999)
        .toDouble();
    var any = false;
    for (var i = 0; i < field.length; i++) {
      field[i] = thresholdField(alphas[i] / 255.0, isoCutoff);
      if (alphas[i] > cutoff) any = true;
    }
    if (!any) return const [];
    final path = buildFromField(
      field: field,
      fillColor: baseStyle.fillColor,
      label: name,
      level: 0.5,
      blurPasses: fieldBlurPasses,
    );
    return path == null ? const [] : [path];
  }

  if (settings.colors <= 1) {
    double bgR = 255, bgG = 255, bgB = 255;
    if (!hasTransparency) {
      final corners = [(0, 0), (gw - 1, 0), (0, gh - 1), (gw - 1, gh - 1)];
      var count = 0;
      var sr = 0.0, sg = 0.0, sb = 0.0;
      for (final (cx, cy) in corners) {
        final idx = cy * gw + cx;
        if (alphas[idx] < 10) continue;
        sr += rs[idx];
        sg += gs[idx];
        sb += bs[idx];
        count++;
      }
      if (count > 0) {
        bgR = sr / count;
        bgG = sg / count;
        bgB = sb / count;
      }
    }
    final field = List<double>.filled(gw * gh, 0);
    final colorLimit = threshold * 320;
    final alphaCutoff = math
        .max(16.0 / 255.0, threshold)
        .clamp(0.0, 0.999)
        .toDouble();
    final colorCutoff = (threshold * 0.72).clamp(0.0, 0.999).toDouble();
    var any = false;
    var sumR = 0.0, sumG = 0.0, sumB = 0.0, sumCount = 0;
    for (var i = 0; i < field.length; i++) {
      if (alphas[i] < 16) continue;
      bool include;
      if (hasTransparency) {
        field[i] = thresholdField(alphas[i] / 255.0, alphaCutoff);
        include = alphas[i] > threshold * 255;
      } else {
        final dr = rs[i] - bgR;
        final dg = gs[i] - bgG;
        final db = bs[i] - bgB;
        final distance = math.sqrt(dr * dr + dg * dg + db * db);
        field[i] = thresholdField(distance / 441.673, colorCutoff);
        include = distance > colorLimit;
      }
      if (include) {
        any = true;
        sumR += rs[i];
        sumG += gs[i];
        sumB += bs[i];
        sumCount++;
      }
    }
    if (!any) return const [];
    final fillColor = useAverageColor && sumCount > 0
        ? _rgbHex(sumR / sumCount, sumG / sumCount, sumB / sumCount)
        : baseStyle.fillColor;
    final path = buildFromField(
      field: field,
      fillColor: fillColor,
      label: name,
      level: 0.5,
      blurPasses: fieldBlurPasses,
    );
    return path == null ? const [] : [path];
  }

  // Multi-color posterization with a lightweight k-means palette.
  final cutoff = math.max(8.0, threshold * 255);
  final included = <int>[];
  for (var i = 0; i < alphas.length; i++) {
    if (alphas[i] > cutoff) included.add(i);
  }
  if (included.isEmpty) return const [];
  final k = math.min(settings.colors, included.length);
  final sampleStep = math.max(1, included.length ~/ 2400);
  final sample = <int>[];
  for (var i = 0; i < included.length; i += sampleStep) {
    sample.add(included[i]);
  }
  sample.sort((a, b) {
    final la = rs[a] * 0.299 + gs[a] * 0.587 + bs[a] * 0.114;
    final lb = rs[b] * 0.299 + gs[b] * 0.587 + bs[b] * 0.114;
    return la.compareTo(lb);
  });
  final centers = <List<double>>[];
  for (var c = 0; c < k; c++) {
    final pick = sample[(c * (sample.length - 1) / math.max(1, k - 1)).round()];
    centers.add([
      rs[pick].toDouble(),
      gs[pick].toDouble(),
      bs[pick].toDouble(),
    ]);
  }
  final labels = List<int>.filled(alphas.length, -1);
  for (var iter = 0; iter < 6; iter++) {
    final sums = List.generate(k, (_) => [0.0, 0.0, 0.0, 0.0]);
    for (final idx in included) {
      var best = 0;
      var bestDist = double.infinity;
      final r = rs[idx], g = gs[idx], b = bs[idx];
      for (var c = 0; c < k; c++) {
        final dr = r - centers[c][0];
        final dg = g - centers[c][1];
        final db = b - centers[c][2];
        final d = dr * dr + dg * dg + db * db;
        if (d < bestDist) {
          bestDist = d;
          best = c;
        }
      }
      labels[idx] = best;
      sums[best][0] += r;
      sums[best][1] += g;
      sums[best][2] += b;
      sums[best][3] += 1;
    }
    for (var c = 0; c < k; c++) {
      final count = sums[c][3];
      if (count > 0) {
        centers[c] = [
          sums[c][0] / count,
          sums[c][1] / count,
          sums[c][2] / count,
        ];
      }
    }
  }
  // Remove isolated label speckles and jagged single-pixel color fringes before
  // contouring. A strict 3x3 majority vote only changes pixels surrounded by a
  // different label, so stable color regions keep their shape.
  var smoothLabels = labels;
  final labelPasses = 1 + ((1 - detail) * 1.2).round().clamp(0, 1);
  for (var pass = 0; pass < labelPasses; pass++) {
    smoothLabels = _modeFilterLabels(smoothLabels, gw, gh, k);
  }
  final counts = List<int>.filled(k, 0);
  for (final idx in included) {
    counts[smoothLabels[idx]]++;
  }
  final order = List<int>.generate(k, (i) => i)
    ..sort((a, b) => counts[b].compareTo(counts[a]));
  final results = <PathObject>[];
  if (k > 1) {
    // Dominant-color underlay over the whole traced silhouette. Adjacent color
    // layers are simplified/smoothed independently, so this prevents tiny
    // hairline gaps between layers from exposing the white canvas.
    final baseIndex = order.first;
    final baseField = List<double>.filled(alphas.length, 0);
    for (final idx in included) {
      baseField[idx] = 1;
    }
    final basePath = buildFromField(
      field: baseField,
      fillColor: _rgbHex(
        centers[baseIndex][0],
        centers[baseIndex][1],
        centers[baseIndex][2],
      ),
      label: '$name Base',
      level: 0.5,
      blurPasses: maskBlurPasses,
    );
    if (basePath != null) results.add(basePath);
  }
  for (final c in order) {
    if (counts[c] <= 0) continue;
    if (counts[c] < math.max(2, included.length * 0.003)) continue;
    final field = List<double>.filled(alphas.length, 0);
    for (final idx in included) {
      if (smoothLabels[idx] == c) field[idx] = 1;
    }
    final path = buildFromField(
      field: field,
      fillColor: _rgbHex(centers[c][0], centers[c][1], centers[c][2]),
      label: k == 1 ? name : '$name ${c + 1}',
      level: 0.5,
      blurPasses: maskBlurPasses,
    );
    if (path != null) results.add(path);
  }
  return results;
}

List<int> _modeFilterLabels(List<int> labels, int w, int h, int k) {
  if (k <= 1 || w < 3 || h < 3) return labels;
  final out = List<int>.from(labels);
  final counts = List<int>.filled(k, 0);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final idx = y * w + x;
      final current = labels[idx];
      if (current < 0 || current >= k) continue;
      for (var c = 0; c < k; c++) {
        counts[c] = 0;
      }
      for (var dy = -1; dy <= 1; dy++) {
        final ny = y + dy;
        if (ny < 0 || ny >= h) continue;
        for (var dx = -1; dx <= 1; dx++) {
          final nx = x + dx;
          if (nx < 0 || nx >= w) continue;
          final neighbor = labels[ny * w + nx];
          if (neighbor >= 0 && neighbor < k) counts[neighbor]++;
        }
      }
      var best = current;
      var bestCount = counts[current];
      for (var c = 0; c < k; c++) {
        if (counts[c] > bestCount) {
          bestCount = counts[c];
          best = c;
        }
      }
      out[idx] = best;
    }
  }
  return out;
}

double _polygonArea(List<Point> pts) {
  var area = 0.0;
  for (var i = 0; i < pts.length; i++) {
    final a = pts[i];
    final b = pts[(i + 1) % pts.length];
    area += a.x * b.y - b.x * a.y;
  }
  return area / 2;
}

double _pointLineDistance(Point p, Point a, Point b) {
  final dx = b.x - a.x;
  final dy = b.y - a.y;
  if (dx == 0 && dy == 0) {
    return math.sqrt(math.pow(p.x - a.x, 2) + math.pow(p.y - a.y, 2));
  }
  final t = ((p.x - a.x) * dx + (p.y - a.y) * dy) / (dx * dx + dy * dy);
  final px = a.x + t * dx;
  final py = a.y + t * dy;
  return math.sqrt(math.pow(p.x - px, 2) + math.pow(p.y - py, 2));
}

List<Point> _rdp(List<Point> pts, double tolerance) {
  if (pts.length <= 2) return pts;
  var maxDist = 0.0;
  var index = 0;
  final first = pts.first;
  final last = pts.last;
  for (var i = 1; i < pts.length - 1; i++) {
    final d = _pointLineDistance(pts[i], first, last);
    if (d > maxDist) {
      maxDist = d;
      index = i;
    }
  }
  if (maxDist > tolerance) {
    final left = _rdp(pts.sublist(0, index + 1), tolerance);
    final right = _rdp(pts.sublist(index), tolerance);
    return [...left.sublist(0, left.length - 1), ...right];
  }
  return [first, last];
}

List<Point> _simplifyClosed(List<Point> pts, double tolerance) {
  if (pts.length <= 4) return pts;
  var far = 0;
  var best = -1.0;
  for (var i = 1; i < pts.length; i++) {
    final d =
        math.pow(pts[i].x - pts.first.x, 2) +
        math.pow(pts[i].y - pts.first.y, 2);
    if (d > best) {
      best = d.toDouble();
      far = i;
    }
  }
  if (far == 0) return pts;
  final chainA = pts.sublist(0, far + 1);
  final chainB = [...pts.sublist(far), pts.first];
  final a = _rdp(chainA, tolerance);
  final b = _rdp(chainB, tolerance);
  final result = <Point>[...a];
  for (var i = 1; i < b.length - 1; i++) {
    result.add(b[i]);
  }
  return result;
}

List<AnchorNode> _smoothClosedNodes(List<Point> pts, {double detail = 0.65}) {
  final n = pts.length;
  if (n < 3) {
    return pts.map((p) => AnchorNode(id: uid('n'), x: p.x, y: p.y)).toList();
  }
  // High detail preserves sharper corners; lower detail rounds more of them
  // for gentler, lower-node curves. Pixel stair-step contours have already
  // been removed by the blurred iso-contour extraction.
  final cornerThreshold = 78.0 - detail.clamp(0.0, 1.0) * 24.0;
  final corner = List<bool>.filled(n, false);
  for (var i = 0; i < n; i++) {
    final prev = pts[(i - 1 + n) % n];
    final cur = pts[i];
    final next = pts[(i + 1) % n];
    final ax = cur.x - prev.x;
    final ay = cur.y - prev.y;
    final bx = next.x - cur.x;
    final by = next.y - cur.y;
    final la = math.sqrt(ax * ax + ay * ay);
    final lb = math.sqrt(bx * bx + by * by);
    if (la < 1e-6 || lb < 1e-6) {
      corner[i] = true;
      continue;
    }
    final cosA = ((ax * bx + ay * by) / (la * lb)).clamp(-1.0, 1.0);
    final deflection = math.acos(cosA) * 180 / math.pi;
    if (deflection > cornerThreshold) corner[i] = true;
  }
  final nodes = <AnchorNode>[];
  for (var i = 0; i < n; i++) {
    final cur = pts[i];
    final prev = pts[(i - 1 + n) % n];
    final next = pts[(i + 1) % n];
    if (corner[i]) {
      nodes.add(AnchorNode(id: uid('n'), x: cur.x, y: cur.y));
      continue;
    }
    final tx = next.x - prev.x;
    final ty = next.y - prev.y;
    final tLen = math.sqrt(tx * tx + ty * ty);
    if (tLen < 1e-6) {
      nodes.add(AnchorNode(id: uid('n'), x: cur.x, y: cur.y));
      continue;
    }
    final ux = tx / tLen;
    final uy = ty / tLen;
    final prevDist = math.sqrt(
      math.pow(cur.x - prev.x, 2) + math.pow(cur.y - prev.y, 2),
    );
    final nextDist = math.sqrt(
      math.pow(next.x - cur.x, 2) + math.pow(next.y - cur.y, 2),
    );
    // Catmull-Rom style tangent handle length: proportional to the local
    // tangent chord and clamped against uneven neighbor spacing so curves stay
    // smooth without looping back on themselves.
    final baseLen = tLen / 6;
    final inLen = math.min(baseLen, prevDist * 0.4);
    final outLen = math.min(baseLen, nextDist * 0.4);
    final inHandle = inLen > 0.05 ? Point(-ux * inLen, -uy * inLen) : null;
    final outHandle = outLen > 0.05 ? Point(ux * outLen, uy * outLen) : null;
    nodes.add(
      AnchorNode(
        id: uid('n'),
        x: cur.x,
        y: cur.y,
        inHandle: inHandle,
        outHandle: outHandle,
        mode: inHandle != null && outHandle != null
            ? NodeHandleMode.symmetric
            : NodeHandleMode.corner,
      ),
    );
  }
  return nodes;
}

/// Traces anti-aliased alpha coverage into smooth vector contours.
///
/// Unlike the binary mask tracer, this uses marching squares on the alpha
/// field and interpolates edge crossings at subpixel precision. It is used for
/// rasterized text (for example CJK/system fallback glyphs) so converted
/// curves stay smooth instead of inheriting pixel stair-steps.
PathObject? traceAlphaMaskToPath({
  required Uint8List alpha,
  required int pixelWidth,
  required int pixelHeight,
  required String layerId,
  required String name,
  required ObjectStyle style,
  required double x,
  required double y,
  required double width,
  required double height,
  double isoLevel = 0.5,
  double detail = 1.0,
}) {
  if (pixelWidth < 2 || pixelHeight < 2) return null;
  final loops = _traceAlphaLoops(
    alpha,
    pixelWidth,
    pixelHeight,
    isoLevel.clamp(0.05, 0.95),
  );
  if (loops.isEmpty) return null;
  final cellW = width / pixelWidth;
  final cellH = height / pixelHeight;
  final detailClamped = detail.clamp(0.0, 1.0);
  final simplifyTol = math.max(
    1e-4,
    math.max(cellW, cellH) * (0.25 + (1 - detailClamped) * 0.8),
  );
  final worldLoops = <List<Point>>[];
  for (final loop in loops) {
    final mapped = loop
        .map(
          (p) => Point(
            x + p.x / pixelWidth * width,
            y + p.y / pixelHeight * height,
          ),
        )
        .toList();
    if (_polygonArea(mapped).abs() < 0.02) continue;
    final simplified = _simplifyClosed(mapped, simplifyTol);
    if (simplified.length < 3) continue;
    worldLoops.add(simplified);
  }
  if (worldLoops.isEmpty) return null;
  final subpaths = worldLoops
      .map((pts) => SubPath(nodes: _smoothClosedNodes(pts), closed: true))
      .toList();
  return PathObject(
    id: uid('trace'),
    name: name,
    layerId: layerId,
    visible: true,
    locked: false,
    style: style,
    nodes: subpaths.first.nodes,
    closed: true,
    subpaths: subpaths.length > 1 ? subpaths.sublist(1) : const [],
    fillRule: 'evenodd',
  );
}

List<List<Point>> _traceAlphaLoops(
  Uint8List alpha,
  int w,
  int h,
  double level,
) {
  final field = List<double>.filled(alpha.length, 0);
  for (var i = 0; i < alpha.length; i++) {
    field[i] = alpha[i] / 255.0;
  }
  return _traceFieldLoops(field, w, h, level);
}

/// Traces closed iso-contours of a normalized scalar field. The field is
/// padded with replicated border values (so full-bleed shapes keep their edge)
/// then a zero ring (so contours always close), and temporary overflow points
/// are clamped back to the image bounds.
List<List<Point>> _traceFieldLoopsClosed(
  List<double> source,
  int w,
  int h,
  double level,
) {
  const replicate = 2;
  const border = 1;
  const offset = replicate + border;
  final pw = w + offset * 2;
  final ph = h + offset * 2;
  final padded = List<double>.filled(pw * ph, 0);
  for (var py = 0; py < ph; py++) {
    final yIn = py >= offset - replicate && py < offset + h + replicate;
    if (!yIn) continue;
    final sy = (py - offset).clamp(0, h - 1).toInt();
    final row = py * pw;
    for (var px = 0; px < pw; px++) {
      final xIn = px >= offset - replicate && px < offset + w + replicate;
      if (!xIn) continue;
      final sx = (px - offset).clamp(0, w - 1).toInt();
      padded[row + px] = source[sy * w + sx];
    }
  }
  final loops = _traceFieldLoops(padded, pw, ph, level);
  final result = <List<Point>>[];
  for (final loop in loops) {
    final cleaned = <Point>[];
    for (final point in loop) {
      final x = (point.x - offset).clamp(0.0, w.toDouble()).toDouble();
      final y = (point.y - offset).clamp(0.0, h.toDouble()).toDouble();
      if (cleaned.isNotEmpty) {
        final last = cleaned.last;
        if ((last.x - x).abs() < 1e-9 && (last.y - y).abs() < 1e-9) {
          continue;
        }
      }
      cleaned.add(Point(x, y));
    }
    if (cleaned.length > 1) {
      final first = cleaned.first;
      final last = cleaned.last;
      if ((first.x - last.x).abs() < 1e-9 && (first.y - last.y).abs() < 1e-9) {
        cleaned.removeLast();
      }
    }
    if (cleaned.length >= 3) result.add(cleaned);
  }
  return result;
}

/// Three-by-three binomial blur (separable, edge-clamped). One pass is roughly
/// sigma 1 px; repeating passes increases smoothing without costly kernels.
List<double> _blurField(List<double> src, int w, int h) {
  if (w < 1 || h < 1) return src;
  final temp = List<double>.filled(w * h, 0);
  for (var y = 0; y < h; y++) {
    final row = y * w;
    for (var x = 0; x < w; x++) {
      final left = src[row + (x > 0 ? x - 1 : 0)];
      final center = src[row + x];
      final right = src[row + (x < w - 1 ? x + 1 : w - 1)];
      temp[row + x] = (left + 2 * center + right) * 0.25;
    }
  }
  final result = List<double>.filled(w * h, 0);
  for (var y = 0; y < h; y++) {
    final upRow = (y > 0 ? y - 1 : 0) * w;
    final row = y * w;
    final downRow = (y < h - 1 ? y + 1 : h - 1) * w;
    for (var x = 0; x < w; x++) {
      result[row + x] =
          (temp[upRow + x] + 2 * temp[row + x] + temp[downRow + x]) * 0.25;
    }
  }
  return result;
}

List<List<Point>> _traceFieldLoops(
  List<double> field,
  int w,
  int h,
  double level,
) {
  double sample(int x, int y) => field[y * w + x];
  final edgePoints = <int, Point>{};
  final adjacency = <int, List<int>>{};

  int hKey(int x, int y) => (y * w + x) << 1;
  int vKey(int x, int y) => ((y * w + x) << 1) | 1;

  double crossing(double a, double b) {
    final dx = b - a;
    if (dx.abs() < 1e-9) return 0.5;
    return ((level - a) / dx).clamp(0.0, 1.0).toDouble();
  }

  int hEdge(int x, int y) {
    final key = hKey(x, y);
    edgePoints.putIfAbsent(key, () {
      final a = sample(x, y);
      final b = sample(x + 1, y);
      final t = crossing(a, b);
      return Point(x + 0.5 + t, y + 0.5);
    });
    return key;
  }

  int vEdge(int x, int y) {
    final key = vKey(x, y);
    edgePoints.putIfAbsent(key, () {
      final a = sample(x, y);
      final b = sample(x, y + 1);
      final t = crossing(a, b);
      return Point(x + 0.5, y + 0.5 + t);
    });
    return key;
  }

  void connect(int a, int b) {
    adjacency.putIfAbsent(a, () => []).add(b);
    adjacency.putIfAbsent(b, () => []).add(a);
  }

  for (var y = 0; y < h - 1; y++) {
    for (var x = 0; x < w - 1; x++) {
      final tl = sample(x, y);
      final tr = sample(x + 1, y);
      final br = sample(x + 1, y + 1);
      final bl = sample(x, y + 1);
      var code = 0;
      if (tl >= level) code |= 1;
      if (tr >= level) code |= 2;
      if (br >= level) code |= 4;
      if (bl >= level) code |= 8;
      if (code == 0 || code == 15) continue;

      int top() => hEdge(x, y);
      int right() => vEdge(x + 1, y);
      int bottom() => hEdge(x, y + 1);
      int left() => vEdge(x, y);

      switch (code) {
        case 1:
          connect(top(), left());
        case 2:
          connect(top(), right());
        case 3:
          connect(left(), right());
        case 4:
          connect(right(), bottom());
        case 5:
          if ((tl + tr + br + bl) / 4 >= level) {
            connect(top(), right());
            connect(left(), bottom());
          } else {
            connect(top(), left());
            connect(right(), bottom());
          }
        case 6:
          connect(top(), bottom());
        case 7:
          connect(left(), bottom());
        case 8:
          connect(left(), bottom());
        case 9:
          connect(top(), bottom());
        case 10:
          if ((tl + tr + br + bl) / 4 >= level) {
            connect(top(), left());
            connect(right(), bottom());
          } else {
            connect(top(), right());
            connect(left(), bottom());
          }
        case 11:
          connect(right(), bottom());
        case 12:
          connect(left(), right());
        case 13:
          connect(top(), right());
        case 14:
          connect(top(), left());
      }
    }
  }

  if (adjacency.isEmpty) return const [];
  int pairKey(int a, int b) {
    final lo = a < b ? a : b;
    final hi = a < b ? b : a;
    return (lo << 32) | hi;
  }

  final visited = <int>{};
  final loops = <List<Point>>[];
  for (final start in adjacency.keys.toList()) {
    while (true) {
      int? first;
      for (final neighbor in adjacency[start]!) {
        if (!visited.contains(pairKey(start, neighbor))) {
          first = neighbor;
          break;
        }
      }
      if (first == null) break;
      final loop = <Point>[];
      var current = start;
      var next = first;
      var closed = false;
      var guard = 0;
      while (guard++ < 400000) {
        loop.add(edgePoints[current]!);
        visited.add(pairKey(current, next));
        final previous = current;
        current = next;
        if (current == start) {
          closed = true;
          break;
        }
        int? following;
        for (final neighbor in adjacency[current] ?? const <int>[]) {
          if (neighbor != previous &&
              !visited.contains(pairKey(current, neighbor))) {
            following = neighbor;
            break;
          }
        }
        if (following == null) break;
        next = following;
      }
      if (closed && loop.length >= 3) loops.add(loop);
      if (!closed) break;
    }
  }
  return loops;
}
