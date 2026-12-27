import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'app_palette.dart';

import '../core/color_palette.dart' show hexFromColor;
import '../core/free_assets.dart';
import '../core/renderer.dart' show paintVectorObject;
import '../core/svg_import.dart';
import '../models/vector.dart';
import 'phone_sheet.dart';
import 'privacy_dialog.dart';

Color get _accent => ArsiranPalette.adapt(Color(0xFF4F7DF3));
Color get _accentSoft => ArsiranPalette.adapt(Color(0xFF7DA2FF));
Color get _muted => ArsiranPalette.adapt(Color(0xFF94A3B8));
Color get _slate300 => ArsiranPalette.adapt(Color(0xFFCBD5E1));
enum FreeAssetTab { icons, vectors, images }

enum FreeAssetKind { icon, vector, image }

class FreeAssetSelection {
  FreeAssetSelection.icon(FreeIconSelection value)
      : kind = FreeAssetKind.icon,
        icon = value,
        vector = null,
        image = null;

  FreeAssetSelection.vector(FreeVectorSelection value)
      : kind = FreeAssetKind.vector,
        icon = null,
        vector = value,
        image = null;

  FreeAssetSelection.image(FreeImageResult value)
      : kind = FreeAssetKind.image,
        icon = null,
        vector = null,
        image = value;

  final FreeAssetKind kind;
  final FreeIconSelection? icon;
  final FreeVectorSelection? vector;
  final FreeImageResult? image;
}

Future<FreeAssetSelection?> showFreeAssetDialog(
  BuildContext context, {
  FreeAssetService? service,
  FreeAssetTab initialTab = FreeAssetTab.icons,
  List<AssetAttribution> attributions = const [],
}) {
  if (isPhonePortrait(context)) {
    return showPhoneSheet<FreeAssetSelection>(
      context: context,
      heightFactor: 0.92,
      maxHeight: 780,
      builder: (_) => _FreeAssetDialog(
        service: service ?? FreeAssetService(),
        initialTab: initialTab,
        attributions: attributions,
        sheet: true,
      ),
    );
  }
  return showDialog<FreeAssetSelection>(
    context: context,
    builder: (_) => _FreeAssetDialog(
      service: service ?? FreeAssetService(),
      initialTab: initialTab,
      attributions: attributions,
    ),
  );
}

Future<FreeIconSelection?> showFreeIconDialog(
  BuildContext context, {
  FreeAssetService? service,
  List<AssetAttribution> attributions = const [],
}) async {
  final result = await showFreeAssetDialog(
    context,
    service: service,
    initialTab: FreeAssetTab.icons,
    attributions: attributions,
  );
  return result?.icon;
}

Future<FreeVectorSelection?> showFreeVectorDialog(
  BuildContext context, {
  FreeAssetService? service,
  List<AssetAttribution> attributions = const [],
}) async {
  final result = await showFreeAssetDialog(
    context,
    service: service,
    initialTab: FreeAssetTab.vectors,
    attributions: attributions,
  );
  return result?.vector;
}

Future<FreeImageResult?> showFreeImageDialog(
  BuildContext context, {
  required Future<bool> Function(FreeImageResult image) onInsert,
  FreeAssetService? service,
  List<AssetAttribution> attributions = const [],
}) async {
  final result = await showFreeAssetDialog(
    context,
    service: service,
    initialTab: FreeAssetTab.images,
    attributions: attributions,
  );
  final image = result?.image;
  if (image == null) return null;
  final ok = await onInsert(image);
  return ok ? image : null;
}

class _FreeAssetDialog extends StatefulWidget {
  const _FreeAssetDialog({
    required this.service,
    required this.initialTab,
    required this.attributions,
    this.sheet = false,
  });

  final FreeAssetService service;
  final FreeAssetTab initialTab;
  final List<AssetAttribution> attributions;

  /// Renders inside [PhoneSheetScaffold] instead of a centered [Dialog].
  final bool sheet;

  @override
  State<_FreeAssetDialog> createState() => _FreeAssetDialogState();
}

class _FreeAssetDialogState extends State<_FreeAssetDialog> {
  late FreeAssetTab _tab;
  final Set<FreeAssetTab> _visited = {};

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
    _visited.add(_tab);
  }

  void _selectTab(FreeAssetTab tab) {
    if (_tab == tab) return;
    setState(() {
      _tab = tab;
      _visited.add(tab);
    });
  }

  void _finish(FreeAssetSelection selection) {
    Navigator.of(context).pop(selection);
  }

  Widget _buildTabBar({required bool compact}) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 18),
      child: Container(
        padding: EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: ArsiranPalette.adapt(Color(0x66000000)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ArsiranPalette.adapt(Color(0x14FFFFFF))),
        ),
        child: Row(
          children: [
            for (final tab in FreeAssetTab.values)
              Expanded(
                child: _AssetTabButton(
                  key: ValueKey('free-asset-tab-${tab.name}'),
                  tab: tab,
                  label: switch (tab) {
                    FreeAssetTab.icons => compact ? 'Icons' : 'Free Icons',
                    FreeAssetTab.vectors =>
                      compact ? 'Vectors' : 'Vector Designs',
                    FreeAssetTab.images =>
                      compact ? 'Images' : 'Free Images',
                  },
                  icon: switch (tab) {
                    FreeAssetTab.icons => LucideIcons.shapes,
                    FreeAssetTab.vectors => LucideIcons.component,
                    FreeAssetTab.images => LucideIcons.imageDown,
                  },
                  active: _tab == tab,
                  onTap: () => _selectTab(tab),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPanels() {
    return IndexedStack(
      index: _tab.index,
      children: [
        for (final tab in FreeAssetTab.values)
          if (_visited.contains(tab))
            switch (tab) {
              FreeAssetTab.icons => _IconsPanel(
                  service: widget.service,
                  onInsert: (selection) =>
                      _finish(FreeAssetSelection.icon(selection)),
                ),
              FreeAssetTab.vectors => _VectorsPanel(
                  service: widget.service,
                  onInsert: (selection) =>
                      _finish(FreeAssetSelection.vector(selection)),
                ),
              FreeAssetTab.images => _ImagesPanel(
                  service: widget.service,
                  onInsert: (selection) =>
                      _finish(FreeAssetSelection.image(selection)),
                ),
            }
          else
            SizedBox.shrink(),
      ],
    );
  }

  Widget _buildDisclosure({required bool compact}) {
    const text =
        'Results and previews are fetched over the internet from Iconify, Openverse and Picsum. Licensed vectors and images that need credit get a framed credit caption.';
    final privacyButton = InkWell(
      key: const ValueKey('free-asset-privacy-button'),
      onTap: () => showPrivacyPolicyDialog(
        context,
        attributions: widget.attributions,
      ),
      borderRadius: BorderRadius.circular(7),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Text(
          'Privacy & Network',
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: _accentSoft,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
      ),
    );
    if (compact) {
      return Container(
        key: const ValueKey('free-asset-network-disclosure'),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
        decoration: BoxDecoration(
          color: ArsiranPalette.adapt(Color(0x40000000)),
          border: Border(
            top: BorderSide(color: ArsiranPalette.adapt(Color(0x1AFFFFFF))),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(LucideIcons.globe, size: 14, color: _muted),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    text,
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.35,
                      color: _muted,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                ),
              ],
            ),
            Align(alignment: Alignment.centerRight, child: privacyButton),
          ],
        ),
      );
    }
    return Container(
      key: const ValueKey('free-asset-network-disclosure'),
      padding: EdgeInsets.fromLTRB(18, 8, 12, 8),
      decoration: BoxDecoration(
        color: ArsiranPalette.adapt(Color(0x40000000)),
        border: Border(
          top: BorderSide(color: ArsiranPalette.adapt(Color(0x1AFFFFFF))),
        ),
      ),
      child: Row(
        children: [
          Icon(
            LucideIcons.globe,
            size: 14,
            color: _muted,
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                height: 1.35,
                color: _muted,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ),
          SizedBox(width: 8),
          privacyButton,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.sheet) {
      return PhoneSheetScaffold(
        key: const ValueKey('free-asset-sheet'),
        title: 'Insert Free Asset',
        titleKey: const ValueKey('free-asset-title'),
        closeKey: const ValueKey('free-asset-close'),
        onClose: () => Navigator.of(context).pop(),
        body: Column(
          children: [
            SizedBox(height: 10),
            _buildTabBar(compact: true),
            SizedBox(height: 10),
            Expanded(child: _buildPanels()),
            _buildDisclosure(compact: true),
          ],
        ),
      );
    }
    final view = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.all(18),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 840,
          maxHeight: (view.height * 0.9).clamp(360.0, 760.0),
        ),
        child: Container(
          decoration: BoxDecoration(
            color: ArsiranPalette.dialogSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: ArsiranPalette.adapt(Color(0x1FFFFFFF))),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(18, 14, 10, 10),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.boxes,
                      size: 18,
                      color: _accentSoft,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Insert Free Asset',
                            key: ValueKey('free-asset-title'),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: ArsiranPalette.white,
                              fontFamily: 'Plus Jakarta Sans',
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Search free icons, vector designs, and photos in one library',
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
                      key: ValueKey('free-asset-close'),
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(
                        LucideIcons.x,
                        size: 18,
                        color: _slate300,
                      ),
                    ),
                  ],
                ),
              ),
              _buildTabBar(compact: false),
              SizedBox(height: 10),
              Expanded(child: _buildPanels()),
              _buildDisclosure(compact: false),
            ],
          ),
        ),
      ),
    );
  }
}

class _AssetTabButton extends StatelessWidget {
  const _AssetTabButton({
    super.key,
    required this.tab,
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final FreeAssetTab tab;
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        height: 40,
        padding: EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? _accent : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: active ? ArsiranPalette.onAccent : _slate300,
            ),
            SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: active ? ArsiranPalette.onAccent : _slate300,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconsPanel extends StatefulWidget {
  const _IconsPanel({required this.service, required this.onInsert});

  final FreeAssetService service;
  final ValueChanged<FreeIconSelection> onInsert;

  @override
  State<_IconsPanel> createState() => _IconsPanelState();
}

class _IconsPanelState extends State<_IconsPanel> {
  final TextEditingController _search = TextEditingController(text: 'star');
  String? _prefix;
  List<FreeIconResult> _results = [];
  FreeIconResult? _selected;
  String? _error;
  bool _loading = false;
  bool _inserting = false;
  int _requestId = 0;
  final Map<String, Future<List<VectorObject>>> _previewCache = {};

  static final _sources = <(String?, String)>[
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

  Future<List<VectorObject>> _loadIconPreview(FreeIconResult icon) {
    final ink = hexFromColor(ArsiranPalette.adapt(const Color(0xFFE2E8F0)));
    return _previewCache.putIfAbsent('${icon.id}|$ink', () async {
      final svg = await widget.service.fetchIconSvg(icon);
      return svgToVectorObjects(
        svg,
        name: icon.label,
        layerId: 'preview',
        baseStyle: ObjectStyle(
          fillColor: ink,
          fillOpacity: 1,
          strokeEnabled: true,
          strokeColor: ink,
          strokeWidth: 1,
          strokeOpacity: 1,
          opacity: 1,
        ),
        targetSize: 32,
        center: Point(24, 24),
      );
    });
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
      widget.onInsert(FreeIconSelection(label: selected.label, svg: svg));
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
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 18),
          child: _SearchRow(
            controller: _search,
            fieldKey: ValueKey('free-icon-search'),
            buttonKey: ValueKey('free-icon-search-button'),
            hint: 'Search icons (star, home, arrow, heart...)',
            onSearch: _runSearch,
          ),
        ),
        SizedBox(height: 10),
        SizedBox(
          height: 34,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: 18),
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
                SizedBox(width: 6),
              ],
            ],
          ),
        ),
        SizedBox(height: 10),
        Expanded(child: _buildBody()),
        if (_error != null && _results.isNotEmpty)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 18),
            child: Text(
              _error!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: ArsiranPalette.adapt(Color(0xFFFDA4AF)),
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(18, 10, 14, 14),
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
              SizedBox(width: 8),
              _DialogButton(
                key: ValueKey('free-icon-insert'),
                label: _inserting ? 'Downloading…' : 'Insert Icon',
                primary: true,
                icon: LucideIcons.plus,
                onTap: _selected == null || _inserting ? null : _insertSelected,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return Center(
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
      return _EmptyState(
        icon: LucideIcons.searchX,
        text: 'No icons found. Try another keyword or source.',
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 680 ? 6 : 4;
        return GridView.builder(
          padding: EdgeInsets.fromLTRB(18, 2, 18, 10),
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
                padding: EdgeInsets.fromLTRB(6, 8, 6, 6),
                decoration: BoxDecoration(
                  color: selected
                      ? ArsiranPalette.adapt(Color(0x334F7DF3))
                      : ArsiranPalette.adapt(Color(0x0DFFFFFF)),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: selected
                        ? ArsiranPalette.adapt(Color(0xFF7DA2FF))
                        : ArsiranPalette.adapt(Color(0x1AFFFFFF)),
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
                    SizedBox(height: 4),
                    Text(
                      icon.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                        color: selected ? ArsiranPalette.white : _slate300,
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

class _VectorsPanel extends StatefulWidget {
  const _VectorsPanel({required this.service, required this.onInsert});

  final FreeAssetService service;
  final ValueChanged<FreeVectorSelection> onInsert;

  @override
  State<_VectorsPanel> createState() => _VectorsPanelState();
}

class _VectorsPanelState extends State<_VectorsPanel> {
  final TextEditingController _search = TextEditingController(
    text: 'illustration',
  );
  List<FreeVectorResult> _results = [];
  FreeVectorResult? _selected;
  String? _error;
  bool _loading = false;
  bool _inserting = false;
  int _requestId = 0;
  final Map<String, Future<String>> _svgCache = {};
  final Map<String, Future<List<VectorObject>>> _previewCache = {};
  final List<Completer<void>> _previewWaiters = [];
  int _previewActive = 0;

  Future<T> _withPreviewSlot<T>(Future<T> Function() action) async {
    while (_previewActive >= 3) {
      final waiter = Completer<void>();
      _previewWaiters.add(waiter);
      await waiter.future;
    }
    _previewActive++;
    try {
      return await action();
    } finally {
      _previewActive--;
      if (_previewWaiters.isNotEmpty) {
        _previewWaiters.removeAt(0).complete();
      }
    }
  }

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

  Future<String> _fetchSvg(FreeVectorResult vector) async {
    final cached = _svgCache[vector.id];
    if (cached != null) return cached;
    final future = widget.service.fetchVectorSvg(vector);
    _svgCache[vector.id] = future;
    try {
      return await future;
    } catch (_) {
      if (identical(_svgCache[vector.id], future)) {
        _svgCache.remove(vector.id);
      }
      rethrow;
    }
  }

  Future<List<VectorObject>> _loadPreview(FreeVectorResult vector) {
    final fallback = hexFromColor(
      ArsiranPalette.adapt(const Color(0xFFCBD5E1)),
    );
    return _previewCache.putIfAbsent('${vector.id}|$fallback', () async {
      return _withPreviewSlot(() async {
        final svg = await _fetchSvg(vector);
        return svgToVectorObjects(
          svg,
          name: vector.title,
          layerId: 'preview',
          baseStyle: ObjectStyle(
            fillColor: fallback,
            fillOpacity: 1,
            strokeEnabled: false,
            opacity: 1,
          ),
          targetSize: 96,
          center: Point(48, 48),
        );
      });
    });
  }

  Future<void> _runSearch() async {
    final id = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
      _selected = null;
    });
    try {
      final results = await widget.service.searchVectors(_search.text);
      if (!mounted || id != _requestId) return;
      setState(() {
        _results = results;
        _loading = false;
        if (results.isEmpty) {
          _error =
              'No free vector designs found. Try another keyword or simpler concept.';
        }
      });
    } catch (_) {
      if (!mounted || id != _requestId) return;
      setState(() {
        _loading = false;
        _results = [];
        _error =
            'Could not search free vector designs. Check your internet connection.';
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
      final svg = await _fetchSvg(selected);
      if (!mounted) return;
      widget.onInsert(
        FreeVectorSelection(
          label: selected.title,
          svg: svg,
          creditLine: selected.attributionCaption,
          creator: selected.creator,
          license: selected.license,
          licenseUrl: selected.licenseUrl,
          sourceUrl: selected.sourceUrl,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _inserting = false;
        _error = 'Could not download this vector design. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 18),
          child: _SearchRow(
            controller: _search,
            fieldKey: ValueKey('free-vector-search'),
            buttonKey: ValueKey('free-vector-search-button'),
            hint: 'Search vectors (mountain, flower, animal, pattern...)',
            onSearch: _runSearch,
          ),
        ),
        SizedBox(height: 8),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Free SVG designs via Openverse · Wikimedia Commons, Openclipart and more. Complex SVG effects may be simplified.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: _muted,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
              SizedBox(width: 8),
              _DialogButton(
                key: ValueKey('free-vector-refresh'),
                label: 'Refresh',
                icon: LucideIcons.refreshCw,
                onTap: _loading ? null : _runSearch,
              ),
            ],
          ),
        ),
        SizedBox(height: 8),
        Expanded(child: _buildBody()),
        if (_error != null && _results.isNotEmpty)
          Padding(
            padding: EdgeInsets.fromLTRB(18, 6, 18, 0),
            child: Text(
              _error!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: ArsiranPalette.adapt(Color(0xFFFDA4AF)),
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(18, 10, 14, 14),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _selected == null
                      ? 'Select a vector design to insert'
                      : _selected!.creditLine,
                  key: ValueKey('free-vector-credit'),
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
              SizedBox(width: 8),
              _DialogButton(
                key: ValueKey('free-vector-insert'),
                label: _inserting ? 'Downloading…' : 'Insert Vector',
                primary: true,
                icon: LucideIcons.plus,
                onTap: _selected == null || _inserting ? null : _insertSelected,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return Center(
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
      return _EmptyState(
        icon: LucideIcons.searchX,
        text: 'No free vector designs found. Try another keyword.',
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 680 ? 3 : 2;
        return GridView.builder(
          padding: EdgeInsets.fromLTRB(18, 2, 18, 8),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.98,
          ),
          itemCount: _results.length,
          itemBuilder: (context, index) {
            final vector = _results[index];
            final selected = _selected?.id == vector.id;
            return InkWell(
              key: ValueKey('free-vector-${vector.id}'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _selected = vector),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: ArsiranPalette.adapt(Color(0x0DFFFFFF)),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: selected
                        ? ArsiranPalette.adapt(Color(0xFF7DA2FF))
                        : ArsiranPalette.adapt(Color(0x1AFFFFFF)),
                    width: selected ? 1.6 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Container(
                            padding: EdgeInsets.all(10),
                            color: ArsiranPalette.adapt(Color(0x22000000)),
                            child: _VectorDesignPreview(
                              preview: _loadPreview(vector),
                              thumbnailUrl: vector.thumbnailUrl,
                            ),
                          ),
                          if (selected)
                            Positioned(
                              top: 6,
                              right: 6,
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: _accent,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  LucideIcons.check,
                                  size: 13,
                                  color: ArsiranPalette.onAccent,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(8, 6, 8, 7),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            vector.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: _slate300,
                              fontFamily: 'Plus Jakarta Sans',
                            ),
                          ),
                          SizedBox(height: 1),
                          Text(
                            [
                              if (vector.creator.isNotEmpty) vector.creator,
                              vector.license,
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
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

class _VectorDesignPreview extends StatelessWidget {
  const _VectorDesignPreview({
    required this.preview,
    required this.thumbnailUrl,
  });

  final Future<List<VectorObject>> preview;
  final String thumbnailUrl;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<VectorObject>>(
      future: preview,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Center(
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        final objects = snapshot.data;
        if (snapshot.hasData && objects != null && objects.isNotEmpty) {
          return FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: 96,
              height: 96,
              child: CustomPaint(
                painter: _SvgIconPreviewPainter(objects),
              ),
            ),
          );
        }
        if (snapshot.hasError || objects == null || objects.isEmpty) {
          if (thumbnailUrl.isNotEmpty) {
            return Image.network(
              thumbnailUrl,
              fit: BoxFit.contain,
              headers: {
                'User-Agent': 'ArsiranDraw/1.0 (Flutter; Android)',
              },
              errorBuilder: (_, _, _) => _PreviewUnavailable(),
            );
          }
          return _PreviewUnavailable();
        }
        return _PreviewUnavailable();
      },
    );
  }
}

class _PreviewUnavailable extends StatelessWidget {
  const _PreviewUnavailable();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.imageOff, size: 22, color: _muted),
          SizedBox(height: 4),
          Text(
            'Preview unavailable',
            style: TextStyle(
              fontSize: 9.5,
              color: _muted,
              fontFamily: 'Plus Jakarta Sans',
            ),
          ),
        ],
      ),
    );
  }
}

class _ImagesPanel extends StatefulWidget {
  const _ImagesPanel({required this.service, required this.onInsert});

  final FreeAssetService service;
  final ValueChanged<FreeImageResult> onInsert;

  @override
  State<_ImagesPanel> createState() => _ImagesPanelState();
}

class _ImagesPanelState extends State<_ImagesPanel> {
  final TextEditingController _search = TextEditingController(text: 'nature');
  FreeImageProvider _provider = FreeImageProvider.openverse;
  List<FreeImageResult> _results = [];
  FreeImageResult? _selected;
  String? _error;
  bool _loading = false;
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

  void _insertSelected() {
    final selected = _selected;
    if (selected == null) return;
    widget.onInsert(selected);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              for (final provider in FreeImageProvider.values) ...[
                Expanded(
                  child: _ProviderChip(
                    key: ValueKey('free-image-provider-${provider.name}'),
                    provider: provider,
                    active: _provider == provider,
                    onTap: () {
                      if (_provider == provider) return;
                      setState(() => _provider = provider);
                      _loadImages();
                    },
                  ),
                ),
                if (provider != FreeImageProvider.values.last)
                  SizedBox(width: 8),
              ],
            ],
          ),
        ),
        SizedBox(height: 10),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 18),
          child: _provider == FreeImageProvider.picsum
              ? Row(
                  children: [
                    Expanded(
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
                    SizedBox(width: 8),
                    _DialogButton(
                      key: ValueKey('free-image-refresh'),
                      label: 'Refresh',
                      icon: LucideIcons.refreshCw,
                      onTap: _loading ? null : _loadImages,
                    ),
                  ],
                )
              : _SearchRow(
                  controller: _search,
                  fieldKey: ValueKey('free-image-search'),
                  buttonKey: ValueKey('free-image-search-button'),
                  hint: 'Search free photos (nature, city, coffee...)',
                  onSearch: _loadImages,
                ),
        ),
        SizedBox(height: 10),
        Expanded(child: _buildBody()),
        if (_error != null && _results.isNotEmpty)
          Padding(
            padding: EdgeInsets.fromLTRB(18, 6, 18, 0),
            child: Text(
              _error!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: ArsiranPalette.adapt(Color(0xFFFDA4AF)),
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(18, 10, 14, 14),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _selected == null
                      ? 'Tap a photo to select it'
                      : _selected!.creditLine,
                  key: ValueKey('free-image-credit'),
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
              SizedBox(width: 8),
              _DialogButton(
                key: ValueKey('free-image-insert'),
                label: 'Insert Photo',
                primary: true,
                icon: LucideIcons.plus,
                onTap: _selected == null ? null : _insertSelected,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return Center(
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
      return _EmptyState(
        icon: LucideIcons.imageOff,
        text: 'No photos found. Try another keyword.',
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 680 ? 3 : 2;
        return GridView.builder(
          padding: EdgeInsets.fromLTRB(18, 2, 18, 8),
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
                  color: ArsiranPalette.adapt(Color(0x0DFFFFFF)),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: selected
                        ? ArsiranPalette.adapt(Color(0xFF7DA2FF))
                        : ArsiranPalette.adapt(Color(0x1AFFFFFF)),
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
                            errorBuilder: (_, _, _) => ColoredBox(
                              color: ArsiranPalette.adapt(Color(0x22000000)),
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
                                decoration: BoxDecoration(
                                  color: _accent,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  LucideIcons.check,
                                  size: 13,
                                  color: ArsiranPalette.onAccent,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(8, 6, 8, 7),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            image.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: _slate300,
                              fontFamily: 'Plus Jakarta Sans',
                            ),
                          ),
                          SizedBox(height: 1),
                          Text(
                            [
                              if (image.creator.isNotEmpty) image.creator,
                              image.license,
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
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

class _SvgIconPreview extends StatelessWidget {
  const _SvgIconPreview({required this.preview});

  final Future<List<VectorObject>> preview;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<VectorObject>>(
      future: preview,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Center(
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        final objects = snapshot.data;
        if (snapshot.hasError || objects == null || objects.isEmpty) {
          return Center(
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
  _SvgIconPreviewPainter(this.objects);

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
            padding: EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: ArsiranPalette.adapt(Color(0x14FFFFFF)),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ArsiranPalette.adapt(Color(0x1FFFFFFF))),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.search, size: 15, color: _muted),
                SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: fieldKey,
                    controller: controller,
                    onSubmitted: (_) => onSearch(),
                    textInputAction: TextInputAction.search,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: _slate300,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: hint,
                      hintStyle: TextStyle(
                        fontSize: 12.5,
                        color: ArsiranPalette.adapt(Color(0xFF64748B)),
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(width: 8),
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
        padding: EdgeInsets.symmetric(horizontal: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? _accent : ArsiranPalette.adapt(Color(0x14FFFFFF)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? _accent : ArsiranPalette.adapt(Color(0x1FFFFFFF)),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: active ? ArsiranPalette.onAccent : _slate300,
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
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: active ? ArsiranPalette.adapt(Color(0x334F7DF3)) : ArsiranPalette.adapt(Color(0x0DFFFFFF)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? ArsiranPalette.adapt(Color(0xFF7DA2FF)) : ArsiranPalette.adapt(Color(0x1AFFFFFF)),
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
                color: active ? ArsiranPalette.white : _slate300,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
            SizedBox(height: 2),
            Text(
              provider.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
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
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 30, color: ArsiranPalette.adapt(Color(0xFF64748B))),
            SizedBox(height: 10),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: _muted,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              SizedBox(height: 12),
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
          padding: EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: primary ? _accent : ArsiranPalette.adapt(Color(0x14FFFFFF)),
            borderRadius: BorderRadius.circular(12),
            border: primary ? null : Border.all(color: ArsiranPalette.adapt(Color(0x1AFFFFFF))),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 15,
                  color: primary ? ArsiranPalette.onAccent : _accentSoft,
                ),
                SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: primary ? ArsiranPalette.onAccent : _slate300,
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
