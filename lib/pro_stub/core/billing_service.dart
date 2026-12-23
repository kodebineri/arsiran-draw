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
  });

  final BillingActionStatus status;
  final String? message;
  final bool brushBundleUnlocked;

  bool get isSuccess => status == BillingActionStatus.success;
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
  Future<BillingActionResult> presentFlowCheckpoint(
    String checkpointId,
  ) async => const BillingActionResult(
    BillingActionStatus.unavailable,
    message: 'RevenueCat Flows are not available in this build.',
  );
}

class DisabledBillingService extends BillingService {
  static const String _unavailableMessage =
      'Arsiran Pro is not included in this build.';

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
