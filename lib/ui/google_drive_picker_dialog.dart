import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/google_drive_service.dart';
import 'app_palette.dart';
import 'phone_sheet.dart';

/// Lists folders and matching files from Google Drive and returns the selected
/// file. Shows sign-in/authorization and network errors inline with Retry.
Future<GoogleDriveFile?> showGoogleDriveFilePicker(
  BuildContext context, {
  required GoogleDriveService service,
  required String title,
  required List<String> extensions,
  String? subtitle,
}) {
  if (isPhonePortrait(context)) {
    return showPhoneSheet<GoogleDriveFile>(
      context: context,
      heightFactor: 0.92,
      maxHeight: 760,
      builder: (_) => _GoogleDrivePickerDialog(
        service: service,
        title: title,
        extensions: extensions,
        subtitle: subtitle,
        sheet: true,
      ),
    );
  }
  return showDialog<GoogleDriveFile>(
    context: context,
    builder: (_) => _GoogleDrivePickerDialog(
      service: service,
      title: title,
      extensions: extensions,
      subtitle: subtitle,
    ),
  );
}

class _GoogleDrivePickerDialog extends StatefulWidget {
  const _GoogleDrivePickerDialog({
    required this.service,
    required this.title,
    required this.extensions,
    this.subtitle,
    this.sheet = false,
  });

  final GoogleDriveService service;
  final String title;
  final List<String> extensions;
  final String? subtitle;

  /// Renders inside [PhoneSheetScaffold] instead of a centered [Dialog].
  final bool sheet;

  @override
  State<_GoogleDrivePickerDialog> createState() =>
      _GoogleDrivePickerDialogState();
}

class _GoogleDrivePickerDialogState extends State<_GoogleDrivePickerDialog> {
  final TextEditingController _searchController = TextEditingController();
  final List<({String id, String name})> _folders = [
    (id: 'root', name: 'My Drive'),
  ];
  Timer? _searchDebounce;
  List<GoogleDriveFile> _items = const [];
  bool _loading = true;
  bool _unlinking = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final query = _searchController.text.trim();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.service.listFiles(
        folderId: query.isEmpty ? _folders.last.id : null,
        query: query,
        extensions: widget.extensions,
      );
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } on GoogleDriveException catch (error) {
      if (!mounted) return;
      if (error.cancelled) {
        Navigator.of(context).maybePop();
        return;
      }
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load Google Drive files. Check your connection.';
        _loading = false;
      });
    }
  }

  void _onSearchChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 420), _load);
  }

  Future<void> _unlinkAccount() async {
    if (_unlinking || _loading) return;
    _searchDebounce?.cancel();
    setState(() {
      _unlinking = true;
      _loading = true;
      _error = null;
    });
    try {
      await widget.service.signOut();
      if (!mounted) return;
      _searchController.clear();
      _folders
        ..clear()
        ..add((id: 'root', name: 'My Drive'));
      setState(() => _unlinking = false);
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _unlinking = false;
        _loading = false;
        _error = error is GoogleDriveException
            ? error.message
            : 'Could not unlink the Google Drive account. Try again.';
      });
    }
  }

  void _openFolder(GoogleDriveFile folder) {
    _searchDebounce?.cancel();
    _searchController.clear();
    _folders.add((id: folder.id, name: folder.name));
    _load();
  }

  void _goUp() {
    if (_folders.length <= 1 && _searchController.text.trim().isEmpty) return;
    _searchDebounce?.cancel();
    _searchController.clear();
    if (_folders.length > 1) _folders.removeLast();
    _load();
  }

  String _formatSize(int? bytes) {
    if (bytes == null || bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String _formatModified(DateTime? modified) {
    if (modified == null) return '';
    final local = modified.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }

  IconData _fileIcon(GoogleDriveFile file) {
    if (file.isFolder) return LucideIcons.folder;
    final ext = file.extension;
    if (ext == 'json') return LucideIcons.fileJson;
    if (ext == 'svg' || ext == 'ai' || ext == 'eps' || ext == 'psd') {
      return LucideIcons.fileCode;
    }
    if (ext == 'pdf') return LucideIcons.fileText;
    return LucideIcons.fileImage;
  }

  @override
  Widget build(BuildContext context) {
    final text = ArsiranPalette.primaryText;
    final muted = ArsiranPalette.mutedText;
    final accentSoft = ArsiranPalette.accentSoft;
    final border = ArsiranPalette.border;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;
    if (widget.sheet) {
      return PhoneSheetScaffold(
        key: const ValueKey('google-drive-picker-sheet'),
        title: widget.title,
        closeKey: const ValueKey('google-drive-close'),
        onClose: () => Navigator.of(context).pop(),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
              child: Text(
                widget.subtitle ??
                    'Files are read from Google Drive only when you choose them.',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: muted,
                  fontSize: 11,
                  height: 1.35,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ),
            _searchField(text, muted, border),
            _pathRow(text, muted),
            Divider(height: 1, color: border),
            Expanded(child: _buildBody(text, muted, accentSoft)),
            Divider(height: 1, color: border),
            _footerRow(muted),
          ],
        ),
      );
    }
    return Dialog(
      key: const ValueKey('google-drive-picker'),
      backgroundColor: ArsiranPalette.dialogSurface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: border),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 560, maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 10, 8),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: ArsiranPalette.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      LucideIcons.cloudDownload,
                      size: 18,
                      color: accentSoft,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: text,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.subtitle ??
                              'Files are read from Google Drive only when you choose them.',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: muted,
                            fontSize: 10.5,
                            height: 1.35,
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('google-drive-close'),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(LucideIcons.x, size: 18, color: muted),
                  ),
                ],
              ),
            ),
            _searchField(text, muted, border),
            _pathRow(text, muted),
            Divider(height: 1, color: border),
            Flexible(
              child: SizedBox(
                height: 360,
                child: _buildBody(text, muted, accentSoft),
              ),
            ),
            Divider(height: 1, color: border),
            _footerRow(muted),
          ],
        ),
      ),
    );
  }

  Widget _searchField(Color text, Color muted, Color border) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
      child: TextField(
        key: const ValueKey('google-drive-search'),
        controller: _searchController,
        onChanged: _onSearchChanged,
        style: TextStyle(color: text, fontSize: 12.5),
        decoration: InputDecoration(
          hintText: 'Search Google Drive…',
          hintStyle: TextStyle(color: muted, fontSize: 12.5),
          prefixIcon: Icon(LucideIcons.search, size: 16, color: muted),
          isDense: true,
          filled: true,
          fillColor: ArsiranPalette.adapt(const Color(0x12FFFFFF)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: ArsiranPalette.accent),
          ),
        ),
      ),
    );
  }

  Widget _pathRow(Color text, Color muted) {
    final searching = _searchController.text.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            height: 34,
            child: IconButton(
              key: const ValueKey('google-drive-up'),
              tooltip: 'Up one folder',
              padding: EdgeInsets.zero,
              onPressed: (_folders.length > 1 || searching) ? _goUp : null,
              icon: Icon(
                LucideIcons.arrowLeft,
                size: 17,
                color: (_folders.length > 1 || searching)
                    ? text
                    : muted.withValues(alpha: 0.45),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              searching
                  ? 'Search results across Google Drive'
                  : _folders.map((f) => f.name).join('  /  '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: muted,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _footerRow(Color muted) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Supported: ${widget.extensions.map((e) => e.toUpperCase()).join(' · ')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: muted,
                fontSize: 10,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton.icon(
            key: const ValueKey('google-drive-unlink'),
            onPressed: (_unlinking || _loading) ? null : _unlinkAccount,
            style: TextButton.styleFrom(
              foregroundColor: ArsiranPalette.accentSoft,
              disabledForegroundColor: muted,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              minimumSize: const Size(0, 34),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: _unlinking
                ? SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: muted,
                    ),
                  )
                : const Icon(LucideIcons.logOut, size: 14),
            label: const Text(
              'Unlink account',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(Color text, Color muted, Color accentSoft) {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(
              strokeWidth: 2.5,
              color: ArsiranPalette.accent,
            ),
            const SizedBox(height: 14),
            Text(
              'Connecting to Google Drive…',
              style: TextStyle(
                color: muted,
                fontSize: 12,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ],
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                LucideIcons.cloudOff,
                size: 34,
                color: muted,
              ),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: text,
                  fontSize: 12.5,
                  height: 1.4,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                key: const ValueKey('google-drive-retry'),
                onPressed: _load,
                style: FilledButton.styleFrom(
                  backgroundColor: ArsiranPalette.accent,
                  foregroundColor: ArsiranPalette.onAccent,
                ),
                icon: const Icon(LucideIcons.refreshCw, size: 15),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    if (_items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.folderOpen, size: 34, color: muted),
              const SizedBox(height: 12),
              Text(
                'No supported files found here.',
                style: TextStyle(
                  color: text,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Try another folder or search by file name.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: muted,
                  fontSize: 11,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ],
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 6),
      itemCount: _items.length,
      separatorBuilder: (_, _) => Divider(
        height: 1,
        indent: 58,
        color: ArsiranPalette.border.withValues(alpha: 0.6),
      ),
      itemBuilder: (context, index) {
        final file = _items[index];
        final size = _formatSize(file.size);
        final modified = _formatModified(file.modifiedTime);
        final meta = [
          if (file.isFolder) 'Folder',
          if (size.isNotEmpty) size,
          if (modified.isNotEmpty) modified,
        ].join('  ·  ');
        return InkWell(
          key: ValueKey('google-drive-item-${file.id}'),
          onTap: () {
            if (file.isFolder) {
              _openFolder(file);
            } else {
              Navigator.of(context).pop(file);
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: file.isFolder
                        ? ArsiranPalette.accent.withValues(alpha: 0.14)
                        : ArsiranPalette.adapt(const Color(0x12FFFFFF)),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    _fileIcon(file),
                    size: 17,
                    color: file.isFolder ? accentSoft : ArsiranPalette.accent,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        file.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: text,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                      if (meta.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          meta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: ArsiranPalette.mutedText,
                            fontSize: 10,
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  file.isFolder
                      ? LucideIcons.chevronRight
                      : LucideIcons.cloudDownload,
                  size: 16,
                  color: ArsiranPalette.mutedText,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
