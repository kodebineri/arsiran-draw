// Public bridge to the optional private Pro overlay.
//
// The committed default exports the free fallback modules in lib/pro_stub/ so
// a clean clone of this repository builds a complete free editor with Pro
// catalogs, pattern fills, Pro export production sections, billing, and
// Pro-only UI omitted. Running tool/setup_pro.ps1 or tool/setup_pro.sh mounts
// ../arsiran-draw-pro at lib/pro and locally rewrites the paths below to
// ../pro/... (hidden from Git with skip-worktree). Keep the committed version
// pointing at pro_stub with arsiranProPackage = false.
export '../pro_stub/core/billing_service.dart';
export '../pro_stub/core/brush_presets.dart';
export '../pro_stub/core/export_options.dart';
export '../pro_stub/core/pattern_fills.dart';
export '../pro_stub/core/print_export.dart';
export '../pro_stub/core/pack_catalog.dart';
export '../pro_stub/core/pack_manager.dart';
export '../pro_stub/core/pro_assets.dart';
export '../pro_stub/core/pro_license.dart';
export '../pro_stub/core/pro_templates.dart';
export '../pro_stub/core/revenuecat_config.dart';
export '../pro_stub/ui/brush_preview.dart';
export '../pro_stub/ui/pattern_fill_controls.dart';
export '../pro_stub/ui/pro_license_dialog.dart';
export '../pro_stub/ui/pack_store_sheet.dart';
export '../pro_stub/ui/pro_terms_dialog.dart';
export '../pro_stub/ui/pro_upgrade_sheet.dart';

const bool arsiranProPackage = false;