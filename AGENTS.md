# AGENTS.md

## Commands

- This repository is now a Flutter app (`kromia_studio`) targeting Android and iOS. Run `flutter pub get`, `flutter analyze`, `flutter test`, and `flutter build apk --debug` from the repo root.
- There is no npm/web toolchain left; ignore any old web references.
- `flutter analyze` must be clean before finishing. Widget tests use a fake `ProjectStore` because `path_provider` is unavailable in the test harness.
- `flutter build apk --debug` verifies the Android Gradle integration. Release builds currently use debug signing (`android/app/build.gradle.kts`) and need a real signing config before distribution.
- iOS project is scaffolded but cannot be built on Windows.

## Architecture

- `lib/main.dart` creates `StudioController`, awaits `init()`, then renders `KromiaApp` with a `ListenableBuilder`. Do not add a second source of truth for document state.
- `lib/state/studio_controller.dart` owns saved projects, active document, undo/redo (snapshots, max 60), selection, tool state, viewport, layers, and toasts. Document edits normally use `commitDoc`; live gestures use `previewObject(s)` and must finish with `finishHistoryBatch` for one undo step per gesture.
- `lib/models/vector.dart` mirrors the original `.kromia.json` schema (flat `objects` list, `layerId`, `groupParentId`, `clipParentId` parent refs, styles, gradients, text fields). `Artboard` also stores `unit` (`px`/`cm`/`mm`/`in`) and `dpi` (default 300; old files without them load as px @ 300). Keep this JSON-compatible.
- Unit/DPI conversion and export sizing helpers live in `lib/core/units.dart`: length conversions use pixel artboard coordinates, export pixels scale by `exportDpi / artboard.dpi`, and PDF pages use physical inches at 72pt/in.
- `lib/ui/studio_screen.dart` keeps Document Settings and Export separate: the document-name header button edits name/artboard/unit/DPI/background; the Export header button opens `lib/ui/export_dialog.dart` (SVG/PDF/PNG/JPG/JSON + DPI selector). `lib/core/file_service.dart` renders PNG/JPG/PDF exports; JPG/PDF rasterize opaque backgrounds and cap raster dimensions at 8192px.
- Groups and clipping are flat same-layer parent references, not trees. Use `lib/core/group_mask.dart` for valid parents, descendants, bounds, hit testing, and cycle checks.
- `lib/core/renderer.dart` is the canvas renderer used by the studio and thumbnails; `lib/core/svg_export.dart` is a separate serializer used by SVG/PNG export and document parsing tests. Keep both in sync when changing object/styling/group/clip behavior.
- Text layout/measurement is shared through `lib/core/text_layout.dart` using Flutter `TextPainter`; templates and import fallbacks rely on it.
- `lib/ui/studio_canvas.dart` handles pointer events, pinch/pan, stylus-only mode, snapping, selection handles, node editing, pen/pencil, shapes, text creation, and keyboard shortcuts. `lib/ui/studio_screen.dart` owns the header, tool rail, context bar, and tablet/narrow-panel layouts; `inspector_panel.dart` has style/gradient/layer controls.
- `lib/core/project_store.dart` saves projects atomically to `kromia_projects.json` in app documents (fallback memory when unavailable). `lib/core/file_service.dart` uses `file_picker` for JSON/images and `share_plus` for exports.

## Known constraints

- Fonts are bundled under `assets/fonts` and registered in `pubspec.yaml` (`Plus Jakarta Sans`, `Inter`, `Poppins`, `Montserrat`, `DM Sans`, `Space Grotesk`, `Playfair Display`, `Oswald`, `Lora`, `Merriweather`, `Libre Baskerville`, `Cormorant Garamond`, `Bebas Neue`, `Caveat`, `JetBrains Mono`). Keep `studioFonts` in `lib/core/text_layout.dart` and template `fontFamily` values aligned with these families.
- Additional Google families are download-on-demand via `lib/core/font_manager.dart` and `lib/ui/font_catalog_dialog.dart`. Downloads resolve TTF URLs from the Google Fonts CSS API, load with `FontLoader`, and cache under app documents `kromia_fonts/`; `FontManager.instance.init()` loads cached fonts at startup. Users can also import custom `.ttf`/`.otf` fonts from the Font Library; they are stored under `kromia_fonts/custom_*` with `custom.txt`/`family.txt`. Android needs the `INTERNET` permission in the main manifest (already added).
- Boolean operations use `Path.combine` and approximate contours as fitted Bezier nodes; verify complex compound shapes after changes.
- Text editing opens a dialog on double-tap/creation rather than an inline canvas textarea. Dialog `TextEditingController`s must be owned and disposed by a Stateful dialog widget, not disposed immediately after `await showDialog`, because the route's closing animation still rebuilds `TextField`s.
- Studio visual layout follows the original web app: 56px header, 60px tool rail, 320px panel docked at width >=1024 and overlaid below that, and a floating bottom context pill instead of a persistent footer. Icons use the Lucide package to match the web reference.
