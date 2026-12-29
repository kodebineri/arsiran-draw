import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'free_limits.dart';
import 'text_layout.dart';

enum FontCategory { sans, serif, display, handwriting, mono }

extension FontCategoryLabel on FontCategory {
  String get label {
    switch (this) {
      case FontCategory.sans:
        return 'Sans';
      case FontCategory.serif:
        return 'Serif';
      case FontCategory.display:
        return 'Display';
      case FontCategory.handwriting:
        return 'Handwriting';
      case FontCategory.mono:
        return 'Mono';
    }
  }

  String get fallback {
    switch (this) {
      case FontCategory.sans:
      case FontCategory.display:
        return 'sans-serif';
      case FontCategory.serif:
        return 'serif';
      case FontCategory.handwriting:
        return 'cursive';
      case FontCategory.mono:
        return 'monospace';
    }
  }
}

FontCategory _googleFontCategory(String? raw) {
  final lower = (raw ?? '').toLowerCase();
  if (lower.contains('mono')) return FontCategory.mono;
  if (lower.contains('hand') || lower.contains('script')) {
    return FontCategory.handwriting;
  }
  if (lower.contains('display')) return FontCategory.display;
  if (lower.contains('serif') && !lower.contains('sans')) {
    return FontCategory.serif;
  }
  if (lower.contains('sans')) return FontCategory.sans;
  return FontCategory.sans;
}

enum FontDownloadStatus {
  bundled,
  notDownloaded,
  downloading,
  downloaded,
  error,
}

String slugifyFontName(String name) => name
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
    .replaceAll(RegExp(r'^_+|_+$'), '');

class FontCatalogEntry {
  const FontCatalogEntry({
    required this.name,
    required this.category,
    this.bundledFamily,
    this.isCustom = false,
  });

  final String name;
  final FontCategory category;
  final String? bundledFamily;
  final bool isCustom;

  bool get isBundled => bundledFamily != null;
  String get id => slugifyFontName(name);

  String get cssFamily =>
      bundledFamily ?? '"$name", ${category.fallback}';

  String get previewFamily => '$name Preview';
}

final List<String> _catalogSans = [
  'Roboto',
  'Open Sans',
  'Lato',
  'Nunito',
  'Rubik',
  'Work Sans',
  'Manrope',
  'Barlow',
  'Barlow Condensed',
  'Quicksand',
  'Karla',
  'Outfit',
  'Figtree',
  'Sora',
  'Urbanist',
  'Mulish',
  'Heebo',
  'Hind',
  'PT Sans',
  'Raleway',
  'Ubuntu',
  'Noto Sans',
  'Cabin',
  'Josefin Sans',
];

final List<String> _catalogSerif = [
  'Noto Serif',
  'PT Serif',
  'Crimson Text',
  'Crimson Pro',
  'EB Garamond',
  'Bitter',
  'Domine',
  'Zilla Slab',
  'Arvo',
  'Vollkorn',
  'Spectral',
  'Alegreya',
  'Source Serif 4',
];

final List<String> _catalogDisplay = [
  'Lobster',
  'Pacifico',
  'Abril Fatface',
  'Alfa Slab One',
  'Righteous',
  'Fredoka',
  'Bungee',
  'Monoton',
  'Cinzel',
  'Yellowtail',
  'Chewy',
  'Luckiest Guy',
];

final List<String> _catalogHandwriting = [
  'Dancing Script',
  'Great Vibes',
  'Sacramento',
  'Kalam',
  'Indie Flower',
  'Satisfy',
  'Permanent Marker',
  'Rock Salt',
  'Allura',
  'Parisienne',
  'Amatic SC',
  'Patrick Hand',
];

final List<String> _catalogMono = [
  'Roboto Mono',
  'Source Code Pro',
  'Fira Code',
  'IBM Plex Mono',
  'Inconsolata',
  'Overpass Mono',
  'Space Mono',
  'Anonymous Pro',
  'Cousine',
  'Share Tech Mono',
  'Ubuntu Mono',
  'PT Mono',
];

final List<FontCatalogEntry> downloadableFontCatalog = [
  for (final name in _catalogSans)
    FontCatalogEntry(name: name, category: FontCategory.sans),
  for (final name in _catalogSerif)
    FontCatalogEntry(name: name, category: FontCategory.serif),
  for (final name in _catalogDisplay)
    FontCatalogEntry(name: name, category: FontCategory.display),
  for (final name in _catalogHandwriting)
    FontCatalogEntry(name: name, category: FontCategory.handwriting),
  for (final name in _catalogMono)
    FontCatalogEntry(name: name, category: FontCategory.mono),
];

const Map<String, FontCategory> _bundledCategories = {
  'Plus Jakarta Sans': FontCategory.sans,
  'Inter': FontCategory.sans,
  'Poppins': FontCategory.sans,
  'Montserrat': FontCategory.sans,
  'DM Sans': FontCategory.sans,
  'Space Grotesk': FontCategory.sans,
  'Playfair Display': FontCategory.serif,
  'Oswald': FontCategory.display,
  'Lora': FontCategory.serif,
  'Merriweather': FontCategory.serif,
  'Libre Baskerville': FontCategory.serif,
  'Cormorant Garamond': FontCategory.serif,
  'Bebas Neue': FontCategory.display,
  'Caveat': FontCategory.handwriting,
  'JetBrains Mono': FontCategory.mono,
};

class FontManager extends ChangeNotifier {
  FontManager._();

  static final FontManager instance = FontManager._();

  static const String _fontsRootName = 'arsiran_fonts';
  static const String _androidUserAgent =
      'Mozilla/5.0 (Linux; U; Android 2.2; en-us; Nexus One Build/FRF91) '
      'AppleWebKit/533.1 (KHTML, like Gecko) Version/4.0 Mobile Safari/533.1';
  static const List<int> _requestedWeights = [400, 500, 600, 700];

  Directory? _root;
  bool _initialized = false;
  final Set<String> _downloaded = {};
  final Set<String> _downloading = {};
  final Map<String, String> _errors = {};
  final Map<String, Map<int, Uint8List>> _fontData = {};
  final List<FontCatalogEntry> _customFonts = [];
  final List<FontCatalogEntry> _cachedFonts = [];
  final List<FontCatalogEntry> _googleFonts = [];
  final Set<String> _previewLoading = {};
  bool _proUnlocked = false;
  Object? _proOwner;
  final Set<String> _previewLoaded = {};
  final Map<String, String> _previewErrors = {};
  final List<FontCatalogEntry> _previewQueue = [];
  int _previewInFlight = 0;
  bool _googleFontsLoaded = false;
  bool _googleFontsLoading = false;
  String? _googleFontsError;

  late final List<FontCatalogEntry> bundledFonts = [
    for (final option in studioFonts)
      FontCatalogEntry(
        name: option.label,
        category: _bundledCategories[option.label] ?? FontCategory.sans,
        bundledFamily: option.family,
      ),
  ];

  List<FontCatalogEntry> get allFonts {
    final seen = <String>{};
    final entries = <FontCatalogEntry>[];
    for (final source in [
      bundledFonts,
      _customFonts,
      downloadableFontCatalog,
      _cachedFonts,
      _googleFonts,
    ]) {
      for (final entry in source) {
        if (seen.add(entry.id)) entries.add(entry);
      }
    }
    return entries;
  }

  List<FontCatalogEntry> get customFonts => List.unmodifiable(_customFonts);

  /// Whether the active entitlement removes the free custom-font import cap.
  bool get proUnlocked => _proUnlocked;

  /// Synchronizes entitlement state from the owning controller so custom font
  /// imports can be capped in the free tier.
  void setProUnlocked(bool unlocked, {Object? owner}) {
    _proUnlocked = unlocked;
    _proOwner = owner;
  }

  /// Clears entitlement only when [owner] is still the active controller.
  void clearProUnlocked(Object owner) {
    if (!identical(_proOwner, owner)) return;
    _proUnlocked = false;
    _proOwner = null;
  }

  bool get canImportCustomFont =>
      _proUnlocked || _customFonts.length < kFreeMaxCustomFonts;

  @visibleForTesting
  void resetCustomFontsForTesting() {
    _customFonts.clear();
    _proUnlocked = false;
    _proOwner = null;
    notifyListeners();
  }

  /// Families that have actual font data loaded right now (bundled, custom,
  /// cached/downloaded). Google catalog-only entries are excluded.
  List<String> get availableFontFamilies {
    final seen = <String>{};
    final result = <String>[];
    void add(String name) {
      final cleaned = name.trim();
      if (cleaned.isEmpty) return;
      if (seen.add(cleaned.toLowerCase())) result.add(cleaned);
    }

    for (final entry in bundledFonts) {
      add(entry.name);
    }
    for (final entry in _customFonts) {
      add(entry.name);
    }
    for (final entry in _cachedFonts) {
      add(entry.name);
    }
    for (final entry in downloadableFontCatalog) {
      if (_downloaded.contains(entry.id)) add(entry.name);
    }
    return result;
  }

  bool isFontAvailable(String family) {
    final cleaned = cleanFontFamily(family).trim().toLowerCase();
    if (cleaned.isEmpty) return false;
    const generic = {
      'sans-serif',
      'serif',
      'monospace',
      'cursive',
      'fantasy',
      'system-ui',
      'ui-sans-serif',
      'ui-serif',
      'ui-monospace',
    };
    if (generic.contains(cleaned)) return true;
    return availableFontFamilies.any(
      (name) => name.toLowerCase() == cleaned,
    );
  }

  String _fontDataKey(String family) =>
      cleanFontFamily(family).trim().toLowerCase();

  void _rememberFontBytes(String family, int weight, Uint8List bytes) {
    if (bytes.isEmpty) return;
    final key = _fontDataKey(family);
    if (key.isEmpty) return;
    _fontData.putIfAbsent(key, () => <int, Uint8List>{})[weight] = bytes;
  }

  int _fontWeightFromFile(String path) {
    final base = p.basenameWithoutExtension(path);
    final match = RegExp(r'(\d{3})').firstMatch(base);
    final weight = match == null ? null : int.tryParse(match.group(1)!);
    if (weight == null || weight < 100 || weight > 900) return 400;
    return weight;
  }

  /// Returns raw TTF/OTF bytes for a loaded family and closest available weight.
  /// Used to extract true glyph outlines when converting text to curves.
  Future<Uint8List?> fontBytesFor(String family, int weight) async {
    final key = _fontDataKey(family);
    if (key.isEmpty) return null;
    var faces = _fontData[key];
    if ((faces == null || faces.isEmpty) &&
        bundledFonts.any((entry) => entry.name.toLowerCase() == key)) {
      final base = cleanFontFamily(family).replaceAll(' ', '');
      final loaded = <int, Uint8List>{};
      for (final candidateWeight in _requestedWeights) {
        try {
          final data =
              await rootBundle.load('assets/fonts/$base-$candidateWeight.ttf');
          loaded[candidateWeight] = data.buffer.asUint8List(
            data.offsetInBytes,
            data.lengthInBytes,
          );
        } catch (_) {
          // That weight is not bundled for this family.
        }
      }
      if (loaded.isNotEmpty) {
        _fontData[key] = loaded;
        faces = loaded;
      }
    }
    if (faces == null || faces.isEmpty) return null;
    final exact = faces[weight];
    if (exact != null) return exact;
    var bestWeight = faces.keys.first;
    var bestDistance = (bestWeight - weight).abs();
    for (final candidate in faces.keys.skip(1)) {
      final distance = (candidate - weight).abs();
      final preferHeavier = weight >= 600;
      if (distance < bestDistance ||
          (distance == bestDistance &&
              ((preferHeavier && candidate > bestWeight) ||
                  (!preferHeavier && candidate < bestWeight)))) {
        bestWeight = candidate;
        bestDistance = distance;
      }
    }
    return faces[bestWeight];
  }

  List<FontCatalogEntry> get googleFonts => List.unmodifiable(_googleFonts);

  bool get googleFontsLoaded => _googleFontsLoaded;

  bool get googleFontsLoading => _googleFontsLoading;

  String? get googleFontsError => _googleFontsError;

  bool isPreviewLoading(FontCatalogEntry entry) =>
      _previewLoading.contains(entry.id);

  bool isPreviewLoaded(FontCatalogEntry entry) =>
      _previewLoaded.contains(entry.id);

  String? previewErrorFor(FontCatalogEntry entry) => _previewErrors[entry.id];

  bool get initialized => _initialized;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final base = await getApplicationDocumentsDirectory();
      _root = Directory(p.join(base.path, _fontsRootName));
      if (!await _root!.exists()) {
        notifyListeners();
        return;
      }
      await for (final entity in _root!.list()) {
        if (entity is! Directory) continue;
        await _loadCachedFontDir(entity);
      }
    } catch (_) {
      // Storage may be unavailable in tests or on restricted platforms.
    }
    notifyListeners();
  }

  Future<void> _loadCachedFontDir(Directory dir) async {
    try {
      final familyFile = File(p.join(dir.path, 'family.txt'));
      if (!await familyFile.exists()) return;
      final family = (await familyFile.readAsString()).trim();
      if (family.isEmpty) return;
      final files = dir
          .listSync()
          .whereType<File>()
          .where((f) {
            final lower = f.path.toLowerCase();
            return lower.endsWith('.ttf') || lower.endsWith('.otf');
          })
          .toList();
      if (files.isEmpty) return;
      final loader = FontLoader(family);
      for (final file in files) {
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty) continue;
        _rememberFontBytes(family, _fontWeightFromFile(file.path), bytes);
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await loader.load();
      final folderId = p.basename(dir.path);
      _downloaded.add(folderId);
      final isCustom =
          await File(p.join(dir.path, 'custom.txt')).exists();
      if (isCustom && !_customFonts.any((e) => e.name == family)) {
        _customFonts.add(
          FontCatalogEntry(
            name: family,
            category: FontCategory.sans,
            isCustom: true,
          ),
        );
      } else if (!isCustom && !_cachedFonts.any((e) => e.id == folderId)) {
        _cachedFonts.add(
          FontCatalogEntry(
            name: family,
            category: FontCategory.sans,
          ),
        );
      }
    } catch (_) {
      // Ignore corrupt cache entries; they will be offered for download again.
    }
  }

  FontCatalogEntry? entryForStoredFamily(String storedFamily) {
    final cleaned = cleanFontFamily(storedFamily).trim();
    if (cleaned.isEmpty) return null;
    final lower = cleaned.toLowerCase();
    for (final entry in allFonts) {
      if (entry.name.toLowerCase() == lower) return entry;
    }
    return null;
  }

  String displayNameForStoredFamily(String storedFamily) {
    final entry = entryForStoredFamily(storedFamily);
    if (entry != null) return entry.name;
    final cleaned = cleanFontFamily(storedFamily).trim();
    return cleaned.isEmpty ? storedFamily : cleaned;
  }

  FontDownloadStatus statusFor(FontCatalogEntry entry) {
    if (entry.isBundled) return FontDownloadStatus.bundled;
    if (entry.isCustom) return FontDownloadStatus.downloaded;
    if (_downloaded.contains(entry.id)) return FontDownloadStatus.downloaded;
    if (_downloading.contains(entry.id)) return FontDownloadStatus.downloading;
    if (_errors.containsKey(entry.id)) return FontDownloadStatus.error;
    return FontDownloadStatus.notDownloaded;
  }

  String? errorFor(FontCatalogEntry entry) => _errors[entry.id];

  List<FontCatalogEntry> filter({
    String query = '',
    FontCategory? category,
  }) {
    final q = query.trim().toLowerCase();
    return allFonts.where((entry) {
      if (category != null && entry.category != category) return false;
      if (q.isEmpty) return true;
      return entry.name.toLowerCase().contains(q);
    }).toList();
  }

  /// Parses the public Google Fonts metadata payload into searchable entries.
  void loadGoogleFontsCatalogFromJson(String responseBody) {
    final trimmed = responseBody.trim();
    final brace = trimmed.indexOf('{');
    if (brace < 0) return;
    final decoded = jsonDecode(
      brace > 0 ? trimmed.substring(brace) : trimmed,
    );
    if (decoded is! Map) return;
    final rawList = decoded['familyMetadataList'];
    if (rawList is! List) return;
    final entries = <FontCatalogEntry>[];
    final seen = <String>{};
    for (final raw in rawList) {
      if (raw is! Map) continue;
      final family = (raw['family'] as String?)?.trim();
      if (family == null || family.isEmpty) continue;
      final entry = FontCatalogEntry(
        name: family,
        category: _googleFontCategory(raw['category'] as String?),
      );
      if (seen.add(entry.id)) entries.add(entry);
    }
    _googleFonts
      ..clear()
      ..addAll(entries);
    _googleFontsLoaded = true;
    _googleFontsError = null;
    notifyListeners();
  }

  Future<void> ensureGoogleFontsLoaded() async {
    if (_googleFontsLoaded || _googleFontsLoading) return;
    _googleFontsLoading = true;
    _googleFontsError = null;
    notifyListeners();
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12)
      ..idleTimeout = const Duration(seconds: 5);
    try {
      final uri = Uri.parse('https://fonts.google.com/metadata/fonts');
      final request = await client
          .getUrl(uri)
          .timeout(const Duration(seconds: 20));
      request.headers.set(HttpHeaders.userAgentHeader, _androidUserAgent);
      final response =
          await request.close().timeout(const Duration(seconds: 20));
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 30));
      loadGoogleFontsCatalogFromJson(body);
    } catch (_) {
      _googleFontsError =
          'Could not load Google Fonts. Check your connection and retry.';
    } finally {
      _googleFontsLoading = false;
      client.close(force: true);
      notifyListeners();
    }
  }

  Future<void> retryGoogleFontsCatalog() async {
    if (_googleFontsLoading) return;
    _googleFontsLoaded = false;
    _googleFontsError = null;
    await ensureGoogleFontsLoaded();
  }

  /// Loads a lightweight 400-weight preview into memory without downloading
  /// the font permanently. Used to preview Google Fonts before download.
  void loadPreview(FontCatalogEntry entry) {
    if (entry.isBundled || entry.isCustom) return;
    final status = statusFor(entry);
    if (status == FontDownloadStatus.bundled ||
        status == FontDownloadStatus.downloaded ||
        status == FontDownloadStatus.downloading) {
      return;
    }
    final id = entry.id;
    if (_previewLoaded.contains(id) || _previewLoading.contains(id)) return;
    _previewLoading.add(id);
    _previewErrors.remove(id);
    _previewQueue.add(entry);
    notifyListeners();
    _drainPreviewQueue();
  }

  void _drainPreviewQueue() {
    const maxConcurrent = 3;
    while (_previewInFlight < maxConcurrent && _previewQueue.isNotEmpty) {
      final entry = _previewQueue.removeAt(0);
      _previewInFlight++;
      unawaited(_runPreview(entry));
    }
  }

  Future<void> _runPreview(FontCatalogEntry entry) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10)
      ..idleTimeout = const Duration(seconds: 4);
    try {
      final familyParam = entry.name.replaceAll(' ', '+');
      final cssUri = Uri.parse(
        'https://fonts.googleapis.com/css?family=$familyParam:400',
      );
      final css = await _fetchText(client, cssUri);
      final weightUrls = _parseCssFontUrls(css);
      String? url;
      if (weightUrls.containsKey(400)) {
        url = weightUrls[400];
      } else if (weightUrls.isNotEmpty) {
        url = weightUrls.values.first;
      }
      if (url == null) {
        throw const FormatException('No preview font files found');
      }
      final bytes = await _fetchBytes(client, url);
      if (bytes.isEmpty) {
        throw const FormatException('Font preview was empty');
      }
      await loadPreviewFromBytes(entry, bytes);
    } catch (_) {
      _previewErrors[entry.id] = 'Preview unavailable';
    } finally {
      _previewLoading.remove(entry.id);
      _previewInFlight--;
      client.close(force: true);
      notifyListeners();
      _drainPreviewQueue();
    }
  }

  /// Registers preview bytes under a separate preview family so the font can
  /// be rendered in the library without marking it as downloaded.
  Future<void> loadPreviewFromBytes(
    FontCatalogEntry entry,
    Uint8List bytes,
  ) async {
    if (bytes.isEmpty) {
      throw const FormatException('The preview font file is empty');
    }
    final loader = FontLoader(entry.previewFamily);
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
    _previewLoaded.add(entry.id);
    _previewErrors.remove(entry.id);
    _previewLoading.remove(entry.id);
    notifyListeners();
  }

  Future<bool> download(FontCatalogEntry entry) async {
    if (entry.isBundled || entry.isCustom) return true;
    if (_downloaded.contains(entry.id)) return true;
    if (_downloading.contains(entry.id)) return false;
    _downloading.add(entry.id);
    _errors.remove(entry.id);
    notifyListeners();

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12)
      ..idleTimeout = const Duration(seconds: 5);

    try {
      final familyParam = entry.name.replaceAll(' ', '+');
      final weights = _requestedWeights.join(',');
      final cssUri = Uri.parse(
        'https://fonts.googleapis.com/css?family=$familyParam:$weights',
      );
      final css = await _fetchText(client, cssUri);
      final weightUrls = _parseCssFontUrls(css);
      if (weightUrls.isEmpty) {
        throw const FormatException('No downloadable TTF files found');
      }

      final files = <(int, Uint8List)>[];
      final loader = FontLoader(entry.name);
      for (final item in weightUrls.entries) {
        final bytes = await _fetchBytes(client, item.value);
        if (bytes.isEmpty) continue;
        files.add((item.key, bytes));
        _rememberFontBytes(entry.name, item.key, bytes);
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      if (files.isEmpty) {
        throw const FormatException('Font download was empty');
      }
      await loader.load();

      final root = await _ensureRoot();
      if (root != null) {
        final dir = Directory(p.join(root.path, entry.id));
        await dir.create(recursive: true);
        for (final (weight, bytes) in files) {
          final file = File(p.join(dir.path, '$weight.ttf'));
          await file.writeAsBytes(bytes, flush: true);
        }
        await File(p.join(dir.path, 'family.txt'))
            .writeAsString(entry.name, flush: true);
      }
      _downloaded.add(entry.id);
      _errors.remove(entry.id);
      return true;
    } catch (error) {
      _errors[entry.id] = _friendlyError(error);
      return false;
    } finally {
      _downloading.remove(entry.id);
      client.close(force: true);
      notifyListeners();
    }
  }

  Future<FontCatalogEntry> importCustomFont({
    required String name,
    required Uint8List bytes,
  }) async {
    final cleanName = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleanName.isEmpty) {
      throw const FormatException('Enter a name for the font');
    }
    if (cleanName.length > 64) {
      throw const FormatException('Font name is too long');
    }
    if (allFonts.any((e) => e.name.toLowerCase() == cleanName.toLowerCase())) {
      throw FormatException('A font named "$cleanName" already exists');
    }
    if (bytes.isEmpty) {
      throw const FormatException('The selected font file is empty');
    }
    if (!_proUnlocked && _customFonts.length >= kFreeMaxCustomFonts) {
      throw const FormatException(
        'Free version supports 1 custom font. Upgrade to Arsiran Draw Pro for '
        'unlimited custom fonts.',
      );
    }

    final loader = FontLoader(cleanName);
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
    try {
      await loader.load();
    } catch (_) {
      throw const FormatException('Could not read this font file');
    }
    _rememberFontBytes(cleanName, 400, bytes);

    final entry = FontCatalogEntry(
      name: cleanName,
      category: FontCategory.sans,
      isCustom: true,
    );
    _customFonts.add(entry);

    try {
      final root = await _ensureRoot();
      if (root != null) {
        final dir = Directory(p.join(root.path, 'custom_${entry.id}'));
        await dir.create(recursive: true);
        await File(p.join(dir.path, 'font.ttf'))
            .writeAsBytes(bytes, flush: true);
        await File(p.join(dir.path, 'family.txt'))
            .writeAsString(cleanName, flush: true);
        await File(p.join(dir.path, 'custom.txt'))
            .writeAsString('true', flush: true);
      }
    } catch (_) {
      // The font remains available for the current session even without cache.
    }

    notifyListeners();
    return entry;
  }

  Future<Directory?> _ensureRoot() async {
    try {
      if (_root == null) {
        final base = await getApplicationDocumentsDirectory();
        _root = Directory(p.join(base.path, _fontsRootName));
      }
      await _root!.create(recursive: true);
      return _root;
    } catch (_) {
      return null;
    }
  }

  Map<int, String> _parseCssFontUrls(String css) {
    final result = <int, String>{};
    final blocks = RegExp(r'@font-face\s*\{[^}]+\}', multiLine: true).allMatches(css);
    for (final block in blocks) {
      final text = block.group(0) ?? '';
      final style = RegExp(r'font-style:\s*(\w+)').firstMatch(text)?.group(1);
      if (style != null && style != 'normal') continue;
      final weight = int.tryParse(
        RegExp(r'font-weight:\s*(\d+)').firstMatch(text)?.group(1) ?? '',
      );
      final url = RegExp(r'url\(([^)]+)\)').firstMatch(text)?.group(1);
      if (weight == null || url == null) continue;
      result[weight] = url.replaceAll("'", '').replaceAll('"', '');
    }
    return result;
  }

  Future<String> _fetchText(HttpClient client, Uri uri) async {
    final request = await client.getUrl(uri).timeout(const Duration(seconds: 15));
    request.headers.set(HttpHeaders.userAgentHeader, _androidUserAgent);
    final response = await request.close().timeout(const Duration(seconds: 15));
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('HTTP ${response.statusCode}');
    }
    return body;
  }

  Future<Uint8List> _fetchBytes(HttpClient client, String url) async {
    final uri = Uri.parse(url);
    final request = await client.getUrl(uri).timeout(const Duration(seconds: 15));
    request.headers.set(HttpHeaders.userAgentHeader, _androidUserAgent);
    final response = await request.close().timeout(const Duration(seconds: 20));
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('HTTP ${response.statusCode}');
    }
    final builder = BytesBuilder(copy: false);
    await for (final chunk in response.timeout(const Duration(seconds: 20))) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  String _friendlyError(Object error) {
    if (error is SocketException) return 'No internet connection';
    if (error is TimeoutException) return 'Download timed out';
    if (error is HttpException) return 'Font server unavailable';
    if (error is FormatException) return 'Font is not available for download';
    return 'Could not download font';
  }
}
