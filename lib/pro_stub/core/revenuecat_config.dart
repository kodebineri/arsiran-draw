import 'package:flutter/foundation.dart';

/// Free-build identifier fallback. Store purchase keys are only supplied by
/// the private Pro overlay; the values below keep the entitlement identifiers
/// aligned for schema/config checks.
class RevenueCatConfig {
  const RevenueCatConfig._();

  static const String testStoreApiKey = 'test_free_build';
  static const String androidApiKey = '';
  static const String iosApiKey = '';
  static const String entitlementId = 'entitlement_pro_lifetime';
  static const String lifetimePackageId = 'offering_pro_lifetime';
  static const String lifetimeProductId = 'product_pro_lifetime';
  static const String packEntitlementPrefix = 'entitlement_pack_';
  static const String allPacksEntitlementId = 'all_packs';
  static const String packsOfferingId = 'packs';

  static String packEntitlementFor(String packKey) =>
      '$packEntitlementPrefix$packKey';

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
