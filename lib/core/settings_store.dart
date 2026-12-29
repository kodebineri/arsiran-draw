import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/vector.dart';
import '../pro_bridge/pro_api.dart';
import 'sanitize.dart';
import 'toolbar_items.dart';

enum AppThemePreference { system, dark, light, liquidDark, liquidLight }

const List<int> supportedSettingDpis = [72, 96, 150, 300, 600, 1200, 2400];
const String defaultAccentHex = '#4F7DF3';
const double defaultGridSize = 20;

double normalizeGridSize(double? raw) {
  if (raw == null || !raw.isFinite) return defaultGridSize;
  return raw.clamp(1.0, 500.0).toDouble();
}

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
    this.theme = AppThemePreference.liquidDark,
    this.accentColor,
    this.visualEffects = true,
    this.toolbarItems,
    this.gridSize = defaultGridSize,
    this.onboardingSeen = false,
    this.firstExportSeen = false,
    this.exportCount = 0,
    this.reviewPromptMilestone = 0,
    this.reviewRated = false,
    this.pushNotificationsEnabled = false,
    this.palmRejection = false,
    this.accessCodeUnlocked = false,
    this.exportPresets = const [],
    this.customCanvasPresets = const [],
  });

  /// `null` means "use the form's own default" (px).
  final LengthUnit? defaultUnit;

  /// `null` means "use the tier default" (150 DPI on Free, 300 DPI on Pro).
  /// Free users can select physical-unit values up to 300 DPI.
  final int? defaultDpi;

  final AppThemePreference theme;

  /// Custom accent color as `#RRGGBB`; `null` uses the theme default.
  final String? accentColor;

  /// Enables optional GPU-heavy chrome effects (frosted blur, aurora glow,
  /// soft shadows). Artwork rendering and exports are unaffected.
  final bool visualEffects;

  /// Visible toolbar item ids. `null` means all default toolbar items are
  /// shown; an explicit empty list hides every toolbar button.
  final List<String>? toolbarItems;

  /// Spacing in pixels for the canvas grid and grid snapping.
  final double gridSize;

  /// Whether the first-launch onboarding walkthrough has been completed.
  final bool onboardingSeen;

  /// Whether the one-time first-export celebration has been shown.
  final bool firstExportSeen;

  /// Cumulative successful export actions on this device.
  final int exportCount;

  /// Highest export-count milestone (1st, 10th, 100th, 200th) that has already
  /// triggered the store rating prompt.
  final int reviewPromptMilestone;

  /// Whether the user chose to rate the app; stops later rating prompts.
  final bool reviewRated;

  /// Whether optional Arsiran Draw push announcements are enabled.
  final bool pushNotificationsEnabled;

  /// Beta palm rejection / stylus-priority input handling. When enabled,
  /// styluses draw/edit while touch pointers only pan/zoom when no stylus is
  /// down and are ignored while a stylus is active.
  final bool palmRejection;

  /// Whether Pro access was unlocked locally by a verified access code.
  final bool accessCodeUnlocked;

  /// Saved Pro export presets (format, DPI, batch/print/SVG options).
  final List<ExportPreset> exportPresets;

  /// Saved Pro custom canvas dimensions.
  final List<CustomCanvasPreset> customCanvasPresets;

  List<String> get visibleToolbarItems => toolbarItems == null
      ? allToolbarItemIds
      : normalizeToolbarItemIds(toolbarItems!);

  bool isToolbarItemVisible(String id) => visibleToolbarItems.contains(id);

  AppSettings copyWith({
    LengthUnit? defaultUnit,
    bool clearDefaultUnit = false,
    int? defaultDpi,
    bool clearDefaultDpi = false,
    AppThemePreference? theme,
    String? accentColor,
    bool clearAccentColor = false,
    bool? visualEffects,
    List<String>? toolbarItems,
    bool resetToolbarItems = false,
    double? gridSize,
    bool? onboardingSeen,
    bool? firstExportSeen,
    int? exportCount,
    int? reviewPromptMilestone,
    bool? reviewRated,
    bool? pushNotificationsEnabled,
    bool? palmRejection,
    bool? accessCodeUnlocked,
    List<ExportPreset>? exportPresets,
    List<CustomCanvasPreset>? customCanvasPresets,
  }) =>
      AppSettings(
        defaultUnit:
            clearDefaultUnit ? null : (defaultUnit ?? this.defaultUnit),
        defaultDpi: clearDefaultDpi ? null : (defaultDpi ?? this.defaultDpi),
        theme: theme ?? this.theme,
        accentColor: clearAccentColor
            ? null
            : (accentColor ?? this.accentColor),
        visualEffects: visualEffects ?? this.visualEffects,
        toolbarItems: resetToolbarItems
            ? null
            : (toolbarItems == null
                ? this.toolbarItems
                : normalizeToolbarItemIds(toolbarItems)),
        gridSize: gridSize == null ? this.gridSize : normalizeGridSize(gridSize),
        onboardingSeen: onboardingSeen ?? this.onboardingSeen,
        firstExportSeen: firstExportSeen ?? this.firstExportSeen,
        exportCount: exportCount == null ? this.exportCount : exportCount < 0 ? 0 : exportCount,
        reviewPromptMilestone: reviewPromptMilestone == null
            ? this.reviewPromptMilestone
            : reviewPromptMilestone < 0
                ? 0
                : reviewPromptMilestone,
        reviewRated: reviewRated ?? this.reviewRated,
        pushNotificationsEnabled:
            pushNotificationsEnabled ?? this.pushNotificationsEnabled,
        palmRejection: palmRejection ?? this.palmRejection,
        accessCodeUnlocked: accessCodeUnlocked ?? this.accessCodeUnlocked,
        exportPresets: exportPresets == null
            ? this.exportPresets
            : normalizeExportPresets(exportPresets),
        customCanvasPresets: customCanvasPresets == null
            ? this.customCanvasPresets
            : normalizeCustomCanvasPresets(customCanvasPresets),
      );

  Map<String, dynamic> toJson() => {
        if (defaultUnit != null)
          'defaultUnit': defaultUnit == LengthUnit.inch
              ? 'in'
              : defaultUnit!.name,
        if (defaultDpi != null) 'defaultDpi': defaultDpi,
        'theme': theme.name,
        if (accentColor != null) 'accentColor': accentColor,
        'visualEffects': visualEffects,
        if (toolbarItems != null) 'toolbarItems': visibleToolbarItems,
        'gridSize': gridSize,
        if (onboardingSeen) 'onboardingSeen': true,
        if (firstExportSeen) 'firstExportSeen': true,
        if (exportCount > 0) 'exportCount': exportCount,
        if (reviewPromptMilestone > 0)
          'reviewPromptMilestone': reviewPromptMilestone,
        if (reviewRated) 'reviewRated': true,
        if (pushNotificationsEnabled) 'pushNotificationsEnabled': true,
        'palmRejection': palmRejection,
        if (accessCodeUnlocked) 'accessCodeUnlocked': true,
        if (exportPresets.isNotEmpty)
          'exportPresets': exportPresets.map((preset) => preset.toJson()).toList(),
        if (customCanvasPresets.isNotEmpty)
          'customCanvasPresets':
              customCanvasPresets.map((preset) => preset.toJson()).toList(),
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
      orElse: () => AppThemePreference.liquidDark,
    );
    final rawAccent = json['accentColor'];
    final rawVisualEffects = json['visualEffects'];
    final legacyHardwareAcceleration = json['hardwareAcceleration'];
    final rawToolbarItems = json['toolbarItems'];
    final List<String>? toolbarItems = rawToolbarItems is List
        ? normalizeToolbarItemIds(rawToolbarItems.whereType<String>())
        : null;
    final rawExportPresets = json['exportPresets'];
    final exportPresets = rawExportPresets is List
        ? normalizeExportPresets(
            rawExportPresets
                .whereType<Map>()
                .map(
                  (entry) =>
                      ExportPreset.fromJson(Map<String, dynamic>.from(entry)),
                ),
          )
        : const <ExportPreset>[];
    final rawSizePresets = json['customCanvasPresets'];
    final customCanvasPresets = rawSizePresets is List
        ? normalizeCustomCanvasPresets(
            rawSizePresets
                .whereType<Map>()
                .map(
                  (entry) => CustomCanvasPreset.fromJson(
                    Map<String, dynamic>.from(entry),
                  ),
                ),
          )
        : const <CustomCanvasPreset>[];
    return AppSettings(
      defaultUnit: unit,
      defaultDpi: dpi,
      theme: theme,
      accentColor: normalizeAccentHex(
        rawAccent is String ? rawAccent : null,
      ),
      visualEffects: rawVisualEffects is bool
          ? rawVisualEffects
          : (legacyHardwareAcceleration is bool
                ? legacyHardwareAcceleration
                : true),
      toolbarItems: toolbarItems,
      gridSize: normalizeGridSize(
        json['gridSize'] is num ? (json['gridSize'] as num).toDouble() : null,
      ),
      onboardingSeen: json['onboardingSeen'] == true,
      firstExportSeen: json['firstExportSeen'] == true,
      exportCount: json['exportCount'] is num
          ? (json['exportCount'] as num).toInt().clamp(0, 1 << 31)
          : 0,
      reviewPromptMilestone: json['reviewPromptMilestone'] is num
          ? (json['reviewPromptMilestone'] as num)
              .toInt()
              .clamp(0, 1 << 31)
          : 0,
      reviewRated: json['reviewRated'] == true,
      pushNotificationsEnabled: json['pushNotificationsEnabled'] == true,
      palmRejection: json['palmRejection'] == true,
      accessCodeUnlocked: json['accessCodeUnlocked'] == true,
      exportPresets: exportPresets,
      customCanvasPresets: customCanvasPresets,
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
      return File(p.join(dir.path, 'arsiran_settings.json'));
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
