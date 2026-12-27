import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/font_manager.dart';
import '../core/import_types.dart';
import 'app_palette.dart';
import 'phone_sheet.dart';

/// Shows a confirmation dialog for missing fonts during file import. The user
/// can either rasterize the imported artwork or replace every missing font
/// with a chosen available font.
Future<MissingFontResolution?> resolveMissingFontsWithDialog(
  BuildContext context,
  List<String> missingFonts,
) {
  final available = FontManager.instance.availableFontFamilies;
  final fonts = available.isEmpty
      ? const <String>['Plus Jakarta Sans']
      : available;
  return showPhoneAwareDialog<MissingFontResolution>(
    context: context,
    barrierDismissible: false,
    builder: (_, sheet) => _MissingFontsDialog(
      missingFonts: missingFonts,
      availableFonts: fonts,
      sheet: sheet,
    ),
  );
}

class _MissingFontsDialog extends StatefulWidget {
  const _MissingFontsDialog({
    required this.missingFonts,
    required this.availableFonts,
    this.sheet = false,
  });

  final List<String> missingFonts;
  final List<String> availableFonts;
  final bool sheet;

  @override
  State<_MissingFontsDialog> createState() => _MissingFontsDialogState();
}

class _MissingFontsDialogState extends State<_MissingFontsDialog> {
  late String _selectedFont;

  @override
  void initState() {
    super.initState();
    final fonts = widget.availableFonts;
    _selectedFont = fonts.firstWhere(
      (family) => family.toLowerCase() == 'plus jakarta sans',
      orElse: () => fonts.first,
    );
  }

  @override
  Widget build(BuildContext context) {
    final missing = widget.missingFonts;
    final preview = missing.length > 3
        ? '${missing.take(3).join(', ')} +${missing.length - 3} more'
        : missing.join(', ');
    final dialog = AlertDialog(
      key: const ValueKey('missing-fonts-dialog'),
      backgroundColor: ArsiranPalette.dialogSurface,
      title: Row(
        children: [
          Icon(LucideIcons.type, size: 18, color: ArsiranPalette.accentSoft),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Missing fonts found',
              style: TextStyle(
                color: ArsiranPalette.primaryText,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'This imported file uses fonts that are not available on this device:',
              style: TextStyle(
                color: ArsiranPalette.secondaryText,
                fontSize: 12.5,
                height: 1.4,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: ArsiranPalette.accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: ArsiranPalette.accent.withValues(alpha: 0.45),
                ),
              ),
              child: Text(
                preview,
                key: const ValueKey('missing-fonts-list'),
                style: TextStyle(
                  color: ArsiranPalette.primaryText,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'JetBrains Mono',
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Replace missing fonts with an available font:',
              style: TextStyle(
                color: ArsiranPalette.secondaryText,
                fontSize: 12,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              key: const ValueKey('missing-fonts-font-picker'),
              initialValue: _selectedFont,
              isExpanded: true,
              dropdownColor: ArsiranPalette.dialogSurface,
              style: TextStyle(
                color: ArsiranPalette.primaryText,
                fontSize: 12.5,
                fontFamily: 'Plus Jakarta Sans',
              ),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: ArsiranPalette.adapt(const Color(0x14FFFFFF)),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: ArsiranPalette.border),
                ),
              ),
              items: [
                for (final family in widget.availableFonts)
                  DropdownMenuItem<String>(
                    value: family,
                    child: Text(
                      family,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _selectedFont = value);
              },
            ),
            const SizedBox(height: 10),
            Text(
              'Rasterize flattens the import into an image; Replace keeps shapes editable and substitutes the chosen font for all missing fonts.',
              style: TextStyle(
                color: ArsiranPalette.mutedText,
                fontSize: 10.5,
                height: 1.35,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('missing-fonts-cancel'),
          onPressed: () => Navigator.of(context).pop(
            const MissingFontResolution(action: MissingFontAction.cancel),
          ),
          child: const Text('Cancel'),
        ),
        OutlinedButton(
          key: const ValueKey('missing-fonts-rasterize'),
          onPressed: () => Navigator.of(context).pop(
            MissingFontResolution(
              action: MissingFontAction.rasterize,
              replacementFont: _selectedFont,
            ),
          ),
          child: const Text('Rasterize'),
        ),
        FilledButton(
          key: const ValueKey('missing-fonts-replace'),
          onPressed: () => Navigator.of(context).pop(
            MissingFontResolution(
              action: MissingFontAction.replace,
              replacementFont: _selectedFont,
            ),
          ),
          child: const Text('Replace Font'),
        ),
      ],
    );
    return presentPhoneDialog(sheet: widget.sheet, dialog: dialog);
  }
}
