# Brief — iOS phase I2, parent area

> Written by Claude for Ibrahima (`CLAUDE.md`: a brief written by Claude says so
> at the top). Handed to one worker session on 2026-12-03, verbatim below.
> Orchestration rules: `docs/brief-orchestration.md`. Plan: `docs/plan-ios.md`.

## 0. What this PR is

Phase **I2** of `docs/plan-ios.md`: the **parent area** of the iOS family app,
in Swift only. One PR. No migration, no CI change, no third-party dependency.

Read first, in this order, and do not work from memory:

- `CLAUDE.md` (project rules — they apply to Swift exactly as to the web)
- `docs/plan-ios.md` (phase I2 line, and the NON-NEGOTIABLE section)
- `docs/ios/parite.md` sections 2, 3 and 6 (every screen below is specified
  there: what it reads, what it writes, which `ui_strings` prefixes)
- ADR 0045 to 0056, and above all **ADR 0050** (the three device flags) and
  **ADR 0055** (family deletions behind the parent code)
- `docs/ios/logique-a-deplacer.md` (what is already in the database, and what is
  not)
- the I1 code: `apps/ios/OverlearnKit/Sources/OverlearnKit/**` and
  `apps/ios/Overlearn/**`

Start from `origin/main` (a8ae51c). Branch:
`claude/ios-i2-espace-parent-993707` — it currently points at an I1 commit, so
reset it onto `origin/main` before you start. Never commit on `main`.

## 1. Screens to deliver

Each one is specified in `docs/ios/parite.md`. iOS calls the **same** SQL
functions and uses the **same** `ui_strings` keys as the web. Any difference
must be a written decision, not an oversight.

1. **Onboarding — consent** (`/bienvenue`): reads `legal_documents`
   (`doc_type, version, title`) and the consent versions from `account_state` to
   tell a first acceptance from a renewal; writes
   `record_consent(p_terms_version, p_privacy_version)`. Keys `consent.*`.
   This screen cannot be skipped: an account without a stored, timestamped
   consent must not exist (ADR 0010).
2. **Onboarding — parent code** (`/bienvenue/code`): `set_parent_pin(p_new_pin)`
   then open the parent area. Keys `onboarding.pin.*`, `pin.gate.wrong`.
   Numeric keypad, masked field, two fields compared. The `^[0-9]{4,6}$` check
   is comfort — the rule lives in the database; never present the client check
   as the rule.
3. **Onboarding — first child profile** (`/bienvenue/enfant`): reads
   `school_levels` (active levels), writes a `children` insert, then sets the
   active child if there is none. Keys `onboarding.firstChild.*`,
   `common.firstName`, `common.level`.
4. **"Qui joue ?"** (`/qui-joue`): reads `children_for_device()`. Addressed to
   the child: no sign-out, no management vocabulary. Choosing a profile writes
   the active-child flag, **closes the parent area**, engages the child-lock
   flag, and applies that child's theme. Keys `children.picker.*`,
   `nav.parentArea`.
5. **Parent home** (`/espace-parent`): reduced to navigation in this PR — see
   §6, deliberate deviation 1. Behind the parent code. Keys `parent.area.*`,
   `nav.childMode`.
6. **Children list** (`/espace-parent/enfants`): `children_for_device()` plus
   `children_count`, `max_children`, `can_add_child` from `account_state`.
   The app counts nothing itself. Keys `children.*`, `error.OL002`.
7. **New child** (`/espace-parent/enfants/nouveau`): `children` insert. The
   limit is the `children_limit_guard` trigger (OL002), not a screen check:
   show the error the database returns.
8. **Edit / delete a child** (`/espace-parent/enfants/[id]`): reads
   `child_for_device(p_child_id)`; updates `children`; deletes with
   `delete_child(p_child_id, p_pin)` — the parent code is **required** and the
   function returns `ok`, `wrong_pin` or `locked` (it does not raise, so the
   failure count survives). Explicit destructive confirmation; clear the local
   active-child flag if it was that child. Keys `children.edit.*`, `common.*`.
9. **Change the code** (`/espace-parent/code`):
   `set_parent_pin(p_new_pin, p_current_pin)`, then re-open the parent area and
   release the child lock. Keys `pin.change.*`, `error.OL001`.
10. **Code forgotten** (`/espace-parent/code/oublie`): reads
    `parent_pin_state()`; writes `reset_parent_pin(p_new_pin)`, which demands a
    sign-in less than five minutes old (OL004, ADR 0011). "Sign in again" means
    **destroy the session** (Keychain included) and return to the sign-in
    screen, keeping nothing. Keys `pin.reset.*`, `error.OL004`,
    `settings.delete.freshLogin`.
11. **The code gate** (`/espace-parent/verrou`): `verify_parent_pin(p_pin)`,
    which returns `ok` / `wrong` / `locked`. It appears in three different
    situations and must **say which one**; its exit is a named navigation
    destination, not a URL (`docs/ios/parite.md` §6 point 6). Keys `pin.gate.*`,
    `children.picker.title`, `error.OL001`.
12. **Account settings** (`/espace-parent/reglages`): display name and locale
    (`parents`), language list (`languages`), theme (Automatique / Clair /
    Sombre — already in I1), password change (`auth.updateUser`), and
    **account deletion in the app** (App Store 5.1.1(v)):
    `delete_account(p_parent_id, p_confirmation, p_pin)`. The confirmation word
    comes from `ui_strings` and **the database compares it** (OL068 if the
    expected word is too short): send what the parent typed, never compare it in
    Swift. Keys `settings.*`, `theme.*`, `auth.reset.update.confirm`,
    `pin.change.title`, `pin.gate.forgot`.
13. **Subscription, read only** (`/espace-parent/abonnement`): `access_state()`
    and `plans`. **No purchase button, no Stripe, no external link** (StoreKit
    is phase I8). Keys `billing.*`, `common.back`.

## 2. The device flags (ADR 0050) — the heart of this PR

Three **Keychain** entries, not one, no signature:
`fr.overlearn.child`, `fr.overlearn.unlocked`, `fr.overlearn.childLock`.
Attributes and payloads exactly as ADR 0050 states:
`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`, no shared access group, the
account id inside the payload, **never the child's first name**, and the
`unlocked` entry also stores a boot reference
(`ProcessInfo.processInfo.systemUptime` as of the write). A reboot, or a clock
that moved backwards, means **the lock is closed** and the code is asked again.
`UserDefaults` is excluded for these three. Theme and language stay in
`UserDefaults` — they open no door.

Sign-out, account deletion and account change **erase all three**. Entering
child mode **closes the parent area**. Do not reproduce the `/enfant/entrer`
detour: it is a Next.js constraint.

Also deliver, as ADR 0050 requires in I2, **`docs/ios/etats-d-appareil.md`**:
one table, `event → (active child, parent lock, child-mode marker)`, covering at
least password sign-in, password changed, code verified, code changed, code
reset, code created at onboarding, profile chosen, exit from child mode, active
profile deleted, sign-out, account deleted. Both platforms will test against it,
so write it as the specification, then make the Swift tests assert every row.

## 3. Architecture and constraints

- **No business rule in Swift.** Limits, consent, PIN attempts, freshness,
  access rights, deletions: all of it is already in Postgres. If a rule I2 needs
  turns out to live only in Next.js, **stop and report** — it becomes a separate
  SQL PR that stops for audit (`docs/plan-ios.md`). Do not write it in Swift and
  do not add a migration in this PR.
- **No `now()` in business logic**, and no client-side date arithmetic on
  business data: the server decides. The thirty-minute lock window is not
  business data (ADR 0050).
- **No UI text in Swift.** Everything through `Translator` and the keys above.
  If a key you need does not exist in
  `apps/ios/OverlearnKit/Sources/OverlearnKit/Resources/fallback.fr.json`,
  **list it in your report** — a new key is an `ui_strings` migration, so a
  separate PR. Never hard-code the text, never let a raw key reach the screen.
- **No colour, size, spacing or font literal.** `Tokens.swift`,
  `OverLearnTheme`, `OverLearnSpace`, `OverLearnTypography` only. Page
  background is the warm grey, never pure white. One coral accent per screen:
  the button that moves forward, and no other.
- **Data layer**: add an RPC gateway to `OverlearnKit` on the `PostgREST` module
  already pinned (ADR 0048 — no new dependency, no new module). Same shape as
  `AuthGateway`: a protocol plus one real implementation, so view models test
  without network. It needs the access token from the Auth client, which I1 does
  not expose — extend the gateway with a token provider rather than building a
  second auth client. RPC failures map through `OverlearnErrorKeys` (OL001,
  OL002, OL004, OL067, OL068 and the rest); register any error code you touch
  that is missing there.
- **Nothing cached but texts and tokens.** The family side of the web is
  `force-dynamic`; mirror it — no business cache, re-read on display.
- `children` carries a staff read policy (`children_select_staff`): always read
  through `children_for_device()` / `child_for_device()`, never a bare table
  select. This is not decoration — a staff-and-family account would otherwise
  see every child in the product.
- `@Observable` + Swift Concurrency, Swift 6 strict concurrency, iOS 17
  minimum, iPhone **and** iPad (ADR 0046, 0047, 0049).
- Target structure changes go through `apps/ios/project.yml` (XcodeGen), then
  regenerate and commit the `.xcodeproj` — never edit the `.pbxproj`.
- **`PrivacyInfo.xcprivacy`**: add `NSPrivacyAccessedAPICategorySystemBootTime`
  with reason `35F9.1`, as the manifest's own comment already requires for I2.
  Forgetting it means a rejected submission.
- **Accessibility**: Dynamic Type up to the largest sizes, VoiceOver labels on
  every control, 44 pt targets, AA contrast light and dark, the charter's dys
  rules (no justified text, no italics, no all-caps).

## 4. Tests and evidence

- `pnpm ios:test` (`swift test` on `OverlearnKit`): unit tests for the device
  flags' **logic** — expiry, account mismatch, reboot, clock moved backwards,
  every row of `etats-d-appareil.md` — and for the RPC gateway's decoding and
  error mapping, against a fake. Do **not** try to exercise the real Keychain in
  `swift test`: a data-protection Keychain item needs an entitlement the test
  host does not have. Put the store behind a protocol, test the logic there, and
  exercise the real Keychain in the simulator suite.
- `xcodebuild test` on the simulator: XCUITest over onboarding, the code gate, a
  child created then deleted, and sign-out clearing the flags. Paste the output
  **ending with `** TEST SUCCEEDED **`** in the PR description.
- `pnpm verify` must pass (it runs the "nothing hard-coded" barriers and
  `pnpm ios:sync`).
- **Screenshots**, light and dark, for every screen above: iPhone SE, a large
  iPhone, and iPad. Commit them under `docs/screens/ios/` and reference them in
  the PR description. The audit reads code and screenshots; it cannot run the
  simulator.
- The PR stays **draft** while you run the full suite locally and paste the
  results. Mark it ready only at the end: that single run is what the free
  Actions quota pays for.

## 5. Human gates — stop and ask, never work around

Passwords, PINs, MFA codes, GitHub secrets; anything created at a third party
(App Store Connect, the bundle id, Apple accounts, Vercel, Supabase projects,
Stripe, domains); anything paid; production; and any CI failure you cannot
explain. Also out of this PR by decision: APNs or push notifications, Face ID /
Touch ID, StoreKit or any purchase, universal links **implemented** (they need a
paid account and a domain — write the plan in `docs/ios/etats-d-appareil.md` or
a short ADR, configure nothing), any new SDK, any CI/workflow edit.

## 6. Deliberate deviations from the web, to state in the PR description

1. **The parent home carries no metrics in this PR.** The web dashboard makes
   five reads per child (`child_metrics`, `child_streak`, badges, last activity,
   avatar). Badges, avatar and progress are phase I5, and the synthesis view
   (`docs/ios/logique-a-deplacer.md`, lot S3, PR F) is not merged. The iOS home
   is therefore navigation only: children, code, settings, subscription, and
   "child mode". Say so in the PR.
2. **Parent-side child progress** (`/espace-parent/enfants/[id]/progres`) is
   **not** in this PR, for the same reason, and because the answer-by-answer
   detail stays closed while `attempts_parent_visibility` is `aggregate`. It
   lands with I5.
3. **Notifications** (`/espace-parent/messages`) are not in this PR: in-app is
   the only channel, and the screen belongs with the content that feeds it.
   No APNs, ever, without a product decision.

## 7. Report (French, short)

What a parent can now do, the evidence (test counts, the `** TEST SUCCEEDED **`
line, screenshot paths), **every point of this brief not delivered and why**,
any `ui_strings` key found missing, and anything you had to stop on. No long
logs: summarise.
