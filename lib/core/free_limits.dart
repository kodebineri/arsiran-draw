/// Resource limits applied when Arsiran Draw Pro is not unlocked.
///
/// Pro removes these caps. Existing content created on a Pro device is never
/// deleted or locked when the entitlement is inactive; the caps only block
/// creating new content beyond the free allowance.
const int kFreeMaxPages = 3;
const int kFreeMaxCustomFonts = 1;
const double kFreeMaxCanvasPixels = 4096;
const double kFreeMaxExportDpi = 150;
const int kFreeMaxPalettes = 3;

/// Absolute supported export DPI for Pro (matches [sanitizeDpi]).
const double kMaxExportDpi = 2400;
