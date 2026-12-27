import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:arsiran_draw/core/color_palette.dart' show hexFromColor;
import 'package:arsiran_draw/core/free_assets.dart';
import 'package:arsiran_draw/core/group_mask.dart';
import 'package:arsiran_draw/core/project_store.dart';
import 'package:arsiran_draw/core/settings_store.dart';
import 'package:arsiran_draw/core/svg_import.dart';
import 'package:arsiran_draw/models/vector.dart';
import 'package:arsiran_draw/state/studio_controller.dart';
import 'package:arsiran_draw/ui/app_palette.dart';
import 'package:arsiran_draw/ui/free_assets_dialogs.dart';
import 'package:material_ui/material_ui.dart';

class _MemoryProjectStore extends ProjectStore {
  List<SavedProject> projects = [];

  @override
  Future<List<SavedProject>> loadSavedProjects() async =>
      List<SavedProject>.from(projects);

  @override
  Future<void> persistSavedProjects(List<SavedProject> next) async {
    projects = List<SavedProject>.from(next);
  }
}

class _FakeAssetService extends FreeAssetService {
  _FakeAssetService({
    this.icons = const [],
    this.images = const [],
    this.vectors = const [],
  });

  final List<FreeIconResult> icons;
  final List<FreeImageResult> images;
  final List<FreeVectorResult> vectors;
  Uint8List? bytes;
  int imageCalls = 0;
  int vectorFetchCalls = 0;
  int vectorFetchFailures = 0;
  FreeImageProvider? lastProvider;
  String? lastQuery;

  @override
  Future<Uint8List> fetchBytes(String url) async => bytes ?? Uint8List(0);

  @override
  Future<List<FreeIconResult>> searchIcons(
    String query, {
    String? prefix,
    int limit = 36,
  }) async {
    lastQuery = query;
    return icons
        .where((icon) => prefix == null || icon.prefix == prefix)
        .toList();
  }

  @override
  Future<String> fetchIconSvg(FreeIconResult icon) async => _houseSvg;

  @override
  Future<List<FreeVectorResult>> searchVectors(
    String query, {
    int page = 1,
    int pageSize = 24,
  }) async {
    lastQuery = query;
    return vectors;
  }

  @override
  Future<String> fetchVectorSvg(FreeVectorResult vector) async {
    vectorFetchCalls++;
    if (vectorFetchCalls <= vectorFetchFailures) {
      throw const HttpException('Temporary failure');
    }
    return _vectorSvg;
  }

  @override
  Future<List<FreeImageResult>> searchImages(
    String query, {
    FreeImageProvider provider = FreeImageProvider.openverse,
    int page = 1,
    int pageSize = 24,
  }) async {
    imageCalls++;
    lastProvider = provider;
    lastQuery = query;
    return images.where((image) => image.provider == provider).toList();
  }
}

const _houseSvg =
    '<svg xmlns="http://www.w3.org/2000/svg" width="1em" height="1em" viewBox="0 0 24 24">'
    '<g fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="2">'
    '<path d="M15 21v-8a1 1 0 0 0-1-1h-4a1 1 0 0 0-1 1v8"/>'
    '<path d="M3 10a2 2 0 0 1 .709-1.528l7-6a2 2 0 0 1 2.582 0l7 6A2 2 0 0 1 21 10v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>'
    '</g></svg>';

const _solidStarSvg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
    '<path fill="currentColor" d="M12 2l3 7h7l-5.5 4.5L18 21l-6-4-6 4 1.5-7.5L2 9h7z"/>'
    '</svg>';

const _vectorSvg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 80">'
    '<rect x="10" y="45" width="80" height="25" fill="#4F7DF3"/>'
    '<circle cx="50" cy="30" r="18" fill="#F97316"/>'
    '</svg>';

const _openverseImage = FreeImageResult(
  id: 'ov-1',
  title: 'Green Hills',
  creator: 'Alice',
  license: 'CC BY 4.0',
  licenseUrl: 'https://creativecommons.org/licenses/by/4.0/',
  sourceUrl: 'https://example.com/ov-1',
  imageUrl: 'https://example.com/ov-1.jpg',
  thumbnailUrl: 'https://example.com/ov-1-thumb.jpg',
  provider: FreeImageProvider.openverse,
);

const _picsumImage = FreeImageResult(
  id: 'picsum-7',
  title: 'Unsplash photo #7',
  creator: 'Bob',
  license: 'Unsplash License',
  licenseUrl: 'https://unsplash.com/license',
  sourceUrl: 'https://unsplash.com/photos/abc',
  imageUrl: 'https://picsum.photos/id/7/1280/800',
  thumbnailUrl: 'https://picsum.photos/id/7/400/250',
  provider: FreeImageProvider.picsum,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('svg importer converts stroke icons with arcs into vector paths', () {
    final objects = svgToVectorObjects(
      _houseSvg,
      name: 'house',
      layerId: 'layer-1',
      baseStyle: const ObjectStyle(fillColor: '#F97316'),
      targetSize: 160,
      center: const Point(400, 300),
    );
    expect(objects.length, 2);
    for (final obj in objects) {
      final path = obj as PathObject;
      expect(path.nodes.length, greaterThanOrEqualTo(3));
      expect(path.style.strokeEnabled, isTrue);
      expect(path.style.fillEnabled, isFalse);
      expect(path.style.strokeColor, '#F97316');
      expect(path.style.strokeWidth, greaterThan(2));
    }
    final bounds = _combinedPathBounds(objects);
    expect(
      bounds.width > bounds.height ? bounds.width : bounds.height,
      closeTo(160, 1.5),
    );
    expect(bounds.centerX, closeTo(400, 0.5));
    expect(bounds.centerY, closeTo(300, 0.5));
  });

  test('svg importer converts filled icons', () {
    final objects = svgToVectorObjects(
      _solidStarSvg,
      name: 'star',
      layerId: 'layer-1',
      baseStyle: const ObjectStyle(fillColor: '#22D3EE'),
      targetSize: 120,
      center: const Point(200, 150),
    );
    expect(objects.length, 1);
    final path = objects.single as PathObject;
    expect(path.closed, isTrue);
    expect(path.style.fillEnabled, isTrue);
    expect(path.style.fillColor, '#22D3EE');
    expect(path.style.strokeEnabled, isFalse);
    expect(path.nodes.length, greaterThanOrEqualTo(4));
  });

  test('openverse vector search parsing keeps only SVG results', () {
    final service = FreeAssetService();
    const payload = '''
{"results":[
  {
    "id":"vec-1",
    "title":"Mountain Scene",
    "url":"https://example.com/mountain.svg",
    "filetype":"svg",
    "creator":"Ann",
    "license":"by",
    "license_version":"4.0",
    "license_url":"https://creativecommons.org/licenses/by/4.0/",
    "foreign_landing_url":"https://example.com/mountain",
    "thumbnail":"https://example.com/mountain-thumb.png"
  },
  {
    "id":"photo-1",
    "title":"Not a vector",
    "url":"https://example.com/photo.jpg",
    "filetype":"jpg"
  }
]}''';
    final vectors = service.parseVectorSearchResults(payload);
    expect(vectors.length, 1);
    expect(vectors.single.id, 'vec-1');
    expect(vectors.single.title, 'Mountain Scene');
    expect(vectors.single.creator, 'Ann');
    expect(vectors.single.license, 'BY 4.0');
    expect(vectors.single.svgUrl, 'https://example.com/mountain.svg');
    expect(vectors.single.thumbnailUrl, 'https://example.com/mountain-thumb.png');
  });

  test('controller inserts a multi-color SVG design as grouped vectors',
      () async {
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Vector Design Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.insertSvgVector(_vectorSvg, name: 'Mountain Scene');
    final paths = controller.doc.objects.whereType<PathObject>().toList();
    expect(paths.length, 2);
    expect(
      paths.map((p) => p.style.fillColor.toUpperCase()),
      containsAll(['#4F7DF3', '#F97316']),
    );
    final group = controller.doc.objects.whereType<GroupObject>().single;
    expect(group.name, 'Mountain Scene');
    expect(controller.selectedObjectIds, [group.id]);
    for (final path in paths) {
      expect(path.groupParentId, group.id);
    }
    expect(controller.historyPast, isNotEmpty);
  });

  test('controller inserts icon as grouped vector objects', () async {
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Icon Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    controller.insertSvgIcon(_houseSvg, name: 'house');
    expect(controller.doc.objects.whereType<PathObject>().length, 2);
    final group = controller.doc.objects.whereType<GroupObject>().single;
    expect(group.name, 'house');
    expect(controller.selectedObjectIds, [group.id]);
    for (final path in controller.doc.objects.whereType<PathObject>()) {
      expect(path.groupParentId, group.id);
    }
    expect(controller.historyPast, isNotEmpty);
  });

  test('controller inserts downloaded image bytes as ImageObject', () async {
    final pngBytes = Uint8List.fromList(img.encodePng(img.Image(width: 1, height: 1)));
    final service = _FakeAssetService()..bytes = pngBytes;
    final controller = StudioController(
      store: _MemoryProjectStore(),
      assetService: service,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Image Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    final ok = await controller.insertImageFromUrl(
      'https://example.com/pixel.png',
      'Pixel',
    );
    expect(ok, isTrue);
    expect(controller.doc.objects.whereType<ImageObject>().length, 1);
    final image = controller.doc.objects.whereType<ImageObject>().single;
    expect(image.name, 'Pixel');
    expect(image.src, startsWith('data:image/png;base64,'));
  });

  test('vector license attribution captions require credit only when needed', () {
    const ccBy = FreeVectorResult(
      id: 'vec-1',
      title: 'Mountain Scene',
      creator: 'Ann',
      license: 'CC BY 4.0',
      licenseUrl: 'https://creativecommons.org/licenses/by/4.0/',
      sourceUrl: 'https://example.com/mountain',
      svgUrl: 'https://example.com/mountain.svg',
    );
    expect(ccBy.requiresAttribution, isTrue);
    expect(ccBy.attributionCaption, contains('Mountain Scene'));
    expect(ccBy.attributionCaption, contains('CC BY 4.0'));

    const cc0 = FreeVectorResult(
      id: 'vec-2',
      title: 'Public Domain Shape',
      creator: '',
      license: 'CC0 1.0',
      licenseUrl: 'https://creativecommons.org/publicdomain/zero/1.0/',
      sourceUrl: '',
      svgUrl: 'https://example.com/shape.svg',
    );
    expect(cc0.requiresAttribution, isFalse);
    expect(cc0.attributionCaption, isNull);

    expect(_openverseImage.requiresAttribution, isTrue);
    expect(_openverseImage.attributionCaption, contains('Green Hills'));
    expect(_picsumImage.requiresAttribution, isFalse);
    expect(_picsumImage.attributionCaption, isNull);
    expect(licenseRequiresAttribution('Public Domain Mark 1.0'), isFalse);
  });

  test('controller inserts vector with framed credit caption', () async {
    final controller = StudioController(store: _MemoryProjectStore());
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Vector Caption Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    const credit = 'Mountain Scene by Ann - CC BY 4.0';
    controller.insertSvgVector(
      _vectorSvg,
      name: 'Mountain Scene',
      creditLine: credit,
      attribution: const AssetAttribution(
        id: '',
        creditLine: credit,
        title: 'Mountain Scene',
        creator: 'Ann',
        license: 'CC BY 4.0',
        licenseUrl: 'https://creativecommons.org/licenses/by/4.0/',
        sourceUrl: 'https://example.com/mountain',
        kind: 'vector',
      ),
    );
    final group = controller.doc.objects.whereType<GroupObject>().single;
    final caption = controller.doc.objects.whereType<TextObject>().single;
    expect(caption.textMode, TextMode.frame);
    expect(caption.content, credit);
    expect(caption.name, 'Credit Caption');
    expect(caption.frameFillEnabled, isTrue);
    expect(caption.frameStrokeEnabled, isTrue);
    final groupBounds =
        getEffectiveObjectBounds(group, controller.doc.objects);
    expect(caption.y, greaterThanOrEqualTo(groupBounds.bottom));
    expect(caption.x, closeTo(groupBounds.centerX - caption.width / 2, 1));
    expect(controller.selectedObjectIds, [group.id]);
    expect(controller.historyPast.length, 1);
    expect(controller.doc.attributions.length, 1);
    final record = controller.doc.attributions.single;
    expect(record.id, startsWith('attr_'));
    expect(record.creditLine, credit);
    expect(record.title, 'Mountain Scene');
    expect(record.creator, 'Ann');
    expect(record.license, 'CC BY 4.0');
    expect(record.licenseUrl, 'https://creativecommons.org/licenses/by/4.0/');
    expect(record.sourceUrl, 'https://example.com/mountain');
    expect(record.kind, 'vector');
    expect(record.pageId, controller.doc.activePage.id);
    expect(record.objectId, group.id);
    final restored = VectorDocument.fromJson(controller.doc.toJson());
    expect(restored.attributions.single.title, 'Mountain Scene');
    expect(restored.attributions.single.objectId, group.id);
  });

  test('controller inserts image with framed credit caption', () async {
    final pngBytes =
        Uint8List.fromList(img.encodePng(img.Image(width: 2, height: 2)));
    final service = _FakeAssetService()..bytes = pngBytes;
    final controller = StudioController(
      store: _MemoryProjectStore(),
      assetService: service,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.createCustomProject(
      name: 'Image Caption Test',
      width: 800,
      height: 600,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    );
    const credit = 'Green Hills by Alice - CC BY 4.0';
    final ok = await controller.insertImageFromUrl(
      'https://example.com/hills.png',
      'Green Hills',
      creditLine: credit,
      attribution: const AssetAttribution(
        id: '',
        creditLine: credit,
        title: 'Green Hills',
        creator: 'Alice',
        license: 'CC BY 4.0',
        licenseUrl: 'https://creativecommons.org/licenses/by/4.0/',
        sourceUrl: 'https://example.com/green-hills',
        kind: 'image',
      ),
    );
    expect(ok, isTrue);
    final image = controller.doc.objects.whereType<ImageObject>().single;
    final caption = controller.doc.objects.whereType<TextObject>().single;
    expect(caption.textMode, TextMode.frame);
    expect(caption.content, credit);
    expect(caption.y, greaterThanOrEqualTo(image.y + image.height));
    expect(controller.selectedObjectIds, [image.id]);
    expect(controller.historyPast.length, 1);
    final record = controller.doc.attributions.single;
    expect(record.title, 'Green Hills');
    expect(record.creator, 'Alice');
    expect(record.kind, 'image');
    expect(record.objectId, image.id);
    expect(record.pageId, controller.doc.activePage.id);
  });

  testWidgets('free icon dialog searches, selects and returns SVG',
      (tester) async {
    final service = _FakeAssetService(icons: const [
      FreeIconResult(id: 'lucide:house', prefix: 'lucide', name: 'house'),
      FreeIconResult(id: 'mdi:home', prefix: 'mdi', name: 'home'),
    ]);
    FreeIconSelection? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  picked = await showFreeIconDialog(context, service: service);
                },
                child: const Text('Open Icons'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Icons'));
    await tester.pumpAndSettle();
    expect(find.text('Insert Free Asset'), findsOneWidget);
    expect(find.byKey(const ValueKey('free-asset-tab-icons')), findsOneWidget);
    expect(find.byKey(const ValueKey('free-icon-lucide:house')), findsOneWidget);
    // Preview tiles render converted SVG paths, not raster Image.network.
    expect(find.byType(Image), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('free-icon-search')),
      'home',
    );
    await tester.tap(find.byKey(const ValueKey('free-icon-search-button')));
    await tester.pumpAndSettle();
    expect(service.lastQuery, 'home');

    await tester.tap(find.byKey(const ValueKey('free-icon-source-lucide')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('free-icon-mdi:home')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('free-icon-lucide:house')));
    await tester.pump();
    expect(find.text('lucide · house'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('free-icon-insert')));
    await tester.pumpAndSettle();
    expect(picked, isNotNull);
    expect(picked!.label, 'house');
    expect(picked!.svg, contains('<svg'));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('free icon previews adapt contrast to frosted glass themes',
      (tester) async {
    addTearDown(() {
      ArsiranPalette.setThemePreference(AppThemePreference.system);
      ArsiranPalette.setBrightness(Brightness.dark);
      ArsiranPalette.setAccentHex(null);
    });
    final service = _FakeAssetService(icons: const [
      FreeIconResult(id: 'lucide:house', prefix: 'lucide', name: 'house'),
    ]);
    for (final preference in [
      AppThemePreference.liquidLight,
      AppThemePreference.liquidDark,
    ]) {
      final dark = preference == AppThemePreference.liquidDark;
      ArsiranPalette.setThemePreference(preference);
      ArsiranPalette.setBrightness(
        dark ? Brightness.dark : Brightness.light,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            brightness: dark ? Brightness.dark : Brightness.light,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () =>
                      showFreeIconDialog(context, service: service),
                  child: const Text('Open Frosted Icons'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Frosted Icons'));
      await tester.pumpAndSettle();
      final tile = find.byKey(const ValueKey('free-icon-lucide:house'));
      expect(tile, findsOneWidget);

      List<VectorObject>? previewObjects;
      for (final paint in tester.widgetList<CustomPaint>(
        find.descendant(of: tile, matching: find.byType(CustomPaint)),
      )) {
        final painter = paint.painter;
        if (painter == null) continue;
        try {
          final dynamic dynamicPainter = painter;
          final value = dynamicPainter.objects;
          if (value is List<VectorObject> && value.isNotEmpty) {
            previewObjects = value;
            break;
          }
        } catch (_) {
          // Ignore non-icon painters.
        }
      }
      expect(previewObjects, isNotNull);
      final expectedInk = hexFromColor(
        ArsiranPalette.adapt(const Color(0xFFE2E8F0)),
      );
      final style = previewObjects!.first.style;
      expect(style.fillColor.toUpperCase(), expectedInk);
      expect(style.strokeColor.toUpperCase(), expectedInk);
      expect(expectedInk, isNot('#E2E8F0'));

      await tester.tap(find.byKey(const ValueKey('free-asset-close')));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('unified free asset dialog switches between icons, vectors and images',
      (tester) async {
    final service = _FakeAssetService(
      icons: const [
        FreeIconResult(id: 'lucide:house', prefix: 'lucide', name: 'house'),
      ],
      vectors: const [
        FreeVectorResult(
          id: 'vec-1',
          title: 'Mountain Scene',
          creator: 'Ann',
          license: 'CC BY 4.0',
          licenseUrl: '',
          sourceUrl: '',
          svgUrl: 'https://example.com/mountain.svg',
        ),
      ],
      images: const [_openverseImage],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showFreeAssetDialog(
                  context,
                  service: service,
                ),
                child: const Text('Open Free Assets'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Free Assets'));
    await tester.pumpAndSettle();
    expect(find.text('Insert Free Asset'), findsOneWidget);
    expect(find.text('Free Icons'), findsOneWidget);
    expect(find.text('Vector Designs'), findsOneWidget);
    expect(find.text('Free Images'), findsOneWidget);
    expect(find.byKey(const ValueKey('free-icon-search')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('free-asset-tab-vectors')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('free-vector-search')), findsOneWidget);
    expect(find.byKey(const ValueKey('free-vector-vec-1')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('free-asset-tab-images')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('free-image-ov-1')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('free-image-provider-picsum')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('free-asset-network-disclosure')),
      findsOneWidget,
    );
    expect(find.textContaining('Iconify'), findsWidgets);
    expect(find.textContaining('Openverse'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('free-asset-privacy-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('privacy-dialog')), findsOneWidget);
    expect(find.byKey(const ValueKey('privacy-dialog-title')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('privacy-close')));
    await tester.pumpAndSettle();
    expect(find.text('Insert Free Asset'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('free-asset-close')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('free vector dialog searches, previews and returns SVG design',
      (tester) async {
    final service = _FakeAssetService(vectors: const [
      FreeVectorResult(
        id: 'vec-1',
        title: 'Mountain Scene',
        creator: 'Ann',
        license: 'CC BY 4.0',
        licenseUrl: 'https://creativecommons.org/licenses/by/4.0/',
        sourceUrl: 'https://example.com/mountain',
        svgUrl: 'https://example.com/mountain.svg',
      ),
    ]);
    FreeVectorSelection? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  picked = await showFreeVectorDialog(
                    context,
                    service: service,
                  );
                },
                child: const Text('Open Vectors'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Vectors'));
    await tester.pumpAndSettle();
    expect(find.text('Insert Free Asset'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('free-asset-tab-vectors')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('free-vector-vec-1')), findsOneWidget);
    expect(find.byType(Image), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('free-vector-search')),
      'robot',
    );
    await tester.tap(find.byKey(const ValueKey('free-vector-search-button')));
    await tester.pumpAndSettle();
    expect(service.lastQuery, 'robot');

    await tester.tap(find.byKey(const ValueKey('free-vector-vec-1')));
    await tester.pump();
    expect(find.textContaining('Mountain Scene'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('free-vector-insert')));
    await tester.pumpAndSettle();
    expect(picked, isNotNull);
    expect(picked!.label, 'Mountain Scene');
    expect(picked!.svg, contains('<svg'));
    expect(picked!.creditLine, contains('Mountain Scene'));
    expect(picked!.creditLine, contains('CC BY 4.0'));
    expect(picked!.creator, 'Ann');
    expect(picked!.license, 'CC BY 4.0');
    expect(
      picked!.licenseUrl,
      'https://creativecommons.org/licenses/by/4.0/',
    );
    expect(picked!.sourceUrl, 'https://example.com/mountain');
    expect(picked!.fullCreditLine, contains('Mountain Scene'));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('free vector dialog retries failed preview fetch on insert',
      (tester) async {
    final service = _FakeAssetService(
      vectors: const [
        FreeVectorResult(
          id: 'vec-retry',
          title: 'Rooster',
          creator: 'Ann',
          license: 'CC BY 4.0',
          licenseUrl: '',
          sourceUrl: '',
          svgUrl: 'https://example.com/rooster.svg',
        ),
      ],
    )..vectorFetchFailures = 1;
    FreeVectorSelection? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  picked = await showFreeVectorDialog(
                    context,
                    service: service,
                  );
                },
                child: const Text('Open Retry Vectors'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Retry Vectors'));
    await tester.pumpAndSettle();
    expect(service.vectorFetchCalls, 1);
    expect(find.byKey(const ValueKey('free-vector-vec-retry')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('free-vector-vec-retry')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('free-vector-insert')));
    await tester.pumpAndSettle();
    expect(service.vectorFetchCalls, 2);
    expect(picked, isNotNull);
    expect(picked!.label, 'Rooster');
    expect(picked!.svg, contains('<svg'));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('free image dialog switches provider and inserts selected photo',
      (tester) async {
    final service = _FakeAssetService(
      images: const [_openverseImage, _picsumImage],
    );
    FreeImageResult? inserted;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  inserted = await showFreeImageDialog(
                    context,
                    service: service,
                    onInsert: (image) async => true,
                  );
                },
                child: const Text('Open Images'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Images'));
    await tester.pumpAndSettle();
    expect(find.text('Insert Free Asset'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('free-asset-tab-images')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('free-image-ov-1')), findsOneWidget);
    expect(service.lastProvider, FreeImageProvider.openverse);

    await tester.tap(
      find.byKey(const ValueKey('free-image-provider-picsum')),
    );
    await tester.pumpAndSettle();
    expect(service.lastProvider, FreeImageProvider.picsum);
    expect(find.byKey(const ValueKey('free-image-picsum-7')), findsOneWidget);
    expect(find.byKey(const ValueKey('free-image-ov-1')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('free-image-picsum-7')));
    await tester.pump();
    expect(
      find.textContaining('Unsplash photo #7'),
      findsWidgets,
    );
    await tester.tap(find.byKey(const ValueKey('free-image-insert')));
    await tester.pumpAndSettle();
    expect(inserted, isNotNull);
    expect(inserted!.id, 'picsum-7');
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('free asset dialog uses a bottom sheet on portrait phones',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _FakeAssetService(
      icons: const [
        FreeIconResult(id: 'lucide:house', prefix: 'lucide', name: 'house'),
      ],
      vectors: const [
        FreeVectorResult(
          id: 'vec-1',
          title: 'Mountain Scene',
          creator: 'Ann',
          license: 'CC BY 4.0',
          licenseUrl: '',
          sourceUrl: '',
          svgUrl: 'https://example.com/mountain.svg',
        ),
      ],
      images: const [_openverseImage],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () =>
                    showFreeAssetDialog(context, service: service),
                child: const Text('Open Free Assets'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Free Assets'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final sheet = find.byKey(const ValueKey('free-asset-sheet'));
    expect(sheet, findsOneWidget);
    expect(find.byKey(const ValueKey('free-asset-title')), findsOneWidget);
    final sheetRect = tester.getRect(sheet);
    expect(sheetRect.left, closeTo(0, 1));
    expect(sheetRect.right, closeTo(360, 1));
    expect(sheetRect.bottom, closeTo(800, 1));
    expect(sheetRect.top, closeTo(64, 2));
    expect(find.byKey(const ValueKey('free-asset-tab-icons')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('free-asset-tab-vectors')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('free-asset-tab-images')), findsOneWidget);
    expect(find.text('Free Icons'), findsNothing);
    expect(find.byKey(const ValueKey('free-icon-lucide:house')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('free-asset-network-disclosure')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('free-asset-privacy-button')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('free-asset-tab-vectors')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('free-vector-search')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('free-asset-tab-images')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('free-image-search')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('free-asset-close')));
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);

    // Fits a 320dp phone too.
    tester.view.physicalSize = const Size(320, 700);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open Free Assets'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('free-asset-sheet')), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });
}

BoundingBox _combinedPathBounds(List<VectorObject> objects) {
  var minX = double.infinity;
  var minY = double.infinity;
  var maxX = -double.infinity;
  var maxY = -double.infinity;
  for (final obj in objects) {
    final path = obj as PathObject;
    for (final nodes in [
      path.nodes,
      ...path.subpaths.map((s) => s.nodes),
    ]) {
      for (final n in nodes) {
        if (n.x < minX) minX = n.x;
        if (n.y < minY) minY = n.y;
        if (n.x > maxX) maxX = n.x;
        if (n.y > maxY) maxY = n.y;
      }
    }
  }
  return BoundingBox(minX, minY, maxX - minX, maxY - minY);
}
