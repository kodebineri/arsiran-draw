import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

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

  static const String _fontsRootName = 'kromia_fonts';
  static const String _androidUserAgent =
      'Mozilla/5.0 (Linux; U; Android 2.2; en-us; Nexus One Build/FRF91) '
      'AppleWebKit/533.1 (KHTML, like Gecko) Version/4.0 Mobile Safari/533.1';
  static const List<int> _requestedWeights = [400, 500, 600, 700];

  Directory? _root;
  bool _initialized = false;
  final Set<String> _downloaded = {};
  final Set<String> _downloading = {};
  final Map<String, String> _errors = {};
  final List<FontCatalogEntry> _customFonts = [];

  late final List<FontCatalogEntry> bundledFonts = [
    for (final option in studioFonts)
      FontCatalogEntry(
        name: option.label,
        category: _bundledCategories[option.label] ?? FontCategory.sans,
        bundledFamily: option.family,
      ),
  ];

  List<FontCatalogEntry> get allFonts =>
      [...bundledFonts, ..._customFonts, ...downloadableFontCatalog];

  List<FontCatalogEntry> get customFonts => List.unmodifiable(_customFonts);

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

    final loader = FontLoader(cleanName);
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
    try {
      await loader.load();
    } catch (_) {
      throw const FormatException('Could not read this font file');
    }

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
