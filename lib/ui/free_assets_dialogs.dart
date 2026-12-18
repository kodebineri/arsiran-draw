import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/free_assets.dart';
import '../core/renderer.dart' show paintVectorObject;
import '../core/svg_import.dart';
import '../models/vector.dart';

const _panel = Color(0xFF191C23);
const _accent = Color(0xFF4F7DF3);
const _accentSoft = Color(0xFF7DA2FF);
const _muted = Color(0xFF94A3B8);
const _slate300 = Color(0xFFCBD5E1);

Future<FreeIconSelection?> showFreeIconDialog(
  BuildContext context, {
  FreeAssetService? service,
}) {
  return showDialog<FreeIconSelection>(
    context: context,
    builder: (_) => _FreeIconDialog(service: service ?? FreeAssetService()),
  );
}

Future<FreeImageResult?> showFreeImageDialog(
  BuildContext context, {
  required Future<bool> Function(FreeImageResult image) onInsert,
  FreeAssetService? service,
}) {
  return showDialog<FreeImageResult>(
    context: context,
    builder: (_) => _FreeImageDialog(
      service: service ?? FreeAssetService(),
      onInsert: onInsert,
    ),
  );
}

class _FreeIconDialog extends StatefulWidget {
  const _FreeIconDialog({required this.service});

  final FreeAssetService service;

  @override
  State<_FreeIconDialog> createState() => _FreeIconDialogState();
}

class _FreeIconDialogState extends State<_FreeIconDialog> {
  final TextEditingController _search = TextEditingController(text: 'star');
  String? _prefix;
  List<FreeIconResult> _results = [];
  FreeIconResult? _selected;
  String? _error;
  bool _loading = false;
  bool _inserting = false;
  int _requestId = 0;
  final Map<String, Future<List<VectorObject>>> _previewCache = {};

  Future<List<VectorObject>> _loadIconPreview(FreeIconResult icon) {
    return _previewCache.putIfAbsent(icon.id, () async {
      final svg = await widget.service.fetchIconSvg(icon);
      return svgToVectorObjects(
        svg,
        name: icon.label,
        layerId: 'preview',
        baseStyle: const ObjectStyle(
          fillColor: '#E2E8F0',
          fillOpacity: 1,
          strokeEnabled: true,
          strokeColor: '#E2E8F0',
          strokeWidth: 1,
          strokeOpacity: 1,
          opacity: 1,
        ),
        targetSize: 32,
        center: const Point(24, 24),
      );
    });
  }

  static const _sources = <(String?, String)>[
    (null, 'All'),
    ('lucide', 'Lucide'),
    ('material-symbols', 'Material'),
    ('tabler', 'Tabler'),
    ('mdi', 'MDI'),
    ('fa6-solid', 'Font Awesome'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _runSearch();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _runSearch() async {
    final query = _search.text.trim();
    if (query.isEmpty) {
      setState(() {
        _error = 'Enter a keyword to search icons';
        _results = [];
        _selected = null;
      });
      return;
    }
    final id = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
      _selected = null;
    });
    try {
      final results = await widget.service.searchIcons(query, prefix: _prefix);
      if (!mounted || id != _requestId) return;
      setState(() {
        _results = results;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || id != _requestId) return;
      setState(() {
        _loading = false;
        _results = [];
        _error = 'Could not load icons. Check your internet connection.';
      });
    }
  }

  Future<void> _insertSelected() async {
    final selected = _selected;
    if (selected == null || _inserting) return;
    setState(() {
      _inserting = true;
      _error = null;
    });
    try {
      final svg = await widget.service.fetchIconSvg(selected);
      if (!mounted) return;
      Navigator.of(context).pop(
        FreeIconSelection(label: selected.label, svg: svg),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _inserting = false;
        _error = 'Could not download this icon. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final view = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(18),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 760,
          maxHeight: (view.height * 0.86).clamp(320.0, 720.0),
        ),
        child: Container(
          decoration: BoxDecoration(
            color: _panel,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0x1FFFFFFF)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 10, 10),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.shapes,
                      size: 18,
                      color: _accentSoft,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Insert Free Vector Icon',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              fontFamily: 'Plus Jakarta Sans',
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Free icon sets via Iconify — Lucide, Material, Tabler, Font Awesome & more',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: _muted,
                              fontFamily: 'Plus Jakarta Sans',
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('free-icon-close'),
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        LucideIcons.x,
                        size: 18,
                        color: _slate300,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: _SearchRow(
                  controller: _search,
                  fieldKey: const ValueKey('free-icon-search'),
                  buttonKey: const ValueKey('free-icon-search-button'),
                  hint: 'Search icons (star, home, arrow, heart...)',
                  onSearch: _runSearch,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 34,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  children: [
                    for (final (prefix, label) in _sources) ...[
                      _SourceChip(
                        key: ValueKey('free-icon-source-${prefix ?? 'all'}'),
                        label: label,
                        active: _prefix == prefix,
                        onTap: () {
                          if (_prefix == prefix) return;
                          setState(() => _prefix = prefix);
                          _runSearch();
                        },
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: _buildBody(),
              ),
              if (_error != null && _results.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Text(
                    _error!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFFFDA4AF),
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 14, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _selected == null
                            ? 'Select an icon to insert'
                            : '${_selected!.prefix} · ${_selected!.label}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _selected == null ? _muted : _slate300,
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _DialogButton(
                      label: 'Cancel',
                      onTap: _inserting
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 8),
                    _DialogButton(
                      key: const ValueKey('free-icon-insert'),
                      label: _inserting ? 'Downloading…' : 'Insert Icon',
                      primary: true,
                      icon: LucideIcons.plus,
                      onTap: _selected == null || _inserting
                          ? null
                          : _insertSelected,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      );
    }
    if (_error != null && _results.isEmpty) {
      return _EmptyState(
        icon: LucideIcons.cloudOff,
        text: _error!,
        actionLabel: 'Retry',
        onAction: _runSearch,
      );
    }
    if (_results.isEmpty) {
      return const _EmptyState(
        icon: LucideIcons.searchX,
        text: 'No icons found. Try another keyword or source.',
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 620 ? 6 : 4;
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(18, 2, 18, 10),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.86,
          ),
          itemCount: _results.length,
          itemBuilder: (context, index) {
            final icon = _results[index];
            final selected = _selected?.id == icon.id;
            return InkWell(
              key: ValueKey('free-icon-${icon.id}'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _selected = icon),
              child: Container(
                padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0x334F7DF3)
                      : const Color(0x0DFFFFFF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: selected
                        ? const Color(0xFF7DA2FF)
                        : const Color(0x1AFFFFFF),
                    width: selected ? 1.5 : 1,
                  ),
                ),
                child: Column(
                  children: [
                    Expanded(
                      child: _SvgIconPreview(
                        preview: _loadIconPreview(icon),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      icon.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                        color: selected ? Colors.white : _slate300,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _SvgIconPreview extends StatelessWidget {
  const _SvgIconPreview({required this.preview});

  final Future<List<VectorObject>> preview;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<VectorObject>>(
      future: preview,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        final objects = snapshot.data;
        if (snapshot.hasError || objects == null || objects.isEmpty) {
          return const Center(
            child: Icon(
              LucideIcons.imageOff,
              size: 24,
              color: _muted,
            ),
          );
        }
        return Center(
          child: SizedBox(
            width: 48,
            height: 48,
            child: CustomPaint(
              painter: _SvgIconPreviewPainter(objects),
            ),
          ),
        );
      },
    );
  }
}

class _SvgIconPreviewPainter extends CustomPainter {
  const _SvgIconPreviewPainter(this.objects);

  final List<VectorObject> objects;

  @override
  void paint(Canvas canvas, Size size) {
    for (final obj in objects) {
      paintVectorObject(canvas, obj);
    }
  }

  @override
  bool shouldRepaint(_SvgIconPreviewPainter oldDelegate) =>
      oldDelegate.objects != objects;
}

class _FreeImageDialog extends StatefulWidget {
  const _FreeImageDialog({required this.service, required this.onInsert});

  final FreeAssetService service;
  final Future<bool> Function(FreeImageResult image) onInsert;

  @override
  State<_FreeImageDialog> createState() => _FreeImageDialogState();
}

class _FreeImageDialogState extends State<_FreeImageDialog> {
  final TextEditingController _search = TextEditingController(text: 'nature');
  FreeImageProvider _provider = FreeImageProvider.openverse;
  List<FreeImageResult> _results = [];
  FreeImageResult? _selected;
  String? _error;
  bool _loading = false;
  bool _inserting = false;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadImages();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadImages() async {
    final id = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
      _selected = null;
    });
    try {
      final results = await widget.service.searchImages(
        _search.text,
        provider: _provider,
      );
      if (!mounted || id != _requestId) return;
      setState(() {
        _results = results;
        _loading = false;
        if (results.isEmpty) {
          _error = 'No images found. Try another keyword or source.';
        }
      });
    } catch (_) {
      if (!mounted || id != _requestId) return;
      setState(() {
        _loading = false;
        _results = [];
        _error = 'Could not load images. Check your internet connection.';
      });
    }
  }

  Future<void> _insertSelected() async {
    final selected = _selected;
    if (selected == null || _inserting) return;
    setState(() {
      _inserting = true;
      _error = null;
    });
    try {
      final ok = await widget.onInsert(selected);
      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pop(selected);
        return;
      }
      setState(() {
        _inserting = false;
        _error = 'Could not insert image. Check your connection and try again.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _inserting = false;
        _error = 'Could not insert image. Check your connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final view = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(18),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 760,
          maxHeight: (view.height * 0.86).clamp(340.0, 720.0),
        ),
        child: Container(
          decoration: BoxDecoration(
            color: _panel,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0x1FFFFFFF)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 10, 8),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.imageDown,
                      size: 18,
                      color: _accentSoft,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Insert Free Image',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              fontFamily: 'Plus Jakarta Sans',
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Search free photos from Openverse or browse free Unsplash photos via Picsum',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: _muted,
                              fontFamily: 'Plus Jakarta Sans',
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('free-image-close'),
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        LucideIcons.x,
                        size: 18,
                        color: _slate300,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  children: [
                    for (final provider in FreeImageProvider.values) ...[
                      Expanded(
                        child: _ProviderChip(
                          key: ValueKey(
                            'free-image-provider-${provider.name}',
                          ),
                          provider: provider,
                          active: _provider == provider,
                          onTap: () {
                            if (_provider == provider || _inserting) return;
                            setState(() => _provider = provider);
                            _loadImages();
                          },
                        ),
                      ),
                      if (provider != FreeImageProvider.values.last)
                        const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: _provider == FreeImageProvider.picsum
                    ? Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Showing free Unsplash photos via Picsum. Keyword search is not available for this source.',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: _muted,
                                fontFamily: 'Plus Jakarta Sans',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _DialogButton(
                            key: const ValueKey('free-image-refresh'),
                            label: 'Refresh',
                            icon: LucideIcons.refreshCw,
                            onTap: _loading ? null : _loadImages,
                          ),
                        ],
                      )
                    : _SearchRow(
                        controller: _search,
                        fieldKey: const ValueKey('free-image-search'),
                        buttonKey: const ValueKey('free-image-search-button'),
                        hint: 'Search free photos (nature, city, coffee...)',
                        onSearch: _loadImages,
                      ),
              ),
              const SizedBox(height: 10),
              Expanded(child: _buildBody()),
              if (_error != null && _results.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
                  child: Text(
                    _error!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFFFDA4AF),
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 14, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _selected == null
                            ? 'Tap a photo to select it'
                            : _selected!.creditLine,
                        key: const ValueKey('free-image-credit'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: _selected == null ? _muted : _slate300,
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _DialogButton(
                      label: 'Cancel',
                      onTap: _inserting
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 8),
                    _DialogButton(
                      key: const ValueKey('free-image-insert'),
                      label: _inserting ? 'Inserting…' : 'Insert Photo',
                      primary: true,
                      icon: LucideIcons.plus,
                      onTap: _selected == null || _inserting
                          ? null
                          : _insertSelected,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      );
    }
    if (_error != null && _results.isEmpty) {
      return _EmptyState(
        icon: LucideIcons.imageOff,
        text: _error!,
        actionLabel: 'Retry',
        onAction: _loadImages,
      );
    }
    if (_results.isEmpty) {
      return const _EmptyState(
        icon: LucideIcons.imageOff,
        text: 'No photos found. Try another keyword.',
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 640 ? 3 : 2;
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.08,
          ),
          itemCount: _results.length,
          itemBuilder: (context, index) {
            final image = _results[index];
            final selected = _selected?.id == image.id;
            return InkWell(
              key: ValueKey('free-image-${image.id}'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _selected = image),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: const Color(0x0DFFFFFF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: selected
                        ? const Color(0xFF7DA2FF)
                        : const Color(0x1AFFFFFF),
                    width: selected ? 1.8 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.network(
                            image.thumbnailUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const ColoredBox(
                              color: Color(0x22000000),
                              child: Center(
                                child: Icon(
                                  LucideIcons.imageOff,
                                  size: 26,
                                  color: _muted,
                                ),
                              ),
                            ),
                          ),
                          if (selected)
                            Positioned(
                              top: 6,
                              right: 6,
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: const BoxDecoration(
                                  color: _accent,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  LucideIcons.check,
                                  size: 13,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 8, 7),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            image.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: _slate300,
                              fontFamily: 'Plus Jakarta Sans',
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            [
                              if (image.creator.isNotEmpty) image.creator,
                              image.license,
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              color: _muted,
                              fontFamily: 'Plus Jakarta Sans',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _SearchRow extends StatelessWidget {
  const _SearchRow({
    required this.controller,
    required this.fieldKey,
    required this.buttonKey,
    required this.hint,
    required this.onSearch,
  });

  final TextEditingController controller;
  final Key fieldKey;
  final Key buttonKey;
  final String hint;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0x14FFFFFF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0x1FFFFFFF)),
            ),
            child: Row(
              children: [
                const Icon(LucideIcons.search, size: 15, color: _muted),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: fieldKey,
                    controller: controller,
                    onSubmitted: (_) => onSearch(),
                    textInputAction: TextInputAction.search,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: _slate300,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: hint,
                      hintStyle: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF64748B),
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        _DialogButton(
          key: buttonKey,
          label: 'Search',
          icon: LucideIcons.search,
          primary: true,
          onTap: onSearch,
        ),
      ],
    );
  }
}

class _SourceChip extends StatelessWidget {
  const _SourceChip({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? _accent : const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? _accent : const Color(0x1FFFFFFF),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: active ? Colors.white : _slate300,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
      ),
    );
  }
}

class _ProviderChip extends StatelessWidget {
  const _ProviderChip({
    super.key,
    required this.provider,
    required this.active,
    required this.onTap,
  });

  final FreeImageProvider provider;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: active ? const Color(0x334F7DF3) : const Color(0x0DFFFFff),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? const Color(0xFF7DA2FF) : const Color(0x1AFFFFFF),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              provider.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: active ? Colors.white : _slate300,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
            const SizedBox(height: 2),
            Text(
              provider.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 9.5,
                height: 1.25,
                color: _muted,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 30, color: const Color(0xFF64748B)),
            const SizedBox(height: 10),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: _muted,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 12),
              _DialogButton(label: actionLabel!, onTap: onAction),
            ],
          ],
        ),
      ),
    );
  }
}

class _DialogButton extends StatelessWidget {
  const _DialogButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.primary = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return Opacity(
      opacity: disabled ? 0.4 : 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: primary ? _accent : const Color(0x14FFFFFF),
            borderRadius: BorderRadius.circular(12),
            border: primary ? null : Border.all(color: const Color(0x1AFFFFFF)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 15,
                  color: primary ? Colors.white : _accentSoft,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: primary ? Colors.white : _slate300,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
