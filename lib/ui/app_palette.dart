import 'package:material_ui/material_ui.dart';

import '../core/renderer.dart' show parseColor;
import '../core/settings_store.dart';

/// Maps the original dark-editor color literals onto the active theme palette.
/// Unknown colors (such as color-picker/gradient swatches) are returned
/// unchanged so artwork-specific colors stay accurate.
class ArsiranPalette {
  ArsiranPalette._();

  static const Color defaultAccent = Color(0xFF4F7DF3);
  static const Color _defaultAccentSoftDark = Color(0xFF7DA2FF);
  static const Color _defaultAccentSoftLight = Color(0xFF4C7BF0);

  static AppThemePreference _preference = AppThemePreference.system;
  static Brightness _brightness = Brightness.dark;
  static Color? _customAccent;

  static AppThemePreference get themePreference => _preference;

  static bool get hasCustomAccent => _customAccent != null;
  static Color? get customAccent => _customAccent;

  /// Sets the user-selected accent color. Passing null resets to the built-in
  /// theme accent; the built-in default hex is also treated as a reset so the
  /// Liquid Glass palettes keep their native accent mapping.
  static void setAccentHex(String? raw) {
    final value = raw?.trim();
    if (value == null || value.isEmpty) {
      _customAccent = null;
      return;
    }
    setAccentColor(parseColor(value, fallback: defaultAccent));
  }

  static void setAccentColor(Color? color) {
    if (color == null) {
      _customAccent = null;
      return;
    }
    final opaque = color.withValues(alpha: 1);
    _customAccent =
        opaque.toARGB32() == defaultAccent.toARGB32() ? null : opaque;
  }

  static bool get isLiquid =>
      _preference == AppThemePreference.liquidDark ||
      _preference == AppThemePreference.liquidLight;

  static bool get isDark {
    switch (_preference) {
      case AppThemePreference.liquidDark:
        return true;
      case AppThemePreference.liquidLight:
        return false;
      case AppThemePreference.dark:
        return true;
      case AppThemePreference.light:
        return false;
      case AppThemePreference.system:
        return _brightness == Brightness.dark;
    }
  }

  static void setThemePreference(AppThemePreference preference) {
    _preference = preference;
  }

  static void setBrightness(Brightness brightness) {
    _brightness = brightness;
  }

  static Color get white => adapt(const Color(0xFFFFFFFF));

  /// Foreground color on a solid accent/danger button. Chooses dark navy for
  /// bright accents (including custom colors and Liquid Glass dark cyan) and
  /// white for darker accents.
  static Color onColor(Color background) =>
      background.computeLuminance() > 0.30
          ? const Color(0xFF061425)
          : const Color(0xFFFFFFFF);

  static Color get onAccent => onColor(accent);

  static Color get black => Colors.black;

  static Color _resolveAccent(
    Color base, {
    required bool dark,
    required bool liquid,
    bool soft = false,
  }) {
    final opaque = base.withValues(alpha: 1);
    if (soft) {
      if (dark) return Color.lerp(opaque, Colors.white, 0.34)!;
      var c = Color.lerp(opaque, Colors.black, 0.10)!;
      if (c.computeLuminance() > 0.42) {
        c = Color.lerp(c, Colors.black, 0.32)!;
      }
      return c;
    }
    if (liquid && dark) return Color.lerp(opaque, Colors.white, 0.16)!;
    if (!dark) {
      var c = liquid ? Color.lerp(opaque, Colors.black, 0.08)! : opaque;
      if (c.computeLuminance() > 0.42) {
        c = Color.lerp(c, Colors.black, 0.32)!;
      }
      return c;
    }
    return opaque;
  }

  /// Accent color for the given theme context. Kept explicit so `ArsiranApp`
  /// can build both light and dark ThemeData before the active brightness is
  /// installed on the static palette.
  static Color accentForTheme({required bool dark, required bool liquid}) {
    final custom = _customAccent;
    if (custom == null) {
      if (liquid) {
        return dark ? const Color(0xFF86B4FF) : const Color(0xFF3568D8);
      }
      return defaultAccent;
    }
    return _resolveAccent(custom, dark: dark, liquid: liquid);
  }

  static Color accentSoftForTheme({
    required bool dark,
    required bool liquid,
  }) {
    final custom = _customAccent;
    if (custom == null) {
      if (liquid) {
        return dark ? const Color(0xFFB8D2FF) : const Color(0xFF5C88E8);
      }
      return dark ? _defaultAccentSoftDark : _defaultAccentSoftLight;
    }
    return _resolveAccent(custom, dark: dark, liquid: liquid, soft: true);
  }

  // Semantic helpers for widgets not built from raw dark literals.
  static Color get pageBackground => adapt(const Color(0xFF111317));
  static Color get panel => adapt(const Color(0xFF191C23));
  static Color get surface => adapt(const Color(0xFF0D0F14));

  /// Opaque-ish dialog backdrop. Standard panels are intentionally translucent
  /// in Liquid Glass, but dialogs sit above the bright aurora backdrop and need
  /// near-solid contrast so labels, fields, and action buttons stay legible.
  static Color get dialogSurface {
    if (isLiquid) {
      return isDark
          ? const Color(0xF7141720)
          : const Color(0xFAFFFFFF);
    }
    return adapt(const Color(0xFF191C23));
  }

  static Color get primaryText => adapt(const Color(0xFFFFFFFF));
  static Color get secondaryText => adapt(const Color(0xFFE2E8F0));
  static Color get mutedText => adapt(const Color(0xFF94A3B8));
  static Color get border => adapt(const Color(0x1AFFFFFF));
  static Color get accent => 
      accentForTheme(dark: isDark, liquid: isLiquid);
  static Color get accentSoft =>
      accentSoftForTheme(dark: isDark, liquid: isLiquid);

  /// Warm gold used for Arsiran Draw Pro markers, cards, and primary CTA.
  static Color get pro {
    switch (_preference) {
      case AppThemePreference.liquidDark:
        return const Color(0xFFFBBF49);
      case AppThemePreference.liquidLight:
        return const Color(0xFFA85E08);
      case AppThemePreference.dark:
        return const Color(0xFFF5B942);
      case AppThemePreference.light:
        return const Color(0xFFB4690E);
      case AppThemePreference.system:
        return _brightness == Brightness.dark
            ? const Color(0xFFF5B942)
            : const Color(0xFFB4690E);
    }
  }

  static Color get proSoft =>
      pro.withValues(alpha: isLiquid ? 0.15 : (isDark ? 0.14 : 0.12));

  static Color get proBorder =>
      pro.withValues(alpha: isLiquid ? 0.45 : (isDark ? 0.42 : 0.38));

  /// Top-left tint for the Pro upgrade sheet backdrop. Dark themes keep a
  /// deep indigo wash; light themes use a soft accent-tinted white so the
  /// sheet remains readable instead of inheriting a raw dark literal.
  static Color get proSheetTint {
    if (isDark) return adapt(const Color(0xFF1B2042));
    return Color.lerp(dialogSurface, accent, 0.10)!;
  }

  /// Surface color for onboarding speech bubbles across all themes.
  static Color get onboardingBubble {
    if (isLiquid) {
      return isDark ? const Color(0xDB1C2134) : const Color(0xEBFFFFFF);
    }
    return isDark ? const Color(0xFF20242E) : const Color(0xFFFFFFFF);
  }

  /// Stronger neutral border used for bubbles and step dots.
  static Color get borderStrong => adapt(const Color(0x29FFFFFF));

  static const Map<int, Color> _lightColors = {
    // Core editor surfaces — soft cool slate rather than stark pure white.
    0xFF111317: Color(0xFFEEF2F7),
    0xFF191C23: Color(0xFFFBFCFE),
    0xFF0D0F14: Color(0xFFF3F6FA),
    0xFF242830: Color(0xFFE4E9F0),
    0xFF323742: Color(0xFFCBD5E1),
    0xFF0F172A: Color(0xFF334155),
    0xFF475569: Color(0xFF94A3B8),
    0xFF64748B: Color(0xFF64748B),
    0xFF94A3B8: Color(0xFF64748B),
    0xFFCBD5E1: Color(0xFF475569),
    0xFFE2E8F0: Color(0xFF1E293B),
    0xFFF8FAFC: Color(0xFF111827),
    0xFFFFFFFF: Color(0xFF1E293B),
    0xFF7DA2FF: Color(0xFF4C7BF0),

    // Translucent black overlays (panels, inputs, markers, shadows).
    0x00000000: Color(0x00000000),
    0x22000000: Color(0x0D1E293B),
    0x33000000: Color(0x121E293B),
    0x40000000: Color(0x121E293B),
    0x4D000000: Color(0x121E293B),
    0x66000000: Color(0x1A1E293B),
    0x73000000: Color(0x1A1E293B),
    0x80000000: Color(0x221E293B),
    0x99000000: Color(0x221E293B),
    0xCC000000: Color(0x2E1E293B),

    // Translucent white overlays (borders, subtle surface fills).
    0x0AFFFFFF: Color(0x0A1E293B),
    0x0DFFFFFF: Color(0x0D1E293B),
    0x0FFFFFFF: Color(0x0F1E293B),
    0x12FFFFFF: Color(0x121E293B),
    0x14FFFFFF: Color(0x141E293B),
    0x1AFFFFFF: Color(0x1A1E293B),
    0x1FFFFFFF: Color(0x1F1E293B),
    0x24FFFFFF: Color(0x241E293B),
    0x26FFFFFF: Color(0x261E293B),
    0x29FFFFFF: Color(0x291E293B),
    0x2EFFFFFF: Color(0x2E1E293B),
    0x33FFFFFF: Color(0x331E293B),
    0x40FFFFFF: Color(0x401E293B),
    0x66FFFFFF: Color(0x661E293B),
    0x99FFFFFF: Color(0x991E293B),
    0xCCFFFFFF: Color(0xCC1E293B),
    0x00191C23: Color(0x00000000),
    0xF2191C23: Color(0xFFFBFCFE),
    0xE2191C23: Color(0xFFFBFCFE),

    // Error and warning accents.
    0xFFFB7185: Color(0xFFE11D48),
    0xFFF43F5E: Color(0xFFE11D48),
    0xFFFDA4AF: Color(0xFFBE123C),
    0xFFF59E0B: Color(0xFFD97706),
    0xFFFCD34D: Color(0xFFB45309),
    0xCCFCD34D: Color(0xCCB45309),
    0xFFFDE68A: Color(0xFF92400E),
    0xFFFBBF24: Color(0xFFB45309),

    // Secondary accents.
    0xFF22D3EE: Color(0xFF0891B2),
    0xFF38BDF8: Color(0xFF0284C7),
    0xFF67E8F9: Color(0xFF0E7490),
    0xFFA78BFA: Color(0xFF7C3AED),
    0xFFC4B5FD: Color(0xFF6D28D9),
    0xFFE9D5FF: Color(0xFF7E22CE),
    0xFFF472B6: Color(0xFFDB2777),
    0xFF6EE7B7: Color(0xFF047857),
    0xFF34D399: Color(0xFF047857),
    0xFF10B981: Color(0xFF047857),
  };

  // Liquid Glass — dark "Obsidian": neutral charcoal glass panes over a
  // restrained cool/warm light bloom. Accent is a soft ice blue rather than
  // saturated neon cyan.
  static const Map<int, Color> _liquidDarkColors = {
    0xFF111317: Color(0xD906080D),
    0xFF191C23: Color(0xA0121620),
    0xFF0D0F14: Color(0xB30D1118),
    0xFF242830: Color(0xC2181D28),
    0xFF323742: Color(0xD9262D3B),
    0xFF0F172A: Color(0xFF070A10),
    0xFF475569: Color(0xFF8E9BB0),
    0xFF64748B: Color(0xFF7F8CA1),
    0xFF94A3B8: Color(0xFF98A5B8),
    0xFFCBD5E1: Color(0xFFD4DAE5),
    0xFFE2E8F0: Color(0xFFE7ECF4),
    0xFFF8FAFC: Color(0xFFF4F6FA),
    0xFFFFFFFF: Color(0xFFF8FAFD),
    0xFF7DA2FF: Color(0xFFB8D2FF),
    0xFF4F7DF3: Color(0xFF86B4FF),
    0x1F4F7DF3: Color(0x1F86B4FF),
    0x224F7DF3: Color(0x2286B4FF),
    0x264F7DF3: Color(0x2686B4FF),
    0x294F7DF3: Color(0x2986B4FF),
    0x2E4F7DF3: Color(0x2E86B4FF),
    0x334F7DF3: Color(0x3386B4FF),
    0x404F7DF3: Color(0x4086B4FF),
    0x4D4F7DF3: Color(0x4D86B4FF),
    0x664F7DF3: Color(0x6686B4FF),
    0x804F7DF3: Color(0x8086B4FF),
    0x994F7DF3: Color(0x9986B4FF),
    0xAA4F7DF3: Color(0xAA86B4FF),
    0x0AFFFFFF: Color(0x0FFFFFFF),
    0x0DFFFFFF: Color(0x14FFFFFF),
    0x0FFFFFFF: Color(0x17FFFFFF),
    0x12FFFFFF: Color(0x1AFFFFFF),
    0x14FFFFFF: Color(0x1EFFFFFF),
    0x1AFFFFFF: Color(0x24FFFFFF),
    0x1FFFFFFF: Color(0x29FFFFFF),
    0x24FFFFFF: Color(0x2EFFFFFF),
    0x26FFFFFF: Color(0x30FFFFFF),
    0x29FFFFFF: Color(0x33FFFFFF),
    0x2EFFFFFF: Color(0x3BFFFFFF),
    0x33FFFFFF: Color(0x40FFFFFF),
    0x40FFFFFF: Color(0x4DFFFFFF),
    0x66FFFFFF: Color(0x7AFFFFFF),
    0x99FFFFFF: Color(0xA6FFFFFF),
    0xCCFFFFFF: Color(0xE0FFFFFF),
    0x00191C23: Color(0x00000000),
    0xF2191C23: Color(0xD9161A24),
    0xE2191C23: Color(0xCC12161F),
    0x00000000: Color(0x00000000),
    0x22000000: Color(0x2606090F),
    0x33000000: Color(0x38080B12),
    0x40000000: Color(0x45090D14),
    0x4D000000: Color(0x520A0E16),
    0x66000000: Color(0x660C111A),
    0x73000000: Color(0x730D121C),
    0x80000000: Color(0x800E131E),
    0x99000000: Color(0x99101521),
    0xCC000000: Color(0xCC0A0E16),
  };

  // Liquid Glass - light "Porcelain": neutral warm-white frosted panes over a
  // quiet powder-blue / warm-porcelain backdrop. Ink and borders stay neutral
  // instead of blue-tinted.
  static const Map<int, Color> _liquidLightColors = {
    0xFF111317: Color(0x1AF6F5F2),
    0xFF191C23: Color(0xA6FCFCFD),
    0xFF0D0F14: Color(0x8FF7F8FA),
    0xFF242830: Color(0xC2F1F2F5),
    0xFF323742: Color(0xFFF4F5F7),
    0xFF0F172A: Color(0xFF141821),
    0xFF475569: Color(0xFF6B7383),
    0xFF64748B: Color(0xFF586275),
    0xFF94A3B8: Color(0xFF6C7688),
    0xFFCBD5E1: Color(0xFF4A5468),
    0xFFE2E8F0: Color(0xFF1D2432),
    0xFFF8FAFC: Color(0xFF131924),
    0xFFFFFFFF: Color(0xFF131924),
    0xFF7DA2FF: Color(0xFF5C88E8),
    0xFF4F7DF3: Color(0xFF3568D8),
    0x1F4F7DF3: Color(0x1F3568D8),
    0x224F7DF3: Color(0x223568D8),
    0x264F7DF3: Color(0x263568D8),
    0x294F7DF3: Color(0x293568D8),
    0x2E4F7DF3: Color(0x2E3568D8),
    0x334F7DF3: Color(0x333568D8),
    0x404F7DF3: Color(0x403568D8),
    0x4D4F7DF3: Color(0x4D3568D8),
    0x664F7DF3: Color(0x663568D8),
    0x804F7DF3: Color(0x803568D8),
    0x994F7DF3: Color(0x993568D8),
    0xAA4F7DF3: Color(0xAA3568D8),
    0x0AFFFFFF: Color(0x0B1B2230),
    0x0DFFFFFF: Color(0x0E1B2230),
    0x0FFFFFFF: Color(0x101B2230),
    0x12FFFFFF: Color(0x131B2230),
    0x14FFFFFF: Color(0x151B2230),
    0x1AFFFFFF: Color(0x1B1B2230),
    0x1FFFFFFF: Color(0x201B2230),
    0x24FFFFFF: Color(0x251B2230),
    0x26FFFFFF: Color(0x281B2230),
    0x29FFFFFF: Color(0x2A1B2230),
    0x2EFFFFFF: Color(0x301B2230),
    0x33FFFFFF: Color(0x361B2230),
    0x40FFFFFF: Color(0x431B2230),
    0x66FFFFFF: Color(0x661B2230),
    0x99FFFFFF: Color(0x991B2230),
    0xCCFFFFFF: Color(0xCC1B2230),
    0x00191C23: Color(0x00FFFFFF),
    0xF2191C23: Color(0xB8FBFCFD),
    0xE2191C23: Color(0xB8FBFCFD),
    0x00000000: Color(0x00000000),
    0x22000000: Color(0x0A1B2230),
    0x33000000: Color(0x0F1B2230),
    0x40000000: Color(0x141B2230),
    0x4D000000: Color(0x171B2230),
    0x66000000: Color(0x1F1B2230),
    0x73000000: Color(0x241B2230),
    0x80000000: Color(0x291B2230),
    0x99000000: Color(0x331B2230),
    0xCC000000: Color(0x4D1B2230),
  };

  static Color adapt(Color color) {
    final argb = color.toARGB32();
    final custom = _customAccent;
    if (custom != null) {
      final rgb = argb & 0xFFFFFF;
      if (rgb == 0x4F7DF3 || rgb == 0x7DA2FF) {
        final alpha = ((argb >> 24) & 0xFF) / 255.0;
        final resolved = rgb == 0x4F7DF3
            ? _resolveAccent(custom, dark: isDark, liquid: isLiquid)
            : _resolveAccent(
                custom,
                dark: isDark,
                liquid: isLiquid,
                soft: true,
              );
        return resolved.withValues(alpha: alpha);
      }
    }
    switch (_preference) {
      case AppThemePreference.liquidDark:
        return _liquidDarkColors[argb] ?? color;
      case AppThemePreference.liquidLight:
        return _liquidLightColors[argb] ?? _lightColors[argb] ?? color;
      case AppThemePreference.dark:
        return color;
      case AppThemePreference.light:
        return _lightColors[argb] ?? color;
      case AppThemePreference.system:
        return _brightness == Brightness.dark
            ? color
            : _lightColors[argb] ?? color;
    }
  }
}
