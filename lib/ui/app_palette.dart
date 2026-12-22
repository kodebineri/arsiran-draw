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
        return dark ? const Color(0xFF5CC8FF) : const Color(0xFF2F7BF6);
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
        return dark ? const Color(0xFF8EDBFF) : const Color(0xFF5AA9FF);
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
          ? const Color(0xF714223B)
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

  // Liquid Glass — dark: frosted deep-navy surfaces over a luminous aurora.
  static const Map<int, Color> _liquidDarkColors = {
    0xFF111317: Color(0x99060A17),
    0xFF191C23: Color(0xC214223B),
    0xFF0D0F14: Color(0x99102036),
    0xFF242830: Color(0xCC1A2B45),
    0xFF323742: Color(0xCC2A4160),
    0xFF0F172A: Color(0xFF0A1427),
    0xFF475569: Color(0xFF8FA4C4),
    0xFF64748B: Color(0xFF8EA4C4),
    0xFF94A3B8: Color(0xFF9BB0D0),
    0xFFCBD5E1: Color(0xFFD6E3F8),
    0xFFE2E8F0: Color(0xFFECF4FF),
    0xFFF8FAFC: Color(0xFFF5FAFF),
    0xFFFFFFFF: Color(0xFFF5FAFF),
    0xFF7DA2FF: Color(0xFF8EDBFF),
    0xFF4F7DF3: Color(0xFF5CC8FF),
    0x1F4F7DF3: Color(0x1F5CC8FF),
    0x224F7DF3: Color(0x225CC8FF),
    0x264F7DF3: Color(0x265CC8FF),
    0x294F7DF3: Color(0x295CC8FF),
    0x2E4F7DF3: Color(0x2E5CC8FF),
    0x334F7DF3: Color(0x335CC8FF),
    0x404F7DF3: Color(0x405CC8FF),
    0x4D4F7DF3: Color(0x4D5CC8FF),
    0x664F7DF3: Color(0x665CC8FF),
    0x804F7DF3: Color(0x805CC8FF),
    0x994F7DF3: Color(0x995CC8FF),
    0xAA4F7DF3: Color(0xAA5CC8FF),
    0x0AFFFFFF: Color(0x1AC9EFFF),
    0x0DFFFFFF: Color(0x20C9EFFF),
    0x0FFFFFFF: Color(0x24C9EFFF),
    0x12FFFFFF: Color(0x28C9EFFF),
    0x14FFFFFF: Color(0x33BDE8FF),
    0x1AFFFFFF: Color(0x3DC4ECFF),
    0x1FFFFFFF: Color(0x42C4ECFF),
    0x24FFFFFF: Color(0x4DC4ECFF),
    0x26FFFFFF: Color(0x52C4ECFF),
    0x29FFFFFF: Color(0x57C4ECFF),
    0x2EFFFFFF: Color(0x5CC4ECFF),
    0x33FFFFFF: Color(0x66C4ECFF),
    0x40FFFFFF: Color(0x80C4ECFF),
    0x66FFFFFF: Color(0xA6C4ECFF),
    0x99FFFFFF: Color(0xCCC4ECFF),
    0xCCFFFFFF: Color(0xF0E2F5FF),
    0x00191C23: Color(0x00000000),
    0xF2191C23: Color(0xE614223B),
    0xE2191C23: Color(0xE614223B),
    0x00000000: Color(0x00000000),
    0x22000000: Color(0x33081224),
    0x33000000: Color(0x4410182E),
    0x40000000: Color(0x5910182E),
    0x4D000000: Color(0x6610182E),
    0x66000000: Color(0x8010182E),
    0x73000000: Color(0x8C10182E),
    0x80000000: Color(0x9910182E),
    0x99000000: Color(0xB310182E),
    0xCC000000: Color(0xCC0A1224),
  };

  // Liquid Glass - light: frosted, cool-tinted panes over a luminous pastel
  // aurora. Panels stay translucent enough for the backdrop colors and blur
  // to show through instead of collapsing into flat pearl white.
  static const Map<int, Color> _liquidLightColors = {
    0xFF111317: Color(0x1FEEF5FF),
    0xFF191C23: Color(0xA6F7FBFF),
    0xFF0D0F14: Color(0x99EFF7FF),
    0xFF242830: Color(0xCCE3EEFF),
    0xFF323742: Color(0xFFEFF7FF),
    0xFF0F172A: Color(0xFF1B2A44),
    0xFF475569: Color(0xFF7B8FAB),
    0xFF64748B: Color(0xFF5E7494),
    0xFF94A3B8: Color(0xFF62799A),
    0xFFCBD5E1: Color(0xFF425573),
    0xFFE2E8F0: Color(0xFF17243C),
    0xFFF8FAFC: Color(0xFF0E1A30),
    0xFFFFFFFF: Color(0xFF14213A),
    0xFF7DA2FF: Color(0xFF5AA9FF),
    0xFF4F7DF3: Color(0xFF2F7BF6),
    0x1F4F7DF3: Color(0x1F2F7BF6),
    0x224F7DF3: Color(0x222F7BF6),
    0x264F7DF3: Color(0x262F7BF6),
    0x294F7DF3: Color(0x292F7BF6),
    0x2E4F7DF3: Color(0x2E2F7BF6),
    0x334F7DF3: Color(0x332F7BF6),
    0x404F7DF3: Color(0x402F7BF6),
    0x4D4F7DF3: Color(0x4D2F7BF6),
    0x664F7DF3: Color(0x662F7BF6),
    0x804F7DF3: Color(0x802F7BF6),
    0x994F7DF3: Color(0x992F7BF6),
    0xAA4F7DF3: Color(0xAA2F7BF6),
    0x0AFFFFFF: Color(0x0F2F5A94),
    0x0DFFFFFF: Color(0x122F5A94),
    0x0FFFFFFF: Color(0x142F5A94),
    0x12FFFFFF: Color(0x162F5A94),
    0x14FFFFFF: Color(0x1A2F5A94),
    0x1AFFFFFF: Color(0x202F5A94),
    0x1FFFFFFF: Color(0x262F5A94),
    0x24FFFFFF: Color(0x2B2F5A94),
    0x26FFFFFF: Color(0x2D2F5A94),
    0x29FFFFFF: Color(0x302F5A94),
    0x2EFFFFFF: Color(0x352F5A94),
    0x33FFFFFF: Color(0x382F5A94),
    0x40FFFFFF: Color(0x452F5A94),
    0x66FFFFFF: Color(0x662F5A94),
    0x99FFFFFF: Color(0x902F5A94),
    0xCCFFFFFF: Color(0xBF1E3A66),
    0x00191C23: Color(0x00FFFFFF),
    0xF2191C23: Color(0xB8F7FBFF),
    0xE2191C23: Color(0xB8F7FBFF),
    0x00000000: Color(0x00000000),
    0x22000000: Color(0x0A2F5A94),
    0x33000000: Color(0x0F2F5A94),
    0x40000000: Color(0x1F2F5A94),
    0x4D000000: Color(0x162F5A94),
    0x66000000: Color(0x1F2F5A94),
    0x73000000: Color(0x242F5A94),
    0x80000000: Color(0x262F5A94),
    0x99000000: Color(0x2B2F5A94),
    0xCC000000: Color(0x402F5A94),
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
