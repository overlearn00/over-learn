# Plan iOS

> Ce plan a été **rédigé par Claude** pour Ibrahima, puis recopié ici verbatim (règle CLAUDE.md : un brief rédigé par Claude le dit en tête). Reçu le 29/11/2026.
>
> **Une ligne n'est plus vraie** : « admin stays web ». Depuis le 2026-12-26,
> l'administration est native (ADR 0092, `docs/plan-admin-natif.md`).

iOS plan (written by Claude for Ibrahima). Save verbatim as docs/plan-ios.md, then start with phase I0 only. Android comes after iOS with the same structure (section at the end: do not start it).

SCOPE
iOS = the family app only: parent area + child mode. Not on iOS: landing, établissements, demo page, admin (admin stays web). Same Supabase backend (Recette project for now), same RPCs, same RLS. Native Swift/SwiftUI, no cross-platform framework.

NON-NEGOTIABLE (CLAUDE.md applies to iOS too)
- No UI text in code: ui_strings fetched from the DB and cached, with a bundled French fallback generated from the DB (extend pnpm i18n:pull to write the iOS bundle). Port the ICU plural formatting of packages/i18n to Swift, and share ONE JSON file of test vectors run by both the TS and Swift suites (Kotlin later).
- No hard-coded colour, font size or spacing: everything from Tokens.swift generated from tokens.json (complete the generator: semantic + component layers, light and dark). Fraunces, Lexend, OpenDyslexic and Atkinson Hyperlegible bundled in the app; check each licence allows embedding and record it in the ADR.
- No business rule in Swift. If a rule iOS needs lives in Next.js today, move it to Postgres or an Edge Function FIRST (separate PR that stops for audit), then call it from both clients.
- Never now(): time comes from the server (app_now).
- Security: only the anon key in the app; session in the Keychain; never the service_role; no analytics, ads, tracking or third-party SDK that phones home; PrivacyInfo.xcprivacy declaring exactly what is collected; no ATT prompt (we do not track).
- Accessibility: Dynamic Type up to the largest sizes, VoiceOver labels everywhere, 44 pt targets, AA contrast light and dark, the charter's dys rules (no justified text, no italics, no all-caps).

PHASES (UI/Swift-only PRs merge after green CI, merge commit authored by overlearn00; any SQL, RLS or auth change stops for audit)
I0 Inventory and decisions (docs + ADRs only):
  - every screen of the family web app with its data calls (RPCs, tables) → docs/ios/parite.md;
  - every piece of business logic currently in Next server actions that iOS would have to duplicate → plan its move to SQL (separate PR, audit);
  - ADRs: layout (apps/ios, an OverlearnKit Swift package for API, models, i18n and tokens + the app target); minimum iOS version (propose 17, justify); iPhone + iPad; supabase-swift; state (@Observable + Swift Concurrency); parent lock and child mode on a device (Keychain flags mirroring the web cookies: child lock engaged, 30-min parent unlock); avatar asset format usable on both mobile platforms (SVG is not native in SwiftUI: propose vector PDF or server-rendered PNG); tests (Swift Testing + XCUITest); CI (path-filtered macOS job on GitHub Actions, since macOS minutes cost ~10x; move to Xcode Cloud once the paid Apple account exists).
I1 Foundation: Xcode project, tokens, fonts, i18n (fetch, cache, fallback, ICU), environment config (Recette URL and anon key in an xcconfig, not in Swift source), sign in / sign out, theme Automatique / Clair / Sombre, CI green.
I2 Parent: onboarding (consent + terms version + PIN), children create / edit / delete with the SQL child limit, "Qui joue ?", PIN lock and rate-limit messages, settings, in-app account deletion (App Store guideline 5.1.1(v)), subscription status read-only (no purchase).
I3 Child practice: home (exercise of the day, done state), series for the 3 types (record_attempt, skip on OL012, settled answer, explanation, end screen), positioning test, help page with tappable phone numbers, exit child mode → PIN.
I4 Reading: paginated text and lesson reader, reading comfort (size, spacing, font, speed) synced with the profile, word tap and "Écouter" with AVSpeechSynthesizer (on device, French voice), French typography helper ported.
I5 Progress and reward: progression (child_metrics, À revoir), badges, avatar editor and rendering, avatar message of the day.
I6 Quality pass: VoiceOver walkthrough, Dynamic Type XXL, iPad layouts, light and dark, simulator screenshots of every screen (iPhone SE, a large iPhone, iPad) under docs/screens/ios/, check on an older device, final privacy manifest.
I7 TestFlight and store file (the App Store Connect account exists — Ibrahima, 2026-12-09 — so this phase is no longer blocked; he signs in himself, no agent ever types an Apple credential, ADR 0054): bundle id, signing, internal TestFlight build, store listing draft, age rating questionnaire, privacy nutrition labels matching the manifest, review notes with a demo account. Public submission only after the legal texts are validated and the production Supabase project exists.
I8 (later, once prices are decided) In-app subscription: StoreKit 2 + RevenueCat, webhook into subscriptions server-side only, parental gate (PIN) before any purchase or external link.

EVERY iOS PR: simulator screenshots of the touched screens, light and dark, in the description (Claude audits from code + screenshots; it cannot run the simulator). Report in French: done / not done with the reason.

ANDROID (after iOS is validated: same phases A0–A8, do not start)
Kotlin + Jetpack Compose, Material 3 themed only from Tokens.kt (default palette replaced), supabase-kt, Keystore-backed storage for the session, Android TextToSpeech, Play Billing + RevenueCat, Data safety form, Families policy if listed for children. New personal Google Play developer accounts must run a closed test with 12 testers for 14 days before production: plan it with the pilot families.
