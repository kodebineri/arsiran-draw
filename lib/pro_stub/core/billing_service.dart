// Free-build fallback billing surface.
//
// The public repository has no RevenueCat implementation; Pro purchases are
// unavailable and the Pro UI is omitted unless the private Pro overlay is
// mounted.
import 'package:flutter/foundation.dart';

bool isRevenueCatPlatformSupported() => false;

enum BillingActionStatus {
  success,
  cancelled,
  pending,
  noPurchaseFound,
  unavailable,
  error,
}

class BrushBundleOffer {
  const BrushBundleOffer({
    required this.productIdentifier,
    required this.title,
    required this.priceString,
    this.packageIdentifier,
  });

  final String productIdentifier;
  final String title;
  final String priceString;
  final String? packageIdentifier;
}

class BillingActionResult {
  const BillingActionResult(
    this.status, {
    this.message,
    this.brushBundleUnlocked = false,
    this.unlockedEntitlements = const <String>{},
  });

  final BillingActionStatus status;
  final String? message;
  final bool brushBundleUnlocked;
  final Set<String> unlockedEntitlements;

  bool get isSuccess => status == BillingActionStatus.success;
}

class PackOffer {
  const PackOffer({
    required this.productIdentifier,
    required this.title,
    required this.priceString,
  });

  final String productIdentifier;
  final String title;
  final String priceString;
}

abstract class BillingService extends ChangeNotifier {
  bool get isPlatformSupported;
  bool get isAvailable;
  bool get isInitialized;
  bool get isBusy;
  bool get brushBundleUnlocked;
  BrushBundleOffer? get offer;

  Future<void> initialize();
  Future<void> refreshCustomerInfo();
  Future<void> loadOffer();
  Future<BillingActionResult> purchaseBrushBundle();
  Future<BillingActionResult> restorePurchases();
  Future<BillingActionResult> presentBrushBundlePaywall();
  Future<BillingActionResult> presentCustomerCenter();

  Set<String> get activeEntitlements =>
      brushBundleUnlocked ? {'entitlement_pro_lifetime'} : const {};
  bool hasEntitlement(String entitlementId) =>
      activeEntitlements.contains(entitlementId);
  Map<String, PackOffer> get packOffers => const {};
  Future<void> loadPackOffers(Iterable<String> productIds) async {}
  Future<BillingActionResult> purchaseProduct(
    String productId, {
    String? expectedEntitlementId,
  }) async =>
      BillingActionResult(
        BillingActionStatus.unavailable,
        message: 'Arsiran Draw Pro is not included in this build.',
        brushBundleUnlocked: brushBundleUnlocked,
      );
}

class DisabledBillingService extends BillingService {
  static const String _unavailableMessage =
      'Arsiran Draw Pro is not included in this build.';

  @override
  bool get isPlatformSupported => false;
  @override
  bool get isAvailable => false;
  @override
  bool get isInitialized => false;
  @override
  bool get isBusy => false;
  @override
  bool get brushBundleUnlocked => false;
  @override
  BrushBundleOffer? get offer => null;

  @override
  Future<void> initialize() async {}
  @override
  Future<void> refreshCustomerInfo() async {}
  @override
  Future<void> loadOffer() async {}

  Future<BillingActionResult> _unavailable() async => const BillingActionResult(
    BillingActionStatus.unavailable,
    message: _unavailableMessage,
  );

  @override
  Future<BillingActionResult> purchaseBrushBundle() => _unavailable();
  @override
  Future<BillingActionResult> restorePurchases() => _unavailable();
  @override
  Future<BillingActionResult> presentBrushBundlePaywall() => _unavailable();
  @override
  Future<BillingActionResult> presentCustomerCenter() => _unavailable();
}

BillingService createDefaultBillingService() => DisabledBillingService();
