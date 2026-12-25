import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

/// App-wide toggle for optional GPU-heavy chrome effects. Flutter's base
/// canvas is always rendered by the platform engine; these flags only control
/// visual effects that Arsiran can skip on low-end devices.
class ArsiranVisualEffects {
  ArsiranVisualEffects._();

  static bool _enabled = true;

  /// While true, expensive backdrop blur is skipped for chrome panels so
  /// canvas gestures stay responsive (e.g. Liquid Glass themes on Android).
  static final ValueNotifier<bool> backdropSuspended =
      ValueNotifier<bool>(false);

  static bool get enabled => _enabled;

  static void setEnabled(bool enabled) {
    _enabled = enabled;
  }

  static void setBackdropSuspended(bool suspended) {
    if (backdropSuspended.value != suspended) {
      backdropSuspended.value = suspended;
    }
  }
}

/// Applies a [BackdropFilter] blur only when visual effects are enabled;
/// otherwise the child is rendered directly.
class AdaptiveBackdropFilter extends StatelessWidget {
  const AdaptiveBackdropFilter({
    super.key,
    required this.blurSigma,
    required this.child,
  });

  final double blurSigma;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!ArsiranVisualEffects.enabled || blurSigma <= 0) {
      return child;
    }
    return ValueListenableBuilder<bool>(
      valueListenable: ArsiranVisualEffects.backdropSuspended,
      child: child,
      builder: (context, suspended, child) {
        if (suspended ||
            !ArsiranVisualEffects.enabled ||
            blurSigma <= 0) {
          return child!;
        }
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: child!,
        );
      },
    );
  }
}
