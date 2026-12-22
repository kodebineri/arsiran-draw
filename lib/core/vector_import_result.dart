import '../models/vector.dart';

/// Result of parsing an external vector format (SVG/EPS) into editable
/// Arsiran objects at source coordinates.
class VectorImportResult {
  const VectorImportResult({
    required this.objects,
    required this.referencedFonts,
    required this.width,
    required this.height,
  });

  final List<VectorObject> objects;
  final List<String> referencedFonts;
  final double width;
  final double height;
}
