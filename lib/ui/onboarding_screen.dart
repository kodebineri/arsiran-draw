import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/free_limits.dart';
import '../core/settings_store.dart';
import '../core/units.dart';
import '../state/studio_controller.dart';
import 'app_palette.dart';
import 'onboarding_previews.dart';

class _OnboardingSlideData {
  const _OnboardingSlideData({
    required this.id,
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.mascotLine,
    required this.mascotAsset,
    required this.mascotAlt,
    required this.highlights,
    this.isPro = false,
  });

  final String id;
  final IconData icon;
  final String eyebrow;
  final String title;
  final String description;
  final String mascotLine;
  final String mascotAsset;
  final String mascotAlt;
  final List<String> highlights;
  final bool isPro;
}

final List<_OnboardingSlideData> _onboardingSlides = [
  const _OnboardingSlideData(
    id: 'intro',
    icon: LucideIcons.sparkles,
    eyebrow: 'Welcome',
    title: 'What is Arsiran Draw?',
    description:
        'A phone & tablet vector studio for stylus drawing, precise editing, '
        'and clean exports—all offline.',
    mascotLine: "Hi! I'm your drawing sidekick.",
    mascotAsset: 'assets/branding/onboarding_fox_hero.png',
    mascotAlt: 'Arsiran Draw fox mascot holding a paintbrush',
    highlights: [
      'Draw, trace, and edit real vector artwork',
      'Stylus, shapes, text, layers & multi-page projects',
      'Projects saved locally on your device',
    ],
  ),
  const _OnboardingSlideData(
    id: 'feature-1',
    icon: LucideIcons.penTool,
    eyebrow: 'Feature 1 of 3',
    title: 'Draw naturally, edit precisely',
    description:
        'Natural stylus strokes plus clean shapes, text, and smart snapping.',
    mascotLine: "Let's draw something great.",
    mascotAsset: 'assets/branding/onboarding_fox_paint.png',
    mascotAlt: 'Arsiran Draw fox mascot painting on a wooden easel',
    highlights: [
      'Pen, pencil & brush strokes',
      'Shapes, text & connectors',
      'Snapping, guides & rulers',
    ],
  ),
  const _OnboardingSlideData(
    id: 'feature-2',
    icon: LucideIcons.spline,
    eyebrow: 'Feature 2 of 3',
    title: 'Every curve stays editable',
    description:
        'Refine nodes, combine shapes, and organize layers across pages.',
    mascotLine: 'Tweak every detail with precision.',
    mascotAsset: 'assets/branding/onboarding_fox_plan.png',
    mascotAlt: 'Arsiran Draw fox mascot thoughtfully planning a curve',
    highlights: [
      'Nodes, Bezier handles & perspective',
      'Booleans, masks, groups & layers',
      'Multi-page projects & custom palettes',
    ],
  ),
  const _OnboardingSlideData(
    id: 'feature-3',
    icon: LucideIcons.fileCode,
    eyebrow: 'Feature 3 of 3',
    title: 'From import to finished export',
    description:
        'Trace images, open design files, and export crisp vector artwork.',
    mascotLine: 'Ready to export your work?',
    mascotAsset: 'assets/branding/onboarding_fox_wink.png',
    mascotAlt: 'Arsiran Draw fox mascot winking confidently',
    highlights: [
      'Image trace & SVG/PDF/AI/PSD import',
      'Export SVG, PDF, PNG, JPG, HTML & JSON',
      'Choose DPI and share from your phone or tablet',
    ],
  ),
  _OnboardingSlideData(
    id: 'pro',
    icon: LucideIcons.crown,
    eyebrow: 'Arsiran Draw Pro',
    title: 'Go further with Arsiran Draw Pro',
    description: 'Optional one-time upgrade. No subscription or sign-up.',
    mascotLine: 'One unlock. Every Pro tool included.',
    mascotAsset: 'assets/branding/onboarding_fox_celebrate.png',
    mascotAlt: 'Arsiran Draw fox mascot celebrating with paint splashes',
    highlights: [
      'Unlimited pages, palettes & custom fonts',
      'Canvases up to ${maxArtboardPixels.round()} px & exports up to '
          '${kMaxExportDpi.round()} DPI',
      'Pro brushes, templates & print-ready tools',
      'Special pricing on add-on packs with Pro',
    ],
    isPro: true,
  ),
];

/// First-launch onboarding walkthrough shown once after the splash screen.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.controller,
    this.onDone,
  });

  final StudioController controller;

  /// Called after finishing or skipping when onboarding is replayed as a
  /// pushed route (for example from Settings). When null, the app shell
  /// switches away from the first-launch onboarding automatically.
  final VoidCallback? onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _page = 0;
  bool _finishing = false;
  bool _interactionLocked = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    final onDone = widget.onDone;
    setState(() => _finishing = true);
    await widget.controller.completeOnboarding();
    if (!mounted) return;
    if (onDone != null) {
      onDone();
      return;
    }
    setState(() => _finishing = false);
  }

  Future<void> _goToPage(int index) async {
    if (index < 0 || index >= _onboardingSlides.length) return;
    await _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _nextPage() {
    if (_page >= _onboardingSlides.length - 1) {
      _finish();
      return;
    }
    _goToPage(_page + 1);
  }

  void _previousPage() {
    if (_page <= 0) return;
    _goToPage(_page - 1);
  }

  Future<void> _openPro(String? reason) async {
    await widget.controller.ensureProFeatureUnlocked(
      reason ??
          'Unlock Pro brushes, patterns, templates, and the full production toolkit with Arsiran Draw Pro.',
    );
  }

  void _handleInteractionChanged(bool active) {
    if (_interactionLocked == active) return;
    setState(() => _interactionLocked = active);
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final wide = screen.width >= 900;
    final compact = screen.width < 600;
    final isFirst = _page == 0;
    final isLast = _page == _onboardingSlides.length - 1;
    final slide = _onboardingSlides[_page];

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): _previousPage,
        const SingleActivator(LogicalKeyboardKey.arrowRight): _nextPage,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          key: const ValueKey('onboarding-screen'),
          backgroundColor: ArsiranPalette.isLiquid
              ? Colors.transparent
              : ArsiranPalette.pageBackground,
          body: Stack(
            fit: StackFit.expand,
            children: [
              const Positioned.fill(
                child: IgnorePointer(child: _OnboardingVectorBackdrop()),
              ),
              SafeArea(
                child: Column(
                  children: [
                    _buildHeader(
                      context,
                      compact: compact,
                      showAppearanceLabel: screen.width >= 640,
                      isLast: isLast,
                    ),
                    Expanded(
                      child: wide
                          ? _buildWideLayout(context, screen, slide)
                          : _buildPortraitLayout(context, screen, slide),
                    ),
                    _buildFooter(
                      context,
                      screen: screen,
                      slide: slide,
                      isFirst: isFirst,
                      isLast: isLast,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context, {
    required bool compact,
    required bool showAppearanceLabel,
    required bool isLast,
  }) {
    final horizontal = compact ? 16.0 : 44.0;
    return SizedBox(
      height: compact ? 52 : 72,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: horizontal),
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _OnboardingBrandMark(compact: compact),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _AppearanceButton(
              showLabel: showAppearanceLabel,
              controller: widget.controller,
            ),
            if (!isLast) ...[
              const SizedBox(width: 2),
              TextButton(
                key: const ValueKey('onboarding-skip'),
                onPressed: _finishing ? null : _finish,
                style: TextButton.styleFrom(
                  foregroundColor: ArsiranPalette.secondaryText,
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Skip',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
            ] else
              const SizedBox(width: 44),
          ],
        ),
      ),
    );
  }

  Widget _buildWideLayout(
    BuildContext context,
    Size screen,
    _OnboardingSlideData slide,
  ) {
    final gap = screen.width >= 1180 ? 56.0 : 32.0;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1320),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 44, vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 44,
                child: _MascotStage(slide: slide, layout: _MascotLayout.split),
              ),
              SizedBox(width: gap),
              Expanded(
                flex: 56,
                child: _buildSlidePager(context, screen),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPortraitLayout(
    BuildContext context,
    Size screen,
    _OnboardingSlideData slide,
  ) {
    final phone = screen.width < 600;
    if (phone) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Column(
          children: [
            _MascotStage(slide: slide, layout: _MascotLayout.phone),
            SizedBox(height: screen.height > 700 ? 6 : 2),
            Expanded(child: _buildSlidePager(context, screen)),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          _MascotStage(slide: slide, layout: _MascotLayout.portrait),
          Expanded(child: _buildSlidePager(context, screen)),
        ],
      ),
    );
  }

  Widget _buildSlidePager(BuildContext context, Size screen) {
    return PageView.builder(
      key: const ValueKey('onboarding-pages'),
      controller: _pageController,
      physics: _interactionLocked
          ? const NeverScrollableScrollPhysics()
          : const PageScrollPhysics(),
      itemCount: _onboardingSlides.length,
      onPageChanged: (index) => setState(() => _page = index),
      itemBuilder: (context, index) {
        final data = _onboardingSlides[index];
        return _OnboardingSlideContent(
          key: ValueKey('onboarding-slide-${data.id}'),
          data: data,
          screenWidth: screen.width,
          controller: widget.controller,
          onOpenPro: _openPro,
          onInteractionChanged: _handleInteractionChanged,
        );
      },
    );
  }

  Widget _buildFooter(
    BuildContext context, {
    required Size screen,
    required _OnboardingSlideData slide,
    required bool isFirst,
    required bool isLast,
  }) {
    final compact = screen.width < 600;
    final horizontal = compact ? 20.0 : (screen.width >= 900 ? 44.0 : 36.0);
    final bottom = compact ? 16.0 : 24.0;
    final accent = ArsiranPalette.accent;
    final pro = ArsiranPalette.pro;
    if (screen.width < 600) {
      return Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          6,
          16,
          screen.height < 720 ? 10 : 16,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              child: isFirst
                  ? const SizedBox.shrink()
                  : Tooltip(
                      message: 'Back',
                      child: InkWell(
                        key: const ValueKey('onboarding-back'),
                        onTap: _finishing ? null : _previousPage,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 42,
                          height: 48,
                          alignment: Alignment.center,
                          child: Icon(
                            LucideIcons.chevronLeft,
                            size: 22,
                            color: ArsiranPalette.secondaryText,
                          ),
                        ),
                      ),
                    ),
            ),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _onboardingSlides.length; i++)
                    SizedBox(
                      width: 18,
                      height: 44,
                      child: Center(
                        child: GestureDetector(
                          key: ValueKey('onboarding-dot-$i'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _goToPage(i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOutCubic,
                            width: i == _page ? 20 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: i == _page
                                  ? (_onboardingSlides[i].isPro
                                      ? pro
                                      : accent)
                                  : ArsiranPalette.borderStrong,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: screen.width < 360 ? 116 : 136,
              child: SizedBox(
                height: 50,
                child: FilledButton(
                  key: ValueKey(
                    isLast ? 'onboarding-finish' : 'onboarding-next',
                  ),
                  onPressed: _finishing ? null : _nextPage,
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: ArsiranPalette.onColor(accent),
                    padding: EdgeInsets.symmetric(
                      horizontal: isLast ? 10 : 14,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: const StadiumBorder(),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          isLast ? 'Start Free' : 'Next',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Plus Jakarta Sans',
                          ),
                        ),
                      ),
                      if (!isLast) ...[
                        const SizedBox(width: 4),
                        const Icon(LucideIcons.chevronRight, size: 16),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(horizontal, 8, horizontal, bottom),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1320),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final tight = constraints.maxWidth < 420;
              final leftWidth = tight ? 64.0 : (compact ? 96.0 : 120.0);
              final rightWidth = tight ? 108.0 : (compact ? 128.0 : 152.0);
              return Row(
                children: [
                  SizedBox(
                    width: leftWidth,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: isFirst
                          ? const SizedBox.shrink()
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                key: const ValueKey('onboarding-back'),
                                onPressed: _finishing ? null : _previousPage,
                                style: TextButton.styleFrom(
                                  foregroundColor:
                                      ArsiranPalette.secondaryText,
                                  minimumSize: const Size(0, 48),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                icon: const Icon(
                                  LucideIcons.chevronLeft,
                                  size: 20,
                                ),
                                label: Text(
                                  tight ? '' : 'Back',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    fontFamily: 'Plus Jakarta Sans',
                                  ),
                                ),
                              ),
                            ),
                    ),
                  ),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < _onboardingSlides.length; i++)
                          SizedBox(
                            width: tight ? 14 : 26,
                            height: 44,
                            child: Center(
                              child: GestureDetector(
                                key: ValueKey('onboarding-dot-$i'),
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _goToPage(i),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  curve: Curves.easeOutCubic,
                                  width: i == _page
                                      ? (tight ? 16 : 28)
                                      : 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: i == _page
                                        ? (_onboardingSlides[i].isPro
                                            ? pro
                                            : accent)
                                        : ArsiranPalette.borderStrong,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: rightWidth,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: FilledButton(
                          key: ValueKey(
                            isLast ? 'onboarding-finish' : 'onboarding-next',
                          ),
                          onPressed: _finishing ? null : _nextPage,
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: ArsiranPalette.onColor(accent),
                            minimumSize: const Size(0, 48),
                            padding: EdgeInsets.symmetric(
                              horizontal: tight ? 14 : 28,
                            ),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: const StadiumBorder(),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                isLast ? 'Start Free' : 'Next',
                                style: TextStyle(
                                  fontSize: tight ? 12.5 : 14,
                                  fontWeight: FontWeight.w700,
                                  fontFamily: 'Plus Jakarta Sans',
                                ),
                              ),
                              if (!isLast) ...[
                                const SizedBox(width: 4),
                                const Icon(LucideIcons.chevronRight, size: 16),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

String _themeShortLabel(AppThemePreference preference) => switch (preference) {
      AppThemePreference.system => 'System',
      AppThemePreference.dark => 'Dark',
      AppThemePreference.light => 'Light',
      AppThemePreference.liquidDark => 'Glass Dark',
      AppThemePreference.liquidLight => 'Glass Light',
    };

Color _themeSwatch(AppThemePreference preference) => switch (preference) {
      AppThemePreference.system => const Color(0xFF64748B),
      AppThemePreference.dark => const Color(0xFF111317),
      AppThemePreference.light => const Color(0xFFF3F5FA),
      AppThemePreference.liquidDark => const Color(0xFF1C2134),
      AppThemePreference.liquidLight => const Color(0xFFDCE7FB),
    };

Color _popoverColor(String hex) =>
    Color(int.parse('FF${hex.replaceFirst('#', '')}', radix: 16));

class _AppearanceButton extends StatelessWidget {
  const _AppearanceButton({
    required this.showLabel,
    required this.controller,
  });

  final bool showLabel;
  final StudioController controller;

  Future<void> _open(BuildContext context) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    final box = context.findRenderObject() as RenderBox?;
    final screenWidth = overlay?.size.width ?? MediaQuery.sizeOf(context).width;
    final buttonRight = box == null || overlay == null
        ? screenWidth - 20
        : box.localToGlobal(Offset(box.size.width, 0), ancestor: overlay).dx;
    final buttonBottom = box == null || overlay == null
        ? 60.0
        : box.localToGlobal(Offset(0, box.size.height), ancestor: overlay).dy;
    final left = math.max(12.0, buttonRight - 268);
    final top = buttonBottom + 6;
    await showDialog<void>(
      context: context,
      barrierColor: const Color(0x22000000),
      builder: (dialogContext) => Stack(
        children: [
          Positioned(
            left: left,
            top: top,
            width: 268,
            child: _AppearancePopover(controller: controller),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final current = controller.settings.theme;
        return InkWell(
          key: const ValueKey('onboarding-appearance'),
          onTap: () => _open(context),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 40,
            padding: EdgeInsets.symmetric(horizontal: showLabel ? 11 : 8),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  LucideIcons.palette,
                  size: 16,
                  color: ArsiranPalette.accentSoft,
                ),
                if (showLabel) ...[
                  const SizedBox(width: 6),
                  Text(
                    _themeShortLabel(current),
                    style: TextStyle(
                      color: ArsiranPalette.secondaryText,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AppearancePopover extends StatelessWidget {
  const _AppearancePopover({required this.controller});

  final StudioController controller;

  static const List<(String id, String label, String hex)> _accents = [
    ('cobalt', 'Cobalt', '#4F7DF3'),
    ('magenta', 'Ribbon Pink', '#E1308F'),
    ('tangerine', 'Fox Amber', '#E86A2C'),
    ('violet', 'Iris Violet', '#8B5CF6'),
  ];

  @override
  Widget build(BuildContext context) {
    final muted = ArsiranPalette.mutedText;
    return Material(
      color: Colors.transparent,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final settings = controller.settings;
          const defaultAccent = '#4F7DF3';
          final activeAccent =
              (settings.accentColor ?? defaultAccent).toUpperCase();
          return Container(
            key: const ValueKey('onboarding-appearance-popover'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: ArsiranPalette.dialogSurface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: ArsiranPalette.borderStrong),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.34),
                  blurRadius: 44,
                  offset: const Offset(0, 22),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Theme surface',
                  style: TextStyle(
                    color: muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final preference in AppThemePreference.values)
                      _PopoverChip(
                        key: ValueKey(
                          'onboarding-theme-${preference.name}',
                        ),
                        label: _themeShortLabel(preference),
                        leading: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: _themeSwatch(preference),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: ArsiranPalette.borderStrong,
                            ),
                          ),
                        ),
                        selected: settings.theme == preference,
                        onTap: () => controller.updateSettings(
                          settings.copyWith(theme: preference),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Accent color',
                  style: TextStyle(
                    color: muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (var i = 0; i < _accents.length; i++) ...[
                      Expanded(
                        child: Tooltip(
                          message: _accents[i].$2,
                          child: InkWell(
                            key: ValueKey(
                              'onboarding-accent-${_accents[i].$1}',
                            ),
                            onTap: () {
                              final hex = _accents[i].$3.toUpperCase();
                              controller.setAccentColor(
                                hex == defaultAccent ? null : hex,
                              );
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              height: 36,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: activeAccent == _accents[i].$3
                                    ? ArsiranPalette.surface
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: activeAccent == _accents[i].$3
                                      ? _popoverColor(_accents[i].$3)
                                      : ArsiranPalette.border,
                                  width: activeAccent == _accents[i].$3
                                      ? 1.5
                                      : 1,
                                ),
                              ),
                              child: Container(
                                width: 16,
                                height: 16,
                                decoration: BoxDecoration(
                                  color: _popoverColor(_accents[i].$3),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (i < _accents.length - 1) const SizedBox(width: 6),
                    ],
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PopoverChip extends StatelessWidget {
  const _PopoverChip({
    super.key,
    required this.label,
    required this.leading,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Widget leading;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? ArsiranPalette.accent.withValues(alpha: 0.16)
              : ArsiranPalette.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? ArsiranPalette.accent.withValues(alpha: 0.45)
                : ArsiranPalette.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            leading,
            const SizedBox(width: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected
                    ? ArsiranPalette.primaryText
                    : ArsiranPalette.secondaryText,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingBrandMark extends StatelessWidget {
  const _OnboardingBrandMark({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final textStyle = TextStyle(
      fontSize: compact ? 17 : 19,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.55,
      height: 1,
      fontFamily: 'Plus Jakarta Sans',
    );
    final logoSize = compact ? 32.0 : 36.0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: logoSize,
          height: logoSize,
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFE1308F).withValues(alpha: 0.22),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Image.asset(
            'assets/branding/onboarding_logo_mark.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
          ),
        ),
        const SizedBox(width: 10),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Arsiran ',
              style: textStyle.copyWith(color: ArsiranPalette.primaryText),
            ),
            ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (bounds) => const LinearGradient(
                colors: [
                  Color(0xFFFF8A1F),
                  Color(0xFFF0328A),
                  Color(0xFF8F4BFF),
                ],
              ).createShader(bounds),
              child: Text(
                'Draw',
                style: textStyle.copyWith(color: Colors.white),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

enum _MascotLayout { split, portrait, phone }

class _MascotStage extends StatelessWidget {
  const _MascotStage({required this.slide, required this.layout});

  final _OnboardingSlideData slide;
  final _MascotLayout layout;

  @override
  Widget build(BuildContext context) {
    final split = layout == _MascotLayout.split;
    final phone = layout == _MascotLayout.phone;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compactText = screenWidth < 600;
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final maxHeight = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : double.infinity;
        double mascotSize;
        if (phone) {
          final byScreen = (MediaQuery.sizeOf(context).height * 0.105)
              .clamp(64.0, 88.0)
              .toDouble();
          mascotSize = math.min(maxWidth * 0.22, byScreen);
        } else if (split) {
          final bubbleReserve = 98.0;
          final byHeight = maxHeight.isFinite
              ? (maxHeight - bubbleReserve).clamp(160.0, 380.0).toDouble()
              : 340.0;
          mascotSize = math.min(maxWidth * 0.86, byHeight);
        } else {
          final byScreen = (MediaQuery.sizeOf(context).height * 0.22)
              .clamp(96.0, 230.0)
              .toDouble();
          mascotSize = math.min(maxWidth * 0.62, byScreen);
        }
        final bubbleMaxWidth = split ? 320.0 : 300.0;
        final bubblePadding = phone
            ? EdgeInsets.symmetric(
                horizontal: compactText ? 12 : 16,
                vertical: 8,
              )
            : split
            ? const EdgeInsets.symmetric(horizontal: 24, vertical: 12)
            : EdgeInsets.symmetric(
                horizontal: compactText ? 16 : 20,
                vertical: compactText ? 8 : 10,
              );
        final mascotWidget = AnimatedSwitcher(
          duration: const Duration(milliseconds: 320),
          switchInCurve: const Cubic(0.22, 1, 0.36, 1),
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.96, end: 1).animate(animation),
              child: child,
            ),
          ),
          child: KeyedSubtree(
            key: ValueKey('mascot-${slide.id}'),
            child: Image.asset(
              slide.mascotAsset,
              key: const ValueKey('onboarding-mascot'),
              width: mascotSize,
              height: mascotSize,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              semanticLabel: slide.mascotAlt,
            ),
          ),
        );
        final glowColors = slide.isPro
            ? [
                ArsiranPalette.pro.withValues(alpha: 0.34),
                const Color(0xFFE1308F).withValues(alpha: 0.14),
                ArsiranPalette.pro.withValues(alpha: 0),
              ]
            : [
                ArsiranPalette.accent.withValues(alpha: 0.22),
                const Color(0xFFF0328A).withValues(alpha: 0.09),
                ArsiranPalette.accent.withValues(alpha: 0),
              ];
        final bubbleWidget = AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: const Cubic(0.16, 1, 0.3, 1),
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.12),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
          child: _MascotBubble(
            key: ValueKey('mascot-bubble-${slide.id}'),
            message: slide.mascotLine,
            split: split,
            compactText: compactText,
            padding: bubblePadding,
            tailLeft: phone,
          ),
        );
        final mascotVisual = SizedBox(
          width: mascotSize * 1.08,
          height: mascotSize * 1.08,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: mascotSize * 1.02,
                height: mascotSize * 1.02,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: glowColors,
                    stops: const [0, 0.55, 1],
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  width: mascotSize * (split ? 0.58 : 0.44),
                  height: split ? 14 : 8,
                  margin: EdgeInsets.only(
                    bottom: mascotSize * (split ? 0.06 : 0.04),
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: Colors.black.withValues(alpha: 0.18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.24),
                        blurRadius: 14,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                ),
              ),
              mascotWidget,
            ],
          ),
        );
        if (phone) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              mascotVisual,
              const SizedBox(width: 8),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: bubbleWidget,
                ),
              ),
            ],
          );
        }
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: math.min(bubbleMaxWidth, maxWidth * 0.88),
                ),
                child: bubbleWidget,
              ),
              SizedBox(height: split ? 16 : 10),
              mascotVisual,
            ],
          ),
        );
      },
    );
  }
}

class _MascotBubble extends StatelessWidget {
  const _MascotBubble({
    super.key,
    required this.message,
    required this.split,
    required this.compactText,
    required this.padding,
    this.tailLeft = false,
  });

  final String message;
  final bool split;
  final bool compactText;
  final EdgeInsets padding;

  /// Phone row layout places the mascot to the left of the bubble, so the tail
  /// points left toward the mascot instead of down toward the mascot below.
  final bool tailLeft;

  @override
  Widget build(BuildContext context) {
    final fill = ArsiranPalette.onboardingBubble;
    final border = ArsiranPalette.borderStrong;
    final tailSize = split ? 14.0 : 12.0;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Container(
          key: const ValueKey('onboarding-mascot-bubble'),
          padding: padding,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.14),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: ArsiranPalette.primaryText,
              fontSize: split
                  ? 15.5
                  : (compactText ? 12.5 : 14.5),
              height: 1.25,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.15,
              fontFamily: 'Plus Jakarta Sans',
            ),
          ),
        ),
        Positioned(
          left: tailLeft ? -5 : null,
          bottom: tailLeft ? null : (split ? -6 : -5),
          child: Transform.rotate(
            angle: math.pi / 4,
            child: Container(
              key: const ValueKey('onboarding-mascot-tail'),
              width: tailSize,
              height: tailSize,
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(2),
                border: Border(
                  left: tailLeft
                      ? BorderSide(color: border)
                      : BorderSide.none,
                  right: tailLeft
                      ? BorderSide.none
                      : BorderSide(color: border),
                  bottom: BorderSide(color: border),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _OnboardingSlideContent extends StatelessWidget {
  const _OnboardingSlideContent({
    super.key,
    required this.data,
    required this.screenWidth,
    required this.controller,
    required this.onOpenPro,
    required this.onInteractionChanged,
  });

  final _OnboardingSlideData data;
  final double screenWidth;
  final StudioController controller;
  final OnboardingOpenPro onOpenPro;
  final OnboardingInteractionChanged onInteractionChanged;

  @override
  Widget build(BuildContext context) {
    final pro = ArsiranPalette.pro;
    final accentSoft = ArsiranPalette.accentSoft;
    final accentColor = data.isPro ? pro : accentSoft;
    final wash = data.isPro
        ? ArsiranPalette.proSoft
        : ArsiranPalette.accent.withValues(alpha: 0.16);
    final phone = screenWidth < 600;
    final titleSize = screenWidth >= 1180
        ? 38.0
        : (screenWidth >= 600 ? 32.0 : (phone ? 22.5 : 24.0));
    final bodySize = screenWidth >= 600 ? 15.5 : (phone ? 13.0 : 13.5);
    final highlightSize = screenWidth >= 600 ? 14.5 : (phone ? 12.5 : 13.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(vertical: phone ? 8 : 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(
                0,
                constraints.maxHeight - (phone ? 16 : 24),
              ),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (phone)
                      Text(
                        data.eyebrow.toUpperCase(),
                        style: TextStyle(
                          color: accentColor,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      )
                    else
                      Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: wash,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              data.icon,
                              size: 18,
                              color: accentColor,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              data.eyebrow.toUpperCase(),
                              style: TextStyle(
                                color: accentColor,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.15,
                                fontFamily: 'Plus Jakarta Sans',
                              ),
                            ),
                          ),
                        ],
                      ),
                    SizedBox(height: phone ? 8 : 14),
                    Text(
                      data.title,
                      style: TextStyle(
                        color: ArsiranPalette.primaryText,
                        fontSize: titleSize,
                        fontWeight: FontWeight.w700,
                        height: 1.12,
                        letterSpacing: phone ? -0.4 : -0.9,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                    SizedBox(height: phone ? 8 : 10),
                    Text(
                      data.description,
                      style: TextStyle(
                        color: ArsiranPalette.mutedText,
                        fontSize: bodySize,
                        height: 1.45,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                    SizedBox(height: phone ? 10 : 18),
                    OnboardingSlidePreview(
                      slideId: data.id,
                      onOpenPro: onOpenPro,
                      onInteractionChanged: onInteractionChanged,
                    ),
                    if (!phone) ...[
                      const SizedBox(height: 18),
                      for (final item in data.highlights)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 18,
                                height: 18,
                                margin: const EdgeInsets.only(top: 1),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: wash,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  LucideIcons.check,
                                  size: 12,
                                  color: accentColor,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  item,
                                  style: TextStyle(
                                    color: ArsiranPalette.secondaryText,
                                    fontSize: highlightSize,
                                    height: 1.4,
                                    fontFamily: 'Plus Jakarta Sans',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                    if (data.isPro) ...[
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          for (final (i, text)
                              in const [
                                'One-time purchase',
                                'No subscription',
                                'Yours to keep',
                              ].indexed) ...[
                            if (i > 0)
                              Text(
                                '·',
                                style: TextStyle(
                                  color: ArsiranPalette.mutedText,
                                  fontSize: 12,
                                ),
                              ),
                            Text(
                              text,
                              style: TextStyle(
                                color: ArsiranPalette.mutedText,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                fontFamily: 'Plus Jakarta Sans',
                              ),
                            ),
                          ],
                        ],
                      ),
                      _OnboardingPushSuggestion(controller: controller),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _OnboardingPushSuggestion extends StatelessWidget {
  const _OnboardingPushSuggestion({required this.controller});

  final StudioController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.pushNotificationsAvailable) {
          return const SizedBox.shrink();
        }
        final enabled = controller.settings.pushNotificationsEnabled;
        final busy = controller.pushNotificationsBusy;
        final accent = ArsiranPalette.accent;
        final accentSoft = ArsiranPalette.accentSoft;
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Container(
            key: const ValueKey('onboarding-push-suggestion'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: ArsiranPalette.adapt(const Color(0x0FFFFFFF)),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: enabled
                    ? accent.withValues(alpha: 0.55)
                    : ArsiranPalette.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        enabled ? LucideIcons.check : LucideIcons.bellRing,
                        size: 17,
                        color: accentSoft,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            enabled ? 'Notifications are on' : 'Stay in the loop',
                            key: const ValueKey('onboarding-push-title'),
                            style: TextStyle(
                              color: ArsiranPalette.primaryText,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'Plus Jakarta Sans',
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            enabled
                                ? 'You may receive occasional Arsiran Draw updates about new brushes, templates, and features.'
                                : 'Optional updates about new brushes, templates, and features. No third-party ads and no artwork data.',
                            key: const ValueKey('onboarding-push-status'),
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
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 40,
                  child: FilledButton.icon(
                    key: const ValueKey('onboarding-push-enable'),
                    onPressed: enabled || busy
                        ? null
                        : () {
                            unawaited(
                              controller.setPushNotificationsEnabled(true),
                            );
                          },
                    icon: busy
                        ? SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: ArsiranPalette.onAccent,
                            ),
                          )
                        : Icon(
                            enabled ? LucideIcons.check : LucideIcons.bellRing,
                            size: 16,
                          ),
                    label: Text(
                      busy
                          ? 'Requesting permission...'
                          : (enabled
                                ? 'Notifications enabled'
                                : 'Enable notifications'),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: ArsiranPalette.onAccent,
                      disabledBackgroundColor: accent.withValues(alpha: 0.14),
                      disabledForegroundColor: accentSoft,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _OnboardingVectorBackdrop extends StatelessWidget {
  const _OnboardingVectorBackdrop();

  @override
  Widget build(BuildContext context) {
    final isLight = !ArsiranPalette.isDark;
    final accent = ArsiranPalette.accent;
    final pro = ArsiranPalette.pro;
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-0.82, -0.78),
              radius: 0.85,
              colors: [
                accent.withValues(alpha: isLight ? 0.12 : 0.13),
                accent.withValues(alpha: 0),
              ],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0.86, 0.82),
              radius: 0.72,
              colors: [
                (isLight ? const Color(0xFFE1308F) : pro)
                    .withValues(alpha: isLight ? 0.06 : 0.045),
                pro.withValues(alpha: 0),
              ],
            ),
          ),
        ),
        CustomPaint(
          painter: _OnboardingVectorPainter(
            isLight: isLight,
            accentSoft: ArsiranPalette.accentSoft,
          ),
        ),
      ],
    );
  }
}

class _OnboardingVectorPainter extends CustomPainter {
  const _OnboardingVectorPainter({
    required this.isLight,
    required this.accentSoft,
  });

  final bool isLight;
  final Color accentSoft;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.scale(size.width / 1440, size.height / 900);
    final mainStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..color = isLight
          ? const Color(0x140F172A)
          : const Color(0x11FFFFFF);
    final guideStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = isLight
          ? const Color(0x243D6BE8)
          : const Color(0x1F7DA2FF);
    final nodeFill = isLight ? const Color(0xFFFFFFFF) : const Color(0xFF111317);

    // Top-right sweeping curves.
    canvas.drawPath(
      Path()
        ..moveTo(860, -40)
        ..cubicTo(980, 210, 1210, 180, 1500, 320),
      mainStroke,
    );
    canvas.drawPath(
      Path()
        ..moveTo(960, -20)
        ..cubicTo(1100, 180, 1280, 80, 1480, 220),
      guideStroke,
    );
    canvas.drawLine(
      const Offset(1030, 90),
      const Offset(1270, 230),
      guideStroke,
    );
    final nodeStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = guideStroke.color;
    canvas.drawCircle(const Offset(1030, 90), 3, Paint()..color = nodeFill);
    canvas.drawCircle(const Offset(1030, 90), 3, nodeStroke);
    canvas.drawCircle(const Offset(1270, 230), 3, Paint()..color = nodeFill);
    canvas.drawCircle(const Offset(1270, 230), 3, nodeStroke);
    final rect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(1146, 156, 8, 8),
      const Radius.circular(1.5),
    );
    canvas.drawRRect(rect, Paint()..color = nodeFill);
    canvas.drawRRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = guideStroke.color,
    );

    // Bottom-left sweeping curve.
    canvas.drawPath(
      Path()
        ..moveTo(-60, 660)
        ..cubicTo(180, 540, 320, 790, 620, 730),
      mainStroke,
    );
    canvas.drawLine(
      const Offset(120, 590),
      const Offset(340, 760),
      guideStroke,
    );
    canvas.drawCircle(const Offset(120, 590), 3, Paint()..color = nodeFill);
    canvas.drawCircle(const Offset(120, 590), 3, nodeStroke);
    canvas.drawCircle(const Offset(340, 760), 3, Paint()..color = nodeFill);
    canvas.drawCircle(const Offset(340, 760), 3, nodeStroke);
    final rect2 = RRect.fromRectAndRadius(
      const Rect.fromLTWH(226, 671, 8, 8),
      const Radius.circular(1.5),
    );
    canvas.drawRRect(rect2, Paint()..color = nodeFill);
    canvas.drawRRect(
      rect2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = guideStroke.color,
    );

    // Subtle registration ticks.
    canvas.drawPath(
      Path()
        ..moveTo(1360, 808)
        ..lineTo(1378, 808)
        ..moveTo(1360, 808)
        ..lineTo(1360, 790)
        ..moveTo(1360, 808)
        ..lineTo(1352, 816),
      mainStroke,
    );
    canvas.drawPath(
      Path()
        ..moveTo(80, 120)
        ..lineTo(62, 120)
        ..moveTo(80, 120)
        ..lineTo(80, 138),
      mainStroke,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OnboardingVectorPainter oldDelegate) =>
      oldDelegate.isLight != isLight ||
      oldDelegate.accentSoft != accentSoft;
}
