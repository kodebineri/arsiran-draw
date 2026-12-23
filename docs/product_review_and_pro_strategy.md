# Arsiran Draw — Product, Design & Pro Strategy Review

**Date:** 22 December 2026  
**Perspective:** Senior marketing manager + senior product designer  
**Subject:** Arsiran Draw tablet vector studio (`com.kodebineri.arsiran.draw`)  
**Status:** Review and recommendations — no app code changed as part of this analysis

> **Implementation update - 23 December 2026:** The Pro feature set is now implemented: **30 artist-grade Pro brush presets** with real stroke previews, stylus pressure/speed response, vector-width ribbons and grain/texture passes; **16 vector pattern fills** across Halftone, Hatching, Geometric, and Botanical families; **30 job-specific Pro templates** across Sticker Sheets, Art Prints (with bleed guides), Social, Logo & Brand, Labels & Packaging, Presentation, and UI Kits; **8 curated vector packs and 8 palettes**; an in-app + repo **Pro Asset License** (commercial use, no attribution required); and **Pro Export & Production** — batch export of all pages (one multi-page PDF for PDF; ZIP archives for SVG/PNG/JPG/HTML), print-ready PDF with bleed and crop marks (respecting Pro art-print trim guides and embedding TrimBox/BleedBox/CropBox), SVG clean/minify options, custom output width/height dimensions with DPI preset cards, saved export presets, and saved custom canvas size presets. Canvas, SVG, HTML, JSON round-trip, Pro gating, presets persistence, and the Android Test Store unlock path are verified (`flutter analyze` clean; **161 tests passing**). The RevenueCat entitlement was corrected to `arsiran-draw-pro`. Findings below describe the baseline at review time - statements that Pro "unlocks nothing yet" are resolved. The supplied custom app icon is applied across Android (legacy, round, adaptive, and monochrome layers, including `.monochrome` runtime theming), iOS AppIcon, Windows ICO, Android 12+ and legacy splash screens, and iOS launch screens, with a dedicated transparent ribbon-and-pen-nib header logo in dark mode (and a colorful light-mode logo variant), the web-style animated in-app splash (blurred banner backdrop, popping colorful logo, gradient Arsiran Draw wordmark, progress bar, floating fox mascot bottom-right) backed by matching native Android/iOS launch screens, and a branded banner in the About dialog. The welcome screen now leads with **Start New / Continue** and uses a two-column layout on wide screens with Saved Projects on the right (stacked on narrow screens), and the generic hosted paywall has been replaced with a **branded in-app Arsiran Pro sheet** (native IAP, real brush previews, value blocks, license entry, Restore Purchases, Purchase Support) while the always-on Brush Bundle banner was removed and remaining user-facing "Brush Bundle" labels were renamed to Arsiran Pro. Real store configuration, release signing, and iOS device verification remain pending.

---

## Contents

1. [Executive verdict](#1-executive-verdict)
2. [Review basis](#2-review-basis)
3. [What is already strong](#3-what-is-already-strong)
4. [Senior designer review](#4-senior-designer-review)
5. [Senior marketing manager review](#5-senior-marketing-manager-review)
6. [SWOT analysis](#6-swot-analysis)
7. [Pro strategy: what to offer](#7-pro-strategy-what-to-offer)
8. [Google Drive recommendation](#8-google-drive-recommendation)
9. [Roadmap, metrics and launch checklist](#9-roadmap-metrics-and-launch-checklist)
10. [The three decisions that matter most](#10-the-three-decisions-that-matter-most)
11. [Appendix: Ready-to-use copy and messaging](#11-appendix-ready-to-use-copy-and-messaging)

---

## 1. Executive verdict

**You do not have an app-quality problem. You have a packaging and go-to-market problem.**

The engine is unusually deep for a tablet app: real vector editing, tracing, broad import/export, built-in fonts and assets, offline-first storage, and clean engineering. But the market-facing layer is not ready to charge money yet.

**Do not launch the current “Brush Bundle.”** In the working tree reviewed for this report, it creates an unlock state, a banner, and a RevenueCat paywall, but it does **not actually lock or add any brushes yet**. A user could pay and receive nothing new — the worst possible first purchase experience.

### Scorecard

| Area | Score | Why |
|---|---:|---|
| Product depth & reliability | 8.5/10 | Genuinely broad feature set; `flutter analyze` is clean and all 126 tests pass |
| Visual craft | 7/10 | Cohesive dark/glass theme, strong templates, but dense and tiny in places |
| UX clarity & activation | 5/10 | Primary “new project” action is hidden; tool overload; no onboarding |
| Brand & launch readiness | 3/10 | Stock Flutter app icon and splash, no store assets, unresolved name |
| Monetization readiness | 3/10 | RevenueCat plumbing exists, but Pro unlocks nothing and has no real offer |
| Positioning & marketing | 4/10 | Broad “vector studio” description; no sharp target customer, hook, or proof |

The low scores are not about capability. They are about market-facing assets that simply have not been built yet.

### Recommended direction in one paragraph

Repackage the offer as **Arsiran Pro** (or **Kromia Pro**, once the name is settled), launch it as a simple one-time purchase with three clear pillars — **Pro Brushes & Patterns, Pro Templates & Asset Packs, and Pro Export & Production** — and keep today's editor genuinely free. Treat **Cloud Sync** as a separate, optional subscription alongside Pro: backup, version history, and multi-device sync, sold only to users who want it. Fix the brand identity, icon, splash, and welcome-screen hierarchy before charging anyone.

---

## 2. Review basis

This review covers the repository and current working tree as of 22 December 2026, including the in-progress RevenueCat / Brush Bundle work.

What was inspected or verified:

- **Codebase:** `lib/`, `docs/`, `pubspec.yaml`, Android/iOS resources, tests, privacy copy, and billing integration.
- **Static checks:** `flutter analyze` completed with **no issues found**.
- **Tests:** `flutter test` completed with **126 tests passing**.
- **Visual pass:** the desktop build was launched at 1280×720 to inspect layout proportions and the welcome screen through the same Flutter UI used on tablets.
- **Not verified:** real Google Play / App Store sandbox purchases, iOS device builds, or physical Android tablet performance. Those remain launch checklist items.

**Snapshot caveat:** the in-progress billing work was being edited during the review window. The strategic conclusions are independent of that churn; if a real brush catalog has since been added, only the “unlocks nothing yet” finding needs rechecking.

---

## 3. What is already strong

- **Real vector core:** pen tool, node editing, boolean operations, perspective distortion, groups, clipping, gradients, blend modes, effects, multi-page documents, snapping and guides, text-on-path, buttons, connectors, image tracing, text/stroke-to-curve, and break-apart.
- **Unusual input breadth:** SVG, EPS, AI, PDF, PSD, and images can be imported; drag-and-drop and Android “Open with” are wired up.
- **Strong output breadth:** SVG, PDF, PNG, JPG, HTML, and JSON export, with DPI controls and sharing.
- **Built-in content:** 15 bundled fonts, downloadable Google Fonts, custom font import, plus icons, vectors, and photos through the built-in asset finder with attribution metadata and credit captions.
- **A real privacy position:** local-first, works offline, no app sign-up, no ads, no analytics. That is a marketing asset, not just a technical detail.
- **Good visual foundation:** coherent theme, five appearance modes, custom accent color, visual-effects toggle, customizable toolbar, and attractive template previews.
- **Healthy test base:** billing is injectable and testable, so the commercial layer can be built safely.

---

## 4. Senior designer review

### What works

The dark navy/glass look is cohesive and more considered than most independent Flutter apps. The template previews are a real strength: they show what the app can produce immediately. JetBrains Mono for metadata and Plus Jakarta Sans for UI is a good pairing. The free-asset previews and color/theme customization also feel like a designed product, not a developer demo.

### What to fix, in order of impact

#### 4.1 The app icon and splash screen are still stock Flutter

Both Android and iOS still use the default Flutter logo, and the launch screens are the default platform ones with no brand mark. In a store, the icon is the first conversion asset; on a tablet, it is the brand. This is P0 launch work, not polish.

**Fix:**

- Create a distinctive icon that hints at vector drawing — a curve + node, or a pen nib forming the “A”/“K”.
- Test it at 48px.
- Add Android adaptive and monochrome icons.
- Add a branded dark/light splash.
- Build the store feature graphic around actual artwork, not UI screenshots.

#### 4.2 The welcome screen hides the most important action

In the 1280×720 build inspected, **Saved Projects and one project card fill the first screen while the right two-thirds sit empty — and “Create New Project” is below the fold**. For a new user with zero projects, it is worse.

**Fix:**

- First: **Start new project** and **Continue latest project**.
- Then: saved projects, either below or in a right-hand column.
- At ≥900px, use a two-column layout: creation on the left, recent work on the right.
- Empty state: “Create your first project” with 2–3 template cards, not a large empty panel pushing the CTA down.

#### 4.3 The brush library sells with icons instead of brush strokes

The current 4-column grid uses generic icons (pen, droplet, highlighter) and 9.5px labels. Artists judge brushes with their eyes.

**Fix:**

- Replace the grid with **stroke preview cards** showing the actual mark each brush makes.
- Locked Pro brushes should show a premium preview and a small lock/Pro badge — not a permanent “Locked · one-time purchase” banner sitting above free tools.
- Remove that banner until there is real locked content.
- Tapping a locked brush should open a short, branded Pro sheet with sample strokes, included packs, price, and one-tap purchase.

#### 4.4 The editor is running at laptop density on a tablet

There are 159 `fontSize` declarations at 11px or smaller across `lib/ui`; many are 9.5–10.5px labels. That is too small for comfortable tablet use.

**Fix:**

- Establish a type scale with control labels at 12–14px and metadata no lower than 11px.
- Audit touch targets to 44–48dp.
- Reduce inspector overload: primary controls first, advanced sections collapsed.
- Reserve frosted/liquid effects mostly for the header, floating bars, and dialogs so the artwork stays the hero.

#### 4.5 The tool rail needs grouping and flyouts

The default rail is effectively 16 tools + 4 insert actions + modifier controls in one scrolling, icon-only column. New users cannot form a mental model of “Pen vs Pencil vs Brush vs Edit Curve vs Perspective.”

**Fix:**

- Group the rail into Draw, Shape, Edit, Insert, and View.
- Put shapes behind a flyout.
- Move Insert actions behind a “+” button.
- Keep the default set short.
- The existing toolbar customization is good — it should not be necessary just to make the first screen usable.

#### 4.6 The context bar should control, not instruct

For the brush tool, the floating bar says “Choose brush presets, color, size & smoothing in Style.” That sends the user’s eyes away from the canvas.

**Fix:** put quick size, opacity, and color controls in the brush context bar, and open the Style tab automatically when Brush is selected. Replace instructional text with controls wherever possible.

#### 4.7 There is no first-run win

No onboarding, interactive tutorial, or coach-mark flow was found.

**Fix:** add a 60-second first-run path: choose a template → draw one stroke → export it. Show one contextual tip the first time each major tool is opened. Ask for a store rating after a successful export, not at launch.

---

## 5. Senior marketing manager review

### 5.1 The positioning is too broad

“Tablet-first vector illustration studio” describes the category, not why someone should choose the app. The feature list tries to serve illustrators, social designers, UI designers, print designers, and icon makers at once. That makes the app look like a smaller Illustrator rather than a must-have.

**Positioning to test first:**

> For artists and indie designers on Android tablets who want the feel of a drawing app but need real vector files: Arsiran Draw lets you draw, trace, and edit with a stylus, then export clean SVG, PDF, and PNG — offline, private, with no sign-up required.

**Sharper version:**

> Draw with a stylus. Export real vectors. On your tablet.

On Android tablets — Samsung, Lenovo, Xiaomi, and similar stylus devices — Procreate is not available. That is a real wedge. Be careful, though: if the marketing claims “Procreate-like feel,” the brush engine must actually respond to stylus pressure and speed. Today it does not.

### 5.2 Resolve the name before selling Pro

The workspace is named **Kromia Vector Studio**, while the app, package, and `.arsiran.json` format are **Arsiran Draw**.

- **Arsiran** is evocative and locally meaningful if Indonesia/SEA is the beachhead.
- **Kromia** is shorter, more global, and more brandable for an international audience.

Pick one before store assets, the Pro brand, the website, and the domain exist. Aligning all of that later is expensive. Do not rebrand after launch.

### 5.3 Sell outcomes, not feature inventory

Store listing and website should lead with proof, not counts:

- **Draw with a stylus. Export real vectors.**
- **Every curve stays editable.** Show a traced logo or sketch becoming clean Bezier nodes.
- **From tablet to print or feed.** Show SVG/PDF/PNG export at the user’s DPI.
- **Fonts, icons, vectors, and photos built in.**
- **Private by design. No sign-up required.**

**Wording note — “no account” vs “no sign-up”:** Buying Pro still uses the user’s Google Play or App Store account, because the store processes the payment. That is not an Arsiran account, and users never create a login inside the app. Use **“No sign-up”** or **“No Arsiran account”** in marketing so the claim is unambiguous. See section 7.7.

**Suggested store title/subtitle direction:**

- Arsiran Draw: Vector Studio
- Draw, trace & export vectors

The best marketing asset is a 30-second video: draw on tablet → edit nodes → export SVG → open the file in Figma/Illustrator/Inkscape. Show real exported files, not just UI.

### 5.4 Missing go-to-market assets

Nothing in the repository covers the launch layer: store screenshots, feature graphic, promotional video, landing page, email capture, tutorials, changelog, or review-request flow. Build these before spending on ads:

- 20–30 beta artists with stylus tablets, ideally Android-first.
- 3–5 short-form videos: trace a logo, draw a sticker, warp artwork onto a product mockup, export a print-ready poster.
- Indonesian/SEA illustration and design communities, tablet-focused creators, Product Hunt, and relevant Reddit communities.
- A simple landing page with waitlist and a free “starter pack” lead magnet.
- Reviews prompt after the first successful export, plus a “Made with Arsiran Draw” gallery with artist permission.

### 5.5 Pricing psychology

One-time pricing is a strategic asset. Competitors are moving toward subscriptions and free tiers — Procreate is roughly a $13 one-time purchase, Concepts is around $30/year, and Affinity is now free for individuals on iPad in late 2026 (approximate store positioning; verify current prices before using them in ads). The counter-positioning is:

> No subscription. No sign-up. Your files. One payment for Pro.

That is much stronger than “Brush Bundle.”

---

## 6. SWOT analysis

### Strengths

- Rare breadth in one tablet app: vector editing + tracing + raster/vector import + fonts + asset finder + six export formats.
- Offline, local-first, no sign-up, no ads, no analytics — a credible privacy differentiator.
- Clean engineering base (`flutter analyze` clean, 126 tests passing).
- Polished visual system with templates and free built-in content that reduces time-to-value.
- Android “Open with” support for SVG, PDF, AI, EPS, PSD, and images creates a natural distribution loop.

### Weaknesses

- Stock Flutter icon and splash, no store assets, unresolved Arsiran/Kromia naming.
- Feature breadth has outrun UX: dense inspector, overloaded tool rail, tiny type, no onboarding.
- Weak activation path: “Create New Project” below the fold; empty state does not invite creation.
- Pro is only a shell today: no locked catalog, no real premium content, “Brush Bundle” name too narrow, generic paywall.
- Brush engine has no pressure/tilt/velocity handling; custom brushes repeat raster image stamps, which can bloat files. “Premium brushes” needs engine work first.
- Local-only storage means device loss destroys projects; there is no backup or version history.
- No analytics or feedback loop, so activation, conversion, export completion, and retention are invisible.
- Release operations incomplete: Android release is still debug-signed, iOS cannot be verified on Windows, production RevenueCat keys/products/paywall are not configured.

### Opportunities

- **Android tablet creators who want real vectors:** a strong niche with no dominant premium option.
- **Subscription fatigue:** one-time, offline, no-sign-up Pro stands out against cloud-locked subscription tools.
- **Creator economy:** sticker makers, print-on-demand sellers, social designers, and freelancers need easy vector output and commercial-ready assets.
- **Google Drive backup as a privacy-friendly cloud story:** “Backed up to your Drive, not ours” is a trust advantage and avoids server storage costs.
- **Content and education:** template/tutorial/brush packs as a repeatable release cadence; schools and workshops as later volume customers.
- **File-handler and share loops:** being the app that opens SVG/PDF/PSD/AI on a tablet brings organic installs.

### Threats

- **Strong substitutes:** Procreate’s polish, Infinite Painter, Concepts, Sketchbook, ibisPaint, Inkscape, and Affinity’s expanded free tier. Buyers compare experience to Procreate, not checklists.
- **Free alternatives include brushes, fonts, and templates.** A small standalone brush pack is easy to copy and may not justify payment.
- **Platform economics:** 15–30% store fees, store review/testing requirements, lower Android willingness to pay, and iOS development needing Apple hardware.
- **Cloud/OAuth risk:** Google Drive verification, privacy policy changes, token/revocation bugs, sync conflicts, and potential backlash against the “no accounts / no cloud sync” promise.
- **AI features and feature races:** competing with Adobe or Canva on feature count is not winnable; brand and workflow focus matter more.
- **Piracy and refunds:** bundled paid assets can be extracted from an APK; assets alone are a weak moat.

### Strategic implications

1. Win with a focused **“stylus drawing + real vector output + private/offline”** wedge.
2. Fix the brand, home screen, and real Pro offer **before charging**.
3. Use Drive as a trust and retention feature, **not the launch hero**.
4. Avoid monetizing pure asset bundles as the entire business; pair them with workflow and production value.

---

## 7. Pro strategy: what to offer

### 7.1 Recommendation: launch Pro, not a Brush Bundle

Market it as **Arsiran Pro** or **Kromia Pro** from day one. Rename the RevenueCat entitlement now, while it is still pre-launch. If any “Brush Bundle” purchase has already gone live, treat those owners as Pro owners — never make them pay again.

“Brush Bundle” boxes the product into one content type and invites a trust problem when templates, export features, or sync are sold later. “Pro” gives room to grow.

### 7.2 Free tier: keep everything that is free today

The full editor, existing tools, 15 bundled fonts, Google Fonts/custom font import, all eight built-in brush styles plus custom image brush, existing templates, free asset finder, and all current export formats should stay free. No watermark, no time limit, no export hostage-taking.

**Rule: Pro is additive, not subtractive.** Taking away existing features to create Pro destroys reviews, word of mouth, and the creator-friendly positioning.

### 7.3 Pro offer menu

| Pillar | What ships | Why it sells | Priority |
|---|---|---|---|
| **Pro Brushes & Patterns** | 24–36 artist-grade presets with actual stroke previews, stylus pressure/speed response, vector-width ribbons, grain/texture presets, plus 12–20 vector pattern fills (halftone, hatching, geometric, botanical) | Delivers a look and speed free brushes do not; highly visual and easy to market | Launch hero — but build the brush engine first |
| **Pro Templates & Packs** | 25–40 job-specific templates: sticker sheets, art prints with bleed, social stories/carousels, logo grids, labels/packaging, presentation layouts, UI kits, plus curated vector packs and palettes. Include a clear commercial-use license with no attribution required | Saves hours and gives users a reason to buy before they are experts. Easy to show in store screenshots | Launch |
| **Pro Export & Production** | Batch export all pages, print-ready PDF with bleed and crop marks, SVG clean/minify options, saved export presets and custom size presets | Freelancers and sellers can deliver client/print work directly. Does not require producing new art assets | Launch / first update |
| **Cloud Sync** — separate optional subscription, **not included in Pro** | Account-based Google Drive backup and two-way sync across signed-in devices, version history, restore on a new tablet, saved preferences, device list; works with Free projects and with Pro projects | Solves device-loss fear and multi-device continuity; sold only to users who value it; creates a clean recurring product without a lifetime-cloud liability | After Pro launch |

**Packaging rule:** **Pro** and **Cloud Sync** are two independent products, not levels of one plan. A user can buy either, both, or neither. Pro unlocks local creative/production features and never expires. Cloud Sync protects and moves project files and history. Cloud Sync does **not** unlock Pro brushes, templates, or exports — and Pro does **not** include sync.

**Do not gate:** basic brushes, export formats, font access, layers, pages, local saving, or “bug-free” quality. Premium brushes must produce a different creative result — not just recolors or a few extra icons.

### 7.4 Important warning about premium brushes

Do not build the Pro Brush Pack as heavier raster image stamps on top of the current custom brush system without fixing the engine first. Today:

- Brush strokes do not respond to pressure, tilt, or velocity.
- Custom brushes place repeated `ImageObject` stamps along a stroke, with image data carried per object. Long strokes can become heavy documents.

A paid brush pack that produces slow files and feels less responsive than free drawing apps will generate refunds and bad reviews. At minimum:

- Add pressure → width/opacity.
- Use velocity-based smoothing.
- Make premium brushes true vector ribbons, pattern strokes, or lightweight deduplicated stamps.
- Profile document size and rendering performance on a real tablet.
- Show actual sample strokes in the brush picker and paywall.

### 7.5 Suggested pricing

Use store-localized price tiers; treat these as starting hypotheses, not fixed numbers.

| Product | Launch | Standard |
|---|---|---|
| **Pro** — one-time purchase | **$14.99 / around Rp 149k–179k** as a founder/launch price | **$24.99 / around Rp 249k–299k** |
| **Cloud Sync** — optional subscription, not part of Pro | **$2.99/month or $19.99/year**, 7-day trial | Same; no lifetime cloud |

Guidance:

- **Cloud Sync is optional and independent.** Users can buy Pro, Cloud Sync, both, or neither. Pro does not include Cloud Sync or Drive backup.
- **Do not sell “lifetime cloud.”** Cloud costs, sync maintenance, conflict handling, and support never end.
- **Do not bundle Cloud Sync into a Pro one-time purchase.** The stores do not let you sell a non-consumable and a subscription as one SKU. If you later want to promote Cloud Sync to Pro owners, use a clearly separate trial or limited promo, not a vague “free forever” promise.
- **Cloud Sync is available to Free users too.** A free user can subscribe just for backup and multi-device sync; Pro content still requires Pro. This gives you a low-friction subscription entry point without forcing anyone to buy Pro.
- **If you later add a genuine higher tier** with shared libraries, team seats, priority support, and recurring drops, call it **Studio** or **Teams** — not Cloud Sync. Keep it separate from Cloud Sync and Pro.
- Avoid “all future features forever” copy. Define scope clearly: “Pro is a one-time purchase for the listed Pro features and packs in the 1.x line. Cloud Sync is an optional subscription for backup, sync, and version history, billed separately.”
- If selling only a standalone Brush Bundle: **$7.99–$9.99 one-time**, with at least 20–30 genuinely premium presets/patterns. That is a smaller, weaker business than Pro.
- These prices need testing. A higher price is easier to justify once the Pro library and brand are proven.

### 7.6 Paywall and purchase UX

- Trigger the paywall contextually: tapping a locked brush/template, plus a quiet “Pro” entry in Settings.
- Remove the always-visible “Brush Bundle” banner above the free brush library.
- Build a branded paywall instead of relying on the default hosted one: title, three value blocks with real previews, included packs, localized one-time price, **“Get Pro — $X”**, **Restore Purchases**, and a clear “One-time purchase. No subscription.” line.
- After purchase: close the sheet, unlock immediately, select the brush or template the user wanted, show a short success confirmation.
- **Keep the two products separate in the UI.** Pro is triggered by locked brushes/templates/exports. Cloud Sync is triggered by “Back up,” multiple devices, version history, or Settings. Do not show a Cloud Sync subscription pitch inside the Pro paywall flow; after a Pro purchase, at most show a dismissible “Optional: set up Cloud Sync” card.
- Model them as **two entitlements** in RevenueCat (for example `pro` and `cloud_sync`), not one shared unlocked flag. Settings should show them independently: “Arsiran Pro — Owned” and “Cloud Sync — Not active / Active.”
- Before launch, configure the Pro product, offering, Paywall, and production API keys; test pending, cancel, offline, restore, and reinstall flows.
- If Customer Center is unavailable on the RevenueCat plan, do not show a “Purchase Support” button that only produces an error.

### 7.7 Accounts, purchases and restore — how it actually works

**Users do not need an Arsiran account to buy or keep Pro.** Pro purchases are tied to the Google Play account or Apple ID that bought them, and RevenueCat manages the entitlement under an anonymous app user ID. No login, email capture, or backend is required for the free editor or Pro. An **optional Arsiran ID sign-in** is needed only for Cloud Sync and for carrying a Pro license across platforms/devices.

| Situation | What happens |
|---|---|
| User buys Pro | Google Play or the App Store charges the signed-in store account and records the purchase |
| User closes and reopens the app | The app refreshes entitlement from RevenueCat and keeps a cached state for offline use |
| User reinstalls or moves to a new device | They tap **Restore Purchases** while signed in to the **same** Google Play or App Store account used to buy |
| User switches Google Play account or Apple ID | Restore may not find the purchase; they must use the purchasing store account |
| User moves from Android to iOS (or back) | Raw store purchases do not transfer automatically. If the user signed in with the same Arsiran ID on both devices, RevenueCat can resolve the linked Pro entitlement; otherwise they need optional account linking |
| User signs in on a second device to use Pro | Optional Arsiran ID link carries Pro; no Cloud Sync subscription is required for this |
| User subscribes to Cloud Sync | Requires signing in with Arsiran ID and granting Google Drive access; billed as a separate auto-renewing subscription through the original store |
| User cancels Cloud Sync | Local projects remain usable, and Pro stays owned. Backup/sync stops renewing; existing Drive files remain in the user’s Drive unless they delete them |

**What to avoid in copy:** “No account required” is technically about an Arsiran account, but buyers may read it literally and wonder about Google Play or Apple. Prefer **“No sign-up required”** or **“No Arsiran account needed.”** In the paywall and store copy, pair it with **“Purchases are handled by Google Play or the App Store”** so the ownership model is obvious.

**If you later want cross-platform Pro ownership** — for example, buy on Android and unlock on iPad — you will need an optional identity layer: sign in with Google/Apple, an email magic link, or a restore code, linked through RevenueCat. This account link is **free for Pro owners** and separate from Cloud Sync; do not require a Cloud Sync subscription just to carry the Pro license. Cloud Sync adds project files, backup and history on top of that identity.

### 7.8 If you decide to use Google Sign-In — or require it

Google Sign-In is not “bad.” It is a trade: you gain a stable identity for cross-device ownership and future cloud features, and you pay for it in conversion, privacy positioning, compliance and support. The severity depends entirely on **when** you require it.

#### What Google Sign-In gives you

- A durable user identity that can follow the buyer across Android and, later, iOS — something raw Google Play / App Store receipts cannot do by themselves.
- A cleaner foundation for Google Drive backup, multi-device sync, team libraries, customer support, and optional product emails.
- Less dependence on “which store account did I use?” support cases, provided users sign in with the same Google account each time.

#### What gets worse — and why

**1. Conversion and activation drop.**
Every extra gate before the first successful drawing or export loses some users. A Google consent screen adds taps, an account chooser, a network request and failure states. On tablets without Google Play services, or with restricted school/work accounts, mandatory sign-in blocks the app entirely. If sign-in is required before the free editor, it also breaks the offline-first promise.

**2. Your privacy positioning changes.**
Today you can credibly say “no account, no ads, no analytics, projects stay on your device.” Once you collect a Google identity, you hold personal data: email address, name, Google account ID, and likely an internal user ID linked to purchase history. That means:

- Rewrite `PRIVACY.md` and the in-app policy: what you collect, why, where it is stored, how long, who processes it.
- Add terms of service, data-retention rules, and a process for access/deletion requests.
- Treat the account backend or identity provider (for example Firebase Auth, Supabase, or your own server) as production infrastructure — it can go down and it must be secured.
- Drop “no account” from all marketing. You can still say “your artwork stays on your device; an account is only used for Pro and optional backup,” but only if that is actually true.

**3. App Store / Play Store compliance work.**
- **iOS login parity:** Apple’s App Review Guidelines generally require an equivalent privacy-focused login option such as Sign in with Apple when an app offers a third-party login service like Google. A Google-only sign-in requirement on iOS is a real review risk; check the current guideline text before building.
- **Account deletion:** Google Play and the App Store require apps that support account creation to let users delete their account in-app (Play also expects a web deletion route). You need a deletion flow that handles identity, PII and purchase records correctly.
- **Privacy disclosures:** Google Play Data Safety and App Privacy details must declare account identifiers and email, in addition to RevenueCat purchase data.
- **Sign in with Google branding/consent-screen requirements** apply even before you request any Drive scope.

**4. Engineering and purchase-link complexity.**
- Configure OAuth clients for Android (signing fingerprint) and iOS, consent screen, backend token verification, nonce checks and token revocation.
- Map Google identity to a stable internal ID and call RevenueCat’s login/identify flow; consider privacy — do not expose email as the public app user ID.
- Handle **anonymous purchase → sign-in merge**: someone buys Pro as a guest, then signs in later. RevenueCat supports merging/aliasing, but you must design and test it so Pro does not disappear or get “already attached to another account” errors.
- Handle account switching, sign-out, expired sessions, offline launches and revoked access. Cache entitlement locally so Pro still works offline; never make network identity validation a requirement to draw.
- Continue supporting **Restore Purchases** for store-level recovery, since identity and store receipts can disagree.

**5. Support burden increases.**
“I bought Pro on my other Google account.” “I reinstalled and signed in with a different email.” “My school account is blocked.” “Delete my account, but I want to keep Pro.” Each of these becomes a support case. Mandatory accounts create a permanent operational queue; optional accounts keep those cases rare.

**6. Google Sign-In is not Drive access.**
Authenticating with Google does not grant Drive file access. Drive backup still needs a separate, explicit OAuth consent for a narrow Drive scope such as `drive.file`. Do not promise both in one vague “sign in with Google” action.

#### Three ways to do it

| Approach | User experience | Verdict |
|---|---|---|
| **Mandatory Google sign-in at first launch** | Users must authenticate before drawing or exporting; offline/local use is blocked | **Not recommended** for this product. Highest conversion loss, biggest privacy and compliance burden, contradicts your tablet-first/offline advantage |
| **Optional Google sign-in at first launch, guest mode prominent** | “Continue without account” is a real, first-class option; signed-in users get Pro tied to their identity and future backup | **Acceptable** if you need cross-device identity and want to start collecting account relationships early |
| **Guest-first; offer optional Google linking at purchase or after purchase** | Users draw free with no gate; buy Pro through the store; afterward see “Keep Pro on all your devices — link Google account” | **Recommended** if you want both low friction and a path to cross-platform Pro and Cloud Sync |

If the real requirement is **cross-platform ownership** (Android ↔ iOS) or a standalone **Cloud Sync** subscription, the clean model is: free local editor → store purchase → optional account linking with Google on Android and **Sign in with Apple on iOS** (or equivalent) → linked entitlement through RevenueCat. Pro license linking is separate from a Cloud Sync subscription.

#### If you require Google sign-in anyway

Make these changes first:

- Remove every “no account” / “no sign-up” claim. Replace with an honest value statement: “Your artwork stays on your device. Sign in only to keep Pro and backups with you.”
- Keep the free editor usable offline if at all possible. Gate only the account-dependent benefits (cross-device Pro, sync, support lookup) — not drawing, saving locally, or exporting.
- Offer Sign in with Apple on iOS if Google sign-in is offered there; budget for account deletion and privacy disclosure work.
- Add “Continue without account” unless you accept the conversion cost; test how many users drop at that screen before deciding to enforce it.
- Instrument sign-in start, success, failure, skip and purchase-after-sign-in so the decision is based on data, not intuition.

**Bottom line:** for “keeping track of the purchase,” Google sign-in solves a problem you do not have — the store account plus RevenueCat already handles it. For **cross-platform ownership, cloud sync and team features**, it solves a real problem, so make it optional and additive rather than a gate before value.

### 7.9 If Google sign-in is optional: what signing up should unlock

The account should be an **upgrade to continuity**, not a gate. Guests keep the full editor and any Pro they buy on that device. Signing in adds benefits that only an identity can provide.

#### What the optional account is called

Do not market it as “Sign up with Google” if the account is really an Arsiran account that can use different sign-in providers. Use a neutral name such as **Arsiran ID** or **Kromia ID**, with buttons:

- Continue with Google
- Continue with Apple (required-equivalent option on iOS when third-party sign-in is offered)

The account owns portability, backup, sync and Pro linkage. The sign-in provider is just the key.

#### Recommended offer ladder

| User state | What they already get | What signing in or subscribing adds |
|---|---|---|
| **Guest — free** | Full editor, offline projects, existing free exports, templates, free asset finder and fonts | Nothing required; can keep using the app forever without an account |
| **Free account — Arsiran ID** | Everything in Guest, plus an identity that follows the user | **Sign-in Starter Pack** sampler (for example 3 Pro templates + 3 sampler brush/pattern presets) permanently claimed; **7-day free trial of Cloud Sync**; optional early-access/beta invites. No permanent free Drive backup |
| **Pro owner** | Local Pro brushes, templates, patterns and export features work offline on the purchase device without signing in | Optional account link makes **Pro go with you** across signed-in devices (Android and later iPad); linked Pro entitlement, Pro packs and favorites. **Cloud Sync is not included**; a Pro owner can subscribe to Cloud Sync separately if they want project backup/sync |
| **Cloud Sync subscriber — with or without Pro** | Works on Free projects too. Requires an Arsiran ID sign-in and explicit Google Drive permission | Unlimited Google Drive backup, automatic Wi-Fi backup, two-way project sync across signed-in devices, version history (for example last 30 versions for 90 days), restore on a new tablet, device list, synced preferences/favorites. **Does not unlock Pro tools** |

The shape: **account sign-in makes Pro licensing portable** (free with Pro); **Cloud Sync is the paid recurring service for protection, history, and multi-device continuity** (works with Free projects or Pro projects). Do not mix them into one entitlement.

#### The functional offer — the real reason to sign in

**1. “Your Pro follows you.”**  
After a Pro purchase, invite the user to link the purchase to their Arsiran ID — no Cloud Sync subscription needed:

> Keep Pro on all your devices. Link this purchase to your account so your brushes, templates and Pro exports are ready when you sign in on another tablet.

Link the entitlement through RevenueCat so Android and, later, iOS share the same ownership. Store receipts remain the fallback; sign-in is the convenience layer. This is a free Pro benefit, not part of Cloud Sync.

**2. “Keep your work if the tablet breaks.”**  
This is the strongest emotional reason for Cloud Sync. Prompt after the first export or when someone creates a second project:

> Your projects are only on this tablet. Start a 7-day Cloud Sync trial to back them up to your own Google Drive and keep them in sync across devices.

This is concrete, permission-based and consistent with the privacy story: files go to the user’s Drive, not an Arsiran server. After the trial, Cloud Sync is a separate subscription; the user keeps local projects either way.

**3. “Nothing gets lost while you experiment.”**  
Version history is a Cloud Sync benefit: restore an earlier version after a bad edit, or when a project file is damaged. Frame it as a safety net, not storage. Do not advertise version history as part of Pro.

**4. “Your studio, set up the same way.”**  
Cloud Sync can sync preferences, favorite brushes/templates and palettes across signed-in devices; Pro content still requires Pro on that account. Users who buy a second tablet feel the value immediately.

**5. “A reason to try before paying.”**  
A small **Sign-in Starter Pack** sampler gives free users a taste of Pro quality without giving away the entire Pro library: for example, 3 production templates and 3 brush/pattern presets, permanently unlocked once claimed. Pair it with the **7-day Cloud Sync trial**, clearly labeled with what happens after the trial and how to cancel. A separate, unchecked opt-in can offer product updates and early-access invitations.

#### What not to offer

- **Do not lock already-paid local Pro behind sign-in.** A buyer who never signs in must keep everything they paid for on that device.
- **Do not make Cloud Sync a requirement for Pro or for carrying Pro to another device.** License portability comes from the optional account link; Cloud Sync is only for project files, backup and history.
- **Do not require sign-in to export, save locally, or use the free editor.** That is the opposite of optional.
- **Do not give away the full Pro brush pack for sign-up.** You will train users to wait for freebies and destroy the upsell. Give a sampler; reserve the full library for Pro.
- **Do not give permanent multi-project cloud backup away as a sign-up reward.** Use a 7-day Cloud Sync trial or a clearly limited lead magnet; the subscription is what pays for ongoing sync support.
- **Do not offer a cash discount as the main sign-up reward.** It trains discount-seeking behavior and attracts low-intent accounts. Functional value and a small sampler are better.
- **Do not pre-check marketing email consent or treat account creation as newsletter opt-in.** Keep transactional account mail separate from promotional consent.
- **Do not claim cross-device sync until it really syncs both ways.** “Backup and restore” is honest for the first version; “sync” comes when conflict handling works.

#### When to ask — optional does not mean random

Best moments to show the optional prompts:

1. **After the first export or second project** — “Back up your work? Start a 7-day Cloud Sync trial.”
2. **After a Pro purchase** — “Keep Pro on your other devices. Link it to your account.” No Cloud Sync pitch required at this moment.
3. **In Settings / Saved Projects** — two separate rows: “Arsiran Pro — Owned / Get Pro” and “Cloud Sync — Active / Start trial / Not active,” with “Not backed up yet” when relevant.
4. **On a second device** — “Already own Pro? Sign in to link it.” Separately: “Want your projects too? Start Cloud Sync.”

Avoid an account wall at launch. If the user taps “Not now,” remember that choice and do not show the same prompt again until a meaningful new trigger, such as completing an export or buying Pro.

#### What signing in unlocks for you as a business

- A durable identity to link Pro entitlements across Android and iOS without charging for the link.
- A clean foundation for Cloud Sync subscriptions, Google Drive backup, version history, future team libraries, and customer support.
- Permission-based email for product updates and early-access programs, if separately opted in.
- The ability to measure account conversion, Cloud trial starts and paid conversion without blocking guests.

**Bottom line:** offer optional sign-in as **“Keep Pro with you and protect your work.”** Signing in links Pro across devices for free and unlocks a Sign-in Starter Pack plus a Cloud Sync trial for free users. Cloud Sync is the separate optional subscription that owns backup, two-way sync, version history and device continuity. Guests still get the full editor and any Pro they paid for locally. No account wall, no hidden subscription inside Pro, and a much simpler story to sell.

### 7.10 Naming the plans

**Recommendation:** rename the one-time tier to **Pro** in the UI, but do **not** rename the sync tier to **Ultra** while it is only a cloud/sync add-on.

| Use this name | Instead of | Why |
|---|---|---|
| **Pro** (with “one-time purchase” always nearby) | “Pro Lifetime” | Shorter, confident, and avoids promising “lifetime of everything forever.” “Pro Lifetime” is fine as internal shorthand, not paywall copy |
| **Cloud Sync** or **Arsiran Cloud** | “Pro Cloud” or “Ultra” | It is a standalone product alongside Pro, not a higher Pro tier. Names the ongoing value and why it recurs; “Pro Cloud” repeats “Pro” and makes two different billing models sound like one tier |
| **Studio** or **Teams** (later, only if true) | “Ultra” | A creative tool’s higher tier reads better as a workspace/team offer. “Ultra” implies a major premium upgrade, which sets expectations higher than sync + version history |

**Why not Pro + Ultra now:**

- **“Ultra” sounds like a superset.** Buyers will expect Ultra to include everything in Pro plus significantly more. If it mainly adds sync and version history, the name over-promises and makes Pro feel incomplete.
- **It creates a tier ladder before you need one.** Free / Pro / Ultra invites comparison shopping. Free / Pro / Cloud Sync is simpler: own the studio, optionally keep it synced.

**Independent-product positioning:** Pro is the one-time creative upgrade. Cloud Sync is the optional subscription for project backup, version history and multi-device continuity. Cloud Sync works alongside Free as well as Pro; it is not a higher tier that includes Pro.
- **“Pro” one-time and “Ultra” subscription are different purchase types.** That can work later, but it demands extra explanation on the paywall and in store listings.

**If you still want Pro and Ultra:** make Ultra an explicit bundle — everything in Pro, plus Cloud Sync, extended version history, priority support and recurring drops — and price it as a real higher tier. Existing Pro owners must never feel demoted. For launch, one-time **Pro** plus a separate optional **Cloud Sync** subscription is cleaner and more flexible.

**Copy patterns:**

- Pro paywall: **Unlock Arsiran Pro** · **Get Pro — $X one-time** · “No subscription. Yours to keep on this device.”
- Settings status: **Arsiran Pro — Owned** and **Cloud Sync — Not active / Active** as two separate rows.
- Cloud Sync upsell: **Cloud Sync** · “Back up your projects, restore on a new tablet, and keep them in sync across devices. $X/year. Cancel anytime.” Cloud Sync does not need to mention unlocking Pro.

If product IDs are already live in the stores, keep the technical IDs and change only the display names. If still pre-launch, rename the entitlement to Pro now.

### 7.11 Cloud Sync as an independent optional product alongside Pro

**Recommendation:** yes — make **Cloud Sync** its own optional subscription sold alongside Pro, not a tier above Pro and not bundled into the Pro purchase. This is cleaner than either “Pro includes cloud” or “Pro Cloud as an Ultra tier.”

| | **Pro** | **Cloud Sync** |
|---|---|---|
| Billing | One-time, non-consumable | Auto-renewing subscription (monthly or annual) |
| Promise | “Own the Pro tools on this device, yours to keep” | “Keep projects backed up, in sync, and recoverable across your devices” |
| What it unlocks | Brushes, patterns, templates/packs, Pro export/production features | Google Drive backup, automatic Wi-Fi backup, two-way sync, version history, restore on a new device, device list, synced preferences/favorites |
| What it never unlocks | Cloud storage, sync, version history | Pro brushes, templates, or exports |
| Account needed | No. Optional Arsiran ID link only if carrying Pro to another device | Yes — Arsiran ID plus explicit Google Drive permission |
| Works offline | Yes, fully, after purchase | Local work continues offline; sync resumes when online |
| Can be bought alone | Yes | Yes, even on the Free editor |
| Store rule | Non-consumable product | Auto-renewable subscription; must remain a separate purchase |

**Five user journeys to support:**

1. **Free guest:** draws and exports locally, never signs in. The app works fully.
2. **Free + Cloud Sync:** signs in, starts the 7-day Cloud Sync trial, backs up and syncs free-tier projects; Pro brushes/templates remain locked.
3. **Pro guest:** buys Pro once, never signs in; all local Pro features work on that device and `Restore Purchases` recovers via the store.
4. **Pro + linked account, no Cloud Sync:** signs in to carry Pro across Android/iPad and keep Pro packs/favorites coming; project files still stay local until they subscribe to Cloud Sync.
5. **Pro + Cloud Sync:** everything unlocked, projects backed up and synced, version history available, entitlements independent. Cancelling Cloud Sync leaves Pro owned and local projects intact.

**Why this model is stronger:**

- **Pro stays a clean promise.** “One payment, yours to keep” is simple to market and has no lifetime-cloud liability.
- **Cloud Sync is honest recurring value.** Users pay monthly/yearly only for an ongoing service, and the same subscription can be sold to free users who want backup without paying for Pro tools.
- **No tier ladder confusion.** Users choose a one-time tool upgrade and/or a cloud service; they do not compare “Pro vs Ultra.”
- **Separate triggers, separate paywalls.** Locked brush/template → Pro paywall. “Back up / switch device / restore” → Cloud Sync trial/paywall. Do not stack two paywalls back-to-back.
- **Failure isolation.** If Google Drive integration or OAuth breaks, Pro still works. If a user never wants cloud, Pro is complete without it.

**Costs and risks to manage:**

- **Two purchase decisions, not one.** Some Pro buyers will not subscribe; attach rate may be lower than a bundled cloud tier. Cloud Sync must stand on its own value: safety, restore, multi-device continuity, history.
- **Double-paywall feeling.** After someone buys Pro, do not immediately push a subscription pop-up. At most show a quiet, dismissible card in Settings or on a new device.
- **Cloud Sync checkout must require sign-in.** Do not let a user pay for a sync subscription while signed out; sign in with Arsiran ID before opening the subscription purchase flow, so the subscription, Drive access, and entitlement can be linked.
- **Clear labels everywhere.** In Settings, store listings, receipts, and help docs, show “Arsiran Pro — one-time purchase” and “Cloud Sync — optional subscription” as separate items. Cloud Sync does not include Pro.
- **Two entitlements in code.** Use separate RevenueCat entitlements (`pro`, `cloud_sync`) and separate offerings/packages; do not reuse one `brushBundleUnlocked` flag. On iOS and Android, a one-time product and an auto-renewable subscription cannot be sold as a single product.
- **Cancellation behavior.** Cancelling Cloud Sync should stop renewal and future syncing but keep local projects and Pro. Decide whether synced cloud copies remain readable/writable during a grace period; state it plainly. Do not hold local files hostage.

**Metrics to watch separately:** Pro paywall → purchase rate; Cloud trial start rate (by entry point and by Free vs Pro); trial → paid conversion; Cloud Sync attach rate among Pro owners vs free users; churn; number of projects backed up; restore success rate.

### 7.12 Purchase management, receipts and invoices

**Short answer:** a user does **not** need an Arsiran account to get a receipt, invoice, refund, or subscription management for Pro or Cloud Sync. Those are handled by the store account that made the purchase. Requiring an Arsiran account for “invoices” would add friction without giving you the ability to issue one.

| User need | Who handles it | What your app should do |
|---|---|---|
| Receipt or proof of purchase for Pro | Google Play or the App Store (emails a receipt; available in the store account’s purchase history) | Explain that the receipt comes from the store; link to store purchase history/help; never call an app-made PDF a tax invoice |
| Formal invoice / VAT details | Store as merchant of record, subject to the store’s regional receipt capabilities | Direct the buyer to the store’s receipt/invoice tools. You cannot add a custom company name or VAT ID to a store IAP receipt |
| Refund for Pro | Google Play or the App Store support | Provide a link to store refund support; refresh entitlement after the store revokes it |
| See whether Pro is active | Your app + RevenueCat | Show “Arsiran Pro — Owned” and **Restore Purchases** on a purchase/status screen; no sign-in required |
| Manage or cancel Cloud Sync | Google Play / App Store subscriptions, or RevenueCat Customer Center if enabled | Show plan, renewal status, and a **Manage subscription** button that opens the store’s subscription page; cancellation stops renewal |
| Receipt/invoice for Cloud Sync | Google Play / App Store (subscription receipts are also emailed by the store) | Link to store subscription management and store receipts; do not promise invoices you cannot issue |
| All purchases in one place across devices | Optional Arsiran ID link (for Pro/Cloud Sync identity) | After sign-in, show linked status; stores remain the source of truth for billing and receipts |
| Company/school purchase with a custom invoice, PO, or VAT ID | Direct B2B/education sales or store volume-purchase programs (Apple Volume Purchase, managed Google Play), not consumer IAP | Treat this as a separate future **Studio/Teams/Education** sales motion; do not try to fake it through a consumer account |

**Recommended purchase screen (no account required):**

- **Arsiran Pro — Owned** (or **Get Pro** if not owned)
- **Cloud Sync — Active / Trial / Not active** (separate row)
- **Restore Purchases**
- **Manage subscription** (Cloud Sync; opens the store or RevenueCat Customer Center)
- **View receipts / store purchases** (opens Google Play or Apple guidance/history)
- **Contact support** (with store order ID guidance)
- Optional account link: “Sign in to carry Pro to your other devices.”

**Why not create an Arsiran account just for invoices?**

- You are not the merchant of record for in-app purchases; the store is. You never see card details or tax data.
- An account-based “invoice” you generate yourself would be a receipt/record, not a tax invoice, unless you become a direct merchant.
- Directing mobile users to an external payment system for digital goods is restricted by store rules (with narrow, region-specific exceptions). Do not build a Stripe/Paddle checkout for in-app Pro.
- For genuine B2B invoicing, sell through a separate direct/volume channel or web storefront where allowed, and keep it distinct from store IAP.

**If the user buys Cloud Sync while signed out:** require sign-in **before** opening the subscription purchase flow so entitlement, Drive access, and account line up. For Pro, do not gate purchase behind sign-in unless the buyer specifically wants cross-device linking; store account restore already covers reinstall.

**Copy pattern:** “Pro and Cloud Sync are billed by Google Play or the App Store. Your receipt is emailed by the store. Need an invoice for your company? Check your store receipt or contact support.”

---

## 8. Google Drive recommendation

Drive backup is the foundation of the optional **Cloud Sync** subscription, but it should not be the reason people buy Pro on day one, and it should not be called “sync” until it really is sync. Cloud Sync is a separate recurring product that works alongside Pro — not a Pro tier, and not included in the one-time purchase.

### 8.1 Why it is attractive

- It solves a real fear: losing all projects when a tablet is lost, reset, or replaced.
- Files live in the user’s own Drive, so storage cost is effectively zero.
- It reinforces ownership and privacy rather than contradicting it, if it is explicitly opt-in.
- Strong marketing line once it exists: **“Backed up to your Google Drive. Not ours. Optional, private, and under your control.”**

### 8.2 Why it is risky as a launch feature

- It contradicts the current privacy copy: “There are no accounts and no cloud sync.” That must be rewritten carefully before shipping.
- Requires OAuth setup and verification, consent-screen branding, store privacy disclosures, and ongoing maintenance.
- True multi-device sync introduces conflicts, offline edits, deletion handling, and data-loss bugs that can destroy trust.
- The current Windows environment cannot verify the iOS side.

### 8.3 Recommended sequence

1. **Phase 1 — build the account + Drive backup foundation (do not sell it as “sync” yet).**  
   Let users connect Google Drive explicitly and back up each project as `.arsiran.json` into a dedicated folder. Show restore thumbnails by project, date, and device. Restore as a new local copy or ask before replacing. Never silently overwrite newer local work. “Disconnect Google Drive” revokes access and deletes nothing. Add “Last backed up” on project cards. Offer optional Wi-Fi-only auto-backup later.
2. **Use the narrow `drive.file` scope only.**  
   It is non-sensitive and covers app-created/opened files — much lighter than requesting full Drive access. Do not ask for the broad `drive` scope unless there is no alternative.
3. **Update the trust boundary.**  
   Rewrite privacy copy to: “No Arsiran account is required for the free editor or Pro. Optional Google Drive backup stores files only in your Google Drive. An Arsiran ID and Google Drive permission are needed only for Cloud Sync.” Update `PRIVACY.md`, the in-app Privacy & Network dialog, Play Data Safety, App Privacy details, and Google OAuth/Limited Use disclosures.
4. **Phase 2 — open the Cloud Sync subscription only when the service is real.**  
   Automatic two-way sync with conflict handling, version history, restore on a new device, device list, and synced preferences/favorites. Requires Arsiran ID sign-in and a Google Drive permission. Works with Free projects as well as Pro projects. This is a recurring service and belongs in a subscription, not in Pro.
   - If you want to charge before full two-way sync is reliable, name the earlier product **Cloud Backup** at a lower price and list exactly what it does. Do not call it Cloud Sync and do not promise simultaneous editing.

### 8.4 Release sequencing

- **Launch Pro without Cloud Sync** if the account/OAuth flow and privacy updates are not fully tested. Pro must feel complete on its own.
- **Ship Cloud Backup first as an optional subscription once backup/restore is reliable**, then upgrade subscribers to two-way Cloud Sync when conflict handling is tested. If you prefer a single release, wait until sync is reliable before charging for Cloud Sync.
- **Do not promise it as a free Pro update.** Cloud Sync is separate and optional; Pro owners can choose to subscribe at the same price as everyone else, with any launch trial clearly stated.
- **Do not mention “sync” in marketing** until two-way sync exists. Use “back up” and “restore.”

---

## 9. Roadmap, metrics and launch checklist

### 9.1 P0 — before charging anyone

- [ ] Decide the brand: Arsiran vs Kromia; align app label, docs, domain, and `.arsiran.json` extension.
- [ ] Replace stock Flutter app icons on Android/iOS; add adaptive/monochrome Android icons, branded splash screens, and store feature graphic. (In-app icons, adaptive/monochrome Android layers, Android/iOS launch screens, and in-app brand assets are done; the store listing feature graphic is still pending.)
- [x] Rebuild the welcome screen hierarchy: Start New / Continue first; saved projects second; two-column wide layout.
- [x] Rename the offer to Pro; change entitlement/product IDs if still pre-launch.
- [x] Build the real brush engine improvements and at least 20–30 visible, tested Pro brush presets/patterns plus 20–30 templates. Gate them properly with previews and lock badges.
- [x] Replace the generic paywall with a branded Pro sheet; remove the always-on Brush Bundle banner.
- [ ] Configure RevenueCat / Play / App Store products, production keys, and Customer Center only if enabled; test sandbox/Test Store flows.
- [ ] Fix Android release signing and pass production keys via build secrets.
- [ ] Add privacy-friendly, opt-in funnel events: project created, template used, export completed, brush used, Pro paywall viewed, Pro purchase started/completed, Cloud Sync trial started, Cloud Sync purchase started/completed, drive backup completed.
- [ ] Run a 20–30 artist beta on real tablets; collect real artwork, exported files, testimonials, and refund-risk feedback.

### 9.2 P1 — launch and first 60 days

- [ ] Publish store listing with screenshot copy and a 30-second proof video.
- [ ] Launch **Pro** at founder pricing; keep the free tier genuinely generous. Do not bundle Cloud Sync into Pro.
- [ ] Run creator partnerships and short-form videos; ask for reviews after the first successful export.
- [ ] Improve type scale, touch targets, tool grouping/flyouts, context-bar quick controls, and first-run tutorial.
- [ ] Release the first additional Pro template pack to show the model is alive.
- [ ] Build the optional accounts + Google Drive backup foundation, with the 7-day Cloud Sync trial as the sign-in incentive.

### 9.3 P2 — next quarter

- [ ] Launch the standalone **Cloud Sync** subscription once two-way sync, conflict handling, and version history are reliable. (An earlier **Cloud Backup** plan at a lower price is an option if you need revenue sooner.)
- [ ] Verify iOS build and purchases on a Mac; validate Android production track.
- [ ] Explore education/classroom or team licensing.
- [ ] Only consider Windows/desktop as a formal product after tablet Pro is working.

### 9.4 Targets to track

Use these as initial targets to validate, not guarantees:

| Metric | Initial target |
|---|---|
| Activation: new users who export within first session | 30–40%+ |
| First export within 24 hours | 40%+ |
| D30 retention | 15–20%+ |
| Active free users converting to Pro in first 90 days | 2–5% |
| Paywall view → purchase, once triggered contextually | 5–10% |
| Refund rate | Under 5% |
| Store rating | 4.6+ |

Also track time-to-first-export, template/brush usage, and export format mix.

### 9.5 Launch-readiness checklist (operational)

- [ ] Android release build signed with a real release keystore — not the debug signing config.
- [ ] RevenueCat production keys supplied through `--dart-define` or CI secrets for release builds.
- [ ] RevenueCat products, entitlement, offering, package, and Paywall configured in the dashboard.
- [ ] Play Console one-time product active and tested with license testers via internal testing.
- [ ] App Store Connect non-consumable IAP created, In-App Purchase capability enabled, Sandbox tester verified on a Mac.
- [ ] Customer Center configured or its button hidden.
- [ ] Privacy policy and in-app privacy dialog updated for billing — and for Google Drive if/when added.
- [ ] Store Data Safety / App Privacy forms match the actual SDKs and network features.
- [ ] Store listing assets complete: icon, feature graphic, screenshots, short description, full description, promo video.
- [ ] Beta feedback and crash/support channel ready.

---

## 10. The three decisions that matter most

1. **Launch “Pro,” not “Brush Bundle”** — one-time at launch, additive to a genuinely complete free editor.
2. **Keep Cloud Sync separate and optional** — Pro owns local creative/production features; Cloud Sync is a standalone subscription for backup, version history and multi-device continuity that works alongside Free or Pro.
3. **Fix the first impression first** — real icon/splash, a welcome screen that leads with “Create,” visible brush previews, and a branded paywall.

If you do those three things, you have a credible paid product. Without them, the current paywall will train users to distrust the first upgrade — and that is much harder to undo than shipping a few weeks later.

---

## 11. Appendix: Ready-to-use copy and messaging

### 11.1 Store listing direction

**Title options**

- Arsiran Draw: Vector Studio
- Kromia: Vector Studio

**Short description direction**

- Draw with a stylus. Edit every curve. Export real SVG, PDF, and PNG — offline, no sign-up required.

**Screenshot captions**

1. Draw with a stylus. Export real vectors.
2. Every curve stays editable.
3. Print-ready PDF, SVG, PNG — at your DPI.
4. Fonts, icons, and assets built in.
5. Private by design. No sign-up required.

**Feature graphic direction**

Real artwork made in the app on a stylus tablet, with clean SVG / PDF / PNG file chips. Avoid a collage of UI screens; show the outcome first.

**Store video outline (30 seconds)**

- 0–5s: stylus draws a bold character or logo sketch.
- 5–12s: switch to Edit Curve, adjust nodes, apply perspective or trace.
- 12–20s: export SVG/PDF/PNG at print resolution.
- 20–27s: exported file opens cleanly on desktop; show completed poster, sticker, or social post.
- 27–30s: logo + “No sign-up. No subscription. Pro is one payment.”

### 11.2 Paywall copy

**Headline:** Unlock Arsiran Pro

**Subheadline:** More brushes. More templates. Pro exports. One payment, yours to keep.

**Value blocks**

- **Pro Brushes & Patterns** — 30+ artist presets and pattern fills, with live stroke previews.
- **Pro Templates & Packs** — Sticker sheets, social sets, print layouts, logo grids, and more.
- **Pro Export** — Batch pages, print-ready PDFs, SVG cleanup, and saved presets.

**Primary CTA:** Get Pro — [localized price]

**Trust line:** One-time purchase. No subscription. No sign-up needed — purchases are handled by Google Play or the App Store.

**Secondary actions:** Restore Purchases · Purchase Support (only if configured)

### 11.3 Cloud Sync copy

**Settings row:** Cloud Sync — Optional subscription

**Description:** Back up your projects to your own Google Drive, restore them on a new tablet, and keep them in sync across your devices. Works alongside the Free editor or Pro. Cancel anytime.

**Button:** Start 7-day free trial

**Status examples:** Last backed up today, 14:32 · Not backed up yet · Backup paused — connect to Wi-Fi

**Disconnect confirmation:** Disconnect Google Drive? Existing backups stay in your Drive. This device stops syncing with them until you connect again.

**Privacy line:** Files are stored only in your Google Drive. Arsiran Draw does not run a cloud server and cannot access your Drive files without your permission.

**Plan attribution:** Cloud Sync is optional and separate from Pro. Subscribing does not unlock Pro tools.

### 11.4 Analytics events to instrument

Keep it privacy-friendly and opt-in; do not send artwork, filenames, or free-text content.

- `app_open`
- `project_created` (source: template / custom / import)
- `template_used` (template id)
- `tool_used` (tool id)
- `brush_used` (free / pro / custom)
- `export_completed` (format, dpi bucket)
- `paywall_viewed` (source: locked_brush / locked_template / settings)
- `purchase_started` (product: pro / cloud_sync)
- `purchase_completed` (product: pro / cloud_sync)
- `purchase_cancelled` (product: pro / cloud_sync)
- `purchase_pending` (product: pro / cloud_sync)
- `account_sign_in_completed` (provider: google / apple)
- `cloud_trial_started`
- `drive_connected`
- `drive_backup_completed`
- `drive_restore_completed`

### 11.5 Competitive context

Approximate store positioning as of late 2026; verify current prices before using them in campaigns.

- **Procreate:** iPad-only, roughly $13 one-time, benchmark for drawing feel and creative brand.
- **Concepts:** vector-hybrid sketching, around $30/year, subscription and lifetime options.
- **Infinite Painter / Sketchbook / ibisPaint:** strong drawing alternatives, various free/subscription tiers.
- **Affinity:** expanded free tier for individuals, including iPad, increasing pressure on paid vector apps.
- **Inkscape:** free desktop vector editor.

**Implication:** compete on a specific job and experience — stylus-friendly vector creation, offline ownership, and production-ready export — not on matching every feature of desktop suites.

---

*End of review.*
