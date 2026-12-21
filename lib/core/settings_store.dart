import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/vector.dart';
import 'sanitize.dart';

enum AppThemePreference { system, dark, light, liquidDark, liquidLight }

const List<int> supportedSettingDpis = [72, 96, 150, 300, 600, 1200];
const String defaultAccentHex = '#4F7DF3';

/// Normalizes a saved accent color to `#RRGGBB`. Invalid values and the
/// built-in default accent return null (meaning "use the theme default").
String? normalizeAccentHex(String? raw) {
  final safe = sanitizeColor(raw, fallback: '');
  if (safe.isEmpty) return null;
  final rgb = safe.length == 9 ? safe.substring(0, 7) : safe;
  if (rgb.length != 7) return null;
  final upper = rgb.toUpperCase();
  return upper == defaultAccentHex ? null : upper;
}

class AppSettings {
  const AppSettings({
    this.defaultUnit,
    this.defaultDpi,
    this.theme = AppThemePreference.dark,
    this.accentColor,
  });

  /// `null` means "ask every time" (use the form's own default).
  final LengthUnit? defaultUnit;

  /// `null` means "ask every time" (use the form's own default).
  final int? defaultDpi;

  final AppThemePreference theme;

  /// Custom accent color as `#RRGGBB`; `null` uses the theme default.
  final String? accentColor;

  AppSettings copyWith({
    LengthUnit? defaultUnit,
    bool clearDefaultUnit = false,
    int? defaultDpi,
    bool clearDefaultDpi = false,
    AppThemePreference? theme,
    String? accentColor,
    bool clearAccentColor = false,
  }) =>
      AppSettings(
        defaultUnit:
            clearDefaultUnit ? null : (defaultUnit ?? this.defaultUnit),
        defaultDpi: clearDefaultDpi ? null : (defaultDpi ?? this.defaultDpi),
        theme: theme ?? this.theme,
        accentColor: clearAccentColor
            ? null
            : (accentColor ?? this.accentColor),
      );

  Map<String, dynamic> toJson() => {
        if (defaultUnit != null)
          'defaultUnit': defaultUnit == LengthUnit.inch
              ? 'in'
              : defaultUnit!.name,
        if (defaultDpi != null) 'defaultDpi': defaultDpi,
        'theme': theme.name,
        if (accentColor != null) 'accentColor': accentColor,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final unitValue = (json['defaultUnit'] as String?)?.trim();
    LengthUnit? unit;
    switch (unitValue) {
      case 'px':
        unit = LengthUnit.px;
      case 'dp':
        unit = LengthUnit.dp;
      case 'cm':
        unit = LengthUnit.cm;
      case 'mm':
        unit = LengthUnit.mm;
      case 'in':
      case 'inch':
        unit = LengthUnit.inch;
    }
    final rawDpi = json['defaultDpi'];
    final dpiValue = rawDpi is num && rawDpi.isFinite ? rawDpi.round() : null;
    final dpi = supportedSettingDpis.contains(dpiValue) ? dpiValue : null;
    final themeValue = (json['theme'] as String?)?.trim();
    final theme = AppThemePreference.values.firstWhere(
      (mode) => mode.name == themeValue,
      orElse: () => AppThemePreference.dark,
    );
    final rawAccent = json['accentColor'];
    return AppSettings(
      defaultUnit: unit,
      defaultDpi: dpi,
      theme: theme,
      accentColor: normalizeAccentHex(
        rawAccent is String ? rawAccent : null,
      ),
    );
  }
}

class SettingsStore {
  AppSettings? _memoryFallback;

  Future<File?> _storageFile() async {
    // path_provider is not available in the Flutter widget-test harness; use
    // the in-memory fallback there just like injected fake project stores.
    if (Platform.environment['FLUTTER_TEST'] == 'true') return null;
    try {
      final dir = await getApplicationDocumentsDirectory();
      return File(p.join(dir.path, 'kromia_settings.json'));
    } catch (_) {
      return null;
    }
  }

  Future<AppSettings> loadSettings() async {
    try {
      final file = await _storageFile();
      if (file == null) return _memoryFallback ?? const AppSettings();
      if (!await file.exists()) return _memoryFallback ?? const AppSettings();
      final raw = await file.readAsString();
      final parsed = jsonDecode(raw);
      if (parsed is! Map) return _memoryFallback ?? const AppSettings();
      final settings =
          AppSettings.fromJson(Map<String, dynamic>.from(parsed));
      _memoryFallback = settings;
      return settings;
    } catch (_) {
      return _memoryFallback ?? const AppSettings();
    }
  }

  Future<void> persistSettings(AppSettings settings) async {
    _memoryFallback = settings;
    try {
      final file = await _storageFile();
      if (file == null) return;
      await file.parent.create(recursive: true);
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(jsonEncode(settings.toJson()), flush: true);
      if (await file.exists()) await file.delete();
      await temp.rename(file.path);
    } catch (_) {
      // Keep the in-memory copy when storage is unavailable.
    }
  }
}
