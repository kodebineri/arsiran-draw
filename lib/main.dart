import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'core/font_manager.dart';
import 'core/import_types.dart';
import 'core/open_with_service.dart';
import 'core/settings_store.dart';
import 'state/studio_controller.dart';
import 'ui/app_palette.dart';
import 'ui/liquid_glass_background.dart';
import 'ui/missing_fonts_dialog.dart';
import 'ui/studio_screen.dart';
import 'ui/visual_effects.dart';
import 'ui/welcome_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LucideIcons.forceCompileTimeTreeShaking();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarDividerColor: Colors.transparent,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarContrastEnforced: false,
    ),
  );
  final controller = StudioController();
  await controller.init();
  await FontManager.instance.init();
  runApp(KromiaApp(controller: controller));
}

class KromiaApp extends StatefulWidget {
  const KromiaApp({
    super.key,
    required this.controller,
    this.openWithService,
  });

  final StudioController controller;
  final OpenWithService? openWithService;

  @override
  State<KromiaApp> createState() => _KromiaAppState();
}

class _KromiaAppState extends State<KromiaApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final OpenWithService _openWith =
      widget.openWithService ?? const OpenWithService();

  StudioController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _openWith.setFileHandler(_handleOpenFiles);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadInitialFiles();
    });
  }

  @override
  void dispose() {
    _openWith.setFileHandler(null);
    super.dispose();
  }

  Future<void> _loadInitialFiles() async {
    final paths = await _openWith.initialFiles();
    if (!mounted || paths.isEmpty) return;
    await _handleOpenFiles(paths);
  }

  Future<void> _handleOpenFiles(List<String> paths) async {
    if (!mounted || paths.isEmpty) return;
    await controller.openExternalFiles(
      paths,
      fontResolver: (missing) async {
        final context = _navigatorKey.currentContext;
        if (context == null) {
          return const MissingFontResolution(
            action: MissingFontAction.replace,
            replacementFont: 'Plus Jakarta Sans',
          );
        }
        return resolveMissingFontsWithDialog(context, missing);
      },
    );
  }

  ThemeMode _themeMode(AppThemePreference preference) {
    switch (preference) {
      case AppThemePreference.system:
        return ThemeMode.system;
      case AppThemePreference.dark:
      case AppThemePreference.liquidDark:
        return ThemeMode.dark;
      case AppThemePreference.light:
      case AppThemePreference.liquidLight:
        return ThemeMode.light;
    }
  }

  ThemeData _buildTheme(Brightness brightness, {bool liquid = false}) {
    final dark = brightness == Brightness.dark;
    final accent = KromiaPalette.accentForTheme(dark: dark, liquid: liquid);
    final accentSoft = KromiaPalette.accentSoftForTheme(
      dark: dark,
      liquid: liquid,
    );
    final onAccent = KromiaPalette.onColor(accent);
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: liquid
          ? Colors.transparent
          : (dark ? const Color(0xFF111317) : const Color(0xFFEEF2F7)),
      colorScheme: dark
          ? ColorScheme.dark(
              primary: accent,
              onPrimary: onAccent,
              secondary: accentSoft,
              onSecondary: KromiaPalette.onColor(accentSoft),
              surface: liquid
                  ? const Color(0xFF14223B)
                  : const Color(0xFF191C23),
            )
          : ColorScheme.light(
              primary: accent,
              onPrimary: onAccent,
              secondary: accentSoft,
              onSecondary: KromiaPalette.onColor(accentSoft),
              surface: const Color(0xFFFBFCFE),
            ),
      fontFamily: 'Plus Jakarta Sans',
      splashFactory: NoSplash.splashFactory,
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? onAccent
              : (liquid
                  ? (dark
                      ? const Color(0xFFD6E3F8)
                      : const Color(0xFF7B8FAB))
                  : const Color(0xFFCBD5E1)),
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? accent
              : (dark
                  ? const Color(0x33FFFFFF)
                  : const Color(0x33000000)),
        ),
        trackOutlineColor:
            const WidgetStatePropertyAll<Color>(Colors.transparent),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: accent,
        inactiveTrackColor:
            dark ? const Color(0x26FFFFFF) : const Color(0x26000000),
        thumbColor: dark ? Colors.white : accent,
        trackHeight: 3,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: liquid
              ? (dark
                  ? const Color(0xE614223B)
                  : const Color(0xE6FFFFFF))
              : (dark ? const Color(0xFF0D0F14) : Colors.white),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: liquid
                ? (dark
                    ? const Color(0x4DC4ECFF)
                    : const Color(0x262F5A94))
                : (dark
                    ? const Color(0x26FFFFFF)
                    : const Color(0x1F0F172A)),
          ),
        ),
        textStyle: TextStyle(
          fontSize: 12,
          color: dark ? Colors.white : const Color(0xFF0F172A),
          fontFamily: 'Plus Jakarta Sans',
        ),
      ),
    );
  }

  Widget _buildHome(BuildContext context) {
    final liquid = KromiaPalette.isLiquid;
    return Stack(
      children: [
        if (liquid)
          Positioned.fill(
            child: LiquidGlassBackground(dark: KromiaPalette.isDark),
          ),
        if (!controller.initialized)
          const ColoredBox(
            color: Color(0xFF111317),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (controller.showWelcome)
          WelcomeScreen(controller: controller)
        else
          StudioScreen(controller: controller),
        if (controller.toast != null)
          Positioned(
            left: 0,
            right: 0,
            top: 68,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xEE0D0F14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0x33FFFFFF)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x66000000),
                        blurRadius: 18,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Text(
                    controller.toast!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFF8FAFC),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppSettings>(
      valueListenable: controller.settingsNotifier,
      builder: (context, settings, _) {
        final preference = settings.theme;
        KromiaPalette.setThemePreference(preference);
        KromiaPalette.setAccentHex(settings.accentColor);
        KromiaVisualEffects.setEnabled(settings.visualEffects);
        final liquid = preference == AppThemePreference.liquidDark ||
            preference == AppThemePreference.liquidLight;
        return MaterialApp(
          navigatorKey: _navigatorKey,
          title: 'Kromia Vector Studio',
          debugShowCheckedModeBanner: false,
          themeMode: _themeMode(preference),
          theme: _buildTheme(Brightness.light, liquid: liquid),
          darkTheme: _buildTheme(Brightness.dark, liquid: liquid),
          builder: (context, child) {
            final brightness = Theme.of(context).brightness;
            KromiaPalette.setBrightness(brightness);
            final dark = brightness == Brightness.dark;
            SystemChrome.setSystemUIOverlayStyle(
              SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness:
                    dark ? Brightness.light : Brightness.dark,
                statusBarBrightness:
                    dark ? Brightness.dark : Brightness.light,
                systemNavigationBarColor: Colors.transparent,
                systemNavigationBarIconBrightness:
                    dark ? Brightness.light : Brightness.dark,
                systemNavigationBarDividerColor: Colors.transparent,
                systemStatusBarContrastEnforced: false,
                systemNavigationBarContrastEnforced: false,
              ),
            );
            return child ?? const SizedBox.shrink();
          },
          home: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => _buildHome(context),
          ),
        );
      },
    );
  }
}
