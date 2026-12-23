# Arsiran Draw

Tablet-first vector illustration studio built with Flutter for Android tablets and iOS/iPadOS.

## Features

- Font library with 15 bundled families, a searchable download-on-demand Google Fonts catalog cached on-device, and custom TTF/OTF font import
- Saved projects and starter templates with live vector previews
- Custom artboards with presets, length units (px/dp/cm/mm/in), rotation units (deg/rad), DPI, background color, and transparency
- Separate Document Settings and Export dialogs
- SVG, PDF, PNG, JPG, `.arsiran.json`, and HTML export, plus project/image/SVG/PDF/AI/EPS/PSD import
- Vector tools: select, node editing, pen, pencil, shapes, lines, text, fill, eyedropper, and pan
- Multi-touch pinch zoom/pan, stylus-only drawing mode, magnetic snapping, and grid snapping
- Layers, groups, boolean operations, clipping masks, gradients, stroke controls, and blend modes
- Undo/redo history and automatic local project persistence

## Private Pro overlay

Pro modules (Pro brush presets, pattern fills, Pro templates/packs, Pro upgrade sheet and licensing/terms dialogs, RevenueCat billing, Pro export/print prepress, and Pro tests) live in a separate private repository checked out as a sibling folder:

```text
../arsiran-draw-pro
```

After cloning both repositories, link the private Pro overlay into this repo once:

```powershell
# Windows (PowerShell)
pwsh -File tool/setup_pro.ps1
```

```bash
# macOS / Linux
bash tool/setup_pro.sh
```

This links `../arsiran-draw-pro/lib` to `lib/pro` (gitignored) and copies `../arsiran-draw-pro/test/*.dart` into `test/pro` (gitignored, plain directory so `flutter test` discovers them). Build and test the app from this repository with the overlay in place. Use `../pro/...` for relative imports from `lib/` files and `package:arsiran_draw/pro/...` in tests. Re-run the setup script after pulling new private Pro tests (the `lib/pro` link stays live automatically).

## Run

```bash
flutter pub get
flutter run -d <device-id>
```

Build an Android debug APK:

```bash
flutter build apk --debug
```

Build a release APK (configure signing first for Play Store distribution):

```bash
flutter build apk --release
```

## Quality checks

```bash
flutter analyze
flutter test
```

## Project structure

- `lib/models/vector.dart` - document, layer, object, style, and tool models with `.arsiran.json` serialization
- `lib/core/` — geometry, text layout, snapping, booleans, rendering, SVG export, templates, persistence, file pick/save
- `lib/state/studio_controller.dart` — application state, history, selection, layers, and editing actions
- `lib/ui/` — welcome screen, studio shell, vector canvas, inspector, and layers panel
- `android/`, `ios/` — platform projects
