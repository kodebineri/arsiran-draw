import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

import '../models/vector.dart';
import 'font_outline.dart';
import 'geometry.dart';
import 'image_trace.dart';
import 'renderer.dart';

const ObjectStyle _traceBaseStyle = ObjectStyle(
  fillColor: '#FFFFFF',
  fillOpacity: 1,
  strokeEnabled: false,
  strokeOpacity: 1,
  opacity: 1,
  blendMode: BlendModeType.normal,
  shadowEnabled: false,
);

Future<List<PathObject>> traceTextToCurves(
  TextObject obj, {
  TraceSettings settings = const TraceSettings(
    colors: 1,
    threshold: 0.3,
    detail: 0.9,
  ),
}) async {
  final finalStyle = obj.style.copyWith(
    fillEnabled: true,
    fillType: obj.style.fillEnabled ? obj.style.fillType : FillType.solid,
    fillColor:
        obj.style.fillEnabled ? obj.style.fillColor : obj.style.strokeColor,
    fillGradient:
        obj.style.fillEnabled ? obj.style.fillGradient : null,
    clearGradient: !obj.style.fillEnabled,
    shadowEnabled: false,
  );
  final outlined = await buildTextOutlinePath(obj, style: finalStyle);
  if (outlined != null) return [outlined];

  final bounds = getObjectBounds(obj);
  final pad = math.max(4.0, math.max(bounds.width, bounds.height) * 0.01);
  final totalW = bounds.width + pad * 2;
  final totalH = bounds.height + pad * 2;
  final scale =
      (1536 / math.max(totalW, totalH)).clamp(0.2, 8.0).toDouble();
  final pixelW = math.max(1, (totalW * scale).ceil());
  final pixelH = math.max(1, (totalH * scale).ceil());

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.save();
  canvas.scale(scale, scale);
  canvas.translate(-(bounds.x - pad), -(bounds.y - pad));
  final renderText = obj.copyWith(
    style: _traceBaseStyle.copyWith(fillEnabled: true),
    frameFillEnabled: false,
    frameStrokeEnabled: false,
  );
  paintVectorObject(canvas, renderText, drawEffects: false);
  canvas.restore();
  final picture = recorder.endRecording();
  final image = await picture.toImage(pixelW, pixelH);
  picture.dispose();
  ByteData? byteData;
  try {
    byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  } finally {
    image.dispose();
  }
  if (byteData == null) return const [];
  final rgba = byteData.buffer.asUint8List(
    byteData.offsetInBytes,
    byteData.lengthInBytes,
  );
  final alpha = Uint8List(pixelW * pixelH);
  for (var i = 0; i < alpha.length; i++) {
    alpha[i] = rgba[i * 4 + 3];
  }
  final traced = traceAlphaMaskToPath(
    alpha: alpha,
    pixelWidth: pixelW,
    pixelHeight: pixelH,
    layerId: obj.layerId,
    name: '${obj.name} (Curve)',
    style: finalStyle,
    x: bounds.x - pad,
    y: bounds.y - pad,
    width: totalW,
    height: totalH,
    isoLevel: 0.5,
    detail: settings.detail,
  );
  return traced == null ? const [] : [traced];
}

Future<List<PathObject>> traceStrokeToCurves(
  VectorObject obj, {
  TraceSettings settings = const TraceSettings(
    colors: 1,
    threshold: 0.3,
    detail: 0.85,
  ),
}) async {
  final bounds = getObjectBounds(obj);
  final pad = math.max(6.0, obj.style.strokeWidth * 1.5 + 4);
  final totalW = bounds.width + pad * 2;
  final totalH = bounds.height + pad * 2;
  final scale =
      (1024 / math.max(totalW, totalH)).clamp(0.5, 5.0).toDouble();
  final pixelW = math.max(1, (totalW * scale).ceil());
  final pixelH = math.max(1, (totalH * scale).ceil());

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.save();
  canvas.scale(scale, scale);
  canvas.translate(-(bounds.x - pad), -(bounds.y - pad));
  final strokeStyle = obj.style.copyWith(
    fillEnabled: false,
    strokeEnabled: true,
    strokeColor: '#FFFFFF',
    strokeOpacity: 1,
    strokeWidth: obj.style.strokeWidth > 0 ? obj.style.strokeWidth : 1,
    clearGradient: true,
    opacity: 1,
    blendMode: BlendModeType.normal,
    shadowEnabled: false,
  );
  final renderObj = obj is TextObject
      ? obj.copyWith(
          style: strokeStyle,
          frameFillEnabled: false,
          frameStrokeEnabled: false,
        )
      : obj.copyBase(style: strokeStyle);
  paintVectorObject(canvas, renderObj, drawEffects: false);
  canvas.restore();
  final picture = recorder.endRecording();
  final image = await picture.toImage(pixelW, pixelH);
  picture.dispose();
  ByteData? byteData;
  try {
    byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  } finally {
    image.dispose();
  }
  if (byteData == null) return const [];
  final rgba = byteData.buffer.asUint8List(
    byteData.offsetInBytes,
    byteData.lengthInBytes,
  );
  final raster = img.Image.fromBytes(
    width: pixelW,
    height: pixelH,
    bytes: rgba.buffer,
    order: img.ChannelOrder.rgba,
  );
  final traced = traceImageToPaths(
    raster,
    layerId: obj.layerId,
    name: '${obj.name} (Stroke Curve)',
    baseStyle: _traceBaseStyle.copyWith(fillEnabled: true),
    x: bounds.x - pad,
    y: bounds.y - pad,
    width: totalW,
    height: totalH,
    settings: TraceSettings(
      colors: 1,
      threshold: settings.threshold,
      detail: settings.detail,
    ),
    alphaMaskOnly: true,
  );
  final finalStyle = obj.style.copyWith(
    fillEnabled: true,
    fillType: FillType.solid,
    fillColor: obj.style.strokeColor,
    fillOpacity: obj.style.strokeOpacity,
    clearGradient: true,
    strokeEnabled: false,
    shadowEnabled: false,
  );
  return traced.map((path) => path.copyWith(style: finalStyle)).toList();
}
