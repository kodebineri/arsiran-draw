import 'package:material_ui/material_ui.dart';

/// Brand fox mascot poses bundled under `assets/branding/`.
const String foxMascotMainAsset = 'assets/branding/mascot_fox.png';
const String foxMascotHeroAsset = 'assets/branding/onboarding_fox_hero.png';
const String foxMascotPaintAsset = 'assets/branding/onboarding_fox_paint.png';
const String foxMascotPlanAsset = 'assets/branding/onboarding_fox_plan.png';
const String foxMascotWinkAsset = 'assets/branding/onboarding_fox_wink.png';
const String foxMascotCelebrateAsset =
    'assets/branding/onboarding_fox_celebrate.png';

/// Static fox mascot with an optional soft radial glow for empty states,
/// dialogs, and Pro surfaces. Use a contextual pose + semantic label so the
/// mascot never appears as generic decoration.
class FoxMascot extends StatelessWidget {
  const FoxMascot({
    super.key,
    required this.asset,
    required this.semanticLabel,
    this.imageKey,
    this.size = 96,
    this.glowColor,
    this.glowOpacity = 0.18,
  });

  final String asset;
  final String semanticLabel;
  final Key? imageKey;
  final double size;
  final Color? glowColor;
  final double glowOpacity;

  @override
  Widget build(BuildContext context) {
    final glow = glowColor;
    final hasGlow = glow != null && glowOpacity > 0;
    return SizedBox(
      width: size * 1.06,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (hasGlow)
            Container(
              width: size * 0.94,
              height: size * 0.94,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    glow.withValues(
                      alpha: glowOpacity.clamp(0.0, 1.0).toDouble(),
                    ),
                    glow.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          Image.asset(
            asset,
            key: imageKey,
            width: size,
            height: size,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            semanticLabel: semanticLabel,
          ),
        ],
      ),
    );
  }
}
