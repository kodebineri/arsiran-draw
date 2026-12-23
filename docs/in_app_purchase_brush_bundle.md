# RevenueCat In-App Purchase - Brush Bundle

> One-time Pro purchase + optional Cloud Sync subscription in the same Google Play app: see [billing_one_time_and_subscription_google_play.md](billing_one_time_and_subscription_google_play.md).
>
> Pro purchase terms: see [PRO_TERMS_OF_SERVICE.md](../PRO_TERMS_OF_SERVICE.md).

Status: **RevenueCat integration implemented in the Flutter app; store products, Paywall, and Customer Center still need dashboard/store configuration.**
App: **Arsiran Draw**  
Package ID: `com.kodebineri.arsiran.draw`  
Entitlement: `arsiran-draw-pro`  
Lifetime package/product ID: `lifetime` (one-time purchase)

---

## 1. What is already implemented

### Dependencies (`pubspec.yaml`)

```yaml
dependencies:
  purchases_flutter: ^12.5.0
  purchases_ui_flutter: ^12.5.0
```

### Flutter code

- `lib/core/revenuecat_config.dart`
  - Entitlement ID: `arsiran-draw-pro`
  - Lifetime package/product ID: `lifetime`
  - Debug builds use the Test Store key `test_TvIlTNwdUCFOQCrVxsOyFblGVIV`
  - Release builds read platform keys from `--dart-define`:
    - `REVENUECAT_ANDROID_API_KEY` (`goog_...`)
    - `REVENUECAT_IOS_API_KEY` (`appl_...`)
- `lib/core/billing_service.dart`
  - `RevenueCatBillingService` configures the SDK once at app startup.
  - Listens to `Purchases.addCustomerInfoUpdateListener` and checks `CustomerInfo.entitlements` for `arsiran-draw-pro`.
  - Loads the lifetime offering/package (`offering.lifetime` or `PackageType.lifetime` / package/product ID `lifetime`), falling back to `Purchases.getProducts(['lifetime'], productCategory: ProductCategory.nonSubscription)` for price display.
  - `Purchases.purchase(PurchaseParams.package(...))` / `PurchaseParams.storeProduct(...)` for direct one-time purchase.
  - `Purchases.restorePurchases()` for restore.
  - `RevenueCatUI.presentPaywallIfNeeded('arsiran-draw-pro')` for the Paywall.
  - `RevenueCatUI.presentCustomerCenter()` for Purchase Support / Customer Center.
  - Maps `PlatformException` / RevenueCat error codes to friendly `BillingActionResult` states (`success`, `cancelled`, `pending`, `noPurchaseFound`, `unavailable`, `error`).
  - Keeps the last known entitlement if a network refresh fails.
  - Disabled safely on desktop and in `flutter test`.
- `lib/state/studio_controller.dart`
  - Injectable `BillingService` (fake it in tests).
  - Exposes `billingAvailable`, `billingBusy`, `brushBundleUnlocked`, `brushBundleOffer`.
  - Actions: `purchaseBrushBundle()`, `presentBrushBundlePaywall()`, `restoreBrushBundlePurchases()`, `openBrushBundleCustomerCenter()`, `ensureBrushBundleUnlocked()`.
- `lib/ui/settings_page.dart`
  - **Brush Bundle** section: owned/locked status, localized price, **Unlock Brush Bundle** (opens Paywall), **Restore Purchases**, and **Purchase Support** (Customer Center when owned).
- `lib/ui/inspector_panel.dart`
  - Compact **Brush Bundle** banner in the Brush Library with lock/owned state and **Unlock** button that opens the Paywall.
- `test/widget_test.dart`
  - Tests for debug/release key selection, entitlement state updates, paywall/purchase/restore/Customer Center flows, error handling, Settings UI, and brush banner UI.
- `PRIVACY.md` and `lib/ui/privacy_dialog.dart`
  - Disclose RevenueCat, Google Play/App Store purchase processing, anonymous app user ID, entitlement/purchase data, and local entitlement cache.

### Native project changes for RevenueCat

- Android:
  - `MainActivity` extends `FlutterFragmentActivity` (required by RevenueCat Paywalls/Customer Center).
  - `launchMode` remains `singleTop`.
  - `minSdk = 24` (RevenueCat UI requires Android 7.0+).
  - `compileSdk` from Flutter is 36 and Kotlin is 2.4.20, both above RevenueCat minimums.
- iOS:
  - Deployment target is already 15.0 (RevenueCat UI requires iOS 15+).
  - Requires Swift Package Manager (enabled by default in current Flutter) and the **In-App Purchase** capability in Xcode. iOS builds cannot be verified on Windows.

---

## 2. RevenueCat dashboard setup (do this before testing purchases)

1. Open the RevenueCat project that owns the Test Store key `test_TvIlTNwdUCFOQCrVxsOyFblGVIV`.
2. Go to **Product catalog → Products**.
3. Create a product for the Test Store (and later the real stores):
   - Identifier: `lifetime`
   - Type: **One-time / Non-consumable**
   - Display name: `Lifetime`
   - Set the price you want to charge.
4. Create or open the entitlement:
   - Identifier: `arsiran-draw-pro`
   - Attach the `lifetime` product to this entitlement.
5. Go to **Product catalog → Offerings**:
   - Use the **Current** offering (or mark the offering with the Brush Bundle as current).
   - Add a package with identifier `lifetime` (or configure it as the **Lifetime** package) and attach the `lifetime` product.
6. Go to **Tools → Paywalls**:
   - Create a Paywall for the offering, or leave it unconfigured to use RevenueCat's default Paywall showing the offering's packages.
   - Include a package/purchase button so the lifetime product can be bought.
7. Customer Center:
   - Customer Center requires a RevenueCat **Pro or Enterprise** plan.
   - For a lifetime one-time purchase it is optional; it is most useful for restore, purchase history, and refund/support requests. If you do not enable it, the **Purchase Support** button will show a friendly error toast.

> Note: The app calls `presentPaywallIfNeeded('arsiran-draw-pro')`, so customers who already own the entitlement will not see the Paywall again.

---

## 3. Real store configuration

### Google Play Console

1. Create/register the app under `com.kodebineri.arsiran.draw` and complete payments profile.
2. Create a **One-time product** with product ID `lifetime`.
3. Set price, tax category, localization, and activate it.
4. Connect Google Play to RevenueCat under RevenueCat **Project Settings → Integrations → Google Play** (service account credentials).
5. Add license testers under **Testing → License testing**.
6. Upload a release AAB (with production RevenueCat key) to **Internal testing**; sideloaded debug APKs cannot exercise Play Billing/Test Store keys in release builds.
7. Enable **Sandbox Testing Access** in RevenueCat if you want only selected test users to receive sandbox entitlements.

### App Store Connect

1. Accept the **Paid Apps Agreement** and finish banking/tax.
2. Create the app record and a **Non-Consumable In-App Purchase** with product identifier `lifetime`.
3. Upload localized display name, description, price, and review screenshot; submit it with a build.
4. Connect App Store Connect to RevenueCat (**Project Settings → Integrations → Apple App Store**) with the App Store Connect API key/in-app purchase key.
5. Create a **Sandbox tester** account.
6. In Xcode, open `ios/Runner.xcworkspace` (or the Swift package project), add the **In-App Purchase** capability to the Runner target, and verify SPM has resolved `purchases_flutter` / `purchases_ui_flutter`.

### API keys for release builds

Debug builds automatically use the Test Store key. **Never ship a release build with a Test Store key** — RevenueCat intentionally crashes in release builds that contain one.

Pass production keys at build time:

```bash
flutter build apk --release \
  --dart-define=REVENUECAT_ANDROID_API_KEY=goog_xxxxxxxxxxxxxxxx

flutter build ipa --release \
  --dart-define=REVENUECAT_IOS_API_KEY=appl_xxxxxxxxxxxxxxxx
```

If a release build has no platform key, the billing UI stays hidden and the editor remains fully usable.

---

## 4. Run and test locally

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

On a connected Android device/emulator:

```bash
flutter run --debug
```

Then in **Settings → Brush Bundle**:
1. Confirm the status shows **Brush Bundle Locked** and the localized price from RevenueCat.
2. Tap **Unlock Brush Bundle** → RevenueCat Paywall opens.
3. Purchase in the Test Store sheet → Paywall dismisses, status becomes **Brush Bundle Owned**, brushes banner updates, success toast appears.
4. Relaunch the app → entitlement should remain active (local RevenueCat cache).
5. Tap **Restore Purchases** → restores/checks entitlement.
6. Tap **Purchase Support** (after owned) → Customer Center opens if configured on your RevenueCat plan.

Testing checklist:

- [ ] Price loads from RevenueCat offering in local currency
- [ ] Paywall opens from Settings and Brush Library
- [ ] Cancel keeps Brush Bundle locked and shows a cancelled toast
- [ ] Pending purchase shows a waiting message and unlocks later via customer info listener
- [ ] Offline/error shows a friendly message and keeps entitlements cached
- [ ] Purchase unlocks immediately and updates Settings + Brush Library
- [ ] Restore unlocks on reinstall/new device with same store account
- [ ] No previous purchase restore shows `noPurchaseFound` message
- [ ] Owned customer opens Paywall -> `notPresented` / already unlocked
- [ ] Customer Center opens and restores refunds/entitlements (if enabled)
- [ ] Real Google Play license tester purchase works from an internal testing AAB
- [ ] Real iOS Sandbox purchase works with a Sandbox Apple ID

---

## 5. Gating future brush bundle presets

When you add the actual premium brush preset catalog/assets, gate them with:

```dart
if (!controller.brushBundleUnlocked) {
  final unlocked = await controller.ensureBrushBundleUnlocked();
  if (!unlocked) return; // user cancelled or error
}
```

And listen for ownership changes via the existing `StudioController` listener (it forwards `BillingService` notifications). Keep free brushes free; only premium bundle presets should call `ensureBrushBundleUnlocked()`.

Recommended `BrushPreset` model for future work:

```dart
class BrushPreset {
  final String id;
  final String name;
  final String assetPath;
  final double naturalWidth;
  final double naturalHeight;
  final double spacing;
  final bool followStroke;
  final bool requiresBrushBundle;
}
```

Locked tiles should show a lock overlay and open `controller.presentBrushBundlePaywall()` rather than activating the brush.

---

## 6. Privacy and compliance

Already updated in this repo:

- `PRIVACY.md`
- `lib/ui/privacy_dialog.dart`

Before shipping to stores also update:

- Play Store Data Safety form (purchases, device/app info, RevenueCat as service provider)
- App Store privacy details (purchases, identifiers, diagnostics if RevenueCat diagnostics enabled)
- Store listing screenshots/description for the Brush Bundle
- RevenueCat **Project Settings → General** legal/privacy links if desired

RevenueCat's SDK sends an anonymous app user ID, purchase/entitlement info, app/device/platform details, and standard connection data. It does not receive the user's artwork, projects, or payment card details.
