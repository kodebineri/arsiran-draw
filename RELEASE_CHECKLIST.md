# Release Checklist - Arsiran Draw

**Last reviewed:** 25 December 2026  
**Target:** Google Play release (Android), with iOS noted where relevant  
**App ID:** `com.kodebineri.arsiran.draw`  
**Current version:** `1.0.0+1` (`pubspec.yaml`)

This is the practical checklist for taking the current workspace to a Play Store release. Check items off as they are completed; do not upload a production AAB while any item under "Launch blockers" is open.

---

## Current status snapshot

- `flutter analyze` is clean.
- Pro-overlay test suite currently passes: **183 tests**.
- `flutter build apk --debug` has been verified on Android Gradle; rerun it after final code changes.
- The Android **release** build still uses the debug signing config in `android/app/build.gradle.kts`. This is a hard blocker for publishing.
- Production RevenueCat / Play Console configuration, store graphics/screenshots/video, and real-device purchase/restore verification are still pending.
- iOS cannot be built on Windows; treat iOS as a separate release track.

---

## 1. Launch blockers

- [ ] Real **upload keystore** created and configured for release signing (not debug signing).
- [ ] **Play Console** app created, with one-time product `product_pro_lifetime` configured and active.
- [ ] **RevenueCat** production Android app configured with entitlement `entitlement_pro_lifetime`, offering package `offering_pro_lifetime`, and product `product_pro_lifetime`.
- [ ] Production RevenueCat Android SDK key supplied to the release build with `--dart-define`.
- [ ] Signed release AAB uploaded to **Internal testing** and smoke-tested from the Play testing link.
- [ ] Play license-tester purchase, cancel, pending, restore, reinstall, and offline entitlement verified.
- [ ] Final store assets produced: 512 icon, 1024×500 feature graphic, phone + tablet screenshots, optional preview video, alt text.
- [ ] Public legal URLs live on the public GitHub repository (`kodebineri/arsiran-draw`, `main`): `PRIVACY.md`, `PRO_TERMS_OF_SERVICE.md`, `PRO_ASSET_LICENSE.md`.
- [ ] Play Console declarations completed: Data Safety, content rating, target audience, ads/IAP/access questions.

---

## 2. Repository hygiene before committing

### Private Pro overlay (`../arsiran-draw-pro`)

- [ ] Commit Pro overlay changes in `../arsiran-draw-pro` first (Pro templates, Pro sheet, pattern controls, docs, tests).
- [ ] Push the private repo to its private remote. Never make this repository public.
- [ ] Re-run setup from the main repo after private test changes:
  ```powershell
  pwsh -File tool/setup_pro.ps1
  ```
  or on macOS/Linux:
  ```bash
  bash tool/setup_pro.sh
  ```

### Public app repository (`arsiran-draw`)

- [ ] Confirm `lib/pro` and `test/pro` will **not** be committed (they are gitignored local overlay mounts).
- [ ] Remove/ignore generated `android/.kotlin/` if it shows as untracked.
- [ ] Commit all intended public changes, including updated docs, assets, onboarding, and legal files.
- [ ] **Critical:** the committed version of `lib/pro_bridge/pro_api.dart` must use the free stub and `arsiranProPackage = false`. Local overlay setups switch it to `../pro/...` with `true` using skip-worktree, so verify the Git index/HEAD, not just the working tree:
  ```powershell
  git show HEAD:lib/pro_bridge/pro_api.dart
  ```
  It must contain `../pro_stub/...` exports and `const bool arsiranProPackage = false;`.
- [ ] Keep the local overlay working copy set to `../pro/...` / `true` while building the full Pro APK/AAB.
- [ ] Confirm the public repo is public on GitHub and the `main` branch contains the legal docs.

---

## 3. Final verification

Run these from the main repository root, with the private overlay mounted, one Flutter command at a time:

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

Expected:
- `flutter analyze` — no issues.
- `flutter test` — all tests pass (currently 183 with the overlay).
- `flutter build apk --debug` — Android Gradle succeeds.

Also verify the standalone free build occasionally when changing shared APIs: temporarily move `lib/pro` and `test/pro` out, ensure the bridge is the committed stub/`false` version, run `flutter analyze` and `flutter test`, then restore the overlay.

---

## 4. Version bump

Before every Play upload:

- [ ] Update `pubspec.yaml`:
  ```yaml
  version: 1.0.0+2
  ```
  Increase `versionCode` (the `+N`) for every upload; update `versionName` only for user-visible releases.
- [ ] Update release notes if this is not the first upload.

---

## 5. Release signing setup (required)

The current `android/app/build.gradle.kts` has:

```kotlin
release {
    signingConfig = signingConfigs.getByName("debug")
}
```

Replace this before publishing.

### 5.1 Create upload keystore

Keep the keystore outside Git and back it up securely (losing it can block updates unless Play App Signing recovery is configured):

```powershell
keytool -genkeypair -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Store it somewhere safe, for example outside the repo or in a private CI secret store. Add the keystore path and `android/key.properties` to `.gitignore` if you keep them under the project directory.

### 5.2 Create ignored `android/key.properties`

```properties
storePassword=your-store-password
keyPassword=your-key-password
keyAlias=upload
storeFile=C:/secure/path/upload-keystore.jks
```

### 5.3 Configure release signing in `android/app/build.gradle.kts`

Load `key.properties` if present and add a release signing config, for example:

```kotlin
import java.util.Properties
import java.io.FileInputStream

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}
```

Keep the exact Gradle/Kotlin syntax compatible with the existing file; do not commit passwords or the keystore.

- [ ] Keystore generated and backed up.
- [ ] `key.properties` ignored by Git.
- [ ] Release build uses the release signing config, not `debug`.
- [ ] Enroll in **Play App Signing** in Play Console.

---

## 6. RevenueCat and Google Play product setup

### RevenueCat identifiers used by the app

| Setting | Value |
|---|---|
| Entitlement ID | `entitlement_pro_lifetime` |
| Lifetime package ID | `offering_pro_lifetime` |
| Store product ID | `product_pro_lifetime` |
| Debug Test Store key | `test_TvIlTNwdUCFOQCrVxsOyFblGVIV` (debug only; never ship in release) |
| Release key `--dart-define` | `REVENUECAT_ANDROID_API_KEY=goog_...` |

### Google Play Console

- [ ] Create the app with package `com.kodebineri.arsiran.draw`.
- [ ] Complete payments profile.
- [ ] Create one-time product:
  - Product ID: `product_pro_lifetime`
  - Type: Non-consumable / one-time product (`INAPP`)
  - Set the price you want to charge (launch hypothesis from the strategy doc: founder $14.99 / Rp 149k-179k; validate before publishing).
- [ ] Upload an initial release-signed AAB to **Internal testing** first — Play requires an uploaded build before products can be activated/created on a new app.
- [ ] Add license tester accounts under **Testing → License testing**.

### RevenueCat dashboard

- [ ] Create/verify the Android app for package `com.kodebineri.arsiran.draw`.
- [ ] Ensure product `product_pro_lifetime` is attached to entitlement `entitlement_pro_lifetime` in the RevenueCat project. The app uses only `entitlement_pro_lifetime`, `offering_pro_lifetime`, and `product_pro_lifetime`; any other Test Store/legacy product or entitlement ID will not unlock Pro.
- [ ] Ensure the current (or first available) offering has package `offering_pro_lifetime` (or a Lifetime package) attached to `product_pro_lifetime`.
- [ ] Copy the production Android SDK key (`goog_...`) for release builds.
- [ ] Enable Customer Center if your RevenueCat plan supports it (needed for **Purchase Support**); if not enabled, hide or expect the friendly unavailable message.
- [ ] Debug builds use the Test Store automatically; do not use the Test Store key for release.

The branded in-app Pro sheet is the purchase UI. No hosted RevenueCat Paywall or debug Flow button is used in production.

---

## 7. Build the signed release bundle

With the production RevenueCat key:

```powershell
flutter build appbundle --release `
  --dart-define=REVENUECAT_ANDROID_API_KEY=goog_your_production_key
```

Output:

```text
build/app/outputs/bundle/release/app-release.aab
```

Useful checks:
- `flutter build apk --release --dart-define=REVENUECAT_ANDROID_API_KEY=goog_...` can be used for direct device testing, but upload the **AAB** to Play.
- If no production key is supplied, billing is intentionally disabled in the release build.
- Never compile the Test Store key into a release build.

---

## 8. Internal testing smoke test

Install from the Play internal-testing link on a real Android device/tablet (plus an emulator if useful), using a license tester account.

### First run and UI
- [ ] Splash appears cleanly with no static logo-only launch screen before it.
- [ ] First launch shows the 5-slide onboarding.
- [ ] `Start Free` leads to Welcome; Skip also works.
- [ ] Returning launch does not show onboarding again.
- [ ] Dark, Light, Liquid Glass Dark, Liquid Glass Light all render correctly.
- [ ] Pro sheet looks correct in light/dark/liquid themes and fits narrow phones.

### Free tier checks
- [ ] 3 pages per project limit; opening an existing 5-page project keeps all pages accessible.
- [ ] 3 custom palettes limit; existing palettes remain usable.
- [ ] 1 custom font import limit; bundled + Google Fonts still usable.
- [ ] Canvas side limit 4096 px on Free.
- [ ] New custom canvas defaults to 150 DPI on Free; entering 300 DPI prompts Pro.
- [ ] Export DPI capped at 150 on Free; higher DPI prompts Pro.
- [ ] Free exports remain watermark-free for SVG/PDF/PNG/JPG/HTML/JSON.

### Purchase checks
- [ ] Price loads from the store offering in local currency.
- [ ] Pro sheet opens from Settings and locked Pro controls.
- [ ] Cancel keeps Free and shows a cancelled message.
- [ ] Pending purchase shows a waiting message and later unlocks via customer info listener.
- [ ] Successful purchase unlocks immediately, shows the header PRO badge, and enables Pro controls.
- [ ] Restore Purchases restores on reinstall/new device with the same store account.
- [ ] No prior purchase shows the friendly `noPurchaseFound` message.
- [ ] Offline/error keeps cached entitlements and shows a friendly message.
- [ ] Purchase Support opens Customer Center when configured.

### Feature checks
- [ ] Pro brushes, pattern fills, Pro templates, vector packs, and palettes unlock correctly.
- [ ] Batch export all pages, print-ready PDF bleed/crop marks, SVG clean/minify, saved export/canvas presets work.
- [ ] Import SVG/PDF/AI/EPS/PSD/images and drag/drop/open-with flows work.
- [ ] Export SVG/PDF/PNG/JPG/HTML/JSON and share sheet works.
- [ ] Privacy & Network dialog and legal links open.
- [ ] Large-screen/tablet layout, back gesture, and Android 7.0+ minimum behavior verified.

---

## 9. Store listing and declarations

Use the full copy/spec kit in `../arsiran-draw-pro/docs/play_store_listing_google_play.md`.

- [ ] Title: `Arsiran Draw: Vector Studio` (27/30 chars).
- [ ] Short description: `Draw with a stylus. Edit every curve. Export clean SVG, PDF & PNG.` (66/80 chars).
- [ ] Full description: use the copy in the listing doc (3,472 / 4,000 chars) and check it still matches shipped caps.
- [ ] Release notes: first-release copy in the listing doc.
- [ ] 512×512 app icon (32-bit PNG with alpha, ≤1024 KB), exported from `assets/branding/app_icon.png`.
- [ ] 1024×500 feature graphic (no alpha).
- [ ] Phone screenshots (2–8) and 10-inch/7-inch tablet screenshots (at least 4 recommended); no fake UI.
- [ ] Optional 30-second preview video and alt text.
- [ ] App access reviewer note:
  `No sign-up or account is required. Start New opens a blank canvas; drawing, import and export work without purchase. Arsiran Pro is an optional one-time in-app purchase (product product_pro_lifetime, RevenueCat entitlement entitlement_pro_lifetime) processed by Google Play; use a license tester account to verify purchase and Restore Purchases.`
- [ ] In-app purchases declaration: one-time product `product_pro_lifetime`.
- [ ] Data Safety declarations:
  - Purchases handled by Google Play; RevenueCat processes anonymous app user ID, purchase/entitlement data, app/device/platform info, connection data/IP.
  - No ads, analytics, or crash-report collection.
  - Artwork/projects/card details are not sent to RevenueCat.
  - Verify against RevenueCat's current Play Data Safety guidance and `PRIVACY.md`.
- [ ] Content rating questionnaire.
- [ ] Target audience: 13+/Teen and older (not Families/children for a professional creative tool with IAP unless Families requirements are completed).
- [ ] Legal URLs live:
  - `https://github.com/kodebineri/arsiran-draw/blob/main/PRIVACY.md`
  - `https://github.com/kodebineri/arsiran-draw/blob/main/PRO_TERMS_OF_SERVICE.md`
  - `https://github.com/kodebineri/arsiran-draw/blob/main/PRO_ASSET_LICENSE.md`

---

## 10. Rollout

1. **Internal testing:** team + license testers, signed AAB; verify install, purchase, restore, exports.
2. **Closed testing / beta:** 20–30 Android tablet artists; collect artwork, exported files, feedback, crash/performance notes. Fix pre-launch report issues.
3. **Open testing:** optional wider beta; watch ratings, reviews, refunds, conversion.
4. **Production:** staged rollout 10% → 20% → 50% → 100%; monitor Android vitals, purchase/restore errors, refunds.
5. **Post-launch:** publish additional Pro template packs, keep legal URLs and in-app constants in sync, collect “Made with Arsiran Draw” gallery with permission.

---

## Quick copy/paste release commands

```powershell
# 1. From the main repo, after committing private Pro overlay and re-running setup
flutter pub get
flutter analyze
flutter test
flutter build apk --debug

# 2. Signed release AAB (replace with your production key)
flutter build appbundle --release `
  --dart-define=REVENUECAT_ANDROID_API_KEY=goog_your_production_key
```

---

## Product facts to keep copy in sync

- **Free:** 3 pages/project, 3 custom palettes, 1 custom font import, 4096 px max canvas side, 150 DPI max export, watermark-free SVG/PDF/PNG/JPG/HTML/JSON, new custom canvas defaults to 150 DPI.
- **Arsiran Pro (one-time purchase):** unlimited pages/palettes/custom fonts, canvases up to 65536 px per side, exports up to 2400 DPI (raster outputs capped at 8192 px/side), 40 Pro brushes, 20 pattern fills, 48 job templates, 12 vector packs, 12 curated palettes, batch export, print-ready PDF with bleed/crop marks, SVG clean/minify, saved export/canvas presets.
- **Existing content is never deleted or locked** when Pro is inactive; limits only block new content creation beyond free caps.
- **Pro markers:** crown icons, never padlocks; header shows a crown **PRO** badge only while active.
- **Onboarding final CTA:** **Start Free** in standard accent color (not a gold Pro buy button).
- **Legal consistency:** `PRIVACY.md`, `lib/ui/privacy_dialog.dart`, `PRO_TERMS_OF_SERVICE.md`/`pro_terms.dart`, and `PRO_ASSET_LICENSE.md`/`pro_license.dart` must stay in sync.

---

*Save this file in the public repo root; update the status snapshot after each release.*
