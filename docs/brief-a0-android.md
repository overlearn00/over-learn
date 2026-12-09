# Brief A0 — inventaire Android et décisions d'architecture

> **Brief rédigé par Claude**, par la session de pilotage, et non par Ibrahima.
> Il est recopié ici **mot pour mot** avant d'écrire une ligne, comme l'exige
> `CLAUDE.md`. Les mots d'Ibrahima qui ouvrent le plan Android sont, eux, dans
> `docs/plan-android.md`, section « Ce qu'Ibrahima a demandé, mot pour mot ».

## Contexte transmis à la session A0, verbatim

> Over'Learn is a French educational app for pupils (CP→Terminale), in French, in
> three subjects. One backend for every client: a Supabase project in the EU —
> Postgres, Auth, Storage, Edge Functions. The web app is Next.js on Vercel and is
> live. A native iOS app (SwiftUI) is being built under `apps/ios`, with a Swift
> package `apps/ios/OverlearnKit` holding the API client, models, i18n and tokens;
> its phases I0 (inventory and ADRs), I1 (foundation) and I2 (parent space) are
> merged, and I3 (child practice) is in flight in another session right now.
> Android is the third client and starts with you.
>
> Read `CLAUDE.md` at the repository root first — it is binding, not advice — then
> `docs/plan-android.md`, which is your plan and holds Ibrahima's own words.
>
> What matters most, and what the whole architecture rests on: **business logic
> lives in Postgres** (SQL functions, RLS, triggers) or in Edge Functions, never
> in a client. Three clients share one backend, so a rule written in Kotlin would
> apply to one client out of three. Android calls and displays. No migration ever
> comes out of Android work: a need the database does not cover stops the lot and
> goes back to Ibrahima.
>
> The other rules that bind every client: no hardcoded interface text (everything
> comes from the `ui_strings` table, with a generated French fallback), no
> hardcoded colour or arbitrary size (everything comes from
> `packages/design-tokens`, which already generates `Tokens.kt`), a dys-friendly
> charter (no justified text, no italics, no capitals in application code, body
> text at least 16 sp, one accent colour per screen), and child data limited to a
> first name and a school level. No analytics, no ads, no trackers, ever.
>
> Everything goes through a pull request; nobody pushes to `main`; merge commits
> are authored by the `overlearn00` GitHub account, and `gh` is already logged in
> as it. Nothing is wired up at a third party — no Google Play account, no
> repository, no domain — without Ibrahima's written agreement, even when an ADR
> says to do it: an ADR records a decision, it does not take it.
>
> Ibrahima is a self-taught developer and is asleep. Reports are written in
> French, short, and every report also lists what was not delivered and why.

## La tâche, verbatim

> Deliver **A0** — the Android inventory and its architecture decisions.
> **Documentation and ADRs only: no Gradle project, no SDK, no emulator, no
> build.** That is deliberate, so this lot costs nothing in disk or battery while
> Ibrahima sleeps.
>
> **Read first:** `CLAUDE.md`, `docs/plan-android.md` (your plan),
> `docs/plan-ios.md` (the phases Android mirrors), `docs/ios/parite.md` (the 35
> web screens with the exact RPCs and tables each one calls, and the seven that
> are out of scope — this document serves both platforms, do not write an Android
> copy of it), and the ADRs `docs/adr/0054` to `docs/adr/0066`, which hold the iOS
> decisions you either reuse or deliberately depart from.
>
> **Write, in `docs/adr/`, one file per decision, numbered from 0067** (0060 is
> already duplicated in the tree — check what exists before you number):
>
> 1. **Repository layout**: `apps/android`, plus a shared module for the API
>    client, models, i18n and tokens — the Kotlin counterpart of `OverlearnKit`.
>    Say what goes in which module and why.
> 2. **Minimum Android version**: propose API 26 and justify it with the device
>    share among the families this app targets, not with a general preference.
> 3. **`supabase-kt`**: the version, and what differs from `supabase-swift` as iOS
>    uses it — session refresh, error shapes, PostgREST error codes (`OL004`,
>    `OL010`, `OL012`, `OL068`, `OL069` and the others) reaching Kotlin.
> 4. **State and concurrency**: Compose plus `ViewModel` plus coroutines, and
>    where the session lives.
> 5. **Session storage**: Keystore and `EncryptedSharedPreferences`, against the
>    iOS Keychain. Say explicitly what happens to a token when the app is
>    reinstalled, and what the activity lifecycle changes compared with iOS.
> 6. **Parental lock and child mode on one device**: the two markers the web keeps
>    in cookies — a thirty-minute parent unlock, and a "child mode engaged" flag —
>    signed and bound to the account. Say how the system back button must behave
>    in child mode, because that has no iOS equivalent.
> 7. **Tests**: JUnit 5 and Compose UI tests, and what replaces the XCUITest
>    screenshot pass.
> 8. **CI**: a path-filtered Android job on GitHub Actions, on a Linux runner,
>    with the Gradle cache in place from day one. Read `.github/workflows/ci.yml`
>    and say where the job hooks in, without writing it yet.
>
> Do **not** re-decide the avatar asset format: I0 settled it for both platforms,
> and Android follows.
>
> **Also write `docs/android/depart.md`**: what differs on Android from the iOS
> port, screen by screen, using the screens of `docs/ios/parite.md` — system back,
> activity lifecycle, permissions, `TextToSpeech` against `AVSpeechSynthesizer`,
> TalkBack against VoiceOver, and the Data safety form Google requires, filled
> from what the app really collects (a first name and a school level, nothing
> else).
>
> **Done means:** every ADR above exists and is readable by someone who was not
> here, each one saying what was decided *and why the other option was refused*;
> `docs/android/depart.md` exists; `pnpm format:check` is green; one pull request,
> CI green, merged as `overlearn00`; and a short French report naming every point
> not delivered with its reason.
>
> **Then stop and wait.** I audit A0, and I send you A1 as a message in this same
> session — do not open another one, and do not start A1 on your own. Before A1
> you will check `df -h /System/Volumes/Data`, and you will install nothing heavy
> — SDK, emulator, Android Studio — without Ibrahima's explicit agreement; under
> 30 GB free, stop and say so.

## Ce qui a été livré, et les deux écarts assumés

Les huit ADR demandées existent, numérotées **0067 à 0074**, plus
`docs/android/depart.md`. Deux points du brief ont été **tranchés autrement**, et
chaque écart est écrit en tête de l'ADR concernée :

1. **`EncryptedSharedPreferences` est refusé**
   ([ADR 0071](adr/0071-stockage-de-session-android.md)) : la bibliothèque est
   dépréciée, sans version suivante annoncée, et c'est elle qui porterait
   l'authentification. Le `Keystore` reste ; le reste est remplacé par
   AES-256-GCM derrière une interface d'un seul fichier.
2. **Les drapeaux d'appareil ne sont pas signés**
   ([ADR 0072](adr/0072-verrou-parental-et-mode-enfant-android.md)) : ils sont
   bien **liés au compte**, comme demandé, mais la signature a été refusée par
   [ADR 0050](adr/0050-verrou-parental-et-mode-enfant-sur-un-appareil.md) avec un
   argument qui vaut identiquement ici — sur un appareil, la clé serait à côté de
   ce qu'elle protège.

Et une **question posée, non tranchée** : le marqueur de CI
([ADR 0074](adr/0074-ci-android-job-filtre-sur-linux.md), point 5) ne peut pas
accueillir le job Android sous sa règle actuelle sans devenir inutilisable.
L'assouplir amenderait
[ADR 0056](adr/0056-ne-pas-reverifier-un-arbre-deja-verifie.md), ce qui ne se
glisse pas dans un lot : la question est pour Ibrahima.
