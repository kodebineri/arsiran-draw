import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

enum FreeImageProvider { openverse, picsum }

String formatCreditLine({
  required String title,
  String creator = '',
  String license = '',
}) {
  final by = creator.trim().isEmpty ? '' : ' by ${creator.trim()}';
  final lic = license.trim().isEmpty ? '' : ' · ${license.trim()}';
  return '${title.trim()}$by$lic';
}

/// Whether an asset license requires attribution/credit when reused.
/// Public-domain, CC0, PDM, Unsplash and Pixabay licenses do not require it;
/// Creative Commons "BY" variants and unknown licensed results do.
bool licenseRequiresAttribution(String license, {String licenseUrl = ''}) {
  final normalized = '$license $licenseUrl'.toLowerCase();
  if (normalized.trim().isEmpty) return false;
  if (normalized.contains('cc0') ||
      normalized.contains('public domain') ||
      normalized.contains('publicdomain') ||
      normalized.contains('pdm') ||
      normalized.contains('unsplash license') ||
      normalized.contains('pixabay')) {
    return false;
  }
  return true;
}

extension FreeImageProviderLabel on FreeImageProvider {
  String get label => switch (this) {
        FreeImageProvider.openverse => 'Openverse',
        FreeImageProvider.picsum => 'Unsplash · Picsum',
      };
  String get description => switch (this) {
        FreeImageProvider.openverse =>
          'Search free Creative Commons photos from Flickr, Wikimedia and more.',
        FreeImageProvider.picsum =>
          'Browse free Unsplash photos via Picsum. Keyword search is not available.',
      };
}

class FreeIconResult {
  const FreeIconResult({
    required this.id,
    required this.prefix,
    required this.name,
  });

  final String id;
  final String prefix;
  final String name;

  String get label => name.replaceAll('-', ' ');

  String get previewUrl =>
      'https://api.iconify.design/$prefix/$name.svg?color=%23E2E8F0&height=48';

  String get svgUrl => 'https://api.iconify.design/$prefix/$name.svg';
}

class FreeImageResult {
  const FreeImageResult({
    required this.id,
    required this.title,
    required this.creator,
    required this.license,
    required this.licenseUrl,
    required this.sourceUrl,
    required this.imageUrl,
    required this.thumbnailUrl,
    required this.provider,
  });

  final String id;
  final String title;
  final String creator;
  final String license;
  final String licenseUrl;
  final String sourceUrl;
  final String imageUrl;
  final String thumbnailUrl;
  final FreeImageProvider provider;

  String get creditLine =>
      formatCreditLine(title: title, creator: creator, license: license);

  bool get requiresAttribution =>
      licenseRequiresAttribution(license, licenseUrl: licenseUrl);

  /// Credit caption to insert with the component, or null when not required.
  String? get attributionCaption {
    if (!requiresAttribution) return null;
    final line = creditLine.trim();
    return line.isEmpty ? null : line;
  }
}

class FreeIconSelection {
  const FreeIconSelection({
    required this.label,
    required this.svg,
  });

  final String label;
  final String svg;
}

class FreeVectorResult {
  const FreeVectorResult({
    required this.id,
    required this.title,
    required this.creator,
    required this.license,
    required this.licenseUrl,
    required this.sourceUrl,
    required this.svgUrl,
    this.thumbnailUrl = '',
  });

  final String id;
  final String title;
  final String creator;
  final String license;
  final String licenseUrl;
  final String sourceUrl;
  final String svgUrl;
  final String thumbnailUrl;

  String get creditLine =>
      formatCreditLine(title: title, creator: creator, license: license);

  bool get requiresAttribution =>
      licenseRequiresAttribution(license, licenseUrl: licenseUrl);

  /// Credit caption to insert with the component, or null when not required.
  String? get attributionCaption {
    if (!requiresAttribution) return null;
    final line = creditLine.trim();
    return line.isEmpty ? null : line;
  }
}

class FreeVectorSelection {
  const FreeVectorSelection({
    required this.label,
    required this.svg,
    this.creditLine,
    this.creator = '',
    this.license = '',
    this.licenseUrl = '',
    this.sourceUrl = '',
  });

  final String label;
  final String svg;

  /// Attribution caption supplied automatically for licensed vectors.
  final String? creditLine;
  final String creator;
  final String license;
  final String licenseUrl;
  final String sourceUrl;

  String get fullCreditLine =>
      formatCreditLine(title: label, creator: creator, license: license);
}

String _wikimediaThumbnailUrl(String svgUrl) {
  final uri = Uri.tryParse(svgUrl);
  if (uri == null || !uri.host.toLowerCase().endsWith('wikimedia.org')) {
    return '';
  }
  const marker = '/commons/';
  final markerIndex = uri.path.indexOf(marker);
  if (markerIndex < 0) return '';
  final prefix = uri.path.substring(0, markerIndex + marker.length);
  final rest = uri.path.substring(markerIndex + marker.length);
  final parts = rest.split('/');
  if (parts.length < 3) return '';
  final fileName = parts.last;
  if (fileName.isEmpty) return '';
  final thumbPath = '${prefix}thumb/$rest/500px-$fileName.png';
  return uri.replace(path: thumbPath).toString();
}

class FreeAssetService {
  static const _userAgent = 'KromiaVectorStudio/1.0 (Flutter; Android)';

  Future<String> _getText(Uri uri) async {
    Object? lastError;
    for (var attempt = 0; attempt < 2; attempt++) {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
      try {
        final request =
            await client.getUrl(uri).timeout(const Duration(seconds: 15));
        request.headers.set(HttpHeaders.userAgentHeader, _userAgent);
        request.headers.set(
          HttpHeaders.acceptHeader,
          'image/svg+xml, text/css, application/json, */*',
        );
        final response =
            await request.close().timeout(const Duration(seconds: 15));
        final body = await response.transform(utf8.decoder).join();
        if (response.statusCode == HttpStatus.ok) return body;
        final error = HttpException('HTTP ${response.statusCode}');
        if (response.statusCode != HttpStatus.tooManyRequests &&
            response.statusCode < 500) {
          throw error;
        }
        lastError = error;
      } catch (error) {
        lastError = error;
        if (error is HttpException &&
            !error.message.contains('429') &&
            !error.message.contains('500') &&
            !error.message.contains('502') &&
            !error.message.contains('503') &&
            !error.message.contains('504')) {
          rethrow;
        }
      } finally {
        client.close(force: true);
      }
      if (attempt == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
      }
    }
    throw lastError ?? const HttpException('Could not download asset');
  }

  Future<Uint8List> fetchBytes(String url) async {
    final client = HttpClient();
    try {
      final uri = Uri.parse(url);
      final request =
          await client.getUrl(uri).timeout(const Duration(seconds: 15));
      request.headers.set(HttpHeaders.userAgentHeader, _userAgent);
      final response =
          await request.close().timeout(const Duration(seconds: 25));
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(const Duration(seconds: 25))) {
        builder.add(chunk);
      }
      return builder.takeBytes();
    } finally {
      client.close(force: true);
    }
  }

  Future<List<FreeIconResult>> searchIcons(
    String query, {
    String? prefix,
    int limit = 36,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];
    final params = <String, String>{
      'query': trimmed,
      'limit': '$limit',
      if (prefix != null && prefix.isNotEmpty) 'prefix': prefix,
    };
    final text = await _getText(
      Uri.https('api.iconify.design', '/search', params),
    );
    final decoded = jsonDecode(text);
    if (decoded is! Map) return const [];
    final icons = (decoded['icons'] as List?) ?? const [];
    final results = <FreeIconResult>[];
    for (final raw in icons) {
      if (raw is! String) continue;
      final idx = raw.indexOf(':');
      if (idx <= 0 || idx >= raw.length - 1) continue;
      results.add(
        FreeIconResult(
          id: raw,
          prefix: raw.substring(0, idx),
          name: raw.substring(idx + 1),
        ),
      );
      if (results.length >= limit) break;
    }
    return results;
  }

  Future<String> fetchIconSvg(FreeIconResult icon) =>
      _getText(Uri.parse(icon.svgUrl));

  List<FreeVectorResult> parseVectorSearchResults(String responseText) {
    final decoded = jsonDecode(responseText);
    if (decoded is! Map) return const [];
    final rawResults = (decoded['results'] as List?) ?? const [];
    final results = <FreeVectorResult>[];
    for (final raw in rawResults) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final svgUrl = (map['url'] as String?)?.trim();
      if (svgUrl == null || svgUrl.isEmpty) continue;
      final filetype = (map['filetype'] as String?)?.trim().toLowerCase();
      final lowerUrl = svgUrl.toLowerCase();
      final looksSvg = (filetype == null || filetype.isEmpty || filetype == 'svg') &&
          (lowerUrl.endsWith('.svg') ||
              lowerUrl.contains('.svg?') ||
              filetype == 'svg');
      if (!looksSvg) continue;
      final license = (map['license'] as String?)?.trim() ?? '';
      final licenseVersion = (map['license_version'] as String?)?.trim() ?? '';
      final fullLicense = [
        if (license.isNotEmpty) license.toUpperCase(),
        if (licenseVersion.isNotEmpty) licenseVersion,
      ].join(' ');
      final title = (map['title'] as String?)?.trim() ?? '';
      final rawThumbnail = (map['thumbnail'] as String?)?.trim() ?? '';
      final derivedThumbnail = _wikimediaThumbnailUrl(svgUrl);
      results.add(
        FreeVectorResult(
          id: (map['id'] as String?) ?? svgUrl,
          title: title.isEmpty ? 'Untitled vector' : title,
          creator: (map['creator'] as String?)?.trim() ?? '',
          license: fullLicense.isEmpty ? 'Creative Commons' : fullLicense,
          licenseUrl: (map['license_url'] as String?)?.trim() ?? '',
          sourceUrl: (map['foreign_landing_url'] as String?)?.trim() ??
              (map['detail_url'] as String?)?.trim() ??
              '',
          svgUrl: svgUrl,
          thumbnailUrl: derivedThumbnail.isNotEmpty
              ? derivedThumbnail
              : rawThumbnail,
        ),
      );
    }
    return results;
  }

  Future<List<FreeVectorResult>> searchVectors(
    String query, {
    int page = 1,
    int pageSize = 24,
  }) async {
    final trimmed = query.trim();
    final text = await _getText(
      Uri.https('api.openverse.org', '/v1/images/', {
        'q': trimmed.isEmpty ? 'vector illustration' : trimmed,
        'page': '$page',
        'page_size': '${pageSize.clamp(1, 20)}',
        'extension': 'svg',
      }),
    );
    return parseVectorSearchResults(text);
  }

  Future<String> fetchVectorSvg(FreeVectorResult vector) =>
      _getText(Uri.parse(vector.svgUrl));

  Future<List<FreeImageResult>> searchImages(
    String query, {
    FreeImageProvider provider = FreeImageProvider.openverse,
    int page = 1,
    int pageSize = 24,
  }) async {
    switch (provider) {
      case FreeImageProvider.picsum:
        return _fetchPicsum(page: page, pageSize: pageSize);
      case FreeImageProvider.openverse:
        return _fetchOpenverse(
          query.trim().isEmpty ? 'nature' : query.trim(),
          page: page,
          pageSize: pageSize,
        );
    }
  }

  Future<List<FreeImageResult>> _fetchOpenverse(
    String query, {
    required int page,
    required int pageSize,
  }) async {
    final text = await _getText(
      Uri.https('api.openverse.org', '/v1/images/', {
        'q': query,
        'page': '$page',
        'page_size': '${pageSize.clamp(1, 20)}',
      }),
    );
    final decoded = jsonDecode(text);
    if (decoded is! Map) return const [];
    final rawResults = (decoded['results'] as List?) ?? const [];
    final results = <FreeImageResult>[];
    for (final raw in rawResults) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final imageUrl = (map['url'] as String?)?.trim();
      if (imageUrl == null || imageUrl.isEmpty) continue;
      final thumbnail = (map['thumbnail'] as String?)?.trim();
      final license = (map['license'] as String?)?.trim() ?? '';
      final licenseVersion = (map['license_version'] as String?)?.trim() ?? '';
      final fullLicense = [
        if (license.isNotEmpty) license.toUpperCase(),
        if (licenseVersion.isNotEmpty) licenseVersion,
      ].join(' ');
      results.add(FreeImageResult(
        id: (map['id'] as String?) ?? imageUrl,
        title: ((map['title'] as String?)?.trim().isNotEmpty ?? false)
            ? (map['title'] as String).trim()
            : 'Untitled image',
        creator: (map['creator'] as String?)?.trim() ?? '',
        license: fullLicense.isEmpty ? 'Creative Commons' : fullLicense,
        licenseUrl: (map['license_url'] as String?)?.trim() ?? '',
        sourceUrl: (map['foreign_landing_url'] as String?)?.trim() ??
            (map['detail_url'] as String?)?.trim() ??
            '',
        imageUrl: imageUrl,
        thumbnailUrl: thumbnail != null && thumbnail.isNotEmpty
            ? thumbnail
            : imageUrl,
        provider: FreeImageProvider.openverse,
      ));
    }
    return results;
  }

  Future<List<FreeImageResult>> _fetchPicsum({
    required int page,
    required int pageSize,
  }) async {
    final text = await _getText(
      Uri.https('picsum.photos', '/v2/list', {
        'page': '$page',
        'limit': '${pageSize.clamp(1, 40)}',
      }),
    );
    final decoded = jsonDecode(text);
    if (decoded is! List) return const [];
    final results = <FreeImageResult>[];
    for (final raw in decoded) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final id = '${map['id'] ?? ''}';
      if (id.isEmpty) continue;
      final w = (map['width'] as num?)?.toDouble() ?? 1;
      final h = (map['height'] as num?)?.toDouble() ?? 1;
      final thumbH = (400 * h / w).round().clamp(1, 800);
      final fullW = 1280;
      final fullH = (fullW * h / w).round().clamp(1, 2560);
      results.add(FreeImageResult(
        id: 'picsum-$id',
        title: 'Unsplash photo #$id',
        creator: (map['author'] as String?)?.trim() ?? '',
        license: 'Unsplash License',
        licenseUrl: 'https://unsplash.com/license',
        sourceUrl: (map['url'] as String?)?.trim() ?? '',
        imageUrl: 'https://picsum.photos/id/$id/$fullW/$fullH',
        thumbnailUrl: 'https://picsum.photos/id/$id/400/$thumbH',
        provider: FreeImageProvider.picsum,
      ));
    }
    return results;
  }
}
