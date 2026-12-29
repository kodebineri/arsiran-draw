# Push Notifications Setup (Firebase Cloud Messaging)

Arsiran Draw supports **optional, opt-in push announcements** through Firebase Cloud Messaging (FCM). Push is **off by default**, uses no Arsiran server or account, and is disclosed in `PRIVACY.md` and the in-app **Privacy & Network** dialog.

| Capability | Behavior |
|---|---|
| Enable push | **Settings → Push Notifications → Announcements** toggle, or the final onboarding slide's **Enable notifications** card |
| Notification permission | Requested from the OS only when the user turns push on (Android 13+ `POST_NOTIFICATIONS`, iOS alert/badge/sound) |
| Topic `arsiran_updates` | Subscribed whenever push is enabled |
| Topic `arsiran_pro` | Subscribed while Arsiran Draw Pro is active (purchase, restore, or access code) |
| Topic `arsiran_pack_collectors` | Subscribed when the device owns at least **3** add-on packs from the remote pack catalog |
| Foreground Android notification | Local notification on channel `arsiran_updates`, icon `ic_stat_notify` |
| Background/terminated notification | Standard FCM notification using default icon/channel metadata |
| Disable push / Reset All Settings | Unsubscribes **all** topics and persists `pushNotificationsEnabled = false` |
| Single-device / personal targeting | **Not supported by topics** — requires a backend (see section 7) |

## 1. Firebase project setup

The app already uses the Firebase project `arsiran-studio`:

- Android package: `com.kodebineri.arsiran.draw`
- Config file: `android/app/google-services.json` (committed; `com.google.gms.google-services` Gradle plugin is applied in `android/app/build.gradle.kts`)
- iOS: `GoogleService-Info.plist` is **not** in the repo; add it on a Mac before testing iOS push.

1. Open Firebase Console → project **arsiran-studio**.
2. Confirm the Android app `com.kodebineri.arsiran.draw` exists and matches the committed `google-services.json`.
3. Ensure **Cloud Messaging** is enabled (Firebase Console → Messaging).
4. For segmented testing, decide whether the Firebase/Google Cloud Android API key in `google-services.json` has package/SHA restrictions that allow your debug/release signing keys. Add debug/release SHA-1 fingerprints to the Firebase Android app if you restrict the key.

No `.env` keys are required for push; it uses `google-services.json` on Android.

## 2. Android configuration (already in repo)

- `android/app/src/main/AndroidManifest.xml`
  - `<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>`
  - `<meta-data android:name="com.google.firebase.messaging.default_notification_icon" android:resource="@drawable/ic_stat_notify"/>`
  - `<meta-data android:name="com.google.firebase.messaging.default_notification_channel_id" android:value="arsiran_updates"/>`
  - `<queries><package android:name="com.google.android.gms"/></queries>` for the Play services availability check on Android 11+.
- `android/app/build.gradle.kts`
  - `compileSdk = 37`, `multiDexEnabled = true`, core library desugaring (`desugar_jdk_libs:2.1.4`) for `flutter_local_notifications`.
  - `implementation("com.google.android.gms:play-services-base:18.9.0")` for `GoogleApiAvailability`.
- `android/app/src/main/kotlin/com/kodebineri/arsiran/draw/MainActivity.kt`
  - `com.kodebineri.arsiran.draw/push` MethodChannel with `isGooglePlayServicesAvailable` using `GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(this) == ConnectionResult.SUCCESS`.
- Notification icons: `android/app/src/main/res/drawable-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_stat_notify.png`.
  - Generated from the monochrome launcher glyph cropped to its alpha bounds and scaled to ~83% of the 24dp canvas (the full launcher PNG has large transparent padding and renders tiny if resized as-is).
  - If the brand mark changes, regenerate these five PNGs with the same crop/scale rule rather than copying the full launcher icon.

## 3. iOS configuration

The repo already includes:

- `ios/Runner/Info.plist`: `UIBackgroundModes` → `remote-notification`.
- `ios/Runner/AppDelegate.swift`: `FLTFirebaseMessagingPlugin.configureNotificationCenterDelegate()` for the UIScene lifecycle.
- `ios/Runner/Runner-Bridging-Header.h`: imports `<firebase_messaging/FLTFirebaseMessagingPlugin.h>` (SPM/CocoaPods-compatible fallback).

Still required on macOS/Xcode for iOS push to work:

1. Download `GoogleService-Info.plist` from Firebase Console for the iOS app with bundle ID `com.kodebineri.arsiran.draw`, add it to the **Runner** target (not only the project), and commit/track it according to your config policy.
2. Enable the **Push Notifications** capability for the Runner target (Xcode adds an `aps-environment` entitlement).
3. Upload an **APNs authentication key** (or certificate) to Firebase Console → Project settings → Cloud Messaging → Apple app configuration.
4. Test on a physical iPhone/iPad with a provisioning profile that includes push. Simulator push support is limited.

## 4. Runtime architecture

### `lib/core/push_notification_service.dart`

- Constants:
  - `arsiranPushUpdatesTopic = 'arsiran_updates'`
  - `arsiranPushProTopic = 'arsiran_pro'`
  - `arsiranPushPackCollectorsTopic = 'arsiran_pack_collectors'`
  - `arsiranPushPackCollectorMinPacks = 3` (change this to tune the VIP pack-owner tier)
- `PushNotificationService` interface with:
  - `isAvailable`
  - `detectAvailability()`
  - `initialize()`
  - `requestPermission()`
  - `subscribeToTopic(topic)` / `unsubscribeFromTopic(topic)`
  - `dispose()`
- `UnavailablePushNotificationService` — used on desktop and in widget tests.
- `FirebasePushNotificationService`:
  - Lazily initializes `Firebase.initializeApp()`.
  - Android only: initializes `flutter_local_notifications`, creates channel `arsiran_updates` (name "Arsiran Draw announcements", importance high), and displays foreground `onMessage` notifications on that channel with `ic_stat_notify`.
  - iOS: sets `setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true)` so foreground alerts display natively.
  - `subscribeToTopic` / `unsubscribeFromTopic` use a 20-second timeout so the Settings toggle cannot hang indefinitely.
  - `detectAvailability()` on Android calls the native `isGooglePlayServicesAvailable` channel; if the check fails or the channel is missing, push is treated as unavailable and the UI hides push controls.
- `registerFirebaseMessagingBackgroundHandler()` / `firebaseMessagingBackgroundHandler` — registered from `lib/main.dart` before `runApp`; initializes Firebase in the background isolate.

### `lib/state/studio_controller.dart`

- Injects `PushNotificationService` (`StudioController(pushNotificationService: fake)` in tests) and optional `pushSubscriptionRetryDelay` (default 10s, used by tests with a short delay).
- `pushNotificationsAvailable` comes from the platform/GMS availability check performed during `init()`.
- `setPushNotificationsEnabled(bool)`:
  1. Checks availability, initializes, requests OS permission.
  2. Persists `pushNotificationsEnabled = true` before subscribing.
  3. Calls `_syncPushTopicsOnce()` to reconcile all desired topics.
  4. On success: toast `"Push notifications enabled"`.
  5. On retryable failure (`TimeoutException`, `SERVICE_NOT_AVAILABLE`, network/unavailable/offline): stays enabled, shows `"Notifications enabled - finishing Google Play services setup in the background..."`, schedules background retries at `pushSubscriptionRetryDelay × attempt` (10s, 20s, 30s, 40s, 50s, 60s; max 6 attempts) and shows `"Push notifications enabled"` on eventual success.
  6. On non-retryable failure: reverts the setting to off and shows `_pushEnableErrorMessage`.
- `_desiredPushTopics()` = `{arsiran_updates}` + `arsiran_pro` when `isProUnlocked` + `arsiran_pack_collectors` when `_packs.owns(pack)` is true for at least 3 catalog packs.
- `_syncPushTopics()` compares desired topics with `_pushSubscribedTopics`: unsubscribes stale topics, subscribes missing ones. `_syncPushTopicsOnce()` deduplicates concurrent syncs.
- Topic sync runs on: enable, startup restore, background retry, Pro entitlement/billing changes (`_handleBillingChanged`), pack catalog/ownership changes via `_handlePacksChanged` (listens to `PackManager`), and access-code unlock (`redeemAccessCode`).
- `_restorePushNotifications()` runs during `init()` when the saved setting is enabled. A revoked OS permission turns the setting back off.
- Disable / `resetAllSettings()` cancels retries and unsubscribes every topic in `_pushSubscribedTopics`.

### UI integration

- **Settings page** (`lib/ui/settings_page.dart`) shows the section only when `pushNotificationsAvailable`; keys:
  - `settings-push-notifications-tile`
  - `settings-push-notifications` (Switch)
  - `settings-push-notifications-status`
- **Onboarding** (`lib/ui/onboarding_screen.dart`) final Pro slide shows `_OnboardingPushSuggestion` only when available; keys:
  - `onboarding-push-suggestion`, `onboarding-push-title`, `onboarding-push-status`, `onboarding-push-enable`
  - Copy: "Stay in the loop" / "Optional updates about new brushes, templates, and features. No ads and no artwork data." / **Enable notifications**
  - Uses `ListenableBuilder(controller)` so busy/enabled state updates immediately.

## 5. How to send announcements (Firebase Console)

These topics are **group broadcasts**, not single-device sends.

1. Open Firebase Console → project **arsiran-studio** → **Messaging**.
2. **New campaign → Notifications** (or **Firebase Notifications** composer).
3. Enter title/body.
4. Target **Topic** and use one of:

| Audience | Topic |
|---|---|
| Everyone with push enabled | `arsiran_updates` |
| Arsiran Draw Pro customers only | `arsiran_pro` |
| Customers owning 3+ add-on packs | `arsiran_pack_collectors` |

5. Select the Android app (and iOS app later) and send or schedule the campaign.
6. If the device is subscribed to multiple matching topics, sending to only the desired segment topic avoids duplicate notifications; if you send to multiple topics, the same device may receive more than one copy.

A topic message's `notification` payload displays automatically in background/terminated state. In foreground, the app's local-notification listener shows the notification on Android; iOS displays it natively. Data-only messages with `data.title`/`data.body` are also displayed on Android foreground through the same channel.

### Quick manual test with one device

- Firebase Console → Messaging → **New campaign** → Send test message can target a single FCM registration token/FID if you have it. This app currently registers by topic only and does not expose its token/FID in the UI; use the topic campaign flow for normal testing.

## 6. Behavior on devices without Google Play services

FCM on Android requires the real **Google Play services** package (`com.google.android.gms`). **Google Play Services for AR** (`com.google.ar.core`) is separate and does **not** provide FCM.

- On devices without working GMS, or emulators without a Google Play image, `detectAvailability()` returns false, and the app:
  - Hides **Settings → Push Notifications**.
  - Hides the onboarding **Enable notifications** suggestion.
  - Does not show a toggle that would time out.
- A device with GMS installed but unable to complete FCM registration can still time out; the UI shows the retry/background setup message instead of leaving the toggle stuck. Check Play Store sign-in/connectivity and MIUI/HyperOS background restrictions for Google Play services if this persists.
- On GMS-less Chinese tablets there is no FCM push. Alternatives are an in-app announcements feed over HTTPS (recommended for this app's announcement-only use case), or OEM/aggregator push SDKs (Huawei Push Kit, Honor Push, Mi Push, JPush/GeTui, etc.) if targeting Chinese app stores. Those require vendor accounts, backend sends, and privacy disclosures.

## 7. Future: targeting a specific device or highest spender

Topics cannot identify a single user or rank spenders. For 1:1 targeting you need a backend (Firebase Cloud Functions or your own API):

1. Give each installation a stable ID or use a RevenueCat App User ID via `Purchases.logIn(...)`; for cross-device identity, add an Arsiran account ID and reuse the same RevenueCat ID.
2. Register the FCM token/FID when push is enabled (store in Firestore `push_devices/{installationId}` with `token`, `revenueCatUserId`, `platform`, `locale`, `pushEnabled`, `updatedAt`), and remove/mark disabled when push is turned off or settings reset.
3. Track purchases server-side from RevenueCat webhooks/API (`purchaseCount`, `totalSpent`, `proActive`, `packsOwned`); never trust client-reported totals.
4. Join `push_devices` with customer purchase stats to select the target; send with Firebase Admin SDK (`admin.messaging().send({ token, notification, data, android: { notification: { channelId: 'arsiran_updates', icon: 'ic_stat_notify' } } })` or `sendEachForMulticast`).
5. Keep the Firebase service-account JSON only on the server and remove invalid tokens reported as unregistered.

The existing `PushNotificationService` abstraction is intended to allow a backend/FID registration layer without changing the Settings/onboarding UI. Update `PRIVACY.md`, `privacy_dialog.dart`, and Play Data Safety before adding device-token storage or purchase-history tracking.

## 8. Verification checklist

Run builds/tests from the repo root:

```powershell
flutter analyze
flutter test
flutter build apk --debug
```

Manual device checks:

- [ ] Settings → Push Notifications → **Announcements**; grant permission; toggle shows On.
- [ ] Enable on a slow first Play services registration: toast says finishing setup, toggle stays On, and background retry completes without another tap (final toast `"Push notifications enabled"`).
- [ ] Send a Firebase Console campaign to `arsiran_updates`; verify foreground, background, and terminated delivery.
- [ ] Activate/unlock/restore Arsiran Draw Pro → verify `arsiran_pro` subscription is added; lose Pro/disable → verify `arsiran_pro` unsubscribes while `arsiran_updates` stays.
- [ ] Own at least 3 catalog packs → verify `arsiran_pack_collectors` is added; below 3 → removed.
- [ ] Disable the toggle or Reset All Settings → verify all topics unsubscribe and setting is off.
- [ ] On a device/emulator without Google Play services → Settings push section and onboarding suggestion are hidden.
- [ ] Notification icon is readable in status bar and notification shade (not tiny); channel is `arsiran_updates`.
- [ ] iOS (Mac + physical device): `GoogleService-Info.plist` added, Push Notifications capability enabled, APNs key uploaded, foreground/background delivery verified.

Useful Windows commands when `adb` is not on PATH (path from `android/local.properties` `sdk.dir`):

```powershell
$adb = "C:\Users\<you>\SDKs\android\platform-tools\adb.exe"
& $adb devices
& $adb logcat -c
# ...toggle push in the app...
& $adb logcat -d -v time | findstr /I "Push notifications availability FirebaseMessaging Firebase-Installations SERVICE_NOT_AVAILABLE flutter"
```

## 9. Privacy and store declarations

Optional push is disclosed in `PRIVACY.md`, `lib/ui/privacy_dialog.dart`, the Play listing Data Safety draft, and `RELEASE_CHECKLIST.md`:

- Push is off by default and only subscribed when the user enables it in Settings or onboarding.
- Firebase Cloud Messaging receives a device messaging token/identifier, app/device/platform details, and connection data such as IP address to deliver announcements.
- Topic membership reflects Pro/pack ownership (`arsiran_pro`, `arsiran_pack_collectors`).
- No ads, analytics, crash-report uploads, artwork, or project data are sent.
- Disabling push or Reset All Settings unsubscribes all topics.
- Keep `PRIVACY.md` / `privacy_dialog.dart` and Play Data Safety in sync if topic names, segment rules, or backend token storage change.
