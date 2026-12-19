import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'core/font_manager.dart';
import 'state/studio_controller.dart';
import 'ui/studio_screen.dart';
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

class KromiaApp extends StatelessWidget {
  const KromiaApp({super.key, required this.controller});

  final StudioController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kromia Vector Studio',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF111317),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF4F7DF3),
          secondary: Color(0xFF7DA2FF),
          surface: Color(0xFF191C23),
        ),
        fontFamily: 'Plus Jakarta Sans',
        splashFactory: NoSplash.splashFactory,
        switchTheme: SwitchThemeData(
          thumbColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? Colors.white
                : const Color(0xFFCBD5E1),
          ),
          trackColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? const Color(0xFF4F7DF3)
                : const Color(0x33FFFFFF),
          ),
          trackOutlineColor:
              const WidgetStatePropertyAll<Color>(Colors.transparent),
        ),
        sliderTheme: const SliderThemeData(
          activeTrackColor: Color(0xFF4F7DF3),
          inactiveTrackColor: Color(0x26FFFFFF),
          thumbColor: Colors.white,
          trackHeight: 3,
        ),
        tooltipTheme: TooltipThemeData(
          decoration: BoxDecoration(
            color: const Color(0xFF0D0F14),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0x26FFFFFF)),
          ),
          textStyle: const TextStyle(
            fontSize: 12,
            color: Colors.white,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
      ),
      home: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          return Stack(
            children: [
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
        },
      ),
    );
  }
}
