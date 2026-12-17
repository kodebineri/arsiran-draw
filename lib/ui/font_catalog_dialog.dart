import 'package:file_picker/file_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/font_manager.dart';
import 'rename_dialog.dart';

Future<String?> showFontCatalogDialog(
  BuildContext context, {
  required String currentFamily,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _FontCatalogDialog(currentFamily: currentFamily),
  );
}

class _FontCatalogDialog extends StatefulWidget {
  const _FontCatalogDialog({required this.currentFamily});

  final String currentFamily;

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
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: 'Choose a TTF or OTF font',
        type: FileType.custom,
        allowedExtensions: const ['ttf', 'otf'],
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

    return AlertDialog(
      backgroundColor: const Color(0xFF191C23),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0x1FFFFFFF)),
      ),
      title: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Font Library',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${manager.allFonts.length} families · bundled, custom, or downloaded on demand',
                  style: const TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 11,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          InkWell(
            key: const ValueKey('add-custom-font'),
            onTap: _addCustomFont,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(
                color: const Color(0xFF4F7DF3),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.plus, size: 15, color: Colors.white),
                  SizedBox(width: 5),
                  Text(
                    'Add Font',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                ],
              ),
            ),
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
              key: const ValueKey('font-catalog-search'),
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontFamily: 'Plus Jakarta Sans',
              ),
              decoration: InputDecoration(
                hintText: 'Search fonts…',
                hintStyle: const TextStyle(color: Color(0xFF64748B)),
                prefixIcon: const Icon(
                  LucideIcons.search,
                  size: 16,
                  color: Color(0xFF94A3B8),
                ),
                filled: true,
                fillColor: const Color(0x4D000000),
                contentPadding: const EdgeInsets.symmetric(vertical: 11),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0x1FFFFFFF)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF4F7DF3)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (_importError != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0x26F43F5E),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0x40FB7185)),
                ),
                child: Text(
                  _importError!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFFFDA4AF),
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
                      const SizedBox(width: 6),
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
            const SizedBox(height: 10),
            Expanded(
              child: ListenableBuilder(
                listenable: manager,
                builder: (context, _) {
                  final entries = manager.filter(
                    query: _searchController.text,
                    category: _category,
                  );
                  if (entries.isEmpty) {
                    return const Center(
                      child: Text(
                        'No matching fonts.',
                        style: TextStyle(
                          color: Color(0xFF94A3B8),
                          fontSize: 12,
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.only(bottom: 4),
                    itemCount: entries.length,
                    separatorBuilder: (_, _) => const Divider(
                      height: 1,
                      thickness: 1,
                      color: Color(0x12FFFFFF),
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
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF94A3B8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _FontCatalogRow extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final isAvailable =
        status == FontDownloadStatus.bundled ||
        status == FontDownloadStatus.downloaded;
    final isDownloading = status == FontDownloadStatus.downloading;
    final isNotDownloaded = status == FontDownloadStatus.notDownloaded;
    final isError = status == FontDownloadStatus.error;

    final String previewText;
    final TextStyle previewStyle;
    if (isAvailable) {
      previewText = 'Aa Bb Cc · The quick brown fox 123';
      previewStyle = TextStyle(
        color: const Color(0xFFE2E8F0),
        fontSize: 15,
        height: 1.25,
        fontFamily: entry.name,
      );
    } else if (isDownloading) {
      previewText = 'Preparing font preview…';
      previewStyle = const TextStyle(
        fontSize: 11.5,
        color: Color(0xFF94A3B8),
        fontFamily: 'Plus Jakarta Sans',
      );
    } else if (isError) {
      previewText = error ?? 'Download failed';
      previewStyle = const TextStyle(
        fontSize: 11.5,
        color: Color(0xFFFDA4AF),
        fontFamily: 'Plus Jakarta Sans',
      );
    } else {
      previewText = 'Download to preview this font';
      previewStyle = const TextStyle(
        fontSize: 11.5,
        color: Color(0xFF94A3B8),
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
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0x264F7DF3) : Colors.transparent,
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
                                ? Colors.white
                                : const Color(0xFFE2E8F0),
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        entry.category.label,
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: Color(0xFF64748B),
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x33000000),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0x0FFFFFFF)),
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
            const SizedBox(width: 8),
            if (isDownloading)
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFF7DA2FF),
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
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: entry.isCustom
                      ? const Color(0x33A78BFA)
                      : status == FontDownloadStatus.bundled
                          ? const Color(0x334F7DF3)
                          : const Color(0x3334D399),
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
                        ? const Color(0xFFC4B5FD)
                        : status == FontDownloadStatus.bundled
                            ? const Color(0xFF7DA2FF)
                            : const Color(0xFF6EE7B7),
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 6),
                const Icon(
                  LucideIcons.check,
                  size: 16,
                  color: Color(0xFF7DA2FF),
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
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: const Color(0x264F7DF3),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: const Color(0xFF7DA2FF)),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF7DA2FF),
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
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF4F7DF3) : const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : const Color(0xFFCBD5E1),
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
      ),
    );
  }
}
