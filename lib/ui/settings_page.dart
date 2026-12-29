import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/free_limits.dart';
import '../core/google_drive_service.dart';
import '../core/renderer.dart' show parseColor;
import '../core/settings_store.dart';
import '../core/toolbar_items.dart';
import '../core/units.dart';
import '../models/vector.dart';
import '../state/studio_controller.dart';
import 'access_code_dialog.dart';
import 'app_palette.dart';
import 'glass_surface.dart';
import 'inspector_panel.dart' show showColorPickerDialog;
import 'liquid_glass_background.dart';
import 'onboarding_screen.dart';
import 'phone_sheet.dart';
import 'privacy_dialog.dart';
import '../pro_bridge/pro_api.dart';
import 'spiral_icon.dart';

const List<(String key, String label, String hex)> _accentPresets = [
  ('rose', 'Rose', '#E5484D'),
  ('orange', 'Orange', '#F97316'),
  ('amber', 'Amber', '#F59E0B'),
  ('emerald', 'Emerald', '#10B981'),
  ('teal', 'Teal', '#0D9488'),
  ('violet', 'Violet', '#8B5CF6'),
  ('pink', 'Pink', '#EC4899'),
];

IconData _lengthUnitIcon(LengthUnit? unit) => switch (unit) {
  null => LucideIcons.circleHelp,
  LengthUnit.px => LucideIcons.grid3x3,
  LengthUnit.dp => LucideIcons.tablet,
  LengthUnit.cm => LucideIcons.ruler,
  LengthUnit.mm => LucideIcons.ratio,
  LengthUnit.inch => LucideIcons.maximize,
};

IconData _dpiIcon(int? dpi) =>
    dpi == null ? LucideIcons.circleHelp : LucideIcons.gauge;

IconData _themeIcon(AppThemePreference mode) => switch (mode) {
  AppThemePreference.system => LucideIcons.sunMoon,
  AppThemePreference.dark => LucideIcons.moon,
  AppThemePreference.light => LucideIcons.sun,
  AppThemePreference.liquidDark => LucideIcons.glasses,
  AppThemePreference.liquidLight => LucideIcons.glasses,
};

IconData _toolbarItemIcon(String id) => switch (id) {
  'select' => LucideIcons.mousePointer2,
  'node' => LucideIcons.spline,
  'perspective' => LucideIcons.scale3d,
  'pen' => LucideIcons.penTool,
  'pencil' => LucideIcons.pencil,
  'brush' => LucideIcons.brush,
  'rect' => LucideIcons.square,
  'ellipse' => LucideIcons.circle,
  'polygon' => LucideIcons.hexagon,
  'star' => LucideIcons.star,
  'spiral' => LucideIcons.refreshCcw,
  'line' => LucideIcons.minus,
  'text' => LucideIcons.type,
  'button' => LucideIcons.mousePointerClick,
  'connector' => LucideIcons.arrowRight,
  'image' => LucideIcons.imagePlus,
  'freeAsset' => LucideIcons.boxes,
  'fill' => LucideIcons.paintBucket,
  'eyedropper' => LucideIcons.pipette,
  'pan' => LucideIcons.hand,
  'constrain' => LucideIcons.lock,
  'stylusPen' => LucideIcons.tablet,
  _ => LucideIcons.settings,
};

Future<void> showAboutArsiranDialog(
  BuildContext context, {
  StudioController? controller,
}) {
  final text = ArsiranPalette.primaryText;
  final muted = ArsiranPalette.mutedText;
  return showPhoneAdaptiveDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const ValueKey('about-dialog'),
      backgroundColor: ArsiranPalette.dialogSurface,
      surfaceTintColor: Colors.transparent,
      contentPadding: EdgeInsets.zero,
      titlePadding: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: ArsiranPalette.border),
      ),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(18),
              ),
              child: AspectRatio(
                aspectRatio: 3061 / 1312,
                child: Image.asset(
                  'assets/branding/about_banner.jpg',
                  key: const ValueKey('about-banner'),
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  semanticLabel: 'Arsiran Draw banner',
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _AboutVersionTapTarget(
                    controller: controller,
                    child: Text(
                      'Version 1.0.0',
                      key: const ValueKey('about-version'),
                      style: TextStyle(
                        color: muted,
                        fontSize: 11,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Draw with a stylus. Edit every curve. Export SVG, PDF & PNG offline. Made with ❤️ by Kodebineri Software',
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
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('about-licenses-button'),
          onPressed: () => showLicensePage(
            context: dialogContext,
            applicationName: 'Arsiran Draw',
            applicationVersion: '1.0.0',
          ),
          style: TextButton.styleFrom(
            foregroundColor: ArsiranPalette.accent,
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

class _AboutVersionTapTarget extends StatefulWidget {
  const _AboutVersionTapTarget({required this.controller, required this.child});

  final StudioController? controller;
  final Widget child;

  @override
  State<_AboutVersionTapTarget> createState() => _AboutVersionTapTargetState();
}

class _AboutVersionTapTargetState extends State<_AboutVersionTapTarget> {
  int _taps = 0;

  Future<void> _handleTap() async {
    final controller = widget.controller;
    if (controller == null) return;
    _taps++;
    if (_taps < 4) return;
    _taps = 0;
    await showAccessCodeDialog(context, controller: controller);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('about-version-tap-target'),
      behavior: HitTestBehavior.opaque,
      onTap: _handleTap,
      child: widget.child,
    );
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.controller});

  final StudioController controller;

  Future<void> _openOnboarding(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) {
          final screen = OnboardingScreen(
            controller: controller,
            onDone: () => Navigator.of(routeContext).maybePop(),
          );
          return ArsiranPalette.isLiquid
              ? LiquidGlassBackground(
                  dark: ArsiranPalette.isDark,
                  child: screen,
                )
              : screen;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final dark = ArsiranPalette.isDark;
        final liquid = ArsiranPalette.isLiquid;
        final bg = liquid ? Colors.transparent : ArsiranPalette.pageBackground;
        final panel = ArsiranPalette.panel;
        final text = ArsiranPalette.primaryText;
        final muted = ArsiranPalette.mutedText;
        final border = ArsiranPalette.border;
        final settings = controller.settings;
        final phonePortrait = isPhonePortrait(context);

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
                            color: ArsiranPalette.adapt(
                              const Color(0x14FFFFFF),
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            LucideIcons.arrowLeft,
                            size: 18,
                            color: ArsiranPalette.adapt(
                              const Color(0xFFCBD5E1),
                            ),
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
                    padding: EdgeInsets.symmetric(
                      horizontal: phonePortrait ? 12 : 16,
                      vertical: phonePortrait ? 16 : 20,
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
                              subtitle: 'Starting unit for new custom canvases. Choose "Form default" to let the canvas form start from pixels.',
                              child: _SettingsOptionGrid(
                                children: [
                                  for (final unit in const [
                                    null,
                                    LengthUnit.px,
                                    LengthUnit.cm,
                                    LengthUnit.mm,
                                    LengthUnit.inch,
                                    LengthUnit.dp,
                                  ])
                                    _SettingsToolbarCard(
                                      key: ValueKey(
                                        unit == null
                                            ? 'settings-unit-ask'
                                            : 'settings-unit-${unit.name}',
                                      ),
                                      icon: _lengthUnitIcon(unit),
                                      label: unit == null
                                          ? 'Form default'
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
                              subtitle: 'Starting DPI for new custom canvases. Choose "Tier default" to use ${kFreeMaxExportDpi.round()} DPI on Free or ${defaultDpi.round()} DPI on Pro.',
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _SettingsOptionGrid(
                                    children: [
                                      _SettingsToolbarCard(
                                        key: const ValueKey('settings-dpi-ask'),
                                        icon: _dpiIcon(null),
                                        label: 'Tier default',
                                        selected: settings.defaultDpi == null,
                                        onTap: () =>
                                            controller.setDefaultDpi(null),
                                      ),
                                      for (final dpi in supportedSettingDpis)
                                        Builder(
                                          builder: (context) {
                                            final locked =
                                                dpi > kFreeMaxExportDpi &&
                                                    !controller.isProUnlocked;
                                            return _SettingsToolbarCard(
                                              key: ValueKey(
                                                'settings-dpi-$dpi',
                                              ),
                                              icon: _dpiIcon(dpi),
                                              label: '$dpi DPI',
                                              selected:
                                                  settings.defaultDpi == dpi,
                                              locked: locked,
                                              onTap: () async {
                                                if (locked) {
                                                  final unlocked =
                                                      await controller
                                                          .ensureProFeatureUnlocked(
                                                            'Free resolution '
                                                            'is limited to '
                                                            '${kFreeMaxExportDpi.round()} DPI. '
                                                            'Unlock higher '
                                                            'resolution with '
                                                            'Arsiran Draw Pro.',
                                                          );
                                                  if (!unlocked) return;
                                                }
                                                await controller.setDefaultDpi(
                                                  dpi,
                                                );
                                              },
                                            );
                                          },
                                        ),
                                    ],
                                  ),
                                  if (!controller.isProUnlocked) ...[
                                    const SizedBox(height: 8),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Icon(
                                          LucideIcons.crown,
                                          size: 12,
                                          color: ArsiranPalette.accentSoft,
                                        ),
                                        const SizedBox(width: 5),
                                        Expanded(
                                          child: Text(
                                            'Free: up to '
                                            '${kFreeMaxExportDpi.round()} DPI '
                                            '· Upgrade to Arsiran Draw Pro for up '
                                            'to ${kMaxExportDpi.round()} DPI',
                                            key: const ValueKey(
                                              'settings-dpi-limit-hint',
                                            ),
                                            style: TextStyle(
                                              color:
                                                  ArsiranPalette.accentSoft,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                              fontFamily: 'Plus Jakarta Sans',
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (controller.billingAvailable)
                              _SettingsSection(
                                panel: panel,
                                border: border,
                                icon: LucideIcons.crown,
                                title: 'Arsiran Draw Pro',
                                subtitle: 'Unlock Arsiran Draw Pro with a one-time purchase, including special Pro pricing on add-on packs. Purchases are handled by Google Play or the App Store and can be restored on any device signed in to the same store account.',
                                child: _ProSettingsPanel(
                                  controller: controller,
                                ),
                              ),
                            _SettingsSection(
                              panel: panel,
                              border: border,
                              icon: LucideIcons.grid3x3,
                              title: 'Grid Size',
                              subtitle: 'Spacing in pixels for the canvas grid and grid snapping. Changes apply immediately to the editor.',
                              child: _GridSizeSetting(
                                controller: controller,
                                value: settings.gridSize,
                              ),
                            ),
                            _SettingsSection(
                              panel: panel,
                              border: border,
                              icon: LucideIcons.penTool,
                              title: 'Stylus Input',
                              subtitle: 'Experimental palm rejection and stylus-priority handling. Marked beta because real stylus and palm behavior has not been verified on every device yet.',
                              child: _PalmRejectionTile(
                                enabled: settings.palmRejection,
                                onChanged: controller.setPalmRejection,
                              ),
                            ),
                            _SettingsSection(
                              panel: panel,
                              border: border,
                              icon: LucideIcons.sunMoon,
                              title: 'Theme',
                              subtitle: 'Choose appearance for app chrome, dialogs, and settings.',
                              child: _SettingsOptionGrid(
                                children: [
                                  for (final mode in const [
                                    AppThemePreference.system,
                                    AppThemePreference.dark,
                                    AppThemePreference.light,
                                    AppThemePreference.liquidDark,
                                    AppThemePreference.liquidLight,
                                  ])
                                    _SettingsToolbarCard(
                                      key: ValueKey(
                                        'settings-theme-${mode.name}',
                                      ),
                                      icon: _themeIcon(mode),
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
                              subtitle: 'Tint buttons, selections, highlights, and glass reflections across the editor.',
                              child: _AccentColorPicker(
                                current: settings.accentColor,
                                onChanged: controller.setAccentColor,
                              ),
                            ),
                            _SettingsSection(
                              panel: panel,
                              border: border,
                              icon: LucideIcons.sparkles,
                              title: 'Visual Effects',
                              subtitle: 'Control optional GPU-heavy chrome effects such as frosted blur, aurora glow, and glass shadows. Artwork and exports are unchanged.',
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _VisualEffectsTile(
                                    enabled: settings.visualEffects,
                                    onChanged: controller.setVisualEffects,
                                  ),
                                ],
                              ),
                            ),
                            if (controller.pushNotificationsAvailable)
                              _SettingsSection(
                                panel: panel,
                                border: border,
                                icon: LucideIcons.bellRing,
                                title: 'Push Notifications',
                                subtitle: 'Optional Arsiran Draw announcements about new brushes, templates, features, and updates. Uses Firebase Cloud Messaging; no third-party ads and no artwork data.',
                                child: _PushNotificationTile(
                                  enabled: settings.pushNotificationsEnabled,
                                  busy: controller.pushNotificationsBusy,
                                  onChanged: controller.setPushNotificationsEnabled,
                                ),
                              ),
                            if (controller.googleDriveService.isAvailable)
                              _GoogleDriveSettingsSection(
                                controller: controller,
                                panel: panel,
                                border: border,
                              ),
                            _SettingsSection(
                              panel: panel,
                              border: border,
                              icon: LucideIcons.layoutTemplate,
                              title: 'Customize Toolbar',
                              subtitle: 'Choose which tools, insert actions, and modes appear in the editor tool rail. Changes apply immediately and are saved locally.',
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _SettingsOptionGrid(
                                    children: [
                                      _SettingsToolbarCard(
                                        key: const ValueKey(
                                          'settings-toolbar-select-all',
                                        ),
                                        icon: LucideIcons.check,
                                        label: 'Select All',
                                        selected: false,
                                        onTap: () {
                                          controller.selectAllToolbarItems();
                                        },
                                      ),
                                      _SettingsToolbarCard(
                                        key: const ValueKey(
                                          'settings-toolbar-clear-all',
                                        ),
                                        icon: LucideIcons.x,
                                        label: 'Clear All',
                                        selected: false,
                                        onTap: () {
                                          controller.clearAllToolbarItems();
                                        },
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '${settings.visibleToolbarItems.length} of ${allToolbarItemIds.length} shown',
                                    key: const ValueKey(
                                      'settings-toolbar-count',
                                    ),
                                    style: TextStyle(
                                      color: muted,
                                      fontSize: 10.5,
                                      fontFamily: 'Plus Jakarta Sans',
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  _SettingsOptionGrid(
                                    children: [
                                      for (final id in allToolbarItemIds)
                                        _SettingsToolbarCard(
                                          key: ValueKey('settings-toolbar-$id'),
                                          icon: id == 'spiral'
                                              ? null
                                              : _toolbarItemIcon(id),
                                          iconBuilder: id == 'spiral'
                                              ? (color) => SpiralIcon(
                                                  size: 12,
                                                  color: color,
                                                )
                                              : null,
                                          label: toolbarItemLabel(id),
                                          selected: settings
                                              .isToolbarItemVisible(id),
                                          onTap: () =>
                                              controller.setToolbarItemVisible(
                                                id,
                                                !settings.isToolbarItemVisible(
                                                  id,
                                                ),
                                              ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            _SettingsSection(
                              panel: panel,
                              border: border,
                              icon: LucideIcons.refreshCcw,
                              title: 'Reset Settings',
                              subtitle: 'Restore every app setting to its default value: appearance, effects, toolbar, grid size, units, and resolution defaults.',
                              child: _SettingsOptionGrid(
                                columns: 1,
                                children: [
                                  _SettingsToolbarCard(
                                    key: const ValueKey('settings-reset-all'),
                                    icon: LucideIcons.refreshCcw,
                                    label: 'Reset All Settings to Defaults',
                                    selected: false,
                                    onTap: () {
                                      controller.resetAllSettings();
                                    },
                                  ),
                                ],
                              ),
                            ),
                            _SettingsSection(
                              panel: panel,
                              border: border,
                              icon: LucideIcons.circlePlay,
                              title: 'Onboarding',
                              subtitle: 'Replay the five-slide welcome tour. Your projects, canvas, and settings stay exactly as they are.',
                              child: _SettingsLinkTile(
                                key: const ValueKey('settings-onboarding-tile'),
                                border: border,
                                icon: LucideIcons.sparkles,
                                title: 'Show Onboarding Again',
                                subtitle: 'Walk through drawing, editing, export, and Pro tips again',
                                onTap: () => _openOnboarding(context),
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
                                    title: 'About Arsiran Draw',
                                    subtitle: 'Version 1.0.0, licenses, and third-party notices',
                                    onTap: () =>
                                        showAboutArsiranDialog(
                                          context,
                                          controller: controller,
                                        ),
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
    final text = ArsiranPalette.primaryText;
    final muted = ArsiranPalette.mutedText;
    return GlassSurface(
      margin: EdgeInsets.only(bottom: isPhonePortrait(context) ? 10 : 14),
      padding: EdgeInsets.all(isPhonePortrait(context) ? 14 : 18),
      color: panel,
      borderRadius: BorderRadius.circular(16),
      border: ArsiranPalette.isLiquid ? null : Border.all(color: border),
      blurSigma: 16,
      matte: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: ArsiranPalette.accentSoft),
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

class _GoogleDriveSettingsSection extends StatefulWidget {
  const _GoogleDriveSettingsSection({
    required this.controller,
    required this.panel,
    required this.border,
  });

  final StudioController controller;
  final Color panel;
  final Color border;

  @override
  State<_GoogleDriveSettingsSection> createState() =>
      _GoogleDriveSettingsSectionState();
}

class _GoogleDriveSettingsSectionState
    extends State<_GoogleDriveSettingsSection> {
  GoogleDriveAccountInfo? _account;
  bool _loading = true;
  bool _unlinking = false;
  String? _feedback;
  bool _feedbackIsError = false;

  @override
  void initState() {
    super.initState();
    _loadAccount();
  }

  Future<void> _loadAccount() async {
    GoogleDriveAccountInfo? account;
    try {
      account = await widget.controller.googleDriveAccount();
    } catch (_) {
      account = null;
    }
    if (!mounted) return;
    setState(() {
      _account = account;
      _loading = false;
    });
  }

  Future<void> _unlink() async {
    if (_unlinking) return;
    setState(() {
      _unlinking = true;
      _feedback = null;
    });
    final success = await widget.controller.unlinkGoogleDriveAccount();
    if (!mounted) return;
    setState(() {
      _unlinking = false;
      if (success) {
        _account = null;
        _feedback = 'Google Drive account unlinked';
        _feedbackIsError = false;
      } else {
        _feedback =
            'Could not unlink Google Drive account. Check your connection and try again.';
        _feedbackIsError = true;
      }
    });
  }

  Widget _statusCard() {
    final text = ArsiranPalette.primaryText;
    final muted = ArsiranPalette.mutedText;
    final accent = ArsiranPalette.accent;
    final accentSoft = ArsiranPalette.accentSoft;
    final border = widget.border;

    final String keyName;
    final IconData icon;
    final String title;
    final String subtitle;
    Color? iconColor;
    Color? tint;
    Widget? leading;
    final linked = !_loading && _account != null;

    if (_loading) {
      keyName = 'settings-google-drive-checking';
      icon = LucideIcons.cloud;
      title = 'Checking linked account…';
      subtitle = 'Looking for a Google account linked to this device.';
      iconColor = muted;
      tint = ArsiranPalette.adapt(const Color(0x0FFFFFFF));
      leading = SizedBox(
        width: 16,
        height: 16,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: accentSoft,
        ),
      );
    } else if (_account != null) {
      final account = _account!;
      keyName = 'settings-google-drive-linked';
      icon = LucideIcons.badgeCheck;
      title = account.label;
      subtitle = '${account.email} · Google Drive linked';
      iconColor = accentSoft;
      tint = accent.withValues(alpha: 0.10);
    } else {
      keyName = 'settings-google-drive-unlinked';
      icon = LucideIcons.cloudOff;
      title = 'No Google Drive account linked';
      subtitle =
          'You will choose a Google account the next time you use Open, Insert, or Save to Drive.';
      iconColor = muted;
      tint = ArsiranPalette.adapt(const Color(0x0FFFFFFF));
    }

    return Container(
      key: ValueKey(keyName),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: linked ? accent : border),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(9),
            ),
            child: leading ?? Icon(icon, size: 17, color: iconColor),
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
        ],
      ),
    );
  }

  Widget _feedbackBanner() {
    final error = _feedbackIsError;
    final color = error
        ? ArsiranPalette.adapt(const Color(0xFFFDA4AF))
        : ArsiranPalette.accentSoft;
    final border = error
        ? ArsiranPalette.adapt(const Color(0x66FB7185))
        : ArsiranPalette.accent;
    return Container(
      key: const ValueKey('settings-google-drive-feedback'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(
            error ? LucideIcons.circleAlert : LucideIcons.check,
            size: 15,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _feedback!,
              style: TextStyle(
                color: ArsiranPalette.primaryText,
                fontSize: 11,
                height: 1.35,
                fontWeight: FontWeight.w600,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final account = _account;
    return _SettingsSection(
      panel: widget.panel,
      border: widget.border,
      icon: LucideIcons.cloudDownload,
      title: 'Google Drive',
      subtitle:
          'Open from Drive, insert images/vectors, and Save to Drive are free. Batch export to Drive is Pro.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_feedback != null) ...[
            _feedbackBanner(),
            const SizedBox(height: 10),
          ],
          _statusCard(),
          if (!_loading && account != null) ...[
            const SizedBox(height: 10),
            _SettingsLinkTile(
              key: const ValueKey('settings-google-drive-unlink'),
              border: widget.border,
              icon: LucideIcons.logOut,
              title: _unlinking
                  ? 'Unlinking Google Drive Account…'
                  : 'Unlink Google Drive Account',
              subtitle:
                  'Sign out and revoke this app\'s Drive access so you can choose another account',
              onTap: _unlinking ? null : _unlink,
              trailing: _unlinking
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: ArsiranPalette.accentSoft,
                      ),
                    )
                  : null,
            ),
          ],
        ],
      ),
    );
  }
}

class _ProSettingsPanel extends StatelessWidget {
  const _ProSettingsPanel({required this.controller});

  final StudioController controller;

  @override
  Widget build(BuildContext context) {
    final unlocked = controller.brushBundleUnlocked;
    final offer = controller.brushBundleOffer;
    final busy = controller.billingBusy;
    final accent = ArsiranPalette.accent;
    final accentSoft = ArsiranPalette.accentSoft;
    final text = ArsiranPalette.primaryText;
    final muted = ArsiranPalette.mutedText;
    final border = ArsiranPalette.border;
    final price = offer?.priceString;
    final lockedDetail = price == null
        ? 'One-time purchase · price shown in the store'
        : 'One-time purchase · $price';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const ValueKey('settings-brush-bundle-status-card'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: unlocked ? 0.12 : 0.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: unlocked ? accent : border),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  unlocked ? LucideIcons.badgeCheck : LucideIcons.crown,
                  size: 18,
                  color: unlocked ? accentSoft : muted,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      unlocked ? 'Arsiran Draw Pro Owned' : 'Arsiran Draw Pro Locked',
                      key: const ValueKey('settings-brush-bundle-status'),
                      style: TextStyle(
                        color: text,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      unlocked
                          ? 'Pro is active on this store account.'
                          : lockedDetail,
                      key: const ValueKey('settings-brush-bundle-detail'),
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
            ],
          ),
        ),
        const SizedBox(height: 10),
        _SettingsOptionGrid(
          columns: 1,
          children: [
            if (!unlocked)
              _SettingsToolbarCard(
                key: const ValueKey('settings-brush-bundle-buy'),
                icon: LucideIcons.shoppingBag,
                label: busy
                    ? 'Opening…'
                    : (price == null
                          ? 'Get Arsiran Draw Pro'
                          : 'Get Arsiran Draw Pro · $price'),
                selected: true,
                onTap: busy
                    ? () {}
                    : () {
                        showProUpgradeSheet(context, controller);
                      },
              ),
            _SettingsToolbarCard(
              key: const ValueKey('settings-brush-bundle-restore'),
              icon: LucideIcons.refreshCcw,
              label: busy ? 'Please wait…' : 'Restore Purchases',
              selected: false,
              onTap: busy
                  ? () {}
                  : () {
                      controller.restoreBrushBundlePurchases();
                    },
            ),
            if (controller.packCatalogAvailable)
              _SettingsToolbarCard(
                key: const ValueKey('settings-addon-pack-offers'),
                icon: LucideIcons.sparkles,
                label: 'Add-on Pack Offers',
                selected: false,
                onTap: busy
                    ? () {}
                    : () {
                        showAddOnPackOffers(context, controller);
                      },
              ),
            if (controller.packCatalogAvailable)
              _SettingsToolbarCard(
                key: const ValueKey('settings-addon-packs'),
                icon: LucideIcons.boxes,
                label: 'Add-on Packs',
                selected: false,
                onTap: busy
                    ? () {}
                    : () {
                        showPackStoreSheet(context, controller);
                      },
              ),
            if (unlocked)
              _SettingsToolbarCard(
                key: const ValueKey('settings-brush-bundle-center'),
                icon: LucideIcons.lifeBuoy,
                label: 'Purchase Support',
                selected: false,
                onTap: busy
                    ? () {}
                    : () {
                        controller.openBrushBundleCustomerCenter();
                      },
              ),
          ],
        ),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            TextButton(
              key: const ValueKey('settings-pro-terms'),
              onPressed: () => showProTermsDialog(context),
              style: TextButton.styleFrom(
                foregroundColor: accentSoft,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                minimumSize: const Size(0, 34),
              ),
              child: const Text(
                'Terms of Service',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              key: const ValueKey('settings-pro-license'),
              onPressed: () => showProAssetLicenseDialog(context),
              style: TextButton.styleFrom(
                foregroundColor: accentSoft,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                minimumSize: const Size(0, 34),
              ),
              child: const Text(
                'Pro Asset License',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        if (unlocked) ...[
          const SizedBox(height: 4),
          Text(
            'Use Purchase Support to restore, view purchase history, or request help with this purchase.',
            style: TextStyle(
              color: muted,
              fontSize: 10.5,
              height: 1.35,
              fontFamily: 'Plus Jakarta Sans',
            ),
          ),
        ],
      ],
    );
  }
}

class _PalmRejectionTile extends StatelessWidget {
  const _PalmRejectionTile({required this.enabled, required this.onChanged});

  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final muted = ArsiranPalette.mutedText;
    final accent = ArsiranPalette.accent;
    final accentSoft = ArsiranPalette.accentSoft;
    return InkWell(
      key: const ValueKey('settings-palm-rejection-tile'),
      onTap: () => onChanged(!enabled),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: ArsiranPalette.adapt(const Color(0x0FFFFFFF)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ArsiranPalette.border),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: ArsiranPalette.adapt(const Color(0x264F7DF3)),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                LucideIcons.penTool,
                size: 17,
                color: accentSoft,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Palm Rejection',
                          style: TextStyle(
                            color: ArsiranPalette.primaryText,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        key: const ValueKey('settings-palm-rejection-beta'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          'BETA',
                          style: TextStyle(
                            color: accentSoft,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    enabled
                        ? 'Beta on — stylus draws and edits; palm touches are ignored while the stylus is down, and touch pan/zoom works only when the stylus is up.'
                        : 'Off — touch and stylus both draw and interact normally.',
                    key: const ValueKey('settings-palm-rejection-status'),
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
            const SizedBox(width: 8),
            Switch(
              key: const ValueKey('settings-palm-rejection'),
              value: enabled,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class _VisualEffectsTile extends StatelessWidget {
  const _VisualEffectsTile({required this.enabled, required this.onChanged});

  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final muted = ArsiranPalette.mutedText;
    return InkWell(
      onTap: () => onChanged(!enabled),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: ArsiranPalette.adapt(const Color(0x0FFFFFFF)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ArsiranPalette.border),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: ArsiranPalette.adapt(const Color(0x264F7DF3)),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                LucideIcons.sparkles,
                size: 17,
                color: ArsiranPalette.accentSoft,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Enhanced Visual Effects',
                    style: TextStyle(
                      color: ArsiranPalette.primaryText,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    enabled
                        ? 'Enabled — frosted blur, aurora glow, and soft shadows are active.'
                        : 'Disabled — simpler surfaces without frosted blur or glow.',
                    key: const ValueKey('settings-visual-effects-status'),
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
            const SizedBox(width: 8),
            Switch(
              key: const ValueKey('settings-visual-effects'),
              value: enabled,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class _PushNotificationTile extends StatelessWidget {
  const _PushNotificationTile({
    required this.enabled,
    required this.busy,
    required this.onChanged,
  });

  final bool enabled;
  final bool busy;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final muted = ArsiranPalette.mutedText;
    return InkWell(
      key: const ValueKey('settings-push-notifications-tile'),
      onTap: busy ? null : () => onChanged(!enabled),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: ArsiranPalette.adapt(const Color(0x0FFFFFFF)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ArsiranPalette.border),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: ArsiranPalette.adapt(const Color(0x264F7DF3)),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                LucideIcons.bellRing,
                size: 17,
                color: ArsiranPalette.accentSoft,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Announcements',
                    style: TextStyle(
                      color: ArsiranPalette.primaryText,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    busy
                        ? 'Updating notification permission...'
                        : enabled
                            ? 'On - occasional news about new brushes, templates, and updates. No third-party ads; no artwork or project data is sent.'
                            : 'Off - no push notifications. Turn on to receive occasional Arsiran Draw announcements.',
                    key: const ValueKey('settings-push-notifications-status'),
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
            const SizedBox(width: 8),
            Switch(
              key: const ValueKey('settings-push-notifications'),
              value: enabled,
              onChanged: busy ? null : onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class _AccentColorPicker extends StatelessWidget {
  const _AccentColorPicker({required this.current, required this.onChanged});

  final String? current;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final active = current?.trim().toUpperCase();
    final isDefault = active == null || active == defaultAccentHex;
    final isCustom =
        !isDefault && !_accentPresets.any((preset) => preset.$3 == active);
    return _SettingsOptionGrid(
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
    final accent = ArsiranPalette.accent;
    final swatch = hex == null
        ? ArsiranPalette.adapt(const Color(0x14FFFFFF))
        : parseColor(hex!);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: isPhonePortrait(context) ? 46 : 42,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: 0.16)
              : ArsiranPalette.adapt(const Color(0x14FFFFFF)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? accent : ArsiranPalette.border,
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
                  color: ArsiranPalette.adapt(const Color(0x33FFFFFF)),
                ),
              ),
              child: icon != null
                  ? Icon(icon, size: 12, color: ArsiranPalette.mutedText)
                  : (selected && hex != null
                        ? Icon(
                            LucideIcons.check,
                            size: 12,
                            color: ArsiranPalette.onColor(swatch),
                          )
                        : null),
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? ArsiranPalette.primaryText
                      : ArsiranPalette.secondaryText,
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

class _GridSizeSetting extends StatefulWidget {
  const _GridSizeSetting({required this.controller, required this.value});

  final StudioController controller;
  final double value;

  @override
  State<_GridSizeSetting> createState() => _GridSizeSettingState();
}

class _GridSizeSettingState extends State<_GridSizeSetting> {
  late final TextEditingController _textController;
  final FocusNode _focusNode = FocusNode();

  static const List<double> _presets = [5, 10, 20, 25, 50, 100];

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(
      text: formatDimensionValue(widget.value),
    );
    _focusNode.addListener(() {
      if (!_focusNode.hasFocus) _applyCurrentText();
    });
  }

  @override
  void didUpdateWidget(covariant _GridSizeSetting oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && !_focusNode.hasFocus) {
      _textController.text = formatDimensionValue(widget.value);
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _textController.dispose();
    super.dispose();
  }

  void _applyText(String raw) {
    final parsed = double.tryParse(raw.trim());
    if (parsed == null || !parsed.isFinite) {
      _textController.text = formatDimensionValue(widget.value);
      return;
    }
    final next = normalizeGridSize(parsed);
    _textController.text = formatDimensionValue(next);
    widget.controller.setGridSize(next);
  }

  void _applyCurrentText() {
    if (!mounted) return;
    _applyText(_textController.text);
  }

  @override
  Widget build(BuildContext context) {
    final muted = ArsiranPalette.mutedText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SettingsOptionGrid(
          columns: 3,
          children: [
            for (final preset in _presets)
              _SettingsToolbarCard(
                key: ValueKey('settings-grid-size-${preset.round()}'),
                icon: LucideIcons.grid3x3,
                label: '${preset.round()} px',
                selected: (widget.value - preset).abs() < 0.001,
                onTap: () => widget.controller.setGridSize(preset),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                key: const ValueKey('settings-grid-size-field'),
                controller: _textController,
                focusNode: _focusNode,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.done,
                style: TextStyle(
                  fontSize: 12.5,
                  color: ArsiranPalette.primaryText,
                  fontFamily: 'JetBrains Mono',
                ),
                decoration: InputDecoration(
                  labelText: 'Custom grid size',
                  labelStyle: TextStyle(
                    fontSize: 11.5,
                    color: muted,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                  suffixText: 'px',
                  suffixStyle: TextStyle(
                    fontSize: 11,
                    color: muted,
                    fontFamily: 'JetBrains Mono',
                  ),
                  filled: true,
                  fillColor: ArsiranPalette.adapt(const Color(0x14FFFFFF)),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: ArsiranPalette.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: ArsiranPalette.accent),
                  ),
                ),
                onFieldSubmitted: _applyText,
              ),
            ),
            const SizedBox(width: 8),
            _SettingsToolbarCard(
              key: const ValueKey('settings-grid-size-apply'),
              icon: LucideIcons.check,
              label: 'Apply',
              selected: false,
              onTap: _applyCurrentText,
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Allowed range: 1–500 px. The grid toggle in the editor header shows the grid using this spacing.',
          style: TextStyle(
            color: muted,
            fontSize: 10.5,
            height: 1.35,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
      ],
    );
  }
}

class _SettingsToolbarCard extends StatelessWidget {
  const _SettingsToolbarCard({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.iconBuilder,
    this.locked = false,
  });

  final IconData? icon;
  final Widget Function(Color color)? iconBuilder;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final phone = isPhonePortrait(context);
    final accent = ArsiranPalette.accent;
    final iconColor = selected
        ? ArsiranPalette.onAccent
        : ArsiranPalette.mutedText;
    return Opacity(
      opacity: locked ? 0.55 : 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: phone ? null : 42,
          constraints: phone
              ? const BoxConstraints(minHeight: 48)
              : const BoxConstraints(minHeight: 42),
          padding: EdgeInsets.symmetric(
            horizontal: 10,
            vertical: phone ? 8 : 0,
          ),
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: 0.16)
                : ArsiranPalette.adapt(const Color(0x14FFFFFF)),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? accent : ArsiranPalette.border,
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
                  color: selected
                      ? accent
                      : ArsiranPalette.adapt(const Color(0x1FFFFFFF)),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected
                        ? accent
                        : ArsiranPalette.adapt(const Color(0x33FFFFFF)),
                  ),
                ),
                child: iconBuilder != null
                    ? iconBuilder!(iconColor)
                    : Icon(
                        icon ?? LucideIcons.settings,
                        size: 12,
                        color: iconColor,
                      ),
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: phone ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? ArsiranPalette.primaryText
                        : ArsiranPalette.secondaryText,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
              if (locked) ...[
                const SizedBox(width: 4),
                Icon(
                  LucideIcons.crown,
                  size: 11,
                  color: ArsiranPalette.accentSoft,
                ),
              ],
              if (selected) ...[
                const SizedBox(width: 5),
                Icon(LucideIcons.check, size: 13, color: accent),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Lays option chips out as a clean full-width / two-column grid on portrait
/// phones, while keeping the compact desktop Wrap layout.
class _SettingsOptionGrid extends StatelessWidget {
  const _SettingsOptionGrid({
    required this.children,
    this.columns = 2,
  });

  final List<Widget> children;
  final int columns;

  static const double _spacing = 8;

  @override
  Widget build(BuildContext context) {
    if (!isPhonePortrait(context)) {
      return Wrap(
        spacing: _spacing,
        runSpacing: _spacing,
        children: children,
      );
    }
    if (columns <= 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: _spacing),
            children[i],
          ],
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width =
            (constraints.maxWidth - _spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: _spacing,
          runSpacing: _spacing,
          children: [
            for (final child in children)
              SizedBox(width: width, child: child),
          ],
        );
      },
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
    this.trailing,
  });

  final Color border;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = ArsiranPalette.primaryText;
    final muted = ArsiranPalette.mutedText;
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.6,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: ArsiranPalette.adapt(const Color(0x0FFFFFFF)),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: ArsiranPalette.adapt(const Color(0x264F7DF3)),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 17, color: ArsiranPalette.accentSoft),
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
              const SizedBox(width: 8),
              trailing ?? Icon(LucideIcons.chevronRight, size: 16, color: muted),
            ],
          ),
        ),
      ),
    );
  }
}
