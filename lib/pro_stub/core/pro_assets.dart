import '../../core/sample_document.dart';
import '../../models/vector.dart';

/// Free-build fallback for the Pro vector pack and palette catalog.
typedef ProPackBuilder = List<VectorObject> Function(
  String layerId,
  ColorPalette palette,
  double ox,
  double oy,
);

class ProVectorPack {
  const ProVectorPack({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.paletteId,
    required this.build,
  });

  final String id;
  final String name;
  final String category;
  final String description;
  final String paletteId;
  final ProPackBuilder build;

  ColorPalette get palette => proPaletteById(paletteId);
}

const List<ProVectorPack> proVectorPacks = [];

const ColorPalette _fallbackPalette = ColorPalette(
  id: 'default',
  name: 'Default',
  preset: 'custom',
  baseColor: '#4F7DF3',
  colors: ['#4F7DF3', '#111827', '#FFFFFF'],
);

final List<ColorPalette> proPalettes = const [];

ColorPalette proPaletteById(String? id) {
  for (final palette in proPalettes) {
    if (palette.id == id) return palette;
  }
  return _fallbackPalette;
}

VectorDocument buildProPackDocument(ProVectorPack pack) =>
    createBlankDocument();
