import 'package:package_info_plus/package_info_plus.dart';

/// Runtime app version metadata.
///
/// Values come from the native package metadata generated from the `version:`
/// field in `pubspec.yaml`, so UI code never hardcodes a version string.
class AppInfo {
  const AppInfo({required this.version, required this.buildNumber});

  final String version;
  final String buildNumber;

  static const AppInfo empty = AppInfo(version: '', buildNumber: '');

  static AppInfo _current = empty;

  /// Last loaded app info. Updated by [load].
  static AppInfo get current => _current;

  static bool _loaded = false;

  /// Loads and caches the package version info.
  ///
  /// Falls back to [empty] when platform metadata is unavailable (for example
  /// in widget tests without a mocked package info plugin).
  static Future<AppInfo> load({bool forceRefresh = false}) async {
    if (_loaded && !forceRefresh) return _current;
    try {
      final info = await PackageInfo.fromPlatform().timeout(
        const Duration(seconds: 2),
      );
      _current = AppInfo(
        version: info.version.trim(),
        buildNumber: info.buildNumber.trim(),
      );
    } catch (_) {
      _current = empty;
    }
    _loaded = true;
    return _current;
  }

  /// Resets the cached value. Intended for tests.
  static void resetForTesting() {
    _current = empty;
    _loaded = false;
  }

  bool get isAvailable => version.isNotEmpty;

  /// Label shown in Settings → About, e.g. `Version 1.0.3`.
  String get versionLabel =>
      isAvailable ? 'Version $version' : 'Version unavailable';
}
