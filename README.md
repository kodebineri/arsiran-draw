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
