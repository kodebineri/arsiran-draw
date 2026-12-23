import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/billing_service.dart';
import '../core/brush_presets.dart';
import '../core/pattern_fills.dart';
import '../core/pro_assets.dart';
import '../core/pro_license.dart';
import '../core/pro_templates.dart';
import '../core/templates.dart';
import '../state/studio_controller.dart';
import 'app_palette.dart';
import 'brand_mark.dart';
import 'brush_preview.dart';
import 'pro_license_dialog.dart';
import 'pro_terms_dialog.dart';

/// Presents the branded in-app Arsiran Pro upgrade sheet.
///
/// Purchases still go through the native Google Play / App Store flow via
/// [StudioController.purchaseBrushBundle]; the sheet is only the presentation
/// layer so the upgrade stays branded and works without the hosted RevenueCat
/// paywall. Returns true when the Pro entitlement is active after closing.
Future<bool> showProUpgradeSheet(
  BuildContext context,
  StudioController controller, {
  String? reason,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.64),
    elevation: 0,
    builder: (sheetContext) => ProUpgradeSheet(
      controller: controller,
      reason: reason,
    ),
  );
  return result ?? controller.brushBundleUnlocked;
}

class ProUpgradeSheet extends StatefulWidget {
  const ProUpgradeSheet({super.key, required this.controller, this.reason});

  final StudioController controller;
  final String? reason;

  @override
  State<ProUpgradeSheet> createState() => _ProUpgradeSheetState();
}

class _ProUpgradeSheetState extends State<ProUpgradeSheet> {
  bool _actionInFlight = false;
  String? _status;

  StudioController get c => widget.controller;

  Future<void> _buy() async {
    if (_actionInFlight || c.billingBusy) return;
    setState(() {
      _actionInFlight = true;
      _status = null;
    });
    final result = await c.purchaseBrushBundle();
    if (!mounted) return;
    if (c.brushBundleUnlocked) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _actionInFlight = false;
      _status = result.status == BillingActionStatus.cancelled
          ? null
          : (result.message ?? 'Could not complete the purchase.');
    });
  }

  Future<void> _restore() async {
    if (_actionInFlight || c.billingBusy) return;
    setState(() {
      _actionInFlight = true;
      _status = null;
    });
    final result = await c.restoreBrushBundlePurchases();
    if (!mounted) return;
    if (c.brushBundleUnlocked) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _actionInFlight = false;
      _status = result.message;
    });
  }

  Future<void> _support() async {
    if (_actionInFlight || c.billingBusy) return;
    setState(() {
      _actionInFlight = true;
      _status = null;
    });
    final result = await c.openBrushBundleCustomerCenter();
    if (!mounted) return;
    setState(() {
      _actionInFlight = false;
      _status = result.isSuccess
          ? null
          : (result.message ?? 'Purchase support is unavailable right now.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: Material(
            color: Colors.transparent,
            child: Container(
              key: const ValueKey('pro-upgrade-sheet'),
              constraints: BoxConstraints(maxHeight: height * 0.92),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    ArsiranPalette.adapt(const Color(0xFF1B2042)),
                    ArsiranPalette.dialogSurface,
                  ],
                ),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(26),
                ),
                border: Border.all(
                  color: ArsiranPalette.accent.withValues(alpha: 0.34),
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x99000000),
                    blurRadius: 36,
                    offset: Offset(0, 14),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: ListenableBuilder(
                  listenable: c,
                  builder: (context, _) => SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildHeader(context),
                        const SizedBox(height: 18),
                        _buildHero(),
                        if (!c.brushBundleUnlocked) ...[
                          const SizedBox(height: 16),
                          _buildValueBlocks(),
                          const SizedBox(height: 14),
                          _buildIncludedPacks(),
                        ],
                        const SizedBox(height: 18),
                        if (c.brushBundleUnlocked)
                          _buildOwnedState(context)
                        else
                          _buildPurchaseActions(context),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final muted = ArsiranPalette.mutedText;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BrandMark(size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ARSIRAN DRAW PRO',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                  color: ArsiranPalette.accentSoft,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.reason ?? 'Unlock Arsiran Pro',
                key: const ValueKey('pro-sheet-headline'),
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  height: 1.18,
                  color: ArsiranPalette.primaryText,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          key: const ValueKey('pro-sheet-close'),
          tooltip: 'Close',
          onPressed: () => Navigator.of(context).pop(false),
          icon: Icon(LucideIcons.x, size: 20, color: muted),
        ),
      ],
    );
  }

  Widget _buildHero() {
    final text = ArsiranPalette.primaryText;
    final muted = ArsiranPalette.mutedText;
    final accent = ArsiranPalette.accent;
    final accentSoft = ArsiranPalette.accentSoft;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.sparkles, size: 18, color: accentSoft),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'More brushes. More templates. Pro exports.',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: text,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'One payment, yours to keep. No subscription, and no sign-up '
            'needed to use Pro in the editor.',
            style: TextStyle(
              fontSize: 12,
              height: 1.45,
              color: muted,
              fontFamily: 'Plus Jakarta Sans',
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: Row(
              children: [
                for (var i = 0; i < proBrushPresets.length && i < 3; i++) ...[
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: ArsiranPalette.surface.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: ProBrushPreview(
                        preset: proBrushPresets[i],
                        color: i == 0
                            ? accentSoft
                            : (i == 1 ? text : accent),
                        baseStrokeWidth: 3.6,
                      ),
                    ),
                  ),
                  if (i < 2) const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildValueBlocks() {
    return Column(
      children: [
        _ProValueBlock(
          key: const ValueKey('pro-sheet-value-brushes'),
          icon: LucideIcons.brush,
          title: 'Pro Brushes & Patterns',
          description:
              '${proBrushPresets.length} artist-grade brush presets with live '
              'stroke previews, plus ${vectorPatternPresets.length} editable '
              'vector pattern fills.',
        ),
        const SizedBox(height: 10),
        _ProValueBlock(
          key: const ValueKey('pro-sheet-value-templates'),
          icon: LucideIcons.layoutTemplate,
          title: 'Pro Templates & Packs',
          description:
              '${proProjectTemplates.length} job-ready templates, '
              '${proVectorPacks.length} curated vector packs, and '
              '${proPalettes.length} palettes. $proAssetLicenseSummary',
        ),
        const SizedBox(height: 10),
        _ProValueBlock(
          key: const ValueKey('pro-sheet-value-export'),
          icon: LucideIcons.printer,
          title: 'Pro Export & Production',
          description:
              'Batch export every page, print-ready PDF with bleed and crop '
              'marks, SVG cleanup, and saved export and canvas presets.',
        ),
      ],
    );
  }

  Widget _buildIncludedPacks() {
    final muted = ArsiranPalette.mutedText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Includes',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: muted,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
        const SizedBox(height: 7),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final category in ProTemplateCategory.values)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: ArsiranPalette.adapt(const Color(0x12FFFFFF)),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: ArsiranPalette.border),
                ),
                child: Text(
                  category.label,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: ArsiranPalette.secondaryText,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildPurchaseActions(BuildContext context) {
    final accent = ArsiranPalette.accent;
    final accentSoft = ArsiranPalette.accentSoft;
    final muted = ArsiranPalette.mutedText;
    final busy = _actionInFlight || c.billingBusy;
    final price = c.brushBundleOffer?.priceString;
    final cta = price == null ? 'Get Pro' : 'Get Pro — $price';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          key: const ValueKey('pro-sheet-buy'),
          onPressed: busy ? null : _buy,
          style: FilledButton.styleFrom(
            backgroundColor: accent,
            foregroundColor: ArsiranPalette.onAccent,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (busy) ...[
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: ArsiranPalette.onAccent,
                  ),
                ),
                const SizedBox(width: 10),
              ] else ...[
                Icon(LucideIcons.gem, size: 18),
                const SizedBox(width: 8),
              ],
              Text(
                busy ? 'Opening store…' : cta,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'One-time purchase. No subscription. Yours to keep on this device.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: ArsiranPalette.secondaryText,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
        if (_status != null) ...[
          const SizedBox(height: 8),
          Container(
            key: const ValueKey('pro-sheet-status'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: accent.withValues(alpha: 0.32)),
            ),
            child: Text(
              _status!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: ArsiranPalette.primaryText,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton(
              key: const ValueKey('pro-sheet-restore'),
              onPressed: busy ? null : _restore,
              style: TextButton.styleFrom(
                foregroundColor: accentSoft,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                minimumSize: const Size(0, 36),
              ),
              child: const Text(
                'Restore Purchases',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              key: const ValueKey('pro-sheet-support'),
              onPressed: busy ? null : _support,
              style: TextButton.styleFrom(
                foregroundColor: muted,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                minimumSize: const Size(0, 36),
              ),
              child: const Text(
                'Purchase Support',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              key: const ValueKey('pro-sheet-terms'),
              onPressed: () => showProTermsDialog(context),
              style: TextButton.styleFrom(
                foregroundColor: accentSoft,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                minimumSize: const Size(0, 36),
              ),
              child: const Text(
                'Terms',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              key: const ValueKey('pro-sheet-license'),
              onPressed: () => showProAssetLicenseDialog(context),
              style: TextButton.styleFrom(
                foregroundColor: accentSoft,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                minimumSize: const Size(0, 36),
              ),
              child: const Text(
                'License',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'By getting Pro you agree to the Pro Terms of Service and Pro Asset '
          'License. No sign-up required. Purchases are handled by Google Play '
          'or the App Store and can be restored with the same store account.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 10.5,
            height: 1.4,
            color: muted,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
      ],
    );
  }

  Widget _buildOwnedState(BuildContext context) {
    final accentSoft = ArsiranPalette.accentSoft;
    final muted = ArsiranPalette.mutedText;
    final busy = _actionInFlight || c.billingBusy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: ArsiranPalette.accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: ArsiranPalette.accent.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            children: [
              Icon(LucideIcons.badgeCheck, size: 20, color: accentSoft),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Arsiran Pro is active on this store account.',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: ArsiranPalette.primaryText,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            TextButton(
              key: const ValueKey('pro-sheet-restore'),
              onPressed: busy ? null : _restore,
              child: const Text('Restore Purchases'),
            ),
            TextButton(
              key: const ValueKey('pro-sheet-support'),
              onPressed: busy ? null : _support,
              child: const Text('Purchase Support'),
            ),
            TextButton(
              key: const ValueKey('pro-sheet-terms'),
              onPressed: () => showProTermsDialog(context),
              child: const Text('Terms'),
            ),
            TextButton(
              key: const ValueKey('pro-sheet-license'),
              onPressed: () => showProAssetLicenseDialog(context),
              child: const Text('Pro Asset License'),
            ),
          ],
        ),
        Text(
          'Pro features stay available offline once unlocked.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 10.5,
            color: muted,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
      ],
    );
  }
}

class _ProValueBlock extends StatelessWidget {
  const _ProValueBlock({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final accentSoft = ArsiranPalette.accentSoft;
    final text = ArsiranPalette.primaryText;
    final muted = ArsiranPalette.mutedText;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: ArsiranPalette.accent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: accentSoft),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: text,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.4,
                  color: muted,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
