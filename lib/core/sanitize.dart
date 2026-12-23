/// Shared sanitizers for values that come from imported `.arsiran.json` files
/// or are written into SVG/HTML export output.
library;

final RegExp _hexColorPattern = RegExp(
  r'^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$',
);
final RegExp _rgbColorPattern = RegExp(
  r'^(rgba?)\(([^)]*)\)$',
  caseSensitive: false,
);
final RegExp _xmlIdPattern = RegExp(r'^[A-Za-z_][A-Za-z0-9_-]{0,63}$');
final RegExp _invalidIdCharacters = RegExp(r'[^A-Za-z0-9_-]+');
final RegExp _edgeHyphens = RegExp(r'^-+|-+$');
final RegExp _fontFamilyAllowed = RegExp(
  r'''[^A-Za-z0-9\u00C0-\u024F _,\-.'"]''',
);
final RegExp _imageSrcPattern = RegExp(
  r'^data:image/(png|jpe?g|gif|webp);base64,([A-Za-z0-9+/\s=]+)$',
  caseSensitive: false,
);

String _fnv1aHash(String value) {
  var hash = 0x811c9dc5;
  for (final code in value.codeUnits) {
    hash ^= code;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}

/// Returns an XML/HTML/CSS-safe identifier. Simple plausible IDs are kept
/// unchanged so existing exports and tests remain stable; invalid or overly
/// long IDs are sanitized and suffixed with a deterministic hash to avoid
/// collisions between distinct imported IDs.
String sanitizeExportId(String? raw) {
  final value = raw?.trim() ?? '';
  if (value.isEmpty) return '';
  if (_xmlIdPattern.hasMatch(value)) return value;
  var cleaned = value
      .replaceAll(_invalidIdCharacters, '-')
      .replaceAll(_edgeHyphens, '');
  if (cleaned.isEmpty) cleaned = 'id';
  if (!RegExp(r'^[A-Za-z_]').hasMatch(cleaned)) {
    cleaned = 'id-$cleaned';
  }
  if (cleaned.length > 48) {
    cleaned = cleaned.substring(0, 48).replaceAll(_edgeHyphens, '');
  }
  if (cleaned.isEmpty) cleaned = 'id';
  return '$cleaned-${_fnv1aHash(value)}';
}

String? sanitizeOptionalId(String? raw) =>
    raw == null ? null : sanitizeExportId(raw);

/// Normalizes colors to strict hexadecimal notation, never passing arbitrary
/// imported strings through into SVG/HTML/CSS attributes.
String sanitizeColor(String? raw, {String fallback = '#4F7DF3'}) {
  final value = raw?.trim() ?? '';
  final hex = _hexColorPattern.firstMatch(value);
  if (hex != null) return '#${hex.group(1)!.toUpperCase()}';
  final rgb = _rgbColorPattern.firstMatch(value);
  if (rgb != null) {
    final function = rgb.group(1)!.toLowerCase();
    final parts = rgb.group(2)!.split(',').map((p) => p.trim()).toList();
    if ((function == 'rgb' && parts.length == 3) ||
        (function == 'rgba' && parts.length == 4)) {
      final channels = <int>[];
      for (var i = 0; i < 3; i++) {
        final channel = num.tryParse(parts[i]);
        if (channel == null || !channel.isFinite) return fallback;
        channels.add(channel.round().clamp(0, 255));
      }
      var alpha = 255;
      if (parts.length == 4) {
        final opacity = num.tryParse(parts[3]);
        if (opacity == null || !opacity.isFinite) return fallback;
        alpha = (opacity.toDouble().clamp(0.0, 1.0) * 255).round();
      }
      final rgbHex = channels
          .map((c) => c.toRadixString(16).padLeft(2, '0'))
          .join()
          .toUpperCase();
      if (alpha < 255) {
        return '#$rgbHex${alpha.toRadixString(16).padLeft(2, '0').toUpperCase()}';
      }
      return '#$rgbHex';
    }
  }
  return fallback;
}

String? sanitizeFillRule(String? raw) {
  final value = raw?.trim().toLowerCase();
  if (value == 'evenodd' || value == 'nonzero') return value;
  return null;
}

String sanitizeFontWeight(String? raw, {String fallback = '600'}) {
  final value = raw?.trim().toLowerCase() ?? '';
  if (value == 'normal' ||
      value == 'bold' ||
      value == 'bolder' ||
      value == 'lighter') {
    return value;
  }
  final numeric = int.tryParse(value);
  if (numeric != null && numeric >= 1 && numeric <= 1000) return '$numeric';
  return fallback;
}

String sanitizeFontFamily(
  String? raw, {
  String fallback = 'Plus Jakarta Sans',
}) {
  final value = (raw ?? '')
      .replaceAll(_fontFamilyAllowed, ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (value.isEmpty) return fallback;
  return value.length > 120 ? value.substring(0, 120).trim() : value;
}

String sanitizeImageSrc(String? raw) {
  final value = raw?.trim() ?? '';
  if (value.isEmpty) return '';
  final match = _imageSrcPattern.firstMatch(value);
  if (match == null) return '';
  return 'data:image/${match.group(1)!.toLowerCase()};base64,${match.group(2)!}';
}

final RegExp _patternIdPattern = RegExp(r'^[a-z0-9][a-z0-9-]{0,39}$');

String sanitizePatternId(String? raw) {
  final value = raw?.trim().toLowerCase() ?? '';
  if (_patternIdPattern.hasMatch(value)) return value;
  return 'halftone-dots';
}

String? sanitizeOptionalImageSrc(String? raw) {
  if (raw == null) return null;
  final safe = sanitizeImageSrc(raw);
  return safe.isEmpty ? null : safe;
}
