import 'dart:async';
import 'dart:io' show Platform;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'core/app_info.dart';
import 'core/drag_drop_service.dart';
import 'core/env_config.dart';
import 'core/font_manager.dart';
import 'core/import_types.dart';
import 'core/open_with_service.dart';
import 'core/push_notification_service.dart';
import 'core/settings_store.dart';
import 'models/vector.dart' show Point;
import 'state/studio_controller.dart';
import 'ui/app_palette.dart';
import 'ui/fox_toast.dart';
import 'ui/liquid_glass_background.dart';
import 'ui/missing_fonts_dialog.dart';
import 'ui/onboarding_screen.dart';
import 'pro_bridge/pro_api.dart';
import 'ui/splash_screen.dart';
import 'ui/studio_screen.dart';
import 'ui/visual_effects.dart';
import 'ui/welcome_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EnvConfig.load();
  registerFirebaseMessagingBackgroundHandler();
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
  final appInfo = await AppInfo.load();
  final controller = StudioController(appInfo: appInfo);
  await controller.init();
  await FontManager.instance.init();
  runApp(ArsiranApp(controller: controller));
}

class ArsiranApp extends StatefulWidget {
  const ArsiranApp({
    super.key,
    required this.controller,
    this.openWithService,
    this.dragDropService,
    this.enableSplash,
    this.splashDuration = const Duration(milliseconds: 2200),
  });

  final StudioController controller;
  final OpenWithService? openWithService;
  final DragDropService? dragDropService;

  /// Overrides the launch splash. When null it is enabled in normal app runs
  /// and skipped in the Flutter test harness.
  final bool? enableSplash;
  final Duration splashDuration;

  @override
  State<ArsiranApp> createState() => _ArsiranAppState();
}

class _ArsiranAppState extends State<ArsiranApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final GlobalKey _canvasAreaKey = GlobalKey();
  late final OpenWithService _openWith =
      widget.openWithService ?? const OpenWithService();
  late final DragDropService _dragDrop =
      widget.dragDropService ?? const DragDropService();
  bool _dragHovering = false;
  Offset? _dragHoverPosition;
  bool _showSplash = false;

  StudioController get controller => widget.controller;
  static bool get _isTestEnvironment =>
      Platform.environment['FLUTTER_TEST'] == 'true';

  @override
  void initState() {
    super.initState();
    _showSplash = widget.enableSplash ?? !_isTestEnvironment;
    controller.setProUpgradePresenter(_presentProSheet);
    _openWith.setFileHandler(_handleOpenFiles);
    _dragDrop.setHandler(_handleDragDropEvent);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadInitialFiles();
    });
  }

  @override
  void didUpdateWidget(covariant ArsiranApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.setProUpgradePresenter(null);
      controller.setProUpgradePresenter(_presentProSheet);
    }
  }

  @override
  void dispose() {
    controller.setProUpgradePresenter(null);
    _openWith.setFileHandler(null);
    _dragDrop.setHandler(null);
    super.dispose();
  }

  Future<bool> _presentProSheet({String? reason}) async {
    final context = _navigatorKey.currentContext;
    if (context == null) {
      await controller.presentBrushBundlePaywall();
      return controller.brushBundleUnlocked;
    }
    return showProUpgradeSheet(context, controller, reason: reason);
  }

  Future<void> _loadInitialFiles() async {
    final paths = await _openWith.initialFiles();
    if (!mounted || paths.isEmpty) return;
    await _handleOpenFiles(paths);
  }

  void _handleDragDropEvent(DragDropEvent event) {
    if (!mounted) return;
    switch (event.type) {
      case DragDropEventType.hover:
        if (!controller.initialized) return;
        if (_dragHovering && _dragHoverPosition == event.position) return;
        setState(() {
          _dragHovering = true;
          _dragHoverPosition = event.position;
        });
      case DragDropEventType.leave:
        if (!_dragHovering) return;
        setState(() {
          _dragHovering = false;
          _dragHoverPosition = null;
        });
      case DragDropEventType.drop:
        if (_dragHovering) {
          setState(() {
            _dragHovering = false;
            _dragHoverPosition = null;
          });
        }
        unawaited(_handleDrop(event.paths, event.position));
    }
  }

  Point? _dropWorldPoint(Offset logicalPosition) {
    if (controller.showWelcome || !controller.hasActiveCanvas) return null;
    final renderObject = _canvasAreaKey.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return null;
    final local = renderObject.globalToLocal(logicalPosition);
    if (local.dx < 0 ||
        local.dy < 0 ||
        local.dx > renderObject.size.width ||
        local.dy > renderObject.size.height) {
      return null;
    }
    final viewport = controller.viewport;
    return viewport.screenToWorld(Point(local.dx, local.dy));
  }

  Future<void> _handleDrop(List<String> paths, Offset position) async {
    final cleanPaths = paths.where((path) => path.trim().isNotEmpty).toList();
    if (cleanPaths.isEmpty) {
      controller.showToast('No supported files to import');
      return;
    }
    await _handleOpenFiles(cleanPaths, dropPoint: _dropWorldPoint(position));
  }

  Future<void> _handleOpenFiles(List<String> paths, {Point? dropPoint}) async {
    if (!mounted || paths.isEmpty) return;
    await controller.openExternalFiles(
      paths,
      dropPoint: dropPoint,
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
    final accent = ArsiranPalette.accentForTheme(dark: dark, liquid: liquid);
    final accentSoft = ArsiranPalette.accentSoftForTheme(
      dark: dark,
      liquid: liquid,
    );
    final onAccent = ArsiranPalette.onColor(accent);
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
              onSecondary: ArsiranPalette.onColor(accentSoft),
              surface: liquid
                  ? const Color(0xFF12161F)
                  : const Color(0xFF191C23),
            )
          : ColorScheme.light(
              primary: accent,
              onPrimary: onAccent,
              secondary: accentSoft,
              onSecondary: ArsiranPalette.onColor(accentSoft),
              surface: const Color(0xFFFBFCFE),
            ),
      fontFamily: 'Plus Jakarta Sans',
      splashFactory: NoSplash.splashFactory,
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? onAccent
              : (liquid
                    ? (dark ? const Color(0xFFD6E3F8) : const Color(0xFF7B8FAB))
                    : const Color(0xFFCBD5E1)),
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? accent
              : (dark ? const Color(0x33FFFFFF) : const Color(0x33000000)),
        ),
        trackOutlineColor: const WidgetStatePropertyAll<Color>(
          Colors.transparent,
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: accent,
        inactiveTrackColor: dark
            ? const Color(0x26FFFFFF)
            : const Color(0x26000000),
        thumbColor: dark ? Colors.white : accent,
        trackHeight: 3,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: liquid
              ? (dark ? const Color(0xEB12161F) : const Color(0xF5FFFFFF))
              : (dark ? const Color(0xFF0D0F14) : Colors.white),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: liquid
                ? (dark ? const Color(0x26FFFFFF) : const Color(0x1F1B2230))
                : (dark ? const Color(0x26FFFFFF) : const Color(0x1F0F172A)),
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

  void _finishSplash() {
    if (!mounted || !_showSplash) return;
    setState(() => _showSplash = false);
  }

  Widget _buildHome(BuildContext context) {
    if (_showSplash) {
      return SplashScreen(
        duration: widget.splashDuration,
        onFinish: _finishSplash,
      );
    }
    final liquid = ArsiranPalette.isLiquid;
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          if (liquid)
            Positioned.fill(
              child: LiquidGlassBackground(dark: ArsiranPalette.isDark),
            ),
          if (!controller.initialized)
            const ColoredBox(
              color: Color(0xFF111317),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (controller.showOnboarding)
            OnboardingScreen(controller: controller)
          else if (controller.showWelcome)
            WelcomeScreen(controller: controller)
          else
            StudioScreen(controller: controller, canvasAreaKey: _canvasAreaKey),
          if (_dragHovering)
            Positioned.fill(
              child: IgnorePointer(
                child: _DragDropOverlay(position: _dragHoverPosition),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppSettings>(
      valueListenable: controller.settingsNotifier,
      builder: (context, settings, _) {
        final preference = settings.theme;
        ArsiranPalette.setThemePreference(preference);
        ArsiranPalette.setAccentHex(settings.accentColor);
        ArsiranVisualEffects.setEnabled(settings.visualEffects);
        final liquid =
            preference == AppThemePreference.liquidDark ||
            preference == AppThemePreference.liquidLight;
        return MaterialApp(
          navigatorKey: _navigatorKey,
          title: 'Arsiran Draw',
          debugShowCheckedModeBanner: false,
          themeMode: _themeMode(preference),
          theme: _buildTheme(Brightness.light, liquid: liquid),
          darkTheme: _buildTheme(Brightness.dark, liquid: liquid),
          builder: (context, child) {
            final brightness = Theme.of(context).brightness;
            ArsiranPalette.setBrightness(brightness);
            final dark = brightness == Brightness.dark;
            SystemChrome.setSystemUIOverlayStyle(
              SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: dark
                    ? Brightness.light
                    : Brightness.dark,
                statusBarBrightness: dark ? Brightness.dark : Brightness.light,
                systemNavigationBarColor: Colors.transparent,
                systemNavigationBarIconBrightness: dark
                    ? Brightness.light
                    : Brightness.dark,
                systemNavigationBarDividerColor: Colors.transparent,
                systemStatusBarContrastEnforced: false,
                systemNavigationBarContrastEnforced: false,
              ),
            );
            return ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                return Stack(
                  children: [
                    child ?? const SizedBox.shrink(),
                    if (controller.toast != null)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 68,
                        child: IgnorePointer(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Center(
                              child: Material(
                                type: MaterialType.transparency,
                                child: AppToastBanner(
                                  message: controller.toast!,
                                  celebrate: controller.toastCelebrate,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            );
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

class _DragDropOverlay extends StatelessWidget {
  const _DragDropOverlay({this.position});

  final Offset? position;

  @override
  Widget build(BuildContext context) {
    final accent = ArsiranPalette.adapt(const Color(0xFF4F7DF3));
    final accentSoft = ArsiranPalette.adapt(const Color(0xFF7DA2FF));
    final cursor = position;
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              border: Border.all(color: accent, width: 3),
            ),
          ),
        ),
        if (cursor != null)
          Positioned(
            left: (cursor.dx - 54).clamp(8.0, double.infinity).toDouble(),
            top: (cursor.dy - 78).clamp(8.0, double.infinity).toDouble(),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: ArsiranPalette.adapt(const Color(0xEE0D0F14)),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0x664F7DF3)),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.imagePlus, size: 16, color: accentSoft),
                    const SizedBox(width: 6),
                    Text(
                      'Drop here',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: ArsiranPalette.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Center(
          child: Container(
            key: const ValueKey('drag-drop-overlay'),
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 22),
            decoration: BoxDecoration(
              color: ArsiranPalette.adapt(const Color(0xEE0D0F14)),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: accent, width: 1.5),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x88000000),
                  blurRadius: 30,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.imagePlus, size: 34, color: accentSoft),
                const SizedBox(height: 10),
                Text(
                  'Drop to import into canvas',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: ArsiranPalette.white,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Image, SVG, PDF, AI, EPS, or PSD',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: ArsiranPalette.adapt(const Color(0xFF94A3B8)),
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
