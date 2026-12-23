# Google Play Billing: One-Time Purchase + Subscription in One App

**Scope:** Arsiran Draw / Kromia Android app (`com.kodebineri.arsiran.draw`)  
**Products covered:**
- **Arsiran Pro** — one-time, non-consumable purchase (`INAPP`)
- **Cloud Sync** — optional auto-renewing subscription (`SUBS`)

---

## 1. Can one Google Play app sell both?

**Yes.** One Google Play app can sell both one-time products and subscriptions at the same time. You do **not** need:

- two Google Play developer accounts,
- two separate apps, or
- two different payment integrations/schemas.

You need **two product types** inside the same Play Console app and the same RevenueCat project.

In the Google Play Billing Library, these are separate product types:

| Product | Google Play type | Purchase behavior |
|---|---|---|
| Arsiran Pro lifetime | One-time product (`ProductType.INAPP`) | Charged once; owned permanently unless refunded/revoked |
| Cloud Sync monthly/annual | Subscription (`ProductType.SUBS`) | Auto-renews or expires/cancels based on subscription state |

A one-time unlock and a subscription **cannot** be bundled into a single combined SKU. They must be separate products, which is the intended model here.

---

## 2. Google Play Console setup

In the same Play Console app, open **Monetize with Play → Products**.

### 2.1 One-time product: Arsiran Pro

Create a **One-time product** (non-consumable):

- **Product ID:** `pro_lifetime` (or keep the existing `lifetime` if it is not live yet)
- **Type:** Non-consumable
- **Entitlement:** Arsiran Pro lifetime access
- Attach it in RevenueCat to entitlement `arsiran-draw-pro`.

### 2.2 Subscription product: Cloud Sync

Create a **Subscription**:

- **Product ID:** `cloud_sync`
- Add base plans, for example:
  - `cloud_sync_monthly`
  - `cloud_sync_annual`
- Set the desired free trial / introductory offer in the base plan or offer configuration.
- Attach the subscription products in RevenueCat to entitlement `cloud_sync`.

You may also create separate subscription products instead of base plans if that is easier for your catalog. Google Play supports multiple subscriptions in one app.

### 2.3 Upload requirement

Google Play requires an APK/AAB to be uploaded to an internal/closed testing track before you can create and activate products. You will also need a properly release-signed build for testing real Play purchases; debug-signed builds and RevenueCat Test Store builds do not complete real Google Play purchases.

---

## 3. RevenueCat setup

Use **one RevenueCat project** and **one Android app** for the package `com.kodebineri.arsiran.draw`.

Create two separate entitlements because Pro and Cloud Sync are independent products:

| RevenueCat entitlement | Attached products | Unlocks |
|---|---|---|
| `arsiran-draw-pro` | `pro_lifetime` (or `lifetime`) | Pro brushes, patterns, templates, packs, palettes, Pro export, canvas presets |
| `cloud_sync` | `cloud_sync_monthly`, `cloud_sync_annual` | Optional Cloud Sync subscription only |

Do **not** attach the Cloud Sync subscription to `arsiran-draw-pro` and do **not** attach the Pro lifetime product to `cloud_sync`.

### Offerings / packages

Keep the purchase flows separate:

- **Pro offering** — e.g. `pro`
  - Lifetime package → `pro_lifetime` / `lifetime`
- **Cloud Sync offering** — e.g. `cloud_sync`
  - Monthly package → `cloud_sync_monthly`
  - Annual package → `cloud_sync_annual`

A user can buy Pro, Cloud Sync, both, or neither. Cloud Sync must also be available to Free users if that is the desired product plan; Pro content still requires the Pro entitlement.

### App-side entitlement checks

The app should check entitlements independently:

- Pro gates use `arsiran-draw-pro`.
- Cloud Sync features use `cloud_sync`.
- Offline Pro access remains local and permanent after purchase; Cloud Sync is an optional network/account feature.

---

## 4. Testing

### RevenueCat Test Store (debug)

- Debug builds use the RevenueCat Test Store key.
- Test Store purchases are simulated and involve **no real charge**.
- Use debug builds for testing the branded Pro sheet, purchase, restore, cancel, pending, and Customer Center flows.
- Debug builds are expected to be slower than release builds; switch back to a release build for performance testing.

### Google Play internal testing (real purchases)

1. Activate the one-time product and subscription base plans in Play Console.
2. Upload a release-signed build to an internal testing track.
3. Add license testers / test accounts in Play Console.
4. Install the build from the Play testing link using a tester account.
5. Verify:
   - Pro one-time purchase and restore.
   - Cloud Sync subscription monthly/annual, trial, renewal, cancel, and restore.
   - Pending payment and offline behavior.
6. Build release with the production RevenueCat SDK key:

```bash
flutter build appbundle --release \
  --dart-define=REVENUECAT_ANDROID_API_KEY=goog_your_production_key
```

or for an APK:

```bash
flutter build apk --release \
  --dart-define=REVENUECAT_ANDROID_API_KEY=goog_your_production_key
```

> RevenueCat Test Store keys must never be compiled into release builds.

### iOS equivalent

Use the same model on iOS:

- App Store Connect **Non-Consumable IAP** for Pro lifetime.
- App Store Connect **Auto-Renewable Subscription** group for Cloud Sync monthly/annual.
- Same RevenueCat project with separate `arsiran-draw-pro` and `cloud_sync` entitlements.
- Build with `REVENUECAT_IOS_API_KEY=appl_...` on a Mac with the In-App Purchase capability enabled.

---

## 5. Policy and launch cautions

- Do not launch the Cloud Sync subscription until backup/sync, account linking, conflict handling, cancellation/restore behavior, privacy policy, and terms are actually implemented and tested.
- Every advertised subscription benefit must be delivered in the app to pass store review.
- Keep copy clear: Pro is a one-time purchase; Cloud Sync is a separate optional subscription.
- Google Play handles billing, renewals, cancellations, and refunds; RevenueCat validates purchases and entitlement state.
- The current app code only implements the single Pro lifetime entitlement (`arsiran-draw-pro`); adding Cloud Sync requires a second entitlement in `lib/core/revenuecat_config.dart` / `lib/core/billing_service.dart`, separate offerings/packages, and separate UI and gating.
- The current Android release build config (`android/app/build.gradle.kts`) still uses debug signing, and a production RevenueCat key must be supplied for release builds. Both are required before real Play purchases work.

---

## 6. Recommended product catalog

| Product | Store product ID(s) | Entitlement/package |
|---|---|---|
| Arsiran Pro — lifetime | `pro_lifetime` (or existing `lifetime`) | `arsiran-draw-pro` / lifetime |
| Cloud Sync — monthly | `cloud_sync_monthly` | `cloud_sync` / monthly |
| Cloud Sync — annual | `cloud_sync_annual` | `cloud_sync` / annual |

Keep product IDs unchanged once a product goes live; renaming is not the same as migrating existing purchasers.
