import '../models/vector.dart';
import 'renderer.dart';
import 'sanitize.dart';

String renderSvgGradientDef(
  String gradId,
  ObjectStyle style,
  GradientConfig resolved,
) {
  final safeGradId = sanitizeExportId(gradId);
  final type = style.fillType;
  if (!style.fillEnabled ||
      type == FillType.solid ||
      type == FillType.image ||
      type == FillType.pattern) {
    return '';
  }
  final stopsMarkup = sortedGradientStops(resolved.stops)
      .map(
        (s) =>
            '<stop offset="${(s.offset * 100).toStringAsFixed(1)}%" stop-color="${sanitizeColor(s.color)}" stop-opacity="${s.opacity}" />',
      )
      .join();

  if (type == FillType.radial) {
    return '<radialGradient id="$safeGradId" cx="${resolved.cx}" cy="${resolved.cy}" r="${resolved.r}" gradientUnits="objectBoundingBox">$stopsMarkup</radialGradient>';
  }
  final spread = type == FillType.reflect ? 'reflect' : 'pad';
  final coords = linearGradientCoords(resolved.angle, type == FillType.reflect);
  return '<linearGradient id="$safeGradId" x1="${coords.x1}" y1="${coords.y1}" x2="${coords.x2}" y2="${coords.y2}" spreadMethod="$spread" gradientUnits="objectBoundingBox">$stopsMarkup</linearGradient>';
}
