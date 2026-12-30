# Release Checklist - Arsiran Draw

**Last reviewed:** 29 December 2026  
**Target:** Google Play release (Android), with iOS noted where relevant  
**App ID:** `com.kodebineri.arsiran.draw`  
**Current version:** `1.0.0+1` (`pubspec.yaml`)

This is the practical checklist for taking the current workspace to a Play Store release. Check items off as they are completed; do not upload a production AAB while any item under "Launch blockers" is open.

---

## Current status snapshot

- `flutter analyze` is clean in both Pro-overlay and standalone Free modes.
- Pro-overlay test suite currently passes: **251 tests** (standalone Free build: **193 passed + 5 skipped**).
- Phone portrait and tablet layouts are implemented: portrait phones use a phone-first editor (⋮ overflow for Export/Settings/view/modifiers, bottom horizontal tool bar with direct icon-only Style/Layers/Palette buttons, bottom-sheet panels/dialogs, bottom Fill tray, wrapped context menu, ruler-aware full-width page bar) plus compact Welcome, Onboarding, and Settings layouts; tablets/desktop keep the side rail and docked inspector. Real phone/tablet device checks remain part of the beta.
- `flutter build apk --debug` and `flutter build apk --release` have both been verified on Android Gradle. The release APK was signed with the local upload certificate (`android/key.properties`); rerun after final code changes.
- Release signing loads `android/key.properties` when present (gitignored) and falls back to debug signing only for local release testing; complete the keystore backup, Play App Signing enrollment, and release/Play SHA-1 Android OAuth client before publishing.
- Production RevenueCat / Play Console configuration, phone/tablet screenshots + preview video (512 icon + 1024×500 feature graphic supplied), and real-device purchase/print verification are still pending.
- Google Drive integration is **disabled for this launch** (`GOOGLE_DRIVE_ENABLED=false`): the release build hides all Drive UI, store listing/screenshots/privacy/Data Safety/reviewer notes exclude Drive, and the future Drive copy is parked in the listing doc appendix and in marked future sections of `PRIVACY.md`/`TERMS_OF_SERVICE.md`. Google Drive OAuth verification remains a post-launch task (section 6b).
- `.env` (gitignored) holds configurable RevenueCat keys and optional iOS `APP_STORE_ID` (post-export rating prompt), plus Google Drive client IDs kept only for future/internal testing; `.env.example` is committed and `tool/setup_env.ps1`/`.sh` copies it on clean checkouts. Keep `GOOGLE_DRIVE_ENABLED=false` in `.env` for the public release. No `--dart-define` is required (optional fallback remains). Android rating links use `com.kodebineri.arsiran.draw` directly; add `APP_STORE_ID=<numeric id>` to `.env` before an iOS release.
- Firebase/Firestore access-code verification uses `android/app/google-services.json`; Firestore `user_access` docs need `code` (string) and `is_active` (boolean), plus rules for the one-document query. Reviewer unlock instructions and privacy disclosure are in `../arsiran-draw-pro/docs/access_code_setup.md` and the Privacy & Network dialog.
- iOS cannot be built on Windows; treat iOS as a separate release track.

---

## 1. Launch blockers

- [x] Local **upload keystore** created and configured in ignored `android/key.properties`; `flutter build apk --release` built and verified with the release certificate.
- [ ] Upload keystore backed up outside the repo; **Play App Signing** enrolled and its SHA-1 added to the Android OAuth client.
- [ ] **Play Console** app created, with one-time product `product_pro_lifetime` configured and active.
- [ ] **RevenueCat** production Android app configured with entitlement `entitlement_pro_lifetime`, offering package `offering_pro_lifetime`, and product `product_pro_lifetime`.
- [ ] Fill production RevenueCat key in `.env` (gitignored; never commit it) and keep `GOOGLE_DRIVE_ENABLED=false` for the public launch. Release builds load `.env` automatically without `--dart-define`.
- [x] Google Drive excluded from this launch: `GOOGLE_DRIVE_ENABLED=false` in `.env`; Drive UI, store listing copy, screenshots/video, privacy/Data Safety declarations, and app-access notes exclude Drive. Google Drive OAuth configuration/verification is tracked in section 6b as that post-launch work and can be enabled later without blocking this release.
- [ ] Signed release AAB uploaded to **Internal testing** and smoke-tested from the Play testing link.
- [ ] Play license-tester purchase, cancel, pending, restore, reinstall, and offline entitlement verified.
- [x] 512×512 Play Store icon supplied at `store_assets/play/icon_512x512.png` (32-bit RGBA PNG, 416,770 bytes) and 1024×500 feature graphic supplied at `store_assets/play/feature_graphic_1024x500.jpg` (JPEG, 24-bit RGB, 569,829 bytes).
- [ ] Final remaining store assets produced: phone + tablet screenshots, optional preview video, alt text.
- [ ] Public legal URLs live on the public GitHub repository (`kodebineri/arsiran-draw`, `main`): `TERMS_OF_SERVICE.md`, `PRIVACY.md`, `PRO_TERMS_OF_SERVICE.md`, `PRO_ASSET_LICENSE.md`.
- [ ] Play Console declarations completed: Data Safety for shipped features only (purchases/RevenueCat, print, optional access code, optional push; exclude Google Drive/Google Sign-In while Drive is disabled), content rating, target audience, ads/IAP/access questions.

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
flutter build apk --release
```

Expected:
- `flutter analyze` — no issues.
- `flutter test` — all tests pass (currently 216 with the overlay).
- `flutter build apk --debug` — Android Gradle succeeds.
- `flutter build apk --release` — Android Gradle succeeds and signs with `android/key.properties` (release certificate, not debug).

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

## 5. Release signing setup (configured locally)

`android/app/build.gradle.kts` loads the gitignored `android/key.properties` when present, creates a `release` signing config from `keyAlias`/`keyPassword`/`storeFile`/`storePassword`, and falls back to `debug` only for local release testing when `key.properties` is absent. The release APK has been built and verified with the local upload certificate; finish the backup/Play steps below before publishing.

> Keep `storeFile` as an absolute path with forward slashes or an escaped path (no quotes). Java `.properties` treats backslashes as escape characters, so a quoted Windows path will fail to resolve.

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

### 5.3 Current release signing implementation in `android/app/build.gradle.kts`

The committed build file already contains the guard and release config below; keep it compatible when editing:

```kotlin
import java.io.FileInputStream
import java.util.Properties

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

android {
    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = keystoreProperties.getProperty("storeFile")?.let {
                    rootProject.file(it)
                }
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(
                if (hasReleaseKeystore) "release" else "debug"
            )
        }
    }
}
```

Keep the exact Gradle/Kotlin syntax compatible with the existing file; do not commit passwords or the keystore.

- [x] Keystore generated and configured locally in `android/key.properties`; release APK signed and verified.
- [x] `android/key.properties` ignored by Git (`android/.gitignore`).
- [x] Release build uses the release signing config when `key.properties` is present.
- [ ] Upload keystore backed up securely outside the repository.
- [ ] Enroll in **Play App Signing** in Play Console and add the Play app-signing/release SHA-1 to the Android OAuth client.

---

## 6. RevenueCat and Google Play product setup

### RevenueCat identifiers used by the app

| Setting | Value |
|---|---|
| Entitlement ID | `entitlement_pro_lifetime` |
| Lifetime package ID | `offering_pro_lifetime` |
| Store product ID | `product_pro_lifetime` |
| Debug Test Store key | `test_TvIlTNwdUCFOQCrVxsOyFblGVIV` (debug only; never ship in release) |
| Release key | `REVENUECAT_ANDROID_API_KEY=goog_...` in `.env` (optional `--dart-define` fallback) |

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

## 6b. Google Drive integration setup (post-launch; disabled in this release)

> **Launch decision:** Google Drive is disabled in the public launch build (`GOOGLE_DRIVE_ENABLED=false`). Do not enable, advertise, declare in Data Safety, or include Drive screenshots/store copy until Google OAuth restricted-scope verification is approved. The steps below are for a future update.

When enabled in a future update, Google Drive Open from Drive, Insert Image → Google Drive, and single-file Save to Drive are **free**; batch export to Drive is **Pro**. See [GOOGLE_DRIVE_SETUP.md](GOOGLE_DRIVE_SETUP.md) for the full Google Cloud, Android, iOS, verification and privacy checklist. Minimum requirements for future enablement:

- [ ] Google Cloud project with **Google Drive API** enabled.
- [ ] OAuth consent screen configured with `drive.readonly` and `drive.file` scopes, public Privacy & Network Policy and Terms of Service URLs (complete Google OAuth verification / restricted-scope review before public release; add test users for Testing mode).
- [ ] Android OAuth client for package `com.kodebineri.arsiran.draw` with debug and release/Play SHA-1 fingerprints; put the **web** OAuth client ID in `.env` as `GOOGLE_DRIVE_SERVER_CLIENT_ID=...apps.googleusercontent.com`.
- [ ] iOS OAuth client for bundle ID `com.kodebineri.arsiran.draw`; add `GIDClientID` and reversed-client-ID `CFBundleURLTypes` to `ios/Runner/Info.plist` and set `GOOGLE_DRIVE_IOS_CLIENT_ID=...` in `.env`.
- [ ] Verify real-device Open from Google Drive, Insert Image → Google Drive, single Save to Drive, Pro batch export to Drive (ZIP + PDF), cancel, offline, and revoked-access handling.
- [ ] Verify **Settings → Google Drive** shows the linked account, **Unlink Google Drive Account** / picker **Unlink account** revokes access with visible confirmation, and the next Drive action prompts for an account again.

---

## 6c. Push notifications setup (Firebase Cloud Messaging)

Push announcements are **optional and off by default**. They use the existing Firebase project (`android/app/google-services.json` for `com.kodebineri.arsiran.draw`), topic segments `arsiran_updates` (all), `arsiran_pro` (Pro active), and `arsiran_pack_collectors` (3+ add-on packs owned), and a local Android notification channel/icon (`arsiran_updates` / `ic_stat_notify`). On Android, FCM requires real Google Play services (`com.google.android.gms`); devices without it (e.g. China ROM/de-Googled or emulators with only Google Play Services for AR) hide the Settings toggle and onboarding suggestion via `MainActivity`'s `isGooglePlayServicesAvailable` check. See [PUSH_NOTIFICATION_SETUP.md](PUSH_NOTIFICATION_SETUP.md) for the full setup, sending, and verification guide.

- [ ] Confirm Firebase Cloud Messaging is enabled for the Firebase project and the Android app registration matches `com.kodebineri.arsiran.draw`.
- [ ] On a slow first Play services registration, verify the toggle stays On with the "finishing Google Play services setup" toast and completes automatically in the background without a second tap; disabling/resetting cancels retries.
- [ ] On a device/emulator, enable **Settings → Push Notifications** and grant notification permission (Android 13+ prompts `POST_NOTIFICATIONS`); confirm the toggle shows On.
- [ ] Verify topic segment subscriptions: general opt-in joins `arsiran_updates`; Pro unlock/restore joins `arsiran_pro` (and losing Pro unsubscribes it); owning 3+ catalog add-on packs joins `arsiran_pack_collectors`; disabling push/Reset Settings unsubscribes all segment topics. Send test campaigns from Firebase Console to each topic.
- [ ] Send a test from Firebase Console → **Messaging → New campaign → Topic `arsiran_updates`** (or a test message to the registered installation) and verify foreground (Android local notification), background, and terminated delivery.
- [ ] Verify notification tap opens the app without errors; disabling **Push Notifications** unsubscribes the topic; **Reset All Settings** disables push and unsubscribes.
- [ ] iOS (Mac required): add `ios/Runner/GoogleService-Info.plist` to the Runner target in Xcode, enable the **Push Notifications** capability (APNs entitlements), upload an APNs authentication key to Firebase Cloud Messaging, then verify foreground/background/terminated delivery on a physical device. `Info.plist` already declares `UIBackgroundModes` `remote-notification` and `AppDelegate.swift` configures the notification center delegate.

---

## 7. Build the signed release bundle

With the production RevenueCat key in `.env`:

```powershell
flutter build appbundle --release
```

Output:

```text
build/app/outputs/bundle/release/app-release.aab
```

Useful checks:
- `flutter build apk --release` can be used for direct device testing, but upload the **AAB** to Play.
- If no production key is supplied in `.env`, billing is intentionally disabled in the release build.
- Never commit `.env` or compile the Test Store key into a release build.

---

## 8. Internal testing smoke test

Install from the Play internal-testing link on a real Android device/tablet (plus an emulator if useful), using a license tester account.

### First run and UI
- [ ] Splash appears cleanly with no static logo-only launch screen before it.
- [ ] First launch shows the 5-slide onboarding; final Pro slide shows the optional **Enable notifications** push suggestion card on devices where push is available (off by default; tapping requests permission and enables `arsiran_updates`; hidden on unsupported builds).
- [ ] `Start Free` leads to Welcome; Skip also works.
- [ ] Returning launch does not show onboarding again.
- [ ] Dark, Light, Liquid Glass Dark, Liquid Glass Light all render correctly.
- [ ] Pro sheet looks correct in light/dark/liquid themes and fits narrow phones.
- [ ] Portrait phone checks: welcome flow (Start New/Continue → Saved Projects → templates) fits without clipping; header keeps back/doc-name/undo/redo/⋮ and Export is in ⋮; bottom tool bar scrolls with icon-only Style/Layers/Palette buttons opening bottom sheets without duplicate tabs; Document Settings, Export, Free Assets, Insert Image source chooser, Color Picker, Pages/New Page, and other dialogs open as bottom sheets; Fill tray and wrapped floating context menu fit without overflow; page bar clears the 22px rulers with rulers on; onboarding mascot row/bubble left tail and wrapped export tabs fit without cramped clipping; Settings option grids reflow at 320–430dp.
- [ ] Google Drive is hidden in the launch build (`GOOGLE_DRIVE_ENABLED=false`): no Welcome Drive button, no Insert Image → Google Drive, no Export Action → Save to Drive, no Settings Google Drive section, and no Drive card in the Privacy & Network dialog.
- [ ] Tablet/desktop checks: side rail and docked 320px inspector unchanged, page pill clears the top ruler when rulers are on, dialogs remain centered dialogs.

### Free tier checks
- [ ] 3 pages per project limit; opening an existing 5-page project keeps all pages accessible.
- [ ] 3 custom palettes limit; existing palettes remain usable.
- [ ] 1 custom font import limit; bundled + Google Fonts still usable.
- [ ] Canvas limits on Free: px/dp up to 3200 px on the longest side (covers FHD/2K/QHD+ wallpapers); cm/mm/in up to A4/Letter at up to 300 DPI. 4K/8K px canvases, larger physical sizes (A3+), or >300 DPI prompt Pro.
- [ ] New custom canvas defaults to 150 DPI on Free for physical units (cm/mm/in); up to 300 DPI is allowed on Free, and entries above 300 DPI prompt Pro. px/dp canvases hide DPI and ignore it for limits.
- [ ] Export limit on Free: 300 DPI for cm/mm/in (A4/Letter max); for px/dp, DPI is ignored and output is capped at 3200 px longest side: FHD, 2K, and QHD+ 1440x3200 work; 4K/8K prompt Pro.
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
- [ ] **Push notifications:** enable Settings → Push Notifications, grant permission, verify foreground/background/terminated notifications from topic `arsiran_updates`, check notification icon/channel, disable unsubscribe and Reset Settings behavior, and confirm the privacy disclosure matches `PRIVACY.md`.
- [ ] **Reviewer access code:** open Settings → About Arsiran Draw → tap Version 1.0.0 four times → modal opens → inactive/wrong code shows error and keeps Pro locked → active Firestore code (`user_access` `is_active: true`) unlocks Pro locally and persists after relaunch; Reset Settings preserves unlock.
- [ ] **Palm Rejection (Beta)** in Settings → Stylus Input toggles and persists; with it on, stylus drags draw/edit, palm/finger touches during a stylus stroke are ignored (no cancelled stroke, pinch, pan, or context menu), active touch pan is cancelled when a stylus goes down, and touch pans/zooms only when no stylus is down. Test on real stylus hardware/tablets before removing the beta label or claiming verified palm rejection.
- [ ] Pro brushes, pattern fills, Pro templates, vector packs, and palettes unlock correctly.
- [ ] Export dialog **Action** cards switch between Save file, Share, and Print with one matching primary button; format/DPI/batch options still apply, and Save to Drive is absent while Drive is disabled.
- [ ] Free Print sends the current page to the system print dialog at up to 300 DPI for cm/mm/in (A4/Letter) or 3200 px longest side for px/dp; Pro batch print all pages (one multi-page PDF) and print-ready PDF bleed/crop marks work.
- [ ] Batch export all pages, print-ready PDF bleed/crop marks, SVG clean/minify, saved export/canvas presets work.
- [ ] Google Drive stays hidden on a real device in the launch build (`GOOGLE_DRIVE_ENABLED=false`). After future OAuth verification and enabling Drive: Welcome Open from Drive, Insert Image → Local device/Google Drive, Save to Drive (free single; Pro batch ZIP/PDF), folder/search/retry, Settings linked account info, unlink confirmation, and next-action account prompt work.
- [ ] Import SVG/PDF/AI/EPS/PSD/images and drag/drop/open-with flows work.
- [ ] Export SVG/PDF/PNG/JPG/HTML/JSON and share sheet works.
- [ ] At the 1st, 10th, 100th, and 200th successful exports, the store rating prompt appears (bottom sheet on portrait phones, centered dialog on tablets/desktop) and states the milestone (e.g. "That's your 1st export"); **Rate** opens the Play Store listing without crashing (iOS uses the App Store link when `APP_STORE_ID` is configured) and stops later prompts; dismissing/Not now allows the next milestone (verify 1st → dismiss → 10th re-prompts); non-milestone exports stay quiet; `exportCount`, `reviewPromptMilestone`, and `reviewRated` persist across relaunch, and **Reset Settings** clears them so the prompt returns at the 1st export.
- [ ] Privacy & Network dialog and legal links open (Print and current network disclosures match `PRIVACY.md`; Drive disclosures are marked future-only and the Drive card is hidden while Drive is disabled).
- [ ] Phone and tablet layouts, both orientations, back gesture, and Android 7.0+ minimum behavior verified.

---

## 9. Store listing and declarations

Use the full copy/spec kit in `../arsiran-draw-pro/docs/play_store_listing_google_play.md`.

- [ ] Title: `Arsiran Draw: Vector Studio` (27/30 chars).
- [ ] Short description: `Draw with a stylus. Edit every curve. Export clean SVG, PDF & PNG.` (66/80 chars).
- [ ] Full description: use the copy in the listing doc (character count in the doc) and check it still matches shipped caps, Print, and phone + tablet positioning; Google Drive copy is intentionally omitted for this launch (future text is kept in the listing doc appendix).
- [ ] Release notes: first-release copy in the listing doc (no Google Drive mention until enabled after verification).
- [x] 512×512 app icon (32-bit PNG with alpha, ≤1024 KB) supplied at `store_assets/play/icon_512x512.png` (416,770 bytes).
- [x] 1024×500 feature graphic (no alpha) supplied at `store_assets/play/feature_graphic_1024x500.jpg` (569,829 bytes).
- [ ] Phone screenshots (2–8, portrait UI using bottom toolbar/bottom sheets/compact welcome/onboarding) and 10-inch/7-inch tablet screenshots (at least 4 recommended, docked side panel layout); no fake UI.
- [ ] Optional 30-second preview video, phone/tablet screenshot alt text, and final on-screen copy check.
- [ ] App access reviewer note (Play Console **App access** / review instructions; no app sign-in required):
  Name: `Reviewer access (Pro)`. Instructions:
  `No Arsiran Draw account is required. Start New opens the full free editor; drawing, local import, export, print and settings/themes work without sign-in or purchase. To test Arsiran Draw Pro without purchase, open Settings > About Arsiran Draw, tap Version 1.0.0 four times, and enter access code [ACTIVE CODE].`
- [ ] In-app purchases declaration: one-time product `product_pro_lifetime`.
- [ ] Data Safety declarations:
  - Purchases handled by Google Play; RevenueCat processes anonymous app user ID, purchase/entitlement data, app/device/platform info, connection data/IP.
  - Google Drive is disabled in this launch build: do **not** declare Google Drive/Google Sign-In, account email/name, or Drive file access in this release's Data Safety. The future Drive declaration (if enabled later after OAuth verification) is parked in the listing doc appendix.
  - Printing renders a PDF locally and hands it to the device print service/printer; no developer server receives print jobs.
  - Optional access codes entered in About send the entered code and standard connection data such as IP address to Firebase Cloud Firestore to verify whether the code is active; no artwork/project data is sent, and this happens only when the user enters a code.
  - Optional push notifications (off by default; enabled only from Settings → Push Notifications) subscribe the device to FCM announcement topics `arsiran_updates` (all opted-in), `arsiran_pro` (Pro active), and `arsiran_pack_collectors` (owns 3+ add-on packs); Firebase Cloud Messaging (Google Firebase) receives a device messaging token/identifier, app/device/platform info, and standard connection data such as IP address to deliver Arsiran Draw announcements, and topic membership reflects purchase/entitlement status. No ads, analytics, artwork or project data are sent; disabling push unsubscribes all topics. Declare Device or other IDs (push token), app activity/other as required by current Play definitions; encrypted in transit.
  - No ads, analytics, or crash-report collection.
  - Artwork/projects/card details are not sent to RevenueCat; no automatic cloud backup or Arsiran cloud sync exists.
  - Verify against RevenueCat's and Google's current Play Data Safety / User Data Policy guidance and `PRIVACY.md`.
- [ ] Content rating questionnaire.
- [ ] Target audience: 13+/Teen and older (not Families/children for a professional creative tool with IAP unless Families requirements are completed).
- [ ] Legal URLs live:
  - `https://github.com/kodebineri/arsiran-draw/blob/main/TERMS_OF_SERVICE.md`
  - `https://github.com/kodebineri/arsiran-draw/blob/main/PRIVACY.md`
  - `https://github.com/kodebineri/arsiran-draw/blob/main/PRO_TERMS_OF_SERVICE.md`
  - `https://github.com/kodebineri/arsiran-draw/blob/main/PRO_ASSET_LICENSE.md`

---

## 10. Rollout

1. **Internal testing:** team + license testers, signed AAB; verify install, purchase, restore, exports.
2. **Closed testing / beta:** 20–30 Android phone/tablet artists (include stylus-tablet and non-stylus phone users); collect artwork, exported files, feedback, crash/performance notes, and phone portrait/tablet layout reports. Fix pre-launch report issues.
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

# 2. Signed release AAB (release signing via android/key.properties; production keys in .env)
flutter build appbundle --release

# 3. Optional release APK verification
flutter build apk --release
```

---

## Product facts to keep copy in sync

- **Free:** 3 pages/project, 3 custom palettes, 1 custom font import; px/dp canvases and exports up to 3200 px on the longest side with DPI ignored; cm/mm/in canvases up to A4/Letter (A4 210×297 mm / US Letter) at up to 300 DPI; watermark-free SVG/PDF/PNG/JPG/HTML/JSON; new physical custom canvas defaults to 150 DPI; quick dimension presets include HD/FHD/2K/4K/8K; free current-page print via system dialog at the same 300 DPI (A4/Letter) / 3200 px longest-side px/dp limits.
- **Print & export actions:** Export dialog **Action** cards (Save file / Share / Print; Save to Drive appears only when Google Drive is enabled) with one primary button; Print renders PDF locally at the selected DPI; Pro adds batch print all pages and print-ready PDF printing (bleed, crop marks, trim guides, up to 2400 DPI). Direct printing cost is zero server-side.
- **Google Drive (disabled in this release pending OAuth verification):** uses Google Sign-In + Drive REST directly (no Arsiran server); optional scopes `drive.readonly` + `drive.file`; Settings shows linked account info and unlink; basic Open/Insert/Save are Free, Pro adds batch export one ZIP (non-PDF) or one multi-page PDF to the app-created `Arsiran Draw` folder. Automatic backup/sync/version history is not part of this integration. Restore Drive copy/declarations from the listing doc appendix after verification.
- **Arsiran Draw Pro (one-time purchase):** unlimited pages/palettes/custom fonts, canvases up to 65536 px per side, exports up to 2400 DPI (raster outputs capped at 8192 px/side), 40 Pro brushes, 20 pattern fills, 48 job templates, 12 vector packs, 12 curated palettes, batch export, print-ready PDF with bleed/crop marks, SVG clean/minify, saved export/canvas presets.
- **Stylus input (Beta):** Settings → **Stylus Input** has a **Palm Rejection BETA** switch (persisted in `arsiran_settings.json` as `palmRejection`, default off); the tool rail **Palm** modifier (`stylusPen` item) is a shortcut to the same setting. When on, stylus pointers draw/edit normally, touch pointers are ignored while a stylus is down (and stay suppressed until they lift, cancelling an active touch pan/pinch), and touch only pans/zooms when no stylus is active. Marked beta because hardware stylus/palm behavior has not yet been verified on real devices.
- **Existing content is never deleted or locked** when Pro is inactive; limits only block new content creation beyond free caps.
- **Pro markers:** crown icons, never padlocks; header shows a crown **PRO** badge only while active.
- **Onboarding final CTA:** **Start Free** in standard accent color (not a gold Pro buy button).
- **Phone & tablet layouts:** portrait phones use the phone-first editor layout (⋮ menu for Export/Settings/view controls/modifiers, bottom horizontal tool bar with icon-only Style/Layers/Palette buttons, bottom-sheet panels/dialogs, ruler-aware full-width page bar, bottom Fill tray, wrapped context menu) plus compact Welcome/Onboarding/Settings layouts; tablets/desktop keep the vertical tool rail and docked 320px side inspector. Onboarding copy says phone & tablet and uses a compact mascot row with left-facing bubble tail on phones.
- **Push notifications (optional, off by default):** Settings → Push Notifications requests OS permission and subscribes to FCM topic `arsiran_updates`; foreground Android notifications use local channel `arsiran_updates`/icon `ic_stat_notify`; disabling unsubscribes; Reset Settings disables. Uses Firebase Cloud Messaging (Google); no ads/analytics/artwork data. iOS requires `GoogleService-Info.plist`, Push Notifications capability, and APNs key in Firebase.
- **Legal consistency:** `TERMS_OF_SERVICE.md`, `PRIVACY.md`, `lib/ui/privacy_dialog.dart`, `PRO_TERMS_OF_SERVICE.md`/`pro_terms.dart`, and `PRO_ASSET_LICENSE.md`/`pro_license.dart` must stay in sync. Google Drive is marked disabled/future in the public terms/privacy and hidden from the in-app Privacy & Network dialog while `GOOGLE_DRIVE_ENABLED=false`; restore the active Drive disclosures together with Drive UI after verification.

---

*Save this file in the public repo root; update the status snapshot after each release.*
