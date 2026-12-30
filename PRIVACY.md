# Arsiran Draw Privacy & Network Policy

## Local-first storage

Arsiran Draw stores projects, palettes, and settings only on your device in the app documents folder (`arsiran_projects.json`), with downloaded and custom fonts cached under `arsiran_fonts/`.

> **Current release note - Google Drive disabled:** Google Drive integration is not enabled in this release while Google OAuth restricted-scope verification is pending. This build makes no Google Sign-In or Google Drive requests and exposes no Drive actions. The Drive disclosure is kept below under **Future optional feature** and applies only if/when Google Drive is enabled in a future update.

- There are no Arsiran Draw accounts and no Arsiran-controlled cloud sync.
- There is no third-party advertising, analytics, or crash-reporting upload. Arsiran Draw Pro and optional add-on packs are own in-app purchases, not third-party ads.
- Optional push notifications are off unless you enable **Push Notifications** in Settings.
- Your artwork and projects are never sent to Arsiran Draw servers; there is no Arsiran Draw server.
- Files leave your device only when you choose **Export** or **Share**, when you choose **Print** (handed to your device print service/printer), or when you explicitly use another network feature below.

## Network features (used only on demand)

The editor itself works offline. Network requests happen only for the following features:

- **Free Assets** - Searches and downloads use Iconify (icons), Openverse and source hosts such as Wikimedia (vector designs and Creative Commons photos), and Picsum/Unsplash (photos). Search terms and standard connection data such as your IP address are sent to those providers to return results.
- **Font Library** - Google Fonts is contacted for catalog metadata, previews, and font downloads. Downloaded fonts are cached locally in `arsiran_fonts/`.
- **Print** - Choosing Print prepares a PDF locally on your device and hands it to the device's system print service and the printer you select (Android Print Services / iOS AirPrint). Arsiran Draw does not send print jobs to its own servers.
- **Access codes (optional):** If you enter an access code in About, Firebase Cloud Firestore (Google Firebase) receives the code and standard connection data such as your IP address to verify whether the code is active. No artwork or project data is sent. Access codes are optional and used only to unlock features locally on the device.
- **Push notifications (optional, off by default):** When you enable **Push Notifications** in Settings, the app requests notification permission and subscribes to Arsiran Draw announcement topics through Firebase Cloud Messaging (Google Firebase): `arsiran_updates` for general announcements, plus `arsiran_draw_pro` when Arsiran Draw Pro is active and `arsiran_pack_collectors` when you own at least three add-on packs. Firebase receives a device messaging token/identifier, app/device/platform details, and standard connection data such as your IP address so announcements can be delivered. No third-party ads, no analytics, and no artwork or project data are sent. Disabling Push Notifications unsubscribes all topics; Reset All Settings also disables it.
- **Arsiran Draw Pro in-app purchase** - Payments are processed by Google Play on Android or the App Store on iOS. RevenueCat (RevenueCat, Inc.) validates purchases, restores entitlements, and reports entitlement status using an anonymous app user ID, purchase and entitlement information, app/device/platform details, and standard connection data such as your IP address. Purchase status is cached locally on your device. Your artwork, projects, and payment card details are not sent to RevenueCat. **Restore Purchases** and **Purchase Support** (RevenueCat Customer Center) use the same service.

Third-party providers process requests under their own privacy policies and terms. Downloads and purchase checks may be unavailable offline or when a provider rate-limits requests.

Third-party services referenced by optional features: Iconify (`iconify.design`), Openverse (`openverse.org`), Wikimedia Commons, Picsum (`picsum.photos`), Unsplash (`unsplash.com`), Google Fonts (`fonts.google.com`), Firebase Cloud Firestore and Firebase Cloud Messaging (`firebase.google.com`), RevenueCat (`revenuecat.com`), Google Play, and the Apple App Store.

### Future optional feature - Google Drive (not enabled in this release)

- **Google Drive (free Open, Insert, and single export; Pro batch export):** When this optional feature is enabled in a future update, Google Sign-In authenticates your Google account and the Google Drive API lists, downloads, and uploads files only when you choose **Open from Google Drive**, **Insert Image → Google Drive**, or **Action → Save to Drive**. Google receives your Google account identity, the file names, metadata and contents you select or upload, and standard connection data such as your IP address. Files are read from or uploaded directly to your Google Drive; there is no Arsiran Draw server. The app requests `drive.readonly` (browse/open selected files) and `drive.file` (save into an app-created "Arsiran Draw" folder). Google Sign-In may cache authorization tokens on your device; **Settings → Google Drive** shows the linked account and provides **Unlink Google Drive Account** (also available as **Unlink account** in the Drive picker) to sign out and revoke the app's Drive access, or you can revoke it in your Google Account permissions at any time. Arsiran Draw's use and transfer to any other app of information received from Google APIs adheres to the [Google API Services User Data Policy](https://developers.google.com/terms/api-services-user-data-policy), including the Limited Use requirements. The future Drive feature would also reference Google Drive API and Google Sign-In (`google.com`), `drive.readonly`, and `drive.file`; neither is used by this release.

## Asset attribution

Free images and vectors whose licenses require credit (for example CC BY) automatically receive a framed credit caption inserted below the component. You can move, edit, or remove that caption like any other text.

Title, creator, license, license URL, and source URL are saved in the project file under `attributions`, including for assets where credit is optional (such as CC0 or Unsplash). Full source and license metadata is included in JSON export; framed credit captions remain visible in exported artwork. Check each asset license before publishing your artwork.

## Terms, Pro terms and asset license

Use of the App is governed by the [Terms of Service](TERMS_OF_SERVICE.md). Arsiran Draw Pro purchases are governed by the [Pro Terms of Service](PRO_TERMS_OF_SERVICE.md), and Pro-only templates, vector packs, pattern fills, and color palettes by the [Pro Asset License](PRO_ASSET_LICENSE.md). All are available in the public repository and linked in the [README](README.md#legal).

## In-app policy

The same policy is available in the app under **Privacy & Network** on the welcome and studio screens, the Free Assets dialog, and the Font Library dialog.
