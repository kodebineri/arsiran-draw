import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:purchases_ui_flutter/purchases_ui_flutter.dart';

import 'revenuecat_config.dart';

/// Whether purchases are supported on this platform/build. The Flutter test
/// harness and desktop builds do not initialize the native billing SDK.
bool isRevenueCatPlatformSupported() {
  if (kIsWeb) return false;
  if (Platform.environment['FLUTTER_TEST'] == 'true') return false;
  return defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
}

/// Creates the default billing service for the current platform.
BillingService createDefaultBillingService() {
  if (!isRevenueCatPlatformSupported()) return DisabledBillingService();
  return RevenueCatBillingService();
}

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

/// Injectable billing abstraction so controller/widget tests can run without
/// the RevenueCat native SDK or network access.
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
}

/// Safe fallback used on unsupported platforms and in widget tests when no
/// fake billing service is injected.
class DisabledBillingService extends BillingService {
  static const String _unavailableMessage =
      'In-app purchases are available in the Android and iOS apps.';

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

  Future<BillingActionResult> _unavailable() async =>
      const BillingActionResult(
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

/// RevenueCat implementation using the current `purchases_flutter` API:
/// `Purchases.configure`, `getOfferings`, `Purchases.purchase(PurchaseParams)`,
/// `getCustomerInfo`, `restorePurchases`, and `RevenueCatUI` for the Customer
/// Center. The upgrade screen itself is the branded in-app Pro sheet.
/// Customer Center.
class RevenueCatBillingService extends BillingService {
  static const String _unconfiguredMessage =
      'Purchases are not configured in this build. Use a debug build for '
      'Test Store purchases, or build with the store SDK key.';

  bool _initialized = false;
  bool _initializing = false;
  bool _available = false;
  bool _busy = false;
  bool _unlocked = false;
  bool _disposed = false;
  BrushBundleOffer? _offer;
  Package? _lifetimePackage;
  StoreProduct? _lifetimeProduct;
  CustomerInfoUpdateListener? _attachedListener;

  @override
  bool get isPlatformSupported => isRevenueCatPlatformSupported();

  @override
  bool get isAvailable => _initialized && _available;

  @override
  bool get isInitialized => _initialized;

  @override
  bool get isBusy => _busy;

  @override
  bool get brushBundleUnlocked => _unlocked;

  @override
  BrushBundleOffer? get offer => _offer;

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  void _setBusy(bool value) {
    if (_busy == value) return;
    _busy = value;
    _notify();
  }

  @override
  Future<void> initialize() async {
    if (_initialized || _initializing) return;
    _initializing = true;
    try {
      final apiKey = RevenueCatConfig.currentApiKey();
      if (apiKey == null) {
        debugPrint(
          'RevenueCat is disabled: no SDK key is configured for this '
          'platform/build.',
        );
        return;
      }
      if (kDebugMode) {
        await Purchases.setLogLevel(LogLevel.debug);
      }
      await Purchases.configure(PurchasesConfiguration(apiKey));
      final listener = _handleCustomerInfo;
      _attachedListener = listener;
      Purchases.addCustomerInfoUpdateListener(listener);
      _initialized = true;
      _available = true;
      _notify();
      unawaited(refreshCustomerInfo());
      unawaited(loadOffer());
    } catch (error) {
      _available = false;
      debugPrint('RevenueCat initialization failed: $error');
      _notify();
    } finally {
      _initializing = false;
    }
  }

  void _handleCustomerInfo(CustomerInfo info) {
    _applyCustomerInfo(info);
  }

  bool _isBrushBundleActive(CustomerInfo info) {
    final entitlements = info.entitlements;
    return entitlements.active.containsKey(RevenueCatConfig.entitlementId) ||
        entitlements.all[RevenueCatConfig.entitlementId]?.isActive == true;
  }

  void _applyCustomerInfo(CustomerInfo info) {
    final active = _isBrushBundleActive(info);
    if (active == _unlocked) return;
    _unlocked = active;
    _notify();
  }

  @override
  Future<void> refreshCustomerInfo() async {
    await _refreshCustomerInfoInternal();
  }

  Future<bool> _refreshCustomerInfoInternal() async {
    if (!isAvailable) return _unlocked;
    try {
      final info = await Purchases.getCustomerInfo();
      _applyCustomerInfo(info);
    } catch (error) {
      // Keep the last known entitlement when the network is unavailable.
      // RevenueCat caches CustomerInfo locally and the editor remains usable.
      debugPrint('RevenueCat customer info refresh failed: $error');
    }
    return _unlocked;
  }

  @override
  Future<void> loadOffer() async {
    if (!isAvailable) return;
    try {
      await _loadOfferInternal();
    } catch (error) {
      debugPrint('RevenueCat offerings load failed: $error');
    }
  }

  Future<void> _loadOfferInternal() async {
    final offerings = await Purchases.getOfferings();
    Offering? current = offerings.current;
    if (current == null && offerings.all.isNotEmpty) {
      current = offerings.all.values.first;
    }
    Package? lifetime = current?.lifetime;
    if (lifetime == null && current != null) {
      for (final pkg in current.availablePackages) {
        if (pkg.packageType == PackageType.lifetime ||
            pkg.identifier == RevenueCatConfig.lifetimePackageId ||
            pkg.storeProduct.identifier ==
                RevenueCatConfig.lifetimeProductId) {
          lifetime = pkg;
          break;
        }
      }
    }
    StoreProduct? product = lifetime?.storeProduct;
    if (lifetime == null) {
      final products = await Purchases.getProducts(
        [RevenueCatConfig.lifetimeProductId],
        productCategory: ProductCategory.nonSubscription,
      );
      if (products.isNotEmpty) product = products.first;
    }
    _lifetimePackage = lifetime;
    _lifetimeProduct = lifetime == null ? product : null;
    if (product == null) {
      _offer = null;
    } else {
      final title =
          product.title.trim().isEmpty ? 'Lifetime' : product.title.trim();
      _offer = BrushBundleOffer(
        productIdentifier: product.identifier,
        title: title,
        priceString: product.priceString,
        packageIdentifier: lifetime?.identifier,
      );
    }
    _notify();
  }

  BillingActionResult _errorFrom(Object error) {
    if (error is PlatformException) {
      final code = PurchasesErrorHelper.getErrorCode(error);
      if (code == PurchasesErrorCode.purchaseCancelledError) {
        return BillingActionResult(
          BillingActionStatus.cancelled,
          message: 'Purchase cancelled.',
          brushBundleUnlocked: _unlocked,
        );
      }
      if (code == PurchasesErrorCode.paymentPendingError) {
        return BillingActionResult(
          BillingActionStatus.pending,
          message:
              'Your purchase is pending approval. Arsiran Pro unlocks '
              'automatically once payment completes.',
          brushBundleUnlocked: _unlocked,
        );
      }
      debugPrint(
        'RevenueCat error ${error.code} (${error.message}): '
        '${error.details}',
      );
      return BillingActionResult(
        BillingActionStatus.error,
        message: _friendlyMessage(code),
        brushBundleUnlocked: _unlocked,
      );
    }
    debugPrint('RevenueCat unexpected error: $error');
    return BillingActionResult(
      BillingActionStatus.error,
      message: 'Could not complete the purchase. Please try again.',
      brushBundleUnlocked: _unlocked,
    );
  }

  String _friendlyMessage(PurchasesErrorCode code) {
    switch (code) {
      case PurchasesErrorCode.networkError:
      case PurchasesErrorCode.offlineConnectionError:
        return 'No internet connection. Check your connection and try again.';
      case PurchasesErrorCode.storeProblemError:
        return 'The store could not complete your request. Please try again.';
      case PurchasesErrorCode.purchaseNotAllowedError:
      case PurchasesErrorCode.insufficientPermissionsError:
        return 'Purchases are not allowed on this device.';
      case PurchasesErrorCode.purchaseInvalidError:
      case PurchasesErrorCode.productNotAvailableForPurchaseError:
        return 'This offer is not available in your store region right now.';
      case PurchasesErrorCode.invalidReceiptError:
      case PurchasesErrorCode.missingReceiptFileError:
      case PurchasesErrorCode.receiptAlreadyInUseError:
      case PurchasesErrorCode.receiptInUseByOtherSubscriberError:
        return 'The store could not verify this purchase. Try Restore Purchases.';
      case PurchasesErrorCode.paymentPendingError:
        return 'Your purchase is pending approval. Arsiran Pro unlocks '
            'automatically once payment completes.';
      case PurchasesErrorCode.configurationError:
        return 'Purchases are not configured correctly in this build.';
      case PurchasesErrorCode.operationAlreadyInProgressError:
        return 'A purchase is already in progress. Please wait.';
      case PurchasesErrorCode.purchaseCancelledError:
        return 'Purchase cancelled.';
      default:
        return 'Could not complete the purchase. Please try again.';
    }
  }

  @override
  Future<BillingActionResult> purchaseBrushBundle() async {
    if (!isAvailable) {
      return BillingActionResult(
        BillingActionStatus.unavailable,
        message: _unconfiguredMessage,
        brushBundleUnlocked: _unlocked,
      );
    }
    if (_unlocked) {
      return BillingActionResult(
        BillingActionStatus.success,
        message: 'Arsiran Pro is already unlocked.',
        brushBundleUnlocked: true,
      );
    }
    if (_busy) {
      return BillingActionResult(
        BillingActionStatus.error,
        message: 'A purchase is already in progress. Please wait.',
        brushBundleUnlocked: _unlocked,
      );
    }
    _setBusy(true);
    try {
      if (_lifetimePackage == null && _lifetimeProduct == null) {
        await _loadOfferInternal();
      }
      final package = _lifetimePackage;
      final product = _lifetimeProduct;
      if (package == null && product == null) {
        return BillingActionResult(
          BillingActionStatus.error,
          message:
              'The Lifetime Arsiran Pro offer is not available in this '
              'store yet. Please try again later.',
          brushBundleUnlocked: _unlocked,
        );
      }
      final PurchaseResult result = package != null
          ? await Purchases.purchase(PurchaseParams.package(package))
          : await Purchases.purchase(PurchaseParams.storeProduct(product!));
      _applyCustomerInfo(result.customerInfo);
      if (!_unlocked) {
        await _refreshCustomerInfoInternal();
      }
      if (_unlocked) {
        return BillingActionResult(
          BillingActionStatus.success,
          message: 'Arsiran Pro unlocked.',
          brushBundleUnlocked: true,
        );
      }
      return BillingActionResult(
        BillingActionStatus.pending,
        message:
            'Purchase completed. Arsiran Pro will unlock when the store '
            'confirms your payment.',
        brushBundleUnlocked: false,
      );
    } catch (error) {
      return _errorFrom(error);
    } finally {
      _setBusy(false);
    }
  }

  @override
  Future<BillingActionResult> restorePurchases() async {
    if (!isAvailable) {
      return BillingActionResult(
        BillingActionStatus.unavailable,
        message: _unconfiguredMessage,
        brushBundleUnlocked: _unlocked,
      );
    }
    if (_busy) {
      return BillingActionResult(
        BillingActionStatus.error,
        message: 'A purchase is already in progress. Please wait.',
        brushBundleUnlocked: _unlocked,
      );
    }
    _setBusy(true);
    try {
      final info = await Purchases.restorePurchases();
      _applyCustomerInfo(info);
      if (!_unlocked) {
        await _refreshCustomerInfoInternal();
      }
      if (_unlocked) {
        return BillingActionResult(
          BillingActionStatus.success,
          message: 'Arsiran Pro restored.',
          brushBundleUnlocked: true,
        );
      }
      return BillingActionResult(
        BillingActionStatus.noPurchaseFound,
        message:
            'No previous Arsiran Pro purchase was found for this store '
            'account.',
        brushBundleUnlocked: false,
      );
    } catch (error) {
      return _errorFrom(error);
    } finally {
      _setBusy(false);
    }
  }

  @override
  Future<BillingActionResult> presentBrushBundlePaywall() =>
      purchaseBrushBundle();

  @override
  Future<BillingActionResult> presentCustomerCenter() async {
    if (!isAvailable) {
      return BillingActionResult(
        BillingActionStatus.unavailable,
        message: _unconfiguredMessage,
        brushBundleUnlocked: _unlocked,
      );
    }
    if (_busy) {
      return BillingActionResult(
        BillingActionStatus.error,
        message: 'Please wait for the current purchase action to finish.',
        brushBundleUnlocked: _unlocked,
      );
    }
    _setBusy(true);
    try {
      await RevenueCatUI.presentCustomerCenter(
        onRestoreCompleted: _applyCustomerInfo,
        onRestoreFailed: (error) {
          debugPrint(
            'RevenueCat Customer Center restore failed: '
            '${error.code}: ${error.message}',
          );
        },
      );
      await _refreshCustomerInfoInternal();
      return BillingActionResult(
        BillingActionStatus.success,
        brushBundleUnlocked: _unlocked,
      );
    } catch (error) {
      if (error is PlatformException) {
        debugPrint(
          'RevenueCat Customer Center error ${error.code}: ${error.message}',
        );
      } else {
        debugPrint('RevenueCat Customer Center error: $error');
      }
      return BillingActionResult(
        BillingActionStatus.error,
        message:
            'Purchase support is not available right now. Please try again '
            'later.',
        brushBundleUnlocked: _unlocked,
      );
    } finally {
      _setBusy(false);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    final listener = _attachedListener;
    if (listener != null) {
      Purchases.removeCustomerInfoUpdateListener(listener);
      _attachedListener = null;
    }
    super.dispose();
  }
}
