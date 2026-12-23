import 'package:flutter_test/flutter_test.dart';

import 'package:arsiran_draw/pro_bridge/pro_api.dart';

void main() {
  test('pro bridge exposes catalogs only when the Pro overlay is active', () {
    if (arsiranProPackage) {
      expect(proBrushPresets, isNotEmpty);
      expect(vectorPatternPresets, isNotEmpty);
      expect(proProjectTemplates, isNotEmpty);
      expect(proVectorPacks, isNotEmpty);
      expect(proPalettes, isNotEmpty);
    } else {
      expect(proBrushPresets, isEmpty);
      expect(vectorPatternPresets, isEmpty);
      expect(proProjectTemplates, isEmpty);
      expect(proVectorPacks, isEmpty);
      expect(proPalettes, isEmpty);
      expect(createDefaultBillingService(), isA<DisabledBillingService>());
      expect(createDefaultBillingService().brushBundleUnlocked, isFalse);
    }
  });

  test('free fallback export options stay API compatible and normalize', () {
    const options = ExportOptions(
      batchAllPages: true,
      pdfBleedMm: 99,
      outputWidth: 0,
    );
    final normalized = options.normalized();
    expect(normalized.batchAllPages, isTrue);
    expect(normalized.safeBleedMm, 20);
    expect(normalized.outputWidth, isNull);
    expect(normalized.usesProFeatures, isTrue);
    expect(normalized.copyWith(clearOutputSize: true).outputWidth, isNull);
    expect(normalized.copyWith(pdfBleedMm: 5).pdfBleedMm, 5);
  });

  test('export presets round-trip through JSON', () {
    const preset = ExportPreset(
      id: 'preset-1',
      name: 'Social PNG',
      format: ExportFormat.png,
      dpi: 300,
      options: ExportOptions(outputWidth: 1080, outputHeight: 1080),
    );
    final roundTrip = ExportPreset.fromJson(preset.toJson());
    expect(roundTrip.id, preset.id);
    expect(roundTrip.format, ExportFormat.png);
    expect(roundTrip.dpi, 300);
    expect(roundTrip.options.outputWidth, 1080);
    expect(roundTrip.options.outputHeight, 1080);
  });
}
