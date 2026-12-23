import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

/// Animated launch splash matching the web app's SplashScreen:
/// blurred brand-banner backdrop, popping colorful logo, gradient wordmark,
/// progress bar, and floating mascot in the bottom-right corner.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.onFinish,
    this.duration = const Duration(milliseconds: 2200),
  });

  final VoidCallback onFinish;

  /// Time before the exit transition begins on normal (non-reduced-motion)
  /// devices.
  final Duration duration;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const _popCurve = Cubic(0.16, 1, 0.3, 1);
  static const _progressCurve = Cubic(0.22, 1, 0.36, 1);

  late final AnimationController _entry;
  late final AnimationController _progress;
  late final AnimationController _float;
  late final Animation<double> _logo;
  late final Animation<double> _wordmark;
  late final Animation<double> _progressIntro;
  late final Animation<double> _mascotPop;

  Timer? _floatTimer;
  Timer? _exitTimer;
  Timer? _finishTimer;
  bool _started = false;
  bool _exiting = false;
  bool _reducedMotion = false;

  @override
  void initState() {
    super.initState();
    _entry = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 740),
    );
    final totalMs = widget.duration.inMilliseconds;
    final progressMs = totalMs <= 0
        ? 1
        : (totalMs * 2150 / 2200).round().clamp(1, 2150);
    _progress = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: progressMs),
    );
    _float = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );
    _logo = CurvedAnimation(
      parent: _entry,
      curve: const Interval(0, 520 / 740, curve: _popCurve),
    );
    _wordmark = CurvedAnimation(
      parent: _entry,
      curve: const Interval(100 / 740, 620 / 740, curve: _popCurve),
    );
    _progressIntro = CurvedAnimation(
      parent: _entry,
      curve: const Interval(180 / 740, 700 / 740, curve: _popCurve),
    );
    _mascotPop = CurvedAnimation(
      parent: _entry,
      curve: const Interval(120 / 740, 1, curve: _popCurve),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _reducedMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_reducedMotion) {
      _entry.value = 1;
      _progress.value = 1;
    } else {
      _entry.forward();
      _progress.forward();
      _floatTimer = Timer(const Duration(milliseconds: 760), () {
        if (mounted && !_reducedMotion) _float.repeat();
      });
    }
    final hold = _reducedMotion
        ? const Duration(milliseconds: 800)
        : widget.duration;
    _exitTimer = Timer(hold, () {
      if (!mounted || _exiting) return;
      setState(() => _exiting = true);
      _finishTimer = Timer(const Duration(milliseconds: 320), () {
        if (mounted) widget.onFinish();
      });
    });
  }

  @override
  void dispose() {
    _floatTimer?.cancel();
    _exitTimer?.cancel();
    _finishTimer?.cancel();
    _logo.removeListener(_noop);
    _wordmark.removeListener(_noop);
    _progressIntro.removeListener(_noop);
    _mascotPop.removeListener(_noop);
    _entry.dispose();
    _progress.dispose();
    _float.dispose();
    super.dispose();
  }

  void _noop() {}

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final sm = width >= 640;
    final md = width >= 768;
    final logoSize = sm ? 144.0 : 112.0;
    final wordSize = sm ? 48.0 : 36.0;
    final barWidth = sm ? 224.0 : 192.0;
    final mascotSize = md ? 144.0 : (sm ? 128.0 : 96.0);
    final progressValue = _reducedMotion
        ? 1.0
        : _progressCurve.transform(_progress.value.clamp(0.0, 1.0));
    return Semantics(
      label: 'Loading Arsiran Draw',
      child: AnimatedOpacity(
        opacity: _exiting ? 0 : 1,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        child: AnimatedScale(
          scale: _exiting ? 1.03 : 1,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          child: IgnorePointer(
            ignoring: _exiting,
            child: Material(
              key: const ValueKey('splash-screen'),
              color: const Color(0xFF0E0D1B),
              child: ClipRect(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const _SplashBackdrop(),
                    Center(
                      child: AnimatedBuilder(
                        animation: Listenable.merge([_entry, _progress]),
                        builder: (context, _) {
                          final logoValue = _logo.value.clamp(0.0, 1.0);
                          final wordValue = _wordmark.value.clamp(0.0, 1.0);
                          final barValue = _progressIntro.value.clamp(0.0, 1.0);
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Opacity(
                                  opacity: logoValue,
                                  child: Transform.translate(
                                    offset: Offset(0, 8 * (1 - logoValue)),
                                    child: Transform.scale(
                                      scale: 0.86 + 0.14 * logoValue,
                                      child: _SplashLogo(size: logoSize),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 24),
                                Opacity(
                                  opacity: wordValue,
                                  child: Transform.translate(
                                    offset: Offset(0, 14 * (1 - wordValue)),
                                    child: _SplashWordmark(fontSize: wordSize),
                                  ),
                                ),
                                const SizedBox(height: 28),
                                Opacity(
                                  opacity: barValue,
                                  child: Transform.translate(
                                    offset: Offset(0, 14 * (1 - barValue)),
                                    child: _SplashProgressBar(
                                      width: barWidth,
                                      value: progressValue,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    Positioned(
                      right: sm ? 40 : 16,
                      bottom: 0,
                      child: AnimatedBuilder(
                        animation: Listenable.merge([_entry, _float]),
                        builder: (context, _) {
                          final pop = _mascotPop.value.clamp(0.0, 1.0);
                          final floatY = _reducedMotion
                              ? 0.0
                              : -6 * math.sin(math.pi * _float.value);
                          return Opacity(
                            opacity: 0.95 * pop,
                            child: Transform.translate(
                              offset: Offset(0, 8 * (1 - pop) + floatY),
                              child: Transform.scale(
                                scale: 0.86 + 0.14 * pop,
                                alignment: Alignment.bottomCenter,
                                child: _SplashMascot(size: mascotSize),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SplashBackdrop extends StatelessWidget {
  const _SplashBackdrop();

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            child: Transform.scale(
              scale: 1.15,
              child: Opacity(
                opacity: 0.22,
                child: Image.asset(
                  'assets/branding/splash_backdrop.jpg',
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                  filterQuality: FilterQuality.low,
                  gaplessPlayback: true,
                ),
              ),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                radius: 1.05,
                colors: [Color(0x73131126), Color(0xEB0B0A16)],
                stops: [0.0, 0.75],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SplashLogo extends StatelessWidget {
  const _SplashLogo({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    Widget logo({bool withKey = false}) => Image.asset(
      'assets/branding/header_logo.png',
      key: withKey ? const ValueKey('splash-logo') : null,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );
    return RepaintBoundary(
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Transform.translate(
            offset: const Offset(0, 14),
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: ColorFiltered(
                colorFilter: const ColorFilter.mode(
                  Color(0x6BEC4899),
                  BlendMode.srcIn,
                ),
                child: logo(),
              ),
            ),
          ),
          logo(withKey: true),
        ],
      ),
    );
  }
}

class _SplashWordmark extends StatelessWidget {
  const _SplashWordmark({required this.fontSize});

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final baseStyle = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      letterSpacing: fontSize * -0.025,
      height: 1.0,
      fontFamily: 'Plus Jakarta Sans',
    );
    return Row(
      key: const ValueKey('splash-wordmark'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text('Arsiran ', style: baseStyle.copyWith(color: Colors.white)),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => const LinearGradient(
            colors: [Color(0xFFFFAE2B), Color(0xFFFF2E93), Color(0xFF8B5CF6)],
          ).createShader(bounds),
          child: Text('Draw', style: baseStyle.copyWith(color: Colors.white)),
        ),
      ],
    );
  }
}

class _SplashProgressBar extends StatelessWidget {
  const _SplashProgressBar({required this.width, required this.value});

  final double width;
  final double value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('splash-progress'),
      width: width,
      height: 4,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0x1FFFFFFF)),
            Transform.scale(
              scaleX: value.clamp(0.0, 1.0),
              alignment: Alignment.centerLeft,
              child: DecoratedBox(
                key: const ValueKey('splash-progress-fill'),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xFFFFAE2B),
                      Color(0xFFFF2E93),
                      Color(0xFF38BDF8),
                    ],
                  ),
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SplashMascot extends StatelessWidget {
  const _SplashMascot({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    Widget mascot({bool withKey = false}) => Image.asset(
      'assets/branding/mascot_fox.png',
      key: withKey ? const ValueKey('splash-mascot') : null,
      width: size,
      height: size,
      fit: BoxFit.contain,
      alignment: Alignment.bottomCenter,
    );
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Transform.translate(
              offset: const Offset(0, 16),
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                child: ColorFiltered(
                  colorFilter: const ColorFilter.mode(
                    Color(0x8C000000),
                    BlendMode.srcIn,
                  ),
                  child: mascot(),
                ),
              ),
            ),
            mascot(withKey: true),
          ],
        ),
      ),
    );
  }
}
