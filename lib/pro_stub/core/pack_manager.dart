// Free-build fallback pack manager: no remote add-on packs are available.
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'billing_service.dart';
import 'pack_catalog.dart';

class LoadedPack {
  const LoadedPack({
    required this.pack,
    required this.version,
    required this.templates,
  });

  final RemotePack pack;
  final int version;
  final List<dynamic> templates;
}

class PackManager extends ChangeNotifier {
  PackManager({
    required this.billing,
    PackCatalogService? catalogService,
    http.Client? httpClient,
    Future<dynamic> Function()? directoryProvider,
    String appVersion = kArsiranPackAppVersion,
  });

  final BillingService billing;

  bool get isAvailable => false;
  bool get initialized => false;
  bool get isLoadingCatalog => false;
  bool get isLoadingOffers => false;
  String? get catalogError => null;
  List<RemotePack> get catalog => const [];
  Map<String, PackOffer> get offers => const {};

  bool isDownloading(String packKey) => false;
  String? downloadError(String packKey) => null;
  bool owns(RemotePack pack) => false;
  String productIdFor(RemotePack pack, {required bool isPro}) => pack.productId;
  PackOffer? offerForProduct(String productId) => null;
  PackOffer? offerFor(RemotePack pack, {required bool isPro}) => null;
  PackOffer? regularOfferFor(RemotePack pack) => null;
  PackOffer? memberOfferFor(RemotePack pack) => null;
  LoadedPack? loadedPack(RemotePack pack) => null;
  bool isLoadedFor(RemotePack pack) => false;

  Future<void> init() async {}
  Future<void> loadCatalog() async {}
  Future<void> refreshOffers() async {}
  Future<void> syncOwnedPacks() async {}

  Future<BillingActionResult> purchasePack(
    RemotePack pack, {
    required bool isPro,
  }) async =>
      BillingActionResult(
        BillingActionStatus.unavailable,
        message: 'Add-on packs are not included in this build.',
        brushBundleUnlocked: billing.brushBundleUnlocked,
      );
}
