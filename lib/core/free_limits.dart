/// Resource limits applied when Arsiran Draw Pro is not unlocked.
///
/// Pro removes these caps. Existing content created on a Pro device is never
/// deleted or locked when the entitlement is inactive; the caps only block
/// creating new content beyond the free allowance.
const int kFreeMaxPages = 3;
const int kFreeMaxCustomFonts = 1;
const int kFreeMaxPalettes = 3;

/// Default starting DPI for new custom canvases on the Free tier.
const double kFreeDefaultDpi = 150;

/// Maximum export/print DPI on the Free tier for physical-unit documents
/// (cm/mm/in). Free is limited to A4/Letter at up to 300 DPI; Pro lifts the
/// cap to [kMaxExportDpi] and allows larger physical sizes. Pixel-unit
/// documents (px/dp) ignore DPI and are limited by [kFreeMaxPixelSize]
/// instead.
const double kFreeMaxExportDpi = 300;

/// Maximum pixel size on the Free tier for px/dp documents: 3200 px on the
/// longest side (covers QHD+ phone wallpapers like 1440x3200 and 2K
/// 2560x1440, while 4K/8K still require Pro). Applies to both canvas creation
/// and exported output. Pro goes up to the 65536 px canvas ceiling and
/// 8192 px raster output.
const int kFreeMaxPixelSize = 3200;

/// Alias kept for export-limit references.
const int kFreeMaxPixelOutputSide = kFreeMaxPixelSize;

/// Maximum physical canvas size on the Free tier (cm/mm/in): A4/Letter at
/// up to [kFreeMaxExportDpi] DPI. Orientation-agnostic bounds cover A4
/// (210 x 297 mm) and US Letter (215.9 x 279.4 mm): the shorter side may not
/// exceed [kFreeMaxPhysicalShortSideMm] and the longer side may not exceed
/// [kFreeMaxPhysicalLongSideMm]. Pro unlocks A3/A3+ and larger paper sizes.
const double kFreeMaxPhysicalShortSideMm = 216;
const double kFreeMaxPhysicalLongSideMm = 300;

/// Absolute supported export DPI for Pro (matches [sanitizeDpi]).
const double kMaxExportDpi = 2400;
