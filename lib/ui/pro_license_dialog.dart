import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';

import '../core/pro_license.dart';

Future<void> showProAssetLicenseDialog(BuildContext context) {
  final text = ArsiranPalette.primaryText;
  final muted = ArsiranPalette.mutedText;
  final accent = ArsiranPalette.accent;
  final border = ArsiranPalette.border;
  Widget bullet(String value, {required IconData icon, required Color color}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 14, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12,
                height: 1.45,
                color: text,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ),
        ],
      ),
    );
  }

  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const ValueKey('pro-license-dialog'),
      backgroundColor: ArsiranPalette.dialogSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: border),
      ),
      titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 0),
      contentPadding: const EdgeInsets.fromLTRB(24, 14, 24, 8),
      title: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(LucideIcons.scale, size: 20, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pro Asset License',
                  style: TextStyle(
                    color: text,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Version $proAssetLicenseVersion  ·  $proAssetLicenseEffectiveDate',
                  style: TextStyle(
                    color: muted,
                    fontSize: 11,
                    fontFamily: 'JetBrains Mono',
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Close',
            onPressed: () => Navigator.of(dialogContext).pop(),
            icon: Icon(LucideIcons.x, size: 18, color: muted),
            style: IconButton.styleFrom(
              fixedSize: const Size(34, 34),
              minimumSize: const Size(34, 34),
              padding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accent.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.badgeCheck, size: 16, color: accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        proAssetLicenseSummary,
                        style: TextStyle(
                          color: text,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                proAssetLicenseIntro,
                style: TextStyle(
                  color: muted,
                  fontSize: 11.5,
                  height: 1.45,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'YOU MAY',
                style: TextStyle(
                  color: accent,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                  fontFamily: 'JetBrains Mono',
                ),
              ),
              const SizedBox(height: 6),
              for (final line in proAssetLicensePermitted)
                bullet(
                  line,
                  icon: LucideIcons.check,
                  color: ArsiranPalette.adapt(const Color(0xFF34D399)),
                ),
              const SizedBox(height: 8),
              Text(
                'YOU MAY NOT',
                style: TextStyle(
                  color: ArsiranPalette.adapt(const Color(0xFFFDA4AF)),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                  fontFamily: 'JetBrains Mono',
                ),
              ),
              const SizedBox(height: 6),
              for (final line in proAssetLicenseRestrictions)
                bullet(
                  line,
                  icon: LucideIcons.x,
                  color: ArsiranPalette.adapt(const Color(0xFFFB7185)),
                ),
              const SizedBox(height: 8),
              for (final (title, body) in [
                ('Ownership', proAssetLicenseOwnership),
                ('Fonts & third-party assets', proAssetLicenseFonts),
                ('Warranty', proAssetLicenseWarranty),
                ('Acceptance', proAssetLicenseFooter),
              ]) ...[
                Text(
                  title,
                  style: TextStyle(
                    color: text,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: TextStyle(
                    color: muted,
                    fontSize: 11.5,
                    height: 1.45,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('pro-license-close'),
          onPressed: () => Navigator.of(dialogContext).pop(),
          style: TextButton.styleFrom(
            foregroundColor: ArsiranPalette.accent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: const Text('Got it'),
        ),
      ],
    ),
  );
}
