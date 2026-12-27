import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';
import 'phone_sheet.dart';

enum InsertImageSource { local, googleDrive }

/// Asks whether the user wants to insert artwork from the local device or
/// from Google Drive. Shown when Google Drive is available on the platform.
Future<InsertImageSource?> showInsertImageSourceDialog(
  BuildContext context, {
  bool googleDriveAvailable = true,
}) {
  if (isPhonePortrait(context)) {
    return showPhoneSheet<InsertImageSource>(
      context: context,
      fitContent: true,
      heightFactor: 0.8,
      maxHeight: 560,
      builder: (_) => _InsertImageSourceDialog(
        googleDriveAvailable: googleDriveAvailable,
        sheet: true,
      ),
    );
  }
  return showDialog<InsertImageSource>(
    context: context,
    builder: (_) => _InsertImageSourceDialog(
      googleDriveAvailable: googleDriveAvailable,
    ),
  );
}

class _InsertImageSourceDialog extends StatelessWidget {
  const _InsertImageSourceDialog({
    required this.googleDriveAvailable,
    this.sheet = false,
  });

  final bool googleDriveAvailable;

  /// Renders inside [PhoneSheetScaffold] instead of a centered [Dialog].
  final bool sheet;

  Widget _cards(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sourceCard(
          key: const ValueKey('insert-image-source-local'),
          icon: LucideIcons.imagePlus,
          title: 'Local device',
          detail:
              'Choose images, SVG, PDF, AI, EPS, or PSD files from this device',
          onTap: () =>
              Navigator.of(context).pop(InsertImageSource.local),
        ),
        if (googleDriveAvailable) ...[
          const SizedBox(height: 10),
          _sourceCard(
            key: const ValueKey('insert-image-source-google-drive'),
            icon: LucideIcons.cloudDownload,
            title: 'Google Drive',
            detail: 'Browse and insert files from your Google Drive',
            onTap: () => Navigator.of(context).pop(
              InsertImageSource.googleDrive,
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = ArsiranPalette.primaryText;
    final muted = ArsiranPalette.mutedText;
    final border = ArsiranPalette.border;
    final accentSoft = ArsiranPalette.accentSoft;
    if (sheet) {
      return PhoneSheetScaffold(
        key: const ValueKey('insert-image-source-sheet'),
        title: 'Insert Image',
        closeKey: const ValueKey('insert-image-source-close'),
        onClose: () => Navigator.of(context).pop(),
        fitContent: true,
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Choose where to insert artwork from.',
                style: TextStyle(
                  color: muted,
                  fontSize: 11.5,
                  height: 1.35,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              const SizedBox(height: 12),
              _cards(context),
            ],
          ),
        ),
      );
    }
    return Dialog(
      key: const ValueKey('insert-image-source-dialog'),
      backgroundColor: ArsiranPalette.dialogSurface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 10, 10),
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
                      LucideIcons.imagePlus,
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
                          'Insert Image',
                          style: TextStyle(
                            color: text,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Choose where to insert artwork from.',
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
                    key: const ValueKey('insert-image-source-close'),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(LucideIcons.x, size: 18, color: muted),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
              child: _cards(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sourceCard({
    required Key key,
    required IconData icon,
    required String title,
    required String detail,
    required VoidCallback onTap,
  }) {
    final text = ArsiranPalette.primaryText;
    final muted = ArsiranPalette.mutedText;
    final border = ArsiranPalette.border;
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: ArsiranPalette.adapt(const Color(0x40000000)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: ArsiranPalette.adapt(const Color(0x264F7DF3)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: ArsiranPalette.accentSoft),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: text,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detail,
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
            Icon(LucideIcons.chevronRight, size: 16, color: muted),
          ],
        ),
      ),
    );
  }
}
