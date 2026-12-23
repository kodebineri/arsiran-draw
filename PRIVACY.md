# Arsiran Draw Privacy & Network Policy

## Local-first storage

Arsiran Draw stores projects, palettes, and settings only on your device in the app documents folder (`arsiran_projects.json`), with downloaded and custom fonts cached under `arsiran_fonts/`.

- There are no accounts and no cloud sync.
- There is no advertising, analytics, or crash-reporting upload.
- Your artwork and projects are never sent to Arsiran Draw servers; there is no Arsiran Draw server.
- Files leave your device only when you choose **Export** or **Share**, or when you explicitly use a network feature below.

## Network features (used only on demand)

The editor itself works offline. Network requests happen only for the following features:

- **Free Assets** - Searches and downloads use Iconify (icons), Openverse and source hosts such as Wikimedia (vector designs and Creative Commons photos), and Picsum/Unsplash (photos). Search terms and standard connection data such as your IP address are sent to those providers to return results.
- **Font Library** - Google Fonts is contacted for catalog metadata, previews, and font downloads. Downloaded fonts are cached locally in `arsiran_fonts/`.
- **Arsiran Pro in-app purchase** - Payments are processed by Google Play on Android or the App Store on iOS. RevenueCat (RevenueCat, Inc.) validates purchases, restores entitlements, and reports entitlement status using an anonymous app user ID, purchase and entitlement information, app/device/platform details, and standard connection data such as your IP address. Purchase status is cached locally on your device. Your artwork, projects, and payment card details are not sent to RevenueCat. **Restore Purchases** and **Purchase Support** (RevenueCat Customer Center) use the same service.

Third-party providers process requests under their own privacy policies and terms. Downloads and purchase checks may be unavailable offline or when a provider rate-limits requests.

Third-party services referenced by optional features: Iconify (`iconify.design`), Openverse (`openverse.org`), Wikimedia Commons, Picsum (`picsum.photos`), Unsplash (`unsplash.com`), Google Fonts (`fonts.google.com`), RevenueCat (`revenuecat.com`), Google Play, and the Apple App Store.

## Asset attribution

Free images and vectors whose licenses require credit (for example CC BY) automatically receive a framed credit caption inserted below the component. You can move, edit, or remove that caption like any other text.

Title, creator, license, license URL, and source URL are saved in the project file under `attributions`, including for assets where credit is optional (such as CC0 or Unsplash). Full source and license metadata is included in JSON export; framed credit captions remain visible in exported artwork. Check each asset license before publishing your artwork.

## Pro terms and asset license

Arsiran Pro purchases are governed by the [Pro Terms of Service](PRO_TERMS_OF_SERVICE.md), and Pro-only templates, vector packs, pattern fills, and color palettes by the [Pro Asset License](PRO_ASSET_LICENSE.md). Both are available in the public repository and linked in the [README](README.md#legal).

## In-app policy

The same policy is available in the app under **Privacy & Network** on the welcome and studio screens, the Free Assets dialog, and the Font Library dialog.
