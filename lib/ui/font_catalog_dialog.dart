import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'app_palette.dart';

import '../core/font_manager.dart';
import '../core/free_limits.dart';
import '../models/vector.dart';
import '../state/studio_controller.dart';
import 'privacy_dialog.dart';
import 'phone_sheet.dart';
import 'rename_dialog.dart';

Future<String?> showFontCatalogDialog(
  BuildContext context, {
  required String currentFamily,
  List<AssetAttribution> attributions = const [],
  StudioController? controller,
}) {
  return showPhoneAwareDialog<String>(
    context: context,
    builder: (_, sheet) => _FontCatalogDialog(
      currentFamily: currentFamily,
      attributions: attributions,
      controller: controller,
      sheet: sheet,
    ),
  );
}

class _FontCatalogDialog extends StatefulWidget {
  const _FontCatalogDialog({
    required this.currentFamily,
    required this.attributions,
    this.controller,
    this.sheet = false,
  });

  final String currentFamily;
  final List<AssetAttribution> attributions;
  final StudioController? controller;
  final bool sheet;

  @override
  State<_FontCatalogDialog> createState() => _FontCatalogDialogState();
}

class _FontCatalogDialogState extends State<_FontCatalogDialog> {
  late final TextEditingController _searchController;
  FontCategory? _category;
  String? _importError;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    unawaited(FontManager.instance.ensureGoogleFontsLoaded());
  }

  String _defaultFontName(String fileName) {
    var base = fileName.replaceAll(RegExp(r'\.[^.]+$'), '');
    base = base.replaceAll(
      RegExp(
        r'[-_ ](Regular|Bold|Italic|Medium|SemiBold|Semi-Bold|Semi Bold|Light|Thin|Black|ExtraBold|Extra-Bold|ExtraLight|Book|Roman|Variable|VF)([-_ ](Italic|Oblique))?$',
        caseSensitive: false,
      ),
      '',
    );
    base = base.replaceAll(RegExp(r'[-_]+'), ' ').trim();
    return base.isEmpty ? 'Custom Font' : base;
  }

  Future<void> _addCustomFont() async {
    setState(() => _importError = null);
    final manager = FontManager.instance;
    if (!manager.canImportCustomFont) {
      final controller = widget.controller;
      if (controller == null) {
        setState(() {
          _importError =
              'Free version supports $kFreeMaxCustomFonts custom font. '
              'Upgrade to Arsiran Draw Pro for unlimited custom fonts.';
        });
        return;
      }
      final unlocked = await controller.ensureProFeatureUnlocked(
        'Free version supports up to $kFreeMaxCustomFonts custom font. '
        'Unlock unlimited custom fonts with Arsiran Draw Pro.',
      );
      if (!unlocked || !mounted) return;
    }
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: 'Choose a TTF or OTF font',
        type: FileType.custom,
        allowedExtensions: ['ttf', 'otf'],
      );
      if (file == null) return;
      final lower = file.name.toLowerCase();
      if (!lower.endsWith('.ttf') && !lower.endsWith('.otf')) {
        if (mounted) {
          setState(() => _importError = 'Choose a .ttf or .otf font file');
        }
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final enteredName = await showRenameDialog(
        context,
        title: 'Add Custom Font',
        initialValue: _defaultFontName(file.name),
        confirmLabel: 'Add Font',
      );
      if (!mounted || enteredName == null) return;
      try {
        final entry = await FontManager.instance.importCustomFont(
          name: enteredName,
          bytes: bytes,
        );
        if (!mounted) return;
        Navigator.of(context).pop(entry.cssFamily);
      } catch (error) {
        if (!mounted) return;
        setState(() {
          _importError = error is FormatException
              ? error.message
              : 'Could not import font';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _importError = 'Could not read the selected font file');
      }
    }
  }

  Widget _buildGoogleFontsStatus(FontManager manager) {
    if (manager.googleFontsLoading) {
      return Padding(
        key: ValueKey('google-fonts-loading'),
        padding: EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Icon(
              LucideIcons.globe,
              size: 13,
              color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
            ),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                'Loading Google Fonts catalog for search…',
                style: TextStyle(
                  fontSize: 11,
                  color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ),
          ],
        ),
      );
    }
    final error = manager.googleFontsError;
    if (error != null && !manager.googleFontsLoaded) {
      return Container(
        key: ValueKey('google-fonts-error'),
        margin: EdgeInsets.only(bottom: 10),
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: ArsiranPalette.adapt(Color(0x1AF59E0B)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: ArsiranPalette.adapt(Color(0x33F59E0B))),
        ),
        child: Row(
          children: [
            Icon(
              LucideIcons.wifiOff,
              size: 13,
              color: ArsiranPalette.adapt(Color(0xFFFCD34D)),
            ),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                error,
                style: TextStyle(
                  fontSize: 10.5,
                  color: ArsiranPalette.adapt(Color(0xFFFDE68A)),
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ),
            SizedBox(width: 6),
            InkWell(
              key: ValueKey('google-fonts-retry'),
              onTap: () => manager.retryGoogleFontsCatalog(),
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: Text(
                  'Retry',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: ArsiranPalette.adapt(Color(0xFFFCD34D)),
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return SizedBox.shrink();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _downloadAndUse(FontCatalogEntry entry) async {
    final manager = FontManager.instance;
    final ok = await manager.download(entry);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(entry.cssFamily);
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final manager = FontManager.instance;
    final currentEntry = manager.entryForStoredFamily(widget.currentFamily);
    final availableHeight = MediaQuery.sizeOf(context).height;

    final dialog = AlertDialog(
      backgroundColor: ArsiranPalette.dialogSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: ArsiranPalette.adapt(Color(0x1FFFFFFF))),
      ),
      title: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Font Library',
                  style: TextStyle(
                    color: ArsiranPalette.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
                SizedBox(height: 2),
                ListenableBuilder(
                  listenable: manager,
                  builder: (context, _) => Text(
                    manager.googleFontsLoaded
                        ? '${manager.allFonts.length} families · bundled, custom & Google Fonts searchable'
                        : '${manager.allFonts.length} families · bundled, custom, or downloaded on demand',
                    style: TextStyle(
                      color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                      fontSize: 11,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 12),
          ListenableBuilder(
            listenable: widget.controller == null
                ? manager
                : Listenable.merge([manager, widget.controller!]),
            builder: (context, _) {
              final canAdd = manager.canImportCustomFont;
              return Opacity(
                opacity: canAdd ? 1 : 0.55,
                child: InkWell(
                  key: ValueKey('add-custom-font'),
                  onTap: _addCustomFont,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    height: 36,
                    padding: EdgeInsets.symmetric(horizontal: 11),
                    decoration: BoxDecoration(
                      color: canAdd
                          ? ArsiranPalette.adapt(Color(0xFF4F7DF3))
                          : ArsiranPalette.adapt(Color(0x264F7DF3)),
                      borderRadius: BorderRadius.circular(10),
                      border: canAdd
                          ? null
                          : Border.all(
                              color: ArsiranPalette.adapt(Color(0x664F7DF3)),
                            ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          canAdd ? LucideIcons.plus : LucideIcons.crown,
                          size: 15,
                          color: canAdd
                              ? ArsiranPalette.onAccent
                              : ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Add Font',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: canAdd
                                ? ArsiranPalette.onAccent
                                : ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      content: SizedBox(
        width: 500,
        height: (availableHeight * 0.62).clamp(300, 560).toDouble(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: ValueKey('font-catalog-search'),
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              style: TextStyle(
                color: ArsiranPalette.white,
                fontSize: 13,
                fontFamily: 'Plus Jakarta Sans',
              ),
              decoration: InputDecoration(
                hintText: 'Search all fonts, including Google Fonts.',
                hintStyle: TextStyle(color: ArsiranPalette.adapt(Color(0xFF64748B))),
                prefixIcon: Icon(
                  LucideIcons.search,
                  size: 16,
                  color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                ),
                filled: true,
                fillColor: ArsiranPalette.adapt(Color(0x4D000000)),
                contentPadding: EdgeInsets.symmetric(vertical: 11),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: ArsiranPalette.adapt(Color(0x1FFFFFFF))),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: ArsiranPalette.adapt(Color(0xFF4F7DF3))),
                ),
              ),
            ),
            SizedBox(height: 8),
            ListenableBuilder(
              listenable: widget.controller == null
                  ? manager
                  : Listenable.merge([manager, widget.controller!]),
              builder: (context, _) {
                final controller = widget.controller;
                final proUnlocked =
                    controller?.isProUnlocked ?? manager.proUnlocked;
                if (proUnlocked) {
                  return _buildGoogleFontsStatus(manager);
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      key: ValueKey('font-free-limit-hint'),
                      width: double.infinity,
                      margin: EdgeInsets.only(bottom: 8),
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: ArsiranPalette.adapt(Color(0x1A4F7DF3)),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: ArsiranPalette.adapt(Color(0x334F7DF3)),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            LucideIcons.crown,
                            size: 12,
                            color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                          ),
                          SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              'Free: $kFreeMaxCustomFonts custom font · '
                              'Upgrade to Arsiran Draw Pro for unlimited custom fonts',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                                fontFamily: 'Plus Jakarta Sans',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildGoogleFontsStatus(manager),
                  ],
                );
              },
            ),
            if (_importError != null)
              Container(
                width: double.infinity,
                margin: EdgeInsets.only(bottom: 10),
                padding: EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: ArsiranPalette.adapt(Color(0x26F43F5E)),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: ArsiranPalette.adapt(Color(0x40FB7185))),
                ),
                child: Text(
                  _importError!,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: ArsiranPalette.adapt(Color(0xFFFDA4AF)),
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
            SizedBox(
              height: 34,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _CategoryChip(
                      label: 'All',
                      selected: _category == null,
                      onTap: () => setState(() => _category = null),
                    ),
                    for (final category in FontCategory.values) ...[
                      SizedBox(width: 6),
                      _CategoryChip(
                        label: category.label,
                        selected: _category == category,
                        onTap: () => setState(() => _category = category),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            SizedBox(height: 10),
            Expanded(
              child: ListenableBuilder(
                listenable: manager,
                builder: (context, _) {
                  final entries = manager.filter(
                    query: _searchController.text,
                    category: _category,
                  );
                  if (entries.isEmpty) {
                    return Center(
                      child: Text(
                        'No matching fonts.',
                        style: TextStyle(
                          color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                          fontSize: 12,
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: EdgeInsets.only(bottom: 4),
                    itemCount: entries.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      thickness: 1,
                      color: ArsiranPalette.adapt(Color(0x12FFFFFF)),
                    ),
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      final status = manager.statusFor(entry);
                      final selected = currentEntry?.id == entry.id;
                      return _FontCatalogRow(
                        entry: entry,
                        status: status,
                        selected: selected,
                        error: manager.errorFor(entry),
                        onUse: () => Navigator.of(context).pop(entry.cssFamily),
                        onDownload: () => _downloadAndUse(entry),
                      );
                    },
                  );
                },
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Previews and font downloads are fetched from Google Fonts over the internet.',
              key: ValueKey('font-network-disclosure'),
              style: TextStyle(
                color: ArsiranPalette.adapt(Color(0xFF64748B)),
                fontSize: 10,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: ValueKey('font-privacy-button'),
          onPressed: () => showPrivacyPolicyDialog(
            context,
            attributions: widget.attributions,
          ),
          style: TextButton.styleFrom(
            foregroundColor: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text('Privacy & Network'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            foregroundColor: ArsiranPalette.adapt(Color(0xFF94A3B8)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text('Close'),
        ),
      ],
    );
    return presentPhoneDialog(sheet: widget.sheet, dialog: dialog);
  }
}

class _FontCatalogRow extends StatefulWidget {
  const _FontCatalogRow({
    required this.entry,
    required this.status,
    required this.selected,
    required this.error,
    required this.onUse,
    required this.onDownload,
  });

  final FontCatalogEntry entry;
  final FontDownloadStatus status;
  final bool selected;
  final String? error;
  final VoidCallback onUse;
  final VoidCallback onDownload;

  @override
  State<_FontCatalogRow> createState() => _FontCatalogRowState();
}

class _FontCatalogRowState extends State<_FontCatalogRow> {
  @override
  void initState() {
    super.initState();
    _maybeLoadPreview();
  }

  @override
  void didUpdateWidget(covariant _FontCatalogRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entry.id != widget.entry.id) {
      _maybeLoadPreview();
    }
  }

  void _maybeLoadPreview() {
    if (widget.status != FontDownloadStatus.notDownloaded) return;
    final entry = widget.entry;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.entry.id != entry.id) return;
      FontManager.instance.loadPreview(entry);
    });
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final status = widget.status;
    final selected = widget.selected;
    final error = widget.error;
    final onUse = widget.onUse;
    final onDownload = widget.onDownload;
    final manager = FontManager.instance;
    final isAvailable =
        status == FontDownloadStatus.bundled ||
        status == FontDownloadStatus.downloaded;
    final isDownloading = status == FontDownloadStatus.downloading;
    final isNotDownloaded = status == FontDownloadStatus.notDownloaded;
    final isError = status == FontDownloadStatus.error;
    final previewLoading = manager.isPreviewLoading(entry);
    final previewLoaded = manager.isPreviewLoaded(entry);
    final previewError = manager.previewErrorFor(entry);

    final String previewText;
    final TextStyle previewStyle;
    if (isAvailable) {
      previewText = 'Aa Bb Cc · The quick brown fox 123';
      previewStyle = TextStyle(
        color: ArsiranPalette.adapt(Color(0xFFE2E8F0)),
        fontSize: 15,
        height: 1.25,
        fontFamily: entry.name,
      );
    } else if (isDownloading) {
      previewText = 'Preparing font preview…';
      previewStyle = TextStyle(
        fontSize: 11.5,
        color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
        fontFamily: 'Plus Jakarta Sans',
      );
    } else if (isError) {
      previewText = error ?? 'Download failed';
      previewStyle = TextStyle(
        fontSize: 11.5,
        color: ArsiranPalette.adapt(Color(0xFFFDA4AF)),
        fontFamily: 'Plus Jakarta Sans',
      );
    } else if (isNotDownloaded && previewLoaded) {
      previewText = 'Aa Bb Cc · The quick brown fox 123';
      previewStyle = TextStyle(
        color: ArsiranPalette.adapt(Color(0xFFE2E8F0)),
        fontSize: 15,
        height: 1.25,
        fontFamily: entry.previewFamily,
      );
    } else if (isNotDownloaded && previewLoading) {
      previewText = 'Loading font preview…';
      previewStyle = TextStyle(
        fontSize: 11.5,
        color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
        fontFamily: 'Plus Jakarta Sans',
      );
    } else if (isNotDownloaded && previewError != null) {
      previewText = 'Preview unavailable — download to inspect this font.';
      previewStyle = TextStyle(
        fontSize: 11.5,
        color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
        fontFamily: 'Plus Jakarta Sans',
      );
    } else {
      previewText = 'Loading font preview…';
      previewStyle = TextStyle(
        fontSize: 11.5,
        color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
        fontFamily: 'Plus Jakarta Sans',
      );
    }

    return InkWell(
      key: ValueKey('font-row-${entry.id}'),
      onTap: isAvailable
          ? onUse
          : isNotDownloaded || isError
              ? onDownload
              : null,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? ArsiranPalette.adapt(Color(0x264F7DF3)) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          entry.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: selected
                                ? ArsiranPalette.white
                                : ArsiranPalette.adapt(Color(0xFFE2E8F0)),
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                      ),
                      SizedBox(width: 6),
                      Text(
                        entry.category.label,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: ArsiranPalette.adapt(Color(0xFF64748B)),
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 5),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: ArsiranPalette.adapt(Color(0x33000000)),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: ArsiranPalette.adapt(Color(0x0FFFFFFF))),
                    ),
                    child: Text(
                      previewText,
                      key: ValueKey('font-preview-${entry.id}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: previewStyle,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: 8),
            if (isDownloading)
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                ),
              )
            else if (isNotDownloaded || isError)
              _FontActionButton(
                key: ValueKey('download-font-${entry.id}'),
                icon: isError ? LucideIcons.refreshCw : LucideIcons.download,
                label: isError ? 'Retry' : 'Download',
                onTap: onDownload,
              )
            else ...[
              Container(
                padding: EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: entry.isCustom
                      ? ArsiranPalette.adapt(Color(0x33A78BFA))
                      : status == FontDownloadStatus.bundled
                          ? ArsiranPalette.adapt(Color(0x334F7DF3))
                          : ArsiranPalette.adapt(Color(0x3334D399)),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  entry.isCustom
                      ? 'Custom'
                      : status == FontDownloadStatus.bundled
                          ? 'Bundled'
                          : 'Downloaded',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: entry.isCustom
                        ? ArsiranPalette.adapt(Color(0xFFC4B5FD))
                        : status == FontDownloadStatus.bundled
                            ? ArsiranPalette.adapt(Color(0xFF7DA2FF))
                            : ArsiranPalette.adapt(Color(0xFF6EE7B7)),
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
              if (selected) ...[
                SizedBox(width: 6),
                Icon(
                  LucideIcons.check,
                  size: 16,
                  color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
class _FontActionButton extends StatelessWidget {
  const _FontActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 32,
        padding: EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: ArsiranPalette.adapt(Color(0x264F7DF3)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: ArsiranPalette.adapt(Color(0xFF7DA2FF))),
            SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 34,
        padding: EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? ArsiranPalette.adapt(Color(0xFF4F7DF3)) : ArsiranPalette.adapt(Color(0x14FFFFFF)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: selected ? ArsiranPalette.onAccent : ArsiranPalette.adapt(Color(0xFFCBD5E1)),
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
      ),
    );
  }
}
