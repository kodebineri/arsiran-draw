# Arsiran Draw — Onboarding Page Design & Content Brief

**Purpose:** Everything a designer, copywriter, or developer needs to design, revise, or build the first-launch onboarding experience for Arsiran Draw.

**Current implementation:** `lib/ui/onboarding_screen.dart` + `lib/ui/onboarding_previews.dart`  
**Entry point:** `ArsiranApp` in `lib/main.dart` — plain native launch background → animated Flutter splash → onboarding (first launch only) → Welcome screen → Studio  
**Persistence:** `AppSettings.onboardingSeen` in `arsiran_settings.json` (see `lib/core/settings_store.dart`)

---

## 1. Product in one sentence

> **Arsiran Draw is a phone-and-tablet, offline vector drawing studio for stylus and touch creatives — sketch naturally, edit every curve precisely, and export print- or client-ready files from one app.**

### Short pitch options

- **For the onboarding hero:** “Draw, refine, and export real vector artwork on your phone or tablet.”
- **For the store / marketing:** “A complete stylus-first vector studio with Pro tools for production work — one-time purchase, no subscription, no sign-up.”
- **For a designer-facing tagline:** “Professional vector drawing that feels as natural as pen on paper.”

---

## 2. Strongest selling points (positioning hierarchy)

Use this order when designing onboarding or deciding what to emphasize first.

| Rank | Strength | Why it matters | Where to show it |
|---|---|---|---|
| 1 | **Real vector editing, not a pixel sketchpad** | Every stroke, shape, text object, and traced detail stays editable. Pens, shapes, nodes, Bezier handles, booleans, masks, layers, multi-page. | Intro + Feature 2 of 3 |
| 2 | **Built for stylus and touch on phone and tablet** | Pressure/speed-aware brush strokes, stylus-only drawing mode, pinch zoom/pan, smart snapping, guides, rulers, and touch-friendly controls. | Feature 1 of 3 |
| 3 | **Complete finish-to-file workflow** | Import images, SVG, EPS, PDF, AI, and PSD; trace images; export SVG, PDF, PNG, JPG, HTML, and editable JSON with DPI control. | Feature 3 of 3 |
| 4 | **Offline, local, and private by default** | Projects and settings stay on-device. No sign-up required; no forced cloud. Network is used only for user-chosen features like Google Fonts or Free Assets. | Intro / trust line |
| 5 | **Arsiran Draw Pro turns it into a production toolkit** | Removes free-tier limits and adds Pro brushes, patterns, templates, packs, palettes, and print/production export tools. | Pro slide + upgrade prompts |

### What makes Arsiran Draw different

- **Hybrid toolset:** natural stylus strokes + precise vector geometry in one editor.
- **Truly offline local ownership:** no account wall, no subscription, projects stored locally.
- **One-time Pro unlock:** permanent entitlement, not a monthly plan.
- **Production-minded export:** print-ready PDF with bleed/crop marks, batch export, SVG cleanup/minify, saved presets, high-DPI output.
- **Built for phones and tablets:** large touch targets, floating context bar, phone bottom toolbar, bottom-sheet panels and dialogs, responsive side panels on tablets, and pointer/stylus handling.

---

## 3. Target audience / user mindsets

Design onboarding for these three user types in this order:

1. **Phone and tablet artists and illustrators** — want natural pen/pencil/brush feel, pressure-sensitive strokes, and clean exported artwork.
2. **Sticker, POD, social-media, and print designers** — want templates, bleed/crop marks, high-DPI export, batch output, and reusable presets.
3. **Logo / brand / freelance designers** — want editable vector curves, boolean operations, image tracing, font control, `.arsiran.json` project files, and client-ready SVG/PDF.

**Emotional target:** confident, creative, uncluttered, premium-but-friendly. The mascot makes it approachable; the feature copy makes it credible.

---

## 4. Current onboarding flow (5 slides)

The implemented onboarding is a swipeable `PageView` with 5 slides. It is shown **only on first launch**, after the animated Flutter splash and before the Welcome screen. Native Android/iOS launch screens are intentionally blank `#0E0D1B` backgrounds (Android API 31+ uses a transparent splash icon) so no static logo-only frame appears before the Flutter splash.

### Global layout & behavior

- Top bar: Arsiran Draw logo + wordmark, **Skip** button (hidden on final slide).
- Mascot stage: fox mascot with **per-slide cropped art** (`assets/branding/onboarding_fox_*.png`) and a **per-slide speech bubble** with tail that changes as the user swipes (e.g. "Hi! I'm your drawing sidekick." → "Let's draw something great." → "One unlock. Every Pro tool included.").
  - Wide layout (`>= 900px`): mascot stage left, content right.
  - Narrow layout: compact mascot stage above the content.
- Open-canvas slide content (no enclosing card): icon badge, eyebrow label, large display title, one-line description, interactive "real app" preview strip, and a short 3-item highlight list.
  - Preview strip examples: Draw → Edit → Export flow; stylus stroke preview; Bezier node/handle preview; import/export format chips; Pro chips (Unlimited / High DPI / Print-ready).
  - **Push suggestion (final Pro slide):** when push notifications are supported on the platform, the final slide shows an optional compact `_OnboardingPushSuggestion` card (`onboarding-push-suggestion`, title `Stay in the loop`, status `onboarding-push-status`, button `onboarding-push-enable` / **Enable notifications**). Copy: "Optional updates about new brushes, templates, and features. No ads and no artwork data." Tapping requests OS permission and subscribes to FCM topic `arsiran_updates` via `StudioController.setPushNotificationsEnabled(true)`; success switches the card to **Notifications enabled** / "Notifications are on". It is off by default, hidden when push is unavailable, and does not block finishing/skipping onboarding.
- Bottom navigation: **Back** (from slide 2 onward), page dots, **Next** / **Start Free**. On the Pro slide, gold is reserved for Pro actions (e.g. **See Pro details**); the primary **Start Free** CTA uses the standard accent so it clearly continues to the free editor rather than starting a purchase.
- Page dots can be tapped to jump between slides.
- Completion: tapping **Skip** or **Start Free** marks `onboardingSeen = true`, persists settings, and opens Welcome.
- Smart skipping: opening a document, template, saved project, or external file directly also marks onboarding seen; returning users with existing saved projects skip onboarding automatically after migration.
- Transition: 320 ms `easeOutCubic` page animation; mascot bubble crossfade 220 ms.
- Reduced motion: no continuous mascot loop is required; keep interactions usable without motion.

### Slide-by-slide content

| # | ID | Eyebrow | Title | Description | Highlights |
|---|---|---|---|---|---|
| 1 | `intro` | WELCOME | **What is Arsiran Draw?** | A phone & tablet vector studio for stylus drawing, precise editing, and clean exports—all offline. | Draw, trace, and edit real vector artwork · Stylus, shapes, text, layers & multi-page projects · Projects saved locally on your device |
| 2 | `feature-1` | FEATURE 1 OF 3 | **Draw naturally, edit precisely** | Natural stylus strokes plus clean shapes, text, and smart snapping. | Pen, pencil & brush strokes · Shapes, text & connectors · Snapping, guides & rulers |
| 3 | `feature-2` | FEATURE 2 OF 3 | **Every curve stays editable** | Refine nodes, combine shapes, and organize layers across pages. | Nodes, Bezier handles & perspective · Booleans, masks, groups & layers · Multi-page projects & custom palettes |
| 4 | `feature-3` | FEATURE 3 OF 3 | **From import to finished export** | Trace images, open design files, and export crisp vector artwork. | Image trace & SVG/PDF/AI/PSD import · Export SVG, PDF, PNG, JPG, HTML & JSON · Choose DPI and share from your phone or tablet |
| 5 | `pro` | ARSIRAN DRAW PRO | **Go further with Arsiran Draw Pro** | Optional one-time upgrade. No subscription or sign-up. | Unlimited pages, palettes & custom fonts · Canvases up to 65536 px & exports up to 2400 DPI · Pro brushes, templates & print-ready tools · Optional **Enable notifications** push suggestion card on supported platforms |

### Mascot speech lines

| Slide | Mascot line |
|---|---|
| Intro | “Hi! I'm your drawing sidekick.” |
| Feature 1 | “Let's draw something great.” |
| Feature 2 | “Tweak every detail with precision.” |
| Feature 3 | “Ready to export your work?” |
| Pro | "One unlock. Every Pro tool included." |

### Current icons / visual markers

| Slide | Icon |
|---|---|
| 1 Intro | `LucideIcons.sparkles` |
| 2 Feature 1 | `LucideIcons.penTool` |
| 3 Feature 2 | `LucideIcons.spline` |
| 4 Feature 3 | `LucideIcons.fileCode` |
| 5 Pro | `LucideIcons.crown` |

**Pro icon rule:** use a **crown** (`LucideIcons.crown`) for Pro markers and Pro-only features. Do not use a padlock for Pro status. If a feature is blocked by the free tier, show the crown plus a visibly disabled state (muted/opacity around 55–65%) while keeping it tappable to open the upgrade sheet.

### Wireframe reference

**Wide (tablet / desktop layout, ≥ 900 px)**

```text
┌──────────────────────────────────────────────────────────────────┐
│  [logo] Arsiran Draw                                      Skip   │
├───────────────────────────────┬──────────────────────────────────┤
│                               │  ┌────────────────────────────┐  │
│   “Hi! I'm your drawing       │  │ [icon] FEATURE 1 OF 3      │  │
│            sidekick.”         │  │                            │  │
│        (fox mascot)           │  │ Title                      │  │
│       with soft glow          │  │ One-line description...    │  │
│                               │  │ [ real UI preview strip ]  │  │
│                               │  │ ✓ highlight one            │  │
│                               │  │ ✓ highlight two            │  │
│                               │  │ ✓ highlight three          │  │
│                               │  └────────────────────────────┘  │
│                               │   ‹ Back   ● ○ ○ ○ ○   [Next]   │
└───────────────────────────────┴──────────────────────────────────┘
```

**Narrow (phone / portrait, < 600 px)**

```text
┌─────────────────────────────┐
│ [logo]              [🎨] Skip│
│   (fox)  “Hi! I'm your       │
│           sidekick.”         │
│  ┌───────────────────────┐  │
│  │ WELCOME               │  │
│  │ Title                 │  │
│  │ One-line description  │  │
│  │ [preview strip]       │  │
│  └───────────────────────┘  │
│      ● ○ ○ ○ ○  [  Next  ]  │
└─────────────────────────────┘
```

The phone layout uses a compact horizontal mascot row (bubble beside the mascot with a left-facing tail pointing at it), a plain uppercase eyebrow without the icon badge, tighter title/description/preview spacing, hides the slide bullet list (and the Pro preview’s extra feature strip), wraps export format buttons 3 per row, and uses centered dots with a wide Next / Start Free button. Onboarding copy positions the app as “A phone & tablet vector studio…” and says to choose DPI/share from your phone or tablet.

---

## 5. Complete feature inventory (for copy & visuals)

### 5.1 Drawing & illustration

- Stylus-first pen, pencil, marker, highlighter, calligraphy, taper, chalk, watercolor, dotted, and custom image brushes.
- Pressure and speed-aware stroke handling where supported.
- Stylus-only drawing mode, touch drawing toggle, pinch zoom/pan.
- Shapes: rectangle, ellipse, polygon, star, spiral, line.
- Text tools: point text and framed text, font family/size/weight/italic, alignment, line height, tracking, padding, fill/stroke/effects.
- Button element with editable label, shape, padding, corner radius.
- Connector arrows with straight/elbow/curved routes, direction, tips, corner radius.
- Image insertion, crop/fill modes, custom image brush, image fill.
- Smart snapping, grid snapping, rulers, guides, 1:1 constraints, transform anchor controls.

### 5.2 Vector editing

- Precise node editing with Bezier handles.
- Perspective distortion (corner handles, projective transform).
- Shear, rotation, flip, scale, duplicate, copy/paste, multi-select.
- Boolean operations, path breaking, shape-to-path conversion.
- Groups and clipping masks.
- Layers: visibility, lock, reorder, rename, duplicate, delete, opacity.
- Multi-page documents (free: 3 pages; Pro: unlimited).
- Undo/redo history (up to 60 snapshots).
- Object tracing (text/strokes to curves) and image tracing (posterized vector paths).
- Gradients (linear, radial, reflected), stroke controls, shadows, effects, blend modes.

### 5.3 Content, fonts & colors

- 15 bundled font families (Plus Jakarta Sans, Inter, Poppins, Montserrat, DM Sans, Space Grotesk, Playfair Display, Oswald, Lora, Merriweather, Libre Baskerville, Cormorant Garamond, Bebas Neue, Caveat, JetBrains Mono).
- Searchable Google Fonts catalog with download-on-demand and offline cache.
- Custom TTF/OTF font import (free: 1; Pro: unlimited).
- Custom color palettes with harmony presets (free: 3; Pro: unlimited).
- Free Assets: Iconify icons, Openverse/Wikimedia/Picsum images and vectors, with license metadata and attribution/credit captions where needed.
- Document-wide palettes and bundled template palettes.

### 5.4 Templates & projects

- Saved projects stored locally on device with autosave.
- Starter templates (posters, social sets, etc.) with live vector previews.
- Custom canvases: pixel/DPI/unit controls, presets, paper sizes, quick dimensions.
- Units: px, dp, cm, mm, in; rotation units: degrees/radians; DPI and transparent background settings.
- Document Settings separate from Export.
- Import/export `.arsiran.json` to preserve full multi-page editable projects.

### 5.5 Import

- Images (common raster formats), SVG, EPS, PDF, AI, PSD.
- Missing-font resolution dialog: replace with available font or rasterize.
- Android “Open with” / share-sheet handling and drag-and-drop into canvas.

### 5.6 Export

- Formats: SVG, PDF, PNG, JPG, HTML, JSON.
- Export DPI selection (free capped at 150 DPI; Pro up to 2400 DPI).
- Output size controls (Pro custom output size up to 8192 px per side).
- Share sheet or save-to-disk.
- Transparent/opaque background handling; JPG/PDF render opaque backgrounds.
- JSON includes all pages, layers, objects, styles, palettes, attributions.

### 5.7 Free Assets network features (disclose honestly)

- Network is used only when the user chooses Google Fonts catalog/downloads or Free Assets.
- Projects and settings stay local.
- Privacy & Network dialog available from Welcome/Font Library and Settings.
- No sign-up or account needed to use the editor.

---

## 6. Free vs Pro: exact caps and copy

The app currently enforces these free-tier caps (`lib/core/free_limits.dart`):

| Feature | Free | Arsiran Draw Pro |
|---|---|---|
| Pages per project | **3** | Unlimited |
| Custom palettes | **3** | Unlimited |
| Custom font imports | **1** | Unlimited |
| Max canvas side | **4096 px** | Larger - up to **65536 px** per side |
| Export DPI | **150 DPI** | Up to **2400 DPI** |
| Pro brushes & patterns | Built-in brushes only | **40 Pro brush presets + 20 pattern fills** (see Pro catalog) |
| Pro templates & packs | Starter templates only | **48 job templates, 12 vector packs, 12 curated palettes** |
| Pro export & production | Basic single-page formats | **Print-ready PDF with bleed/crop marks, batch all pages, SVG clean/minify, output size, saved export/canvas presets** |
| Custom canvas size presets | — | Saved Pro presets |
| Commercial/asset license | Free Assets keep their own licenses; user’s original art is always theirs | Pro Asset License for Pro content: commercial use without attribution |

### Important UX rules for limits

1. **Show caps early** where they apply, not only at the last step.
   - Pages: “Free: 3 pages · Upgrade to Arsiran Draw Pro for unlimited pages”
   - Palettes: “Free: 3 palettes · x/3 used · Upgrade to Pro for unlimited”
   - Fonts: “Free: 1 custom font · Upgrade to Arsiran Draw Pro for unlimited custom fonts”
   - Canvas: “Free max per side: 4096 px · Upgrade to Pro for larger canvases”
   - DPI: “Free: up to 150 DPI · Upgrade to Arsiran Draw Pro for up to 2400 DPI”
2. **Never delete or lock existing content.** Projects created earlier/on Pro with more pages, palettes, custom fonts, or large canvases stay openable and editable. Only creating new content beyond the free cap is blocked.
3. **Use the crown icon, not a padlock, for Pro.**
4. **Blocked controls still open the Pro upgrade sheet when tapped** and show a disabled look while locked.
5. **Exports are capped, not held hostage.** Free users keep watermark-free SVG/PDF/PNG/JPG/HTML/JSON export.
6. **Pro messaging must stay honest:** one-time purchase, no subscription, no sign-up required, purchases handled by Google Play / App Store, restore purchases supported.

---

## 7. Arsiran Draw Pro details (for the Pro slide and paywall)

### Pro value pillars

1. **Pro Brushes & Patterns**
   - Pressure/speed-aware vector brush presets across categories (ink, wash, texture, marker, technical, etc.).
   - Editable vector pattern fills with scale/rotation controls.
2. **Pro Templates & Packs**
   - Job-ready templates: art prints with bleed/trim guides, sticker sheets, social sets, labels, presentations, brand boards, UI kits, and more.
   - Curated vector packs with bundled palettes.
   - Pro palettes and commercial-use Pro Asset License without attribution.
3. **Pro Export & Production**
   - Print-ready PDF with bleed, crop marks, TrimBox/BleedBox.
   - Batch export all pages (single multi-page PDF or ZIP for other formats).
   - SVG clean/minify options.
   - Explicit output dimensions (up to 8192 px per side).
   - Save export presets and custom canvas size presets.
   - Higher export DPI (above 150 up to 2400).
4. **Unlimited creative capacity**
   - Unlimited pages, custom palettes, custom font imports, larger canvases.

### Trust / purchase copy

> **One-time purchase. No subscription. No sign-up required.**
> Purchases are handled by Google Play or the App Store and can be restored on any device signed in to the same store account.
> Pro features stay available offline once unlocked.

### Pro slide design notes

- Lead with **unlimited creative limits** (pages, palettes, fonts, canvas, DPI) because those are immediate free-to-Pro differences users just encountered.
- Then show outcome-driven Pro benefits: **Pro templates/packs** and **Pro export/production**.
- Keep brushes/patterns as the visual “delight” bonus — show a small brush stroke preview if space allows.
- Use crown markers and warm/premium accent tint; avoid padlock imagery.
- Primary button on onboarding final slide is **Start Free** in the standard accent color (not gold, not a paywall); users continue into the free editor, and actual purchase happens only from Pro actions such as **See Pro details** or the Pro upgrade sheet.

---

## 8. Visual design system & technical details for designers

### 8.1 Brand assets

All assets are bundled under `assets/branding/`:

| Asset | Path | Usage |
|---|---|---|
| Fox mascot (splash) | `assets/branding/mascot_fox.png` | Splash screen mascot |
| Onboarding fox hero | `assets/branding/onboarding_fox_hero.png` | Intro slide mascot + Welcome empty-state mascot |
| Onboarding fox painting | `assets/branding/onboarding_fox_paint.png` | Feature 1 slide mascot |
| Onboarding fox planning | `assets/branding/onboarding_fox_plan.png` | Feature 2 slide mascot |
| Onboarding fox wink | `assets/branding/onboarding_fox_wink.png` | Feature 3 slide mascot |
| Onboarding fox celebrate | `assets/branding/onboarding_fox_celebrate.png` | Pro slide mascot + Pro sheet hero and owned state + celebration toast mascot |
| Onboarding logo mark | `assets/branding/onboarding_logo_mark.png` | Onboarding header brand mark |
| Header logo (dark theme) | `assets/branding/header_logo.png` | BrandMark, onboarding top bar, splash |
| Header logo (light theme) | `assets/branding/header_logo_light.png` | BrandMark in light theme |
| App icon | `assets/branding/app_icon.png` | Launcher icon source |
| Splash backdrop | `assets/branding/splash_backdrop.jpg` | Animated Flutter splash screen background |
| About banner | `assets/branding/about_banner.jpg` | Settings/About dialog |

> **Native launch screens:** Android (`launch_background.xml`, API 31+ `launch_transparent` icon) and iOS (`LaunchScreen.storyboard`) intentionally contain only the `#0E0D1B` matching background. The legacy native `launch_logo`/`launch_mascot`/`splash_icon` drawables are not referenced by the launch theme, so no static logo-only frame appears before the animated Flutter splash.

**Mascot notes:** render with `BoxFit.contain`, keep transparent breathing room, never crop the face/ears, preserve original aspect ratio. Current onboarding places it on a soft radial accent glow with a per-slide speech bubble above it; mascot key for tests is `onboarding-mascot`, bubble key is `onboarding-mascot-bubble`. On narrow screens, give the mascot + bubble together ~174 px height; on wide screens, up to ~320 px for the mascot. Make sure the bubble text stays short enough to fit one or two lines at 360 px width.

### 8.2 Color tokens (adaptive themes)

Use `ArsiranPalette` (`lib/ui/app_palette.dart`) rather than raw hardcoded colors so dark, light, frosted dark, and frosted light themes all work.

Default design tokens:

| Token | Default / value |
|---|---|
| Accent | `#4F7DF3` |
| Accent soft (dark) | `#7DA2FF` |
| Accent soft (light) | `#4C7BF0` |
| Dark page background | `#111317` |
| Dark panel | `#191C23` |
| Dark surface | `#0D0F14` |
| Primary text | adapts white/dark |
| Secondary text | adapts slate `#E2E8F0`/dark |
| Muted text | adapts `#94A3B8`/dark |
| Border | translucent white/black |
| Dialog surface | near-opaque adaptive surface |

Themes supported: `system`, `dark`, `light`, `liquidDark`, `liquidLight` (default: `liquidDark` / Frosted Glass Dark). Liquid themes use translucent frosted panels over a restrained obsidian/porcelain aurora backdrop with grain; keep onboarding surfaces readable and do not rely on low-contrast white text on light frosted backgrounds.

User-selectable custom accent color replaces the accent and alpha overlays at runtime. Design with neutral surfaces + accent highlights so the layout survives any accent hue.

### 8.3 Typography

- **UI font:** `Plus Jakarta Sans` (bundled, weights 400–700).
- **Mono data/numbers:** `JetBrains Mono`.
- Other bundled families exist for artwork and can be previewed in the font library, but keep onboarding UI consistent with Plus Jakarta Sans.
- Suggested hierarchy used in implementation:
  - Eyebrow: 10.5 px, w700, tracking ~1.1, accentSoft, uppercase.
  - Slide title: 22 px, w700, height 1.18, letter-spacing -0.3.
  - Body: 12.5 px, height 1.48, muted text.
  - Bullets: 12 px, height 1.35, secondary text.
  - Buttons/labels: 12 px, w600–700.
- On larger/wider canvas designs, scale title to 28–34 px while keeping line length comfortable (60–75 characters).

### 8.4 Shape, spacing, effects

- Cards: radius 22–24; buttons 12; chips/badges 6–10; dialogs 18.
- Border: 1 px translucent border; Pro emphasis card can use accent border at ~45% alpha.
- Shadows: soft dark shadow (e.g., black 18% alpha, blur 20, offset 0 8). Avoid heavy shadows in liquid themes.
- Background decoration: `WelcomeBackdropDecoration` draws faint Bezier curves/nodes and a subtle accent wash; works in both solid and liquid themes.
- Touch targets: minimum ~44×44 logical px for primary buttons; 36+ for secondary.
- Content must be scrollable within the slide card so short landscape viewports don't clip.

### 8.5 Responsive breakpoints (current implementation)

- Wide split layout: `width >= 900` (mascot left, content right).
- Compact top bar: `width < 600`.
- Narrow stack (600–899 px): mascot above content.
- Phone layout (`width < 600`): compact horizontal mascot+bubble row, plain eyebrow label, slide bullet list hidden, export format tabs wrapped 3 per row, compact dots + wide Next/Start Free button.
- Tablet/desktop keeps the slide bullet list and single-row export format tabs.
- Test frame targets:
  - Phone portrait: **360 × 800**
  - Tablet portrait / small tablet: **768 × 1024**
  - Tablet/desktop landscape: **1280 × 800** or **1400 × 1000**

### 8.6 Icons & Pro visual language

- Icon library: `lucide_icons_flutter`.
- Pro marker: **crown** (`LucideIcons.crown`).
- Pro-disabled state: opacity ~0.55–0.65, muted colors, keep tappable to open Pro sheet.
- Avoid padlocks for Pro status; reserve padlock icons for actual object/layer/aspect locking controls.

### 8.7 Motion

- Existing onboarding page transition: 320 ms `easeOutCubic`.
- Mascot speech bubble crossfade/slide: 220 ms ease-out.
- Dot indicator animates width/color over 220 ms.
- Splash uses its own pop/progress/float animation in the Flutter `SplashScreen`; onboarding does not need to duplicate it. Native launch screens (`android/.../launch_background.xml`, API 31+ `launch_transparent`, iOS `LaunchScreen.storyboard`) deliberately show only the matching dark background so the animated Flutter splash is the first branded frame; do not embed static launch logo or mascot images there.
- Keep motion optional/respect reduced-motion (`MediaQuery.disableAnimations`) if adding mascot idle animation later.

### 8.8 Onboarding UX rules

1. **Time-to-canvas rule:** onboarding must be skippable and take under ~20–30 seconds.
2. **One idea per slide:** no slide should require reading more than ~35 words.
3. **Benefit-first copy:** avoid unnecessary jargon like “boolean operations” or “projective transform” unless paired with plain language.
4. **Show real product UI:** use the preview strip/illustration to prove each feature, not just list it.
   - Previews may only show capabilities the editor actually supports. Gradient fills apply to **fills only**; strokes always use a single solid color (with opacity), so never draw gradient-stroked lines in onboarding. Use real Pro brush names (`Super Taper`, `Soft Wash`, `Pastel Chalk`, etc.) when labelling preview tabs.
5. **No paywall in onboarding:** show Pro value on the final slide, but the primary action is **Start Free** (standard accent color), never "Get Started" on a gold button that could be mistaken for buying Pro.
6. **Mascot behavior rule:** mascot appears on every slide and reacts with a short per-slide speech bubble; keep it compact on small devices and content-heavy slides.
7. **Smart skip rule:** opening a document, template, saved project, or external file marks onboarding seen; existing users with saved projects skip onboarding after migration.
8. **Accessibility check:** test at `360×800` and with larger text scale (1.3–2.0); keep content scrollable and preview strips scale-down safe.
9. **Replay path (shipped):** “Show Onboarding Again” in Settings replays the flow without touching the active document.

### 8.9 Accessibility & content rules

- Mascot has a semantic label (“Arsiran Draw fox mascot”).
- Primary navigation buttons have readable labels and keys.
- Ensure text contrast in all themes; do not use pure white text on light frosted surfaces.
- Don’t rely on color alone for Pro/locked state — pair with crown + label/disabled styling.
- Keep each slide title short (≤ 2 lines) and bullets concise (≤ 4 items).
- Do not claim a feature exists unless listed in this doc or implemented in code.
- Avoid “unlimited free” claims; free tier has explicit caps.

---

## 9. Implementation & handoff notes

### 9.1 Where onboarding lives

- `lib/ui/onboarding_screen.dart` - `OnboardingScreen`, slide data, layout, navigation, mascot stage, backdrop, appearance popover.
- `lib/ui/onboarding_previews.dart` - interactive per-slide previews (pipeline, stylus scratchpad, Bezier editor, export/DPI selector, Pro toolkit).
- `lib/main.dart` - `_buildHome()` decides:
  0. native blank launch background (`#0E0D1B`; no static logo assets)
  1. Flutter animated splash (`enableSplash` / `_showSplash`)
  2. onboarding if `controller.showOnboarding`
  3. Welcome if `controller.showWelcome`
  4. Studio otherwise
- `lib/state/studio_controller.dart`:
  - `bool get showOnboarding => showWelcome && !settings.onboardingSeen;`
  - `Future<void> completeOnboarding()` sets `onboardingSeen = true` and persists.
  - `init()` migrates returning users with saved projects by marking `onboardingSeen = true`.
  - `openDocument()` marks `onboardingSeen = true` when a document/template/external file is opened directly.
- `lib/core/settings_store.dart`:
  - `AppSettings.onboardingSeen` (default `false`, JSON key `onboardingSeen`, only persisted when true).
  - Preserved by `resetAllSettings()` so resetting preferences does not repeat onboarding.

### 9.2 Widget keys for tests / automation

- Screen: `onboarding-screen`
- Page view: `onboarding-pages`
- Slides: `onboarding-slide-intro`, `onboarding-slide-feature-1`, `onboarding-slide-feature-2`, `onboarding-slide-feature-3`, `onboarding-slide-pro`
- Mascot: `onboarding-mascot`
- Mascot speech bubble: `onboarding-mascot-bubble`
- Actions: `onboarding-skip`, `onboarding-back`, `onboarding-next`, `onboarding-finish`
- Dots: `onboarding-dot-0` … `onboarding-dot-4`
- Appearance: `onboarding-appearance`, `onboarding-appearance-popover`, `onboarding-theme-*`, `onboarding-accent-*`
- Preview interactions: `onboarding-preview-*`, `onboarding-stage-*`, `onboarding-export-*`, `onboarding-pro-brush-*`

### 9.3 To replace onboarding art or content

- **Copy:** edit `_onboardingSlides` in `lib/ui/onboarding_screen.dart`.
- **Icons:** swap `icon:` fields.
- **Mascot:** replace/update `assets/branding/mascot_fox.png` or point the asset path in `_buildMascotPanel`.
- **Theme colors:** use `ArsiranPalette.*`; do not add raw theme-specific colors unless intentionally raw artwork.
- **New assets:** add to `assets/branding/` (already declared in `pubspec.yaml` under `assets/branding/`).
- **Replay onboarding during QA:** set `onboardingSeen` to false in a fresh settings file, or clear app data; there is no settings toggle by design.

---

## 10. Designer deliverables checklist

Before handoff, provide:

1. **5 high-fidelity slide comps** matching the flow above (or approved revised copy), in dark theme first.
2. **Light + liquid-dark readability check** for cards, buttons, mascot glow, and text.
3. **Phone comp (360 × 800)** and **wide tablet/desktop comp (1400 × 1000)**; ensure mascot and card don’t clip and primary CTA is reachable.
4. **Asset exports:** mascot PNG (transparent), logo variants, any new illustration/icon assets; keep filenames in `assets/branding/`.
5. **Pro marker treatment** using crown + disabled look; include complementary Pro slide visual showing unlocked benefits.
6. **Motion spec** (optional): page transition 320 ms ease-out; dot transition 220 ms; mascot idle motion optional and subtle.
7. **Final copy deck** with title, body, bullets, and button labels for all 5 slides.
8. **Acceptance check:**
   - First launch shows onboarding once after splash.
   - Skip/Start Free leads to Welcome and persists completion.
   - Returning users never see onboarding again.
   - Opening a file/project directly or having existing saved projects skips onboarding.
   - All 5 slides navigable via Next/Back/dots/swipe; mascot speech bubble updates per slide.
   - Mascot visible in all slides, no overflow at 360×800.
   - Crown (not padlock) marks Pro; locked controls look disabled but remain tappable to upgrade.
   - No claims that contradict the free/Pro caps table.

---

## 11. Quick copy deck (ready to paste)

**Slide 1**
- Eyebrow: WELCOME
- Title: What is Arsiran Draw?
- Body: A phone & tablet vector studio for stylus drawing, precise editing, and clean exports—all offline.
- Mascot bubble: “Hi! I'm your drawing sidekick.”
- Bullets:
  - Draw, trace, and edit real vector artwork
  - Stylus, shapes, text, layers & multi-page projects
  - Projects saved locally on your device

**Slide 2**
- Eyebrow: FEATURE 1 OF 3
- Title: Draw naturally, edit precisely
- Body: Natural stylus strokes plus clean shapes, text, and smart snapping.
- Mascot bubble: “Let's draw something great.”
- Bullets:
  - Pen, pencil & brush strokes
  - Shapes, text & connectors
  - Snapping, guides & rulers

**Slide 3**
- Eyebrow: FEATURE 2 OF 3
- Title: Every curve stays editable
- Body: Refine nodes, combine shapes, and organize layers across pages.
- Mascot bubble: “Tweak every detail with precision.”
- Bullets:
  - Nodes, Bezier handles & perspective
  - Booleans, masks, groups & layers
  - Multi-page projects & custom palettes

**Slide 4**
- Eyebrow: FEATURE 3 OF 3
- Title: From import to finished export
- Body: Trace images, open design files, and export crisp vector artwork.
- Mascot bubble: “Ready to export your work?”
- Bullets:
  - Image trace & SVG/PDF/AI/PSD import
  - Export SVG, PDF, PNG, JPG, HTML & JSON
  - Choose DPI and share from your phone or tablet

**Slide 5**
- Eyebrow: ARSIRAN DRAW PRO
- Title: Go further with Arsiran Draw Pro
- Body: Optional one-time upgrade. No subscription or sign-up.
- Mascot bubble: "One unlock. Every Pro tool included."
- Bullets:
  - Unlimited pages, palettes & custom fonts
  - Canvases up to 65536 px & exports up to 2400 DPI
  - Pro brushes, templates & print-ready tools
- Footer: One-time purchase · No subscription · Yours to keep

**Buttons**
- Top: Skip
- Bottom: Back · Next · Start Free (standard accent CTA on the Pro slide; **See Pro details** inside the preview is the Pro action)
