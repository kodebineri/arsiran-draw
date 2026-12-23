/// Free-build fallback for the Pro brush catalog.
///
/// The public repository builds without the private Pro overlay; Pro brush
/// presets are therefore omitted. The model types stay API-compatible so the
/// shared brush engine and inspector compile unchanged.
enum ProBrushCategory { ink, markers, lettering, dryMedia, wash, texture }

extension ProBrushCategoryLabel on ProBrushCategory {
  String get label => switch (this) {
    ProBrushCategory.ink => 'Ink',
    ProBrushCategory.markers => 'Markers',
    ProBrushCategory.lettering => 'Lettering',
    ProBrushCategory.dryMedia => 'Dry Media',
    ProBrushCategory.wash => 'Wash & Paint',
    ProBrushCategory.texture => 'Texture',
  };
}

class ProBrushPass {
  const ProBrushPass({
    required this.widthScale,
    required this.opacity,
    this.jitter = 0,
    this.minWidth,
  });

  final double widthScale;
  final double opacity;
  final double jitter;
  final double? minWidth;
}

class ProBrushPreset {
  const ProBrushPreset({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    this.widthScale = 1,
    this.opacityScale = 1,
    this.coreOpacity = 1,
    this.minWidth = 0.25,
    this.taperIn = 0.04,
    this.taperOut = 0.12,
    this.pressureWidth = 0.45,
    this.speedWidth = 0.18,
    this.pressureOpacity = 0.12,
    this.nibAngleDeg = 0,
    this.nibStrength = 0,
    this.waveAmount = 0,
    this.waveCycles = 3,
    this.wavePhase = 0,
    this.jitter = 0,
    this.fiberCount = 0,
    this.fiberWidth = 0.18,
    this.fiberOpacity = 0.5,
    this.grain = 0.35,
    this.speckleAmount = 0,
    this.speckleSize = 0.06,
    this.speckleOpacity = 0.8,
    this.scatterSize = 0.25,
    this.scatterSpacing = 0.55,
    this.scatterSpread = 0.65,
    this.roundedEnds = false,
    this.passes = const [],
    this.seed = 7,
  });

  final String id;
  final String name;
  final ProBrushCategory category;
  final String description;
  final double widthScale;
  final double opacityScale;
  final double coreOpacity;
  final double minWidth;
  final double taperIn;
  final double taperOut;
  final double pressureWidth;
  final double speedWidth;
  final double pressureOpacity;
  final double nibAngleDeg;
  final double nibStrength;
  final double waveAmount;
  final double waveCycles;
  final double wavePhase;
  final double jitter;
  final int fiberCount;
  final double fiberWidth;
  final double fiberOpacity;
  final double grain;
  final double speckleAmount;
  final double speckleSize;
  final double speckleOpacity;
  final double scatterSize;
  final double scatterSpacing;
  final double scatterSpread;
  final bool roundedEnds;
  final List<ProBrushPass> passes;
  final int seed;
}

const List<ProBrushPreset> proBrushPresets = [];
const List<ProBrushPreset> previewProBrushPresets = proBrushPresets;

ProBrushPreset? proBrushPresetById(String? id) => null;
