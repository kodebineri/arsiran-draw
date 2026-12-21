import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/renderer.dart' show parseColor;
import '../core/settings_store.dart';
import '../core/units.dart';
import '../models/vector.dart';
import '../state/studio_controller.dart';
import 'app_palette.dart';
import 'glass_surface.dart';
import 'inspector_panel.dart' show showColorPickerDialog;
import 'liquid_glass_background.dart';
import 'privacy_dialog.dart';

const List<(String key, String label, String hex)> _accentPresets = [
  ('rose', 'Rose', '#E5484D'),
  ('orange', 'Orange', '#F97316'),
  ('amber', 'Amber', '#F59E0B'),
  ('emerald', 'Emerald', '#10B981'),
  ('teal', 'Teal', '#0D9488'),
  ('violet', 'Violet', '#8B5CF6'),
  ('pink', 'Pink', '#EC4899'),
];

Future<void> showAboutKromiaDialog(BuildContext context) {
  final text = KromiaPalette.primaryText;
  final muted = KromiaPalette.mutedText;
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const ValueKey('about-dialog'),
      backgroundColor: KromiaPalette.dialogSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: KromiaPalette.border),
      ),
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: KromiaPalette.adapt(const Color(0x264F7DF3)),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              LucideIcons.info,
              size: 20,
              color: KromiaPalette.accent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'About Kromia Studio',
                  key: const ValueKey('about-title'),
                  style: TextStyle(
                    color: text,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Version 1.0.0',
                  style: TextStyle(
                    color: muted,
                    fontSize: 11,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tablet-first vector illustration studio for Android and iOS, built with Flutter.',
              style: TextStyle(
                color: text,
                fontSize: 12,
                height: 1.45,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Projects stay on your device. Free Assets and the Font Library contact third-party providers only when you choose to use them, and licensed assets can carry attribution metadata and credit captions.',
              style: TextStyle(
                color: muted,
                fontSize: 11.5,
                height: 1.45,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Bundled fonts and third-party libraries remain the property of their respective authors and are distributed under their own licenses.',
              style: TextStyle(
                color: muted,
                fontSize: 11,
                height: 1.4,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('about-licenses-button'),
          onPressed: () => showLicensePage(
            context: dialogContext,
            applicationName: 'Kromia Vector Studio',
            applicationVersion: '1.0.0',
          ),
          style: TextButton.styleFrom(
            foregroundColor: KromiaPalette.accent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text('Open-source licenses'),
        ),
        TextButton(
          key: const ValueKey('about-close'),
          onPressed: () => Navigator.of(dialogContext).pop(),
          style: TextButton.styleFrom(
            foregroundColor: muted,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.controller});

  final StudioController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final dark = KromiaPalette.isDark;
        final liquid = KromiaPalette.isLiquid;
        final bg = liquid ? Colors.transparent : KromiaPalette.pageBackground;
        final panel = KromiaPalette.panel;
        final text = KromiaPalette.primaryText;
        final muted = KromiaPalette.mutedText;
        final border = KromiaPalette.border;
        final settings = controller.settings;

        final scaffold = Scaffold(
          key: const ValueKey('settings-page'),
          backgroundColor: bg,
          body: SafeArea(
            child: Column(
              children: [
                GlassSurface(
                  height: 56,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  color: panel,
                  borderRadius: BorderRadius.zero,
                  border: Border(bottom: BorderSide(color: border)),
                  blurSigma: 18,
                  child: Row(
                    children: [
                      InkWell(
                        key: const ValueKey('settings-back'),
                        onTap: () => Navigator.of(context).pop(),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 42,
                          height: 42,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: KromiaPalette.adapt(const Color(0x14FFFFFF)),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            LucideIcons.arrowLeft,
                            size: 18,
                            color: KromiaPalette.adapt(const Color(0xFFCBD5E1)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Settings',
                              style: TextStyle(
                                color: text,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Plus Jakarta Sans',
                              ),
                            ),
                            Text(
                              'Defaults for new projects, privacy, and appearance',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: muted,
                                fontSize: 10.5,
                                fontFamily: 'Plus Jakarta Sans',
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(LucideIcons.settings, size: 18, color: muted),
                      const SizedBox(width: 8),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 20,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _SettingsSection(
                              panel: panel,
                              border: border,
                              icon: LucideIcons.ruler,
                              title: 'Default Length Unit',
                              subtitle: 'Starting unit for new custom canvases. Choose "Ask every time" to let the canvas form start from pixels.',
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final unit in const [
                                    null,
                                    LengthUnit.px,
                                    LengthUnit.cm,
                                    LengthUnit.mm,
                                    LengthUnit.inch,
                                    LengthUnit.dp,
                                  ])
                                    _SettingsChoice(
                                      key: ValueKey(
                                        unit == null
                                            ? 'settings-unit-ask'
                                            : 'settings-unit-${unit.name}',
                                      ),
                                      label: unit == null
                                          ? 'Ask every time'
                                          : unit.label,
                                      selected: settings.defaultUnit == unit,
                                      onTap: () =>
                                          controller.setDefaultUnit(unit),
                                    ),
                                ],
                              ),
                            ),
                            _SettingsSection(
                              panel: panel,
                              border: border,
                              icon: LucideIcons.image,
                              title: 'Default Resolution',
                              subtitle: 'Starting DPI for new custom canvases. Choose "Ask every time" to keep the current form default.',
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  _SettingsChoice(
                                    key: const ValueKey('settings-dpi-ask'),
                                    label: 'Ask every time',
                                    selected: settings.defaultDpi == null,
                                    onTap: () => controller.setDefaultDpi(null),
                                  ),
                                  for (final dpi in supportedSettingDpis)
                                    _SettingsChoice(
                                      key: ValueKey('settings-dpi-$dpi'),
                                      label: '$dpi DPI',
                                      selected: settings.defaultDpi == dpi,
                                      onTap: () =>
                                          controller.setDefaultDpi(dpi),
                                    ),
                                ],
                              ),
                            ),
                            _SettingsSection(
                              panel: panel,
                              border: border,
                              icon: LucideIcons.sunMoon,
                              title: 'Theme',
                              subtitle: 'Choose appearance for app chrome, dialogs, and settings.',
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final mode in const [
                                    AppThemePreference.system,
                                    AppThemePreference.dark,
                                    AppThemePreference.light,
                                    AppThemePreference.liquidDark,
                                    AppThemePreference.liquidLight,
                                  ])
                                    _SettingsChoice(
                                      key: ValueKey(
                                        'settings-theme-${mode.name}',
                                      ),
                                      label: switch (mode) {
                                        AppThemePreference.system =>
                                          'Same as system',
                                        AppThemePreference.dark => 'Dark',
                                        AppThemePreference.light => 'Light',
                                        AppThemePreference.liquidDark =>
                                          'Frosted Glass Dark',
                                        AppThemePreference.liquidLight =>
                                          'Frosted Glass Light',
                                      },
                                      selected: settings.theme == mode,
                                      onTap: () =>
                                          controller.setThemePreference(mode),
                                    ),
                                ],
                              ),
                            ),
                            _SettingsSection(
                              panel: panel,
                              border: border,
                              icon: LucideIcons.palette,
                              title: 'Accent Color',
                              subtitle:
                                  'Tint buttons, selections, highlights, and glass reflections across the editor.',
                              child: _AccentColorPicker(
                                current: settings.accentColor,
                                onChanged: controller.setAccentColor,
                              ),
                            ),
                            _SettingsSection(
                              panel: panel,
                              border: border,
                              icon: LucideIcons.shield,
                              title: 'Privacy, network & about',
                              subtitle: 'Review network disclosures, credits, and app information.',
                              child: Column(
                                children: [
                                  _SettingsLinkTile(
                                    key: const ValueKey(
                                      'settings-privacy-tile',
                                    ),
                                    border: border,
                                    icon: LucideIcons.shieldCheck,
                                    title: 'Privacy & Network',
                                    subtitle: 'Local storage, third-party requests, and asset credits',
                                    onTap: () => showPrivacyPolicyDialog(
                                      context,
                                      attributions: controller.doc.attributions,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  _SettingsLinkTile(
                                    key: const ValueKey('settings-about-tile'),
                                    border: border,
                                    icon: LucideIcons.info,
                                    title: 'About Kromia Studio',
                                    subtitle: 'Version 1.0.0, licenses, and third-party notices',
                                    onTap: () => showAboutKromiaDialog(context),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'Settings are saved locally on this device.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: muted,
                                  fontSize: 10.5,
                                  fontFamily: 'Plus Jakarta Sans',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        return liquid
            ? LiquidGlassBackground(dark: dark, child: scaffold)
            : scaffold;
      },
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({
    required this.panel,
    required this.border,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final Color panel;
  final Color border;
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final text = KromiaPalette.primaryText;
    final muted = KromiaPalette.mutedText;
    return GlassSurface(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      color: panel,
      borderRadius: BorderRadius.circular(16),
      border: KromiaPalette.isLiquid ? null : Border.all(color: border),
      blurSigma: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: KromiaPalette.accentSoft),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: text,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              color: muted,
              fontSize: 11,
              height: 1.4,
              fontFamily: 'Plus Jakarta Sans',
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _AccentColorPicker extends StatelessWidget {
  const _AccentColorPicker({
    required this.current,
    required this.onChanged,
  });

  final String? current;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final active = current?.trim().toUpperCase();
    final isDefault = active == null || active == defaultAccentHex;
    final isCustom =
        !isDefault &&
        !_accentPresets.any((preset) => preset.$3 == active);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _AccentSwatchButton(
          key: const ValueKey('settings-accent-default'),
          label: 'Default',
          hex: defaultAccentHex,
          selected: isDefault,
          onTap: () => onChanged(null),
        ),
        for (final preset in _accentPresets)
          _AccentSwatchButton(
            key: ValueKey('settings-accent-${preset.$1}'),
            label: preset.$2,
            hex: preset.$3,
            selected: active == preset.$3,
            onTap: () => onChanged(preset.$3),
          ),
        _AccentSwatchButton(
          key: const ValueKey('settings-accent-custom'),
          label: isCustom ? active : 'Custom…',
          hex: isCustom ? active : null,
          icon: isCustom ? null : LucideIcons.pipette,
          selected: isCustom,
          onTap: () async {
            final picked = await showColorPickerDialog(
              context,
              active ?? defaultAccentHex,
            );
            if (picked != null && picked.trim().isNotEmpty) {
              onChanged(picked.toUpperCase());
            }
          },
        ),
      ],
    );
  }
}

class _AccentSwatchButton extends StatelessWidget {
  const _AccentSwatchButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.hex,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? hex;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final accent = KromiaPalette.accent;
    final swatch = hex == null
        ? KromiaPalette.adapt(const Color(0x14FFFFFF))
        : parseColor(hex!);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: 0.16)
              : KromiaPalette.adapt(const Color(0x14FFFFFF)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? accent : KromiaPalette.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: swatch,
                shape: BoxShape.circle,
                border: Border.all(
                  color: KromiaPalette.adapt(const Color(0x33FFFFFF)),
                ),
              ),
              child: icon != null
                  ? Icon(icon, size: 12, color: KromiaPalette.mutedText)
                  : (selected && hex != null
                        ? Icon(
                            LucideIcons.check,
                            size: 12,
                            color: KromiaPalette.onColor(swatch),
                          )
                        : null),
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: selected
                    ? KromiaPalette.primaryText
                    : KromiaPalette.secondaryText,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsChoice extends StatelessWidget {
  const _SettingsChoice({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = KromiaPalette.primaryText;
    final border = KromiaPalette.border;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? KromiaPalette.accent
              : KromiaPalette.adapt(const Color(0x14FFFFFF)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? KromiaPalette.accent : border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              Icon(LucideIcons.check, size: 14, color: KromiaPalette.onAccent),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? KromiaPalette.onAccent : text,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsLinkTile extends StatelessWidget {
  const _SettingsLinkTile({
    super.key,
    required this.border,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Color border;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = KromiaPalette.primaryText;
    final muted = KromiaPalette.mutedText;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: KromiaPalette.adapt(const Color(0x0FFFFFFF)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: KromiaPalette.adapt(const Color(0x264F7DF3)),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 17, color: KromiaPalette.accentSoft),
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
                    subtitle,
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
