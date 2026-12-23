import 'package:flutter/foundation.dart';

/// RevenueCat identifiers and API-key selection for Arsiran Draw.
///
/// Debug builds use the RevenueCat Test Store key so purchases can be tested
/// without App Store Connect / Play Console setup. Release builds must provide
/// the platform SDK keys with `--dart-define`:
///
/// ```text
/// flutter build apk --release \
///   --dart-define=REVENUECAT_ANDROID_API_KEY=goog_...
///
/// flutter build ipa --release \
///   --dart-define=REVENUECAT_IOS_API_KEY=appl_...
/// ```
///
/// A Test Store key must never be compiled into a release build: the
/// RevenueCat SDK intentionally crashes when it detects one there.
class RevenueCatConfig {
  const RevenueCatConfig._();

  /// RevenueCat Test Store key used for debug builds on Android and iOS.
  static const String testStoreApiKey = 'test_TvIlTNwdUCFOQCrVxsOyFblGVIV';

  /// Production Google Play SDK key (`goog_...`) supplied at build time.
  static const String androidApiKey = String.fromEnvironment(
    'REVENUECAT_ANDROID_API_KEY',
  );

  /// Production App Store SDK key (`appl_...`) supplied at build time.
  static const String iosApiKey = String.fromEnvironment(
    'REVENUECAT_IOS_API_KEY',
  );

  /// Pro entitlement configured in RevenueCat.
  static const String entitlementId = 'arsiran-draw-pro';

  /// Package identifier used for the lifetime one-time purchase.
  static const String lifetimePackageId = 'lifetime';

  /// Store product identifier used for the lifetime one-time purchase.
  static const String lifetimeProductId = 'lifetime';

  /// Returns the RevenueCat public SDK key for [platform], or null when
  /// billing should stay disabled for that build/platform.
  ///
  /// [debugOverride] exists for tests; production callers use [kDebugMode].
  static String? apiKeyFor(TargetPlatform platform, {bool? debugOverride}) {
    if (platform != TargetPlatform.android && platform != TargetPlatform.iOS) {
      return null;
    }
    final debug = debugOverride ?? kDebugMode;
    if (debug) return testStoreApiKey;
    final raw = platform == TargetPlatform.android ? androidApiKey : iosApiKey;
    final key = raw.trim();
    return key.isEmpty ? null : key;
  }

  /// Returns the SDK key for the current platform/build, or null if not
  /// configured.
  static String? currentApiKey() => apiKeyFor(defaultTargetPlatform);
}
