import 'package:material_ui/material_ui.dart';

import '../../models/vector.dart';

/// Free-build fallback for the Pro pattern fill catalog.
///
/// No premium pattern presets are bundled, so fill types compile and export
/// without painting a pattern. Pattern fill controls show a short notice.
enum PatternCategory { halftone, hatching, geometric, botanical }

extension PatternCategoryLabel on PatternCategory {
  String get label => switch (this) {
    PatternCategory.halftone => 'Halftone',
    PatternCategory.hatching => 'Hatching',
    PatternCategory.geometric => 'Geometric',
    PatternCategory.botanical => 'Botanical',
  };
}

sealed class PatternMark {
  const PatternMark({required this.opacity});

  final double opacity;
}

class PatternPathMark extends PatternMark {
  const PatternPathMark(
    this.pathData, {
    required this.filled,
    this.strokeWidth = 1.6,
    super.opacity = 1,
  });

  final String pathData;
  final bool filled;
  final double strokeWidth;
}

class PatternCircleMark extends PatternMark {
  const PatternCircleMark(
    this.cx,
    this.cy,
    this.radius, {
    required this.filled,
    this.strokeWidth = 1.6,
    super.opacity = 1,
  });

  final double cx;
  final double cy;
  final double radius;
  final bool filled;
  final double strokeWidth;
}

class VectorPatternPreset {
  const VectorPatternPreset({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.marks,
  });

  final String id;
  final String name;
  final PatternCategory category;
  final String description;
  final List<PatternMark> marks;
}

const double patternTileSize = 48;

const List<VectorPatternPreset> vectorPatternPresets = [];

const VectorPatternPreset _fallbackPattern = VectorPatternPreset(
  id: 'none',
  name: 'No pattern',
  category: PatternCategory.geometric,
  description: 'Pattern fills are part of Arsiran Draw Pro.',
  marks: [],
);

VectorPatternPreset vectorPatternPresetById(String? id) {
  for (final preset in vectorPatternPresets) {
    if (preset.id == id) return preset;
  }
  return _fallbackPattern;
}

Path parsePatternPath(String data) => Path();

void paintPatternTile(
  Canvas canvas, {
  required VectorPatternPreset preset,
  required double size,
  required Color color,
}) {}

String renderPatternSvgDef(String safeId, ObjectStyle style, Rect bounds) => '';
