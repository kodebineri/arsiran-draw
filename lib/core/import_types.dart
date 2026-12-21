/// User choice when an imported file references a font that is not available.
enum MissingFontAction { rasterize, replace, cancel }

class MissingFontResolution {
  const MissingFontResolution({
    required this.action,
    this.replacementFont,
  });

  final MissingFontAction action;
  final String? replacementFont;
}

typedef MissingFontResolver = Future<MissingFontResolution?> Function(
  List<String> missingFonts,
);
