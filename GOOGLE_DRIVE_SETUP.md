# Google Drive Integration Setup

Arsiran Draw integrates Google Drive for:

| Capability | Tier |
|---|---|
| Open project/file from Google Drive (`.arsiran.json`, SVG, PDF, AI, EPS, PSD, PNG/JPG/WEBP/GIF/BMP) | Free |
| Insert Image → Google Drive (insert images/vectors/PDF/etc. onto the canvas; Local device is offered in the same chooser) | Free |
| Export dialog Action → Save to Drive (one export) | Free |
| Export dialog Action → Save to Drive with Batch all pages (one ZIP or multi-page PDF) | Pro |
| Automatic backup / sync / version history | Not part of this integration |

Uploads use a resumable upload session (JSON metadata init + raw-byte PUT) into an app-created Drive folder named **Arsiran Draw**. Files are transferred directly between the device and the user's Google Drive; Arsiran Draw has no server. Settings **Google Drive** shows the linked account (name/email) or unlinked state, and **Unlink Google Drive Account** revokes access with visible confirmation; the picker footer also offers **Unlink account**.

The app uses `google_sign_in` 7.x and the Google Drive REST API directly. **Google Drive UI is hidden unless `GOOGLE_DRIVE_ENABLED=true` is set in `.env` (or via `--dart-define`); it defaults to `false` in `.env.example` so public builds ship without Drive until OAuth verification is approved.** Set it to `true` only for internal/testing builds.

Requested OAuth scopes:

- `https://www.googleapis.com/auth/drive.readonly` — browse and download files the user selects.
- `https://www.googleapis.com/auth/drive.file` — create the `Arsiran Draw` folder and upload exports created by this app.

## 1. Google Cloud Console

1. Create/select a Google Cloud project for Arsiran Draw (`com.kodebineri.arsiran.draw`).
2. Enable **Google Drive API** under **APIs & Services → Library**.
3. Configure **OAuth consent screen**:
   - User type: External (or Internal for Workspace-only testing).
   - App name: `Arsiran Draw`, support email, developer contact, and these public legal URLs:
     - Privacy policy URL: `https://github.com/kodebineri/arsiran-draw/blob/main/PRIVACY.md`
     - Terms of service URL: `https://github.com/kodebineri/arsiran-draw/blob/main/TERMS_OF_SERVICE.md`
     - Application home page (optional): `https://github.com/kodebineri/arsiran-draw`
   - Scopes: add `.../auth/drive.readonly` and `.../auth/drive.file`.
   - Add test users while the app is in Testing mode.
   - For public distribution, complete Google OAuth verification for the Drive scopes. `drive.readonly` is a restricted/sensitive scope, so Google may require a security assessment and a demonstration video. Do not ship release builds while the OAuth app is unverified unless you understand the user cap/consent warnings. The public Terms of Service and Privacy & Network Policy both include the Google API Services User Data Policy Limited Use statement.
4. Create OAuth 2.0 Client IDs under **APIs & Services → Credentials** — all in the **same Google Cloud project** as the Drive API and OAuth consent screen:
   - **Android** (required — this is what fixes `[28444] Developer console is not set up correctly`):
     - Type: Android
     - Package name: exactly `com.kodebineri.arsiran.draw`
     - SHA-1: fingerprint of the keystore that signed the installed app. Add one Android client per signing key (debug keystore now, upload/release and Play App Signing certificate before release).
   - **Web application**: required as the Android `serverClientId`; copy its **Web** client ID (not the Android client ID) into `.env`.
   - **iOS**:
     - Type: iOS, bundle ID `com.kodebineri.arsiran.draw`
     - Copy its client ID and reversed client ID for `.env` and `Info.plist`.

Get the SHA-1 of the build you are installing (fastest, no PATH issues):

```powershell
cd android
.\gradlew signingReport
```

Look for:

```text
Variant: debug
Config: debug
Store: C:\Users\<you>\.android\debug.keystore
Alias: AndroidDebugKey
SHA1: AA:BB:CC:...
```

Add that exact SHA1 to the **Android** OAuth client for package `com.kodebineri.arsiran.draw`. If you later build with a different keystore or Play App Signing, add its SHA-1 too (Play Console → Setup → App integrity → App signing key certificate).

## 2. Android configuration

No manifest changes are needed (Internet permission is already declared). Put the **web** OAuth client ID in `.env`:

```text
GOOGLE_DRIVE_SERVER_CLIENT_ID=YOUR_WEB_CLIENT_ID.apps.googleusercontent.com
```

Then run/build normally (no `--dart-define` needed):

```powershell
flutter run -d <android-device>
```

The app loads `.env` automatically at startup. Alternatively, a `google-services.json` containing a web OAuth client (`client_type: 3`) can be used with Firebase/Gradle registration.

Common Android errors:
- `[28444] Developer console is not set up correctly` → the Google Cloud OAuth setup does not match the installed APK. Check all four:
  1. `.env` `GOOGLE_DRIVE_SERVER_CLIENT_ID` contains the **Web application** OAuth client ID (not the Android client ID), from the same GCP project where Google Drive API is enabled. The Android client is registered separately with its package + SHA-1 and its client ID is **never** put in `.env`. Putting the Android client ID in `.env` produces this exact error.
  2. An **Android** OAuth client exists with package `com.kodebineri.arsiran.draw` and the exact SHA-1 from `android\gradlew signingReport` for the variant/keystore you installed.
  3. You reinstalled/rebuilt after adding the SHA-1 (Google can take a few minutes to propagate; if needed clear app data: `adb shell pm clear com.kodebineri.arsiran.draw`).
  4. The device/emulator has Google Play services and you added your Google account as an OAuth consent-screen test user while the app is in Testing mode.
- `clientConfigurationError` or `canceled` right after choosing an account → wrong package name, missing SHA-1 for that build type, or wrong/missing `GOOGLE_DRIVE_SERVER_CLIENT_ID`.
- `Google Drive sign-in is not configured in this build` → missing `GOOGLE_DRIVE_SERVER_CLIENT_ID` in `.env` (or not registered in GCP).

## 3. iOS configuration

1. Add the iOS OAuth client ID and reversed client ID to `ios/Runner/Info.plist`:

```xml
<key>GIDClientID</key>
<string>YOUR_IOS_CLIENT_ID.apps.googleusercontent.com</string>
<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleTypeRole</key>
    <string>Editor</string>
    <key>CFBundleURLSchemes</key>
    <array>
      <string>YOUR_REVERSED_IOS_CLIENT_ID</string>
    </array>
  </dict>
</array>
```

2. Put the iOS client ID in `.env` as well (`GOOGLE_DRIVE_IOS_CLIENT_ID=YOUR_IOS_CLIENT_ID...`). The app passes it to `GoogleSignIn.initialize`; the `Info.plist` `GIDClientID` and URL scheme above are still required.

## 4. Verify on a real device

1. Build a debug Android/iOS app normally (`.env` loaded automatically).
2. Welcome screen → **Google Drive** → sign in and allow Drive access → pick a project, SVG, PDF, AI, EPS, PSD, or image.
   - `.arsiran.json` opens as a project.
   - Other supported artwork opens in a new 1080×760 project with the artwork inserted.
3. Studio → tool rail → **Insert Image** → choose **Google Drive** → pick an image/vector/PDF file; it inserts into the active canvas as a free feature. Choose **Local device** for device files.
4. Export → **Action** → **Save to Drive**:
   - Free user: one exported file uploads to Drive → `Arsiran Draw` folder.
   - Pro user: enable **Batch all pages** → **Save to Drive** uploads one ZIP (SVG/PNG/JPG/HTML) or one multi-page PDF to the same folder.
   - Free user cannot batch-export; the Pro sheet opens.
5. Test cancel at the Google consent screen (no error toast), offline error, revoked access, and Restore/Retry in the picker dialog.
6. Test **Settings → Google Drive** linked-account status (name and email shown while connected) and **Unlink Google Drive Account** / picker **Unlink account**: the app shows an inline confirmation and toast, signs out/revokes Drive access, switches to the unlinked state, and the next Open/Insert/Save to Drive action prompts you to choose a Google account again.
7. For release builds, repeat the Android OAuth client setup with the upload/release keystore SHA-1 from `android\gradlew signingReport` (and the Play App Signing certificate SHA-1 from Play Console before upload). Put the Web client ID in `.env`; `flutter build apk --release` signs via the ignored `android/key.properties`.

## 5. Privacy & store declarations

Already disclosed in `PRIVACY.md` and the in-app **Privacy & Network** dialog:

- Google Sign-In and Google Drive API access only when you choose Open from Google Drive, Insert Image → Google Drive, or Action → Save to Drive.
- Google receives Google account identity, selected/uploaded file names/metadata and contents, and connection data such as IP address.
- Tokens are managed/cached by Google Sign-In on the device; Settings → Google Drive shows the linked account and provides Unlink Google Drive Account (picker also has Unlink account, which revokes access), and users can revoke access in their Google Account permissions.
- No Arsiran Draw server stores projects or Drive data; automatic backup/sync/version history is not provided.

Also update:
- Play Console **Data safety**: personal info / email and name (Google account), files and docs (Drive files selected/uploaded), app activity as required by current Google Play definitions; declare data is transferred encrypted in transit and deletable/revocable via Settings → Google Drive → Unlink Google Drive Account or Google Account permissions. See `RELEASE_CHECKLIST.md` section 9 for the working draft and verify each answer in Play Console.
- App Store **Privacy Nutrition Label**: Google account data / user content if applicable.
- The Google API Services User Data Policy Limited Use statement is included in both `PRIVACY.md` and `TERMS_OF_SERVICE.md`.
