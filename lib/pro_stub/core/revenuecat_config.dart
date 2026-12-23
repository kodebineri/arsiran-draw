import 'package:flutter/foundation.dart';

/// Free-build identifier fallback. Store purchase keys are only supplied by
/// the private Pro overlay; the values below keep the entitlement identifiers
/// aligned for schema/config checks.
class RevenueCatConfig {
  const RevenueCatConfig._();

  static const String testStoreApiKey = 'test_free_build';
  static const String androidApiKey = '';
  static const String iosApiKey = '';
  static const String entitlementId = 'arsiran-draw-pro';
  static const String lifetimePackageId = 'lifetime';
  static const String lifetimeProductId = 'lifetime';
  static const String flowCheckpointId = 'unlock_pro_tool';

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

  static String? currentApiKey() => apiKeyFor(defaultTargetPlatform);
}
