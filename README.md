# Arsiran Draw

Vector illustration studio built with Flutter for Android and iOS phones and tablets.

## Features

- Optional **Push Notifications** (off by default): the final onboarding slide also suggests enabling them when push is supported (`Enable notifications`; no third-party ads/artwork data), and Settings → Push Notifications requests notification permission, subscribes the device to Firebase Cloud Messaging announcement topics, and shows foreground Android announcements through a local notification channel. Topics: `arsiran_updates` (all opted-in users), `arsiran_pro` (Pro active), and `arsiran_pack_collectors` (owns at least 3 add-on packs); subscriptions update automatically when Pro/pack ownership changes or purchases are restored, and all are unsubscribed when push is disabled or settings are reset. Send group announcements from Firebase Console → Messaging to the matching topic (no Arsiran server or account required; per-device targeting needs a backend).
- **Print** from the Export dialog's **Action** picker: free current-page system print at up to 300 DPI for cm/mm/in documents (A4/Letter max canvas) or 3200 px longest side for px/dp documents; Pro adds batch print all pages and print-ready PDF printing (bleed and crop marks)
- Export dialog uses one **Action** card picker (Save file, Share, Print) plus a single primary button instead of separate footer buttons
- Font library with 15 bundled families, a searchable download-on-demand Google Fonts catalog cached on-device, and custom TTF/OTF font import
- Animated splash screen and first-launch 5-slide onboarding with fox mascot and interactive app previews
- Milestone rating prompt after the 1st, 10th, 100th, and 200th successful exports: phone bottom sheet / tablet dialog that opens the Google Play or App Store listing (Rate on Google Play / Not now); dismissing allows the next milestone, and rating stops later prompts
- Saved projects and starter templates with live vector previews
- Custom artboards with presets, length units (px/dp/cm/mm/in), rotation units (deg/rad), DPI, background color, and transparency
- Separate Document Settings and Export sheets/dialogs
- **Phone & tablet layouts** — portrait phones use a compact header with Export/Settings/view controls/modifiers in the ⋮ overflow menu, a scrollable bottom tool bar with direct icon-only Style/Layers/Palette buttons, bottom-sheet panels and dialogs (Document Settings, Export, Free Assets, Insert Image source chooser, Color Picker, Pages, Trace Image, privacy/rename/text/etc.), a bottom-docked Fill tray, a wrapped floating context menu, a full-width page bar that clears the rulers, and compact Welcome, Onboarding, and Settings layouts; tablets and desktop keep the vertical tool rail and docked side inspector.
- SVG, PDF, PNG, JPG, `.arsiran.json`, and HTML export, plus project/image/SVG/PDF/AI/EPS/PSD import
- Vector tools: select, node editing, perspective, pen, pencil, brush, shapes, lines, text, buttons, connectors, fill, eyedropper, and pan
- Beta **Palm Rejection** in Settings → Stylus Input (also the tool-rail **Palm** modifier): ignores finger/palm touches while a stylus is down, lets touch pan/zoom only when the stylus is up; marked beta until verified on real stylus hardware
- Multi-touch pinch zoom/pan, stylus-only drawing mode, magnetic snapping, and grid snapping
- Layers, groups, boolean operations, clipping masks, fills/gradients/pattern fills, stroke controls, effects, and blend modes
- Undo/redo history and automatic local project persistence
- Themes: Liquid Glass Dark (default), Liquid Glass Light, System, Dark, and Light, with optional custom accent colors and reduced-effects mode

## Free vs Arsiran Draw Pro

The full vector editor, local project saving, imports, Free Assets, font library, and watermark-free SVG/PDF/PNG/JPG/HTML/JSON export are available free. Free projects have these limits:

- 3 pages per project and 3 custom palettes per document
- 1 custom font import (15 bundled fonts and Google Fonts downloads stay free)
- Pixel-unit documents (px/dp): canvases and exports are limited to 3200 px on the longest side (covers FHD, 2K and QHD+ phone wallpapers like 1440×3200); DPI is ignored and higher sizes (4K/8K) prompt for Pro. Quick Dimensions include HD, FHD, 2K, 4K and 8K presets
- Physical-unit documents (cm/mm/in): canvases up to A4/Letter (A4 210×297 mm / US Letter, orientation-agnostic) at up to 300 DPI; Free custom canvases still start at 150 DPI by default; larger sizes (A3+) or higher DPI prompt for Pro
- Current-page printing through the system print dialog at up to 300 DPI for cm/mm/in (A4/Letter) or 3200 px longest side for px/dp (Pro adds batch printing and print-ready bleed/crop-mark PDF)

Arsiran Draw Pro is an optional one-time purchase that removes those limits (up to the 65536 px app ceiling and 2400 DPI, with raster exports capped at 8192 px per side) and adds 40 Pro brushes, 20 pattern fills, 48 job templates, 12 vector packs, 12 palettes, and Pro export/production tools (batch export, batch printing, print-ready PDF). Pro-locked controls use crown markers, and the Studio header shows a PRO badge while Pro is active. Existing content never becomes locked or deleted when the entitlement is inactive.

**Using Arsiran Draw Pro on a second device:** Pro is tied to the store account (Google Play account), not an Arsiran Draw account — the app has no Arsiran sign-in. On another Android phone/tablet signed in to the **same Google Play account**, install Arsiran Draw, open the Arsiran Draw Pro sheet or Settings, and tap **Restore Purchases**; the store receipt is restored and Pro unlocks locally (then works offline). If you tap **Purchase** again instead on a device signed in to that same Google Play account, Google Play refuses the duplicate (no second charge) and the app restores the existing purchase automatically, falling back to a "tap Restore Purchases" message if the restore cannot complete. There is no automatic cross-device account sync, and Android and iOS purchases are not linked.

## Future optional Google Drive integration (disabled in this release)

Google Drive is **not enabled in this release** while Google OAuth restricted-scope verification is pending (`GOOGLE_DRIVE_ENABLED=false` by default; the app hides all Drive UI and makes no Google Sign-In or Drive requests). The following text is retained for future enablement after verification:

- **Google Drive:** open a project or artwork from Drive, insert images/vectors/PDFs via **Insert Image → Google Drive**, or save a single export with **Action → Save to Drive**. Requires Google Sign-In only when you choose a Drive action; free for basic actions (Open from Drive, Insert Image → Google Drive, single-export Save to Drive), Pro for batch Save to Drive (ZIP or multi-page PDF).
- Export dialog **Action** picker adds **Save to Drive** when Drive is enabled.
- Phone dialogs add the Google Drive picker; Settings adds Google Drive linked-account status and unlink.
- See [GOOGLE_DRIVE_SETUP.md](GOOGLE_DRIVE_SETUP.md) for Google Cloud/OAuth configuration and verification steps.

## Standalone free build

The public repository builds and runs on its own without the private Pro overlay. In that build the free editor, fonts, Free Assets, import/export formats, local saving, and multi-page documents work normally; Pro brushes, pattern fills, Pro templates, vector packs/palettes, Pro export production options, the Pro sheet, and billing are omitted.

`lib/pro_bridge/pro_api.dart` selects between the public fallback modules in `lib/pro_stub/` (default `arsiranProPackage = false`) and the private Pro modules (mounted at `lib/pro`). Keep the default flag `false` in version control — the setup script changes it locally and marks it skip-worktree.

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

This links `../arsiran-draw-pro/lib` to `lib/pro` (gitignored), copies `../arsiran-draw-pro/test/*.dart` into `test/pro` (gitignored, plain directory so `flutter test` discovers them), and locally switches `lib/pro_bridge/pro_api.dart` to the private Pro modules. Build and test the app from this repository with the overlay in place. Shared main-repo code imports Pro modules through `../pro_bridge/pro_api.dart` (or `package:arsiran_draw/pro_bridge/pro_api.dart` in tests), never directly from `../pro/...`, so a clean clone without the overlay still compiles as the standalone free build. Re-run the setup script after pulling new private Pro tests (the `lib/pro` link stays live automatically). To build the standalone free version again, remove the `lib/pro` junction and `test/pro` directory and reset `arsiranProPackage` to `false` (or clone without running the setup script).

## Run

```bash
flutter pub get
cp .env.example .env   # or: pwsh -File tool/setup_env.ps1 | bash tool/setup_env.sh
flutter run -d <device-id>
```

All configurable client IDs/keys live in the root `.env` file (gitignored). `.env.example` is committed to GitHub as the template; copy it to `.env` and fill in your values once. `flutter build`/`flutter run` automatically bundle and load `.env` — no `--dart-define` flags are needed. On a fresh clone, run the copy command before `flutter analyze`, `flutter test`, `flutter run`, or `flutter build` so the declared `.env` asset exists.

Build an Android debug APK:

```bash
flutter build apk --debug
```

Build a release APK (configure the ignored `android/key.properties` upload keystore first for Play Store distribution; the build falls back to debug signing only when `key.properties` is absent):

```bash
flutter build apk --release
```

Debug builds on Android/iOS use the RevenueCat Test Store key (or `REVENUECAT_TEST_STORE_API_KEY` from `.env`). Release RevenueCat keys (`REVENUECAT_ANDROID_API_KEY=goog_...` / `REVENUECAT_IOS_API_KEY=appl_...`), and the optional iOS `APP_STORE_ID` (used by the post-export rating prompt) go in `.env` - see [`.env.example`](.env.example). Google Drive stays disabled for public releases (`GOOGLE_DRIVE_ENABLED=false`, the default in `.env.example`) while OAuth restricted-scope verification is pending; its UI and store copy are excluded from this launch (see [GOOGLE_DRIVE_SETUP.md](GOOGLE_DRIVE_SETUP.md) for future enablement). Optional Google OAuth client IDs (`GOOGLE_DRIVE_SERVER_CLIENT_ID`, `GOOGLE_DRIVE_IOS_CLIENT_ID`) go in `.env` only when enabling Drive for internal testing. `--dart-define` values remain optional fallbacks. The app keeps billing disabled when no release key is configured. The animated brand splash is a Flutter screen; native Android/iOS launch screens intentionally show only the matching `#0E0D1B` background so no static logo frame appears before it.

Push notifications require Google Play services (`com.google.android.gms`) on Android; Google Play Services for AR does not provide FCM. On de-Googled/China-ROM devices or emulators without Google Play services, the app detects the missing package and hides the Settings push toggle and onboarding suggestion automatically. On slow first-time Play services registration, the toggle stays on and retries the topic subscription automatically in the background (with a "finishing Google Play services setup" toast) instead of requiring another tap.

**Push notifications (Firebase Cloud Messaging):** Android uses the committed `android/app/google-services.json`. The in-app **Settings → Push Notifications** toggle is off by default; enabling it requests OS notification permission and subscribes to the matching announcement topics: `arsiran_updates` (everyone opted in), `arsiran_pro` (Pro unlocked), and `arsiran_pack_collectors` (3+ add-on packs owned). Send announcements from Firebase Console → Messaging → New campaign → choose the target topic (`arsiran_updates` for everyone opted in, `arsiran_pro` for Pro members, or `arsiran_pack_collectors` for owners of 3+ add-on packs; topic membership updates automatically when Pro/pack ownership changes or purchases are restored; these are group broadcasts — per-device targeting needs a backend). iOS additionally requires adding `ios/Runner/GoogleService-Info.plist` to the Runner target, enabling the **Push Notifications** capability, and uploading an APNs auth key to Firebase before notifications work on a Mac-built iOS app. See [PUSH_NOTIFICATION_SETUP.md](PUSH_NOTIFICATION_SETUP.md) for full Firebase/Android/iOS setup, topic segments, sending campaigns from Firebase Console, and verification.

## GitHub Actions releases

Android release builds (debug APK, release APK, and release AAB) are built and published as GitHub Releases in the private `kodebineri/arsiran-draw-pro` repository. Its `Android Release` workflow checks out this public app repository, mounts the private Pro overlay, builds the full Pro app, and attaches these files to the private repository's release:

- `arsiran-draw-<tag>-debug.apk`
- `arsiran-draw-<tag>-release.apk`
- `arsiran-draw-<tag>-release.aab`

Because the release lives in the private repository, the assets are visible only to repository collaborators. See `arsiran-draw-pro/README.md` for triggers, the optional `app_ref` input, and the required signing/RevenueCat secrets.

The public repository itself does not publish GitHub Releases.

## Quality checks

```bash
flutter analyze
flutter test
```

Clean checkout? Run `pwsh -File tool/setup_env.ps1` (Windows) or `bash tool/setup_env.sh` first to create `.env` from `.env.example`; otherwise the declared `.env` asset is missing.

See [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md) for the full Play Store release, signing, RevenueCat, testing, and store-listing checklist.

## Legal

- [Terms of Service](TERMS_OF_SERVICE.md)
- [Privacy & Network Policy](PRIVACY.md)
- [Arsiran Draw Pro Terms of Service](PRO_TERMS_OF_SERVICE.md)
- [Pro Asset License](PRO_ASSET_LICENSE.md)
- [App license](LICENSE)

Public GitHub copies for store listings:

- [Terms of Service](https://github.com/kodebineri/arsiran-draw/blob/main/TERMS_OF_SERVICE.md)
- [Privacy & Network Policy](https://github.com/kodebineri/arsiran-draw/blob/main/PRIVACY.md)
- [Arsiran Draw Pro Terms of Service](https://github.com/kodebineri/arsiran-draw/blob/main/PRO_TERMS_OF_SERVICE.md)
- [Pro Asset License](https://github.com/kodebineri/arsiran-draw/blob/main/PRO_ASSET_LICENSE.md)

## Project structure

- `lib/models/vector.dart` - document, layer, object, style, and tool models with `.arsiran.json` serialization
- `lib/core/` — geometry, text layout, snapping, booleans, rendering, SVG export, templates, persistence, file pick/save
- `lib/state/studio_controller.dart` — application state, history, selection, layers, and editing actions
- `lib/ui/` — animated splash, onboarding, welcome screen, Studio shell, vector canvas, glass surfaces, inspector, settings, and panels
- `store_assets/play/` — ready Play Store listing assets (`icon_512x512.png`, `feature_graphic_1024x500.jpg`); phone/tablet screenshots and preview video are still to be captured
- `android/`, `ios/` — platform projects (plain dark native launch screens; Flutter renders the animated splash)
