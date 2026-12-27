// Free-build fallback pack catalog surface.
//
// The public repository has no remote add-on pack store; packs are only
// available when the private Pro overlay is mounted.
import 'dart:io';

const int kSupportedPackSchemaVersion = 1;
const String kArsiranPackAppVersion = '1.0.0';

/// Minimal add-on pack descriptor used by the free-build controller stubs.
class RemotePack {
  const RemotePack({
    required this.key,
    required this.title,
    this.subtitle = '',
    this.category = '',
    this.coverUrl = '',
    this.productId = '',
    this.memberProductId,
    this.entitlementId = '',
    this.version = 1,
    this.schemaVersion = 1,
    this.bundleUrl = '',
    this.sizeBytes = 0,
    this.sha256 = '',
    this.minAppVersion,
    this.available = false,
    this.order = 0,
    this.templateCount,
    this.tagline = '',
    this.highlights = const <String>[],
    this.gallery = const <String>[],
  });

  final String key;
  final String title;
  final String subtitle;
  final String category;
  final String coverUrl;
  final String productId;
  final String? memberProductId;
  final String entitlementId;
  final int version;
  final int schemaVersion;
  final String bundleUrl;
  final int sizeBytes;
  final String sha256;
  final String? minAppVersion;
  final bool available;
  final int order;
  final int? templateCount;
  final String tagline;
  final List<String> highlights;
  final List<String> gallery;

  bool get hasMemberPrice => false;

  List<String> get displayImages {
    final images = <String>[];
    if (coverUrl.trim().isNotEmpty) images.add(coverUrl.trim());
    for (final image in gallery) {
      final trimmed = image.trim();
      if (trimmed.isNotEmpty && !images.contains(trimmed)) images.add(trimmed);
    }
    return images;
  }
}

class PackCatalogResult {
  const PackCatalogResult({
    this.packs = const [],
    this.fromCache = false,
    this.error,
  });

  final List<RemotePack> packs;
  final bool fromCache;
  final String? error;
}

abstract class PackCatalogService {
  bool get isAvailable;
  Future<PackCatalogResult> loadCatalog();
}

class UnavailablePackCatalogService implements PackCatalogService {
  const UnavailablePackCatalogService();

  @override
  bool get isAvailable => false;

  @override
  Future<PackCatalogResult> loadCatalog() async => const PackCatalogResult();
}

bool isPackCatalogPlatformSupported() => false;

PackCatalogService createDefaultPackCatalogService() =>
    const UnavailablePackCatalogService();

class FirestorePackCatalogService implements PackCatalogService {
  FirestorePackCatalogService({
    Future<Directory> Function()? directoryProvider,
  });

  @override
  bool get isAvailable => false;

  @override
  Future<PackCatalogResult> loadCatalog() async => const PackCatalogResult();
}
