# Phase 1 — Web familles : les comptes (semaines S3–S5)

> Brief reçu d'Ibrahima le 2026-11-06. Reproduit ici tel quel (texte d'origine en
> anglais), puis commenté. À lire avec `CLAUDE.md` et `docs/brief-phase-0.md`.
> Avancement : `TACHES.md`.

## Numérotation des phases (corrigée le 2026-11-06)

| Phase | Périmètre                                                                                                                                   |
| ----- | ------------------------------------------------------------------------------------------------------------------------------------------- |
| 0     | Fondations (fait) : monorepo, tokens, i18n, schéma, RLS, pgTAP, CI                                                                          |
| **1** | **Comptes familles sur le web** : accueil public, authentification, consentement, profils enfants, code parental, espace parent, réglages** |
| 2     | Apprentissage : avatar, test de positionnement, exercices, textes, lecture dys, progression, badges, notifications, Stripe en mode test     |
| 3     | Panneau d'administration (contenu géré par Aïda), `tutor_leads`                                                                             |
| 4     | Tests et simulation                                                                                                                         |
| 5     | iOS natif (Swift / SwiftUI)                                                                                                                 |
| 7     | Android natif (Kotlin / Compose)                                                                                                            |

Tables reportées : `themes`, `media`, `attempts`, `student_badges`, `avatar_items`,
`avatar_messages`, `subscriptions` → **phase 2** ; `tutor_leads` → **phase 3**.
Voir `docs/plan-tables-restantes.md`.

---

## Texte original du brief

### 0. Numbering fix (do first)

Our plan's phases: 1 = family accounts (this brief), 2 = learning (avatar,
placement test, exercises, texts, dys reading, progress, badges, notifications,
Stripe in test mode), 3 = admin panel, 4 = tests & simulation, 5 = iOS,
7 = Android.

Update `TACHES.md` and `docs/plan-tables-restantes.md` accordingly: `themes`,
`media`, `attempts`, `student_badges`, `avatar_items`, `avatar_messages`,
`subscriptions` → phase 2; `tutor_leads` → phase 3.

Housekeeping: move Aïda's source files from the repo root to `docs/sources/`.

### 1. Scope (web, mobile-first responsive, neutral theme, every string from `ui_strings`)

1. **Public welcome page**: value proposition, sign up, sign in, language switch
   (active languages only).
2. **Auth** (Supabase Auth + `@supabase/ssr`): sign up, sign in, sign out,
   password reset. Email confirmation required. Local config: minimum password
   length 10.
3. **Consent gate**: after first sign-in, nothing is reachable until the parent
   accepts the terms and the privacy policy. Legal texts are versioned documents
   editable later by the admin (propose a `legal_documents` table: type, version,
   body JSONB per language, published_at; public read of published, admin write).
   A newly published version triggers re-consent. Consent rows reference the
   exact versions.
4. **Child profiles**: list, add (first name + level), edit, delete (with
   confirmation). Max children per account enforced in the DB (propose a number).
   "Who is playing?" picker.
5. **Parent PIN**: mandatory creation during onboarding; parent area and exiting
   child mode require the PIN; lockout message (OL001); change PIN. **Forgotten
   PIN**: reset only after a fresh password login (e.g. JWT issued < 5 min ago),
   enforced in a DB function. Write an ADR.
6. **Parent area** (behind PIN): children overview with empty states ("progress
   arrives soon").
7. **Settings**: display name, interface language, change password, change PIN,
   **delete account** (double confirmation + fresh login, calls `delete_account`,
   then signs out).
8. **Child mode shell**: minimal home with the child's first name and a
   placeholder; leaving it requires the PIN. The active child id is kept in a
   cookie only (no personal data in it).

### 2. Rules for this phase

- Next.js stays presentation only. Consent check, child limit, PIN rules =
  Postgres functions/triggers with RLS, explicit grants and pgTAP tests (same
  standard as phase 0).
- Server-side route protection (Next 16 `proxy.ts`), but RLS remains the real
  barrier.
- DB error codes mapped to `ui_strings` keys, never a raw error on screen.
- Accessible forms: labels, keyboard, `aria-live` errors, visible focus.
- Only strictly necessary auth cookies; no analytics. Confirm whether a cookie
  banner is then needed and document it.
- Everything stays local. Do not touch the remote Supabase project or Vercel
  without asking.

### 3. Quality

- Playwright end-to-end tests, run in CI against local Supabase: sign up →
  consent → child profile; PIN lockout and fresh-login reset; parent A cannot see
  parent B through the UI; account deletion removes everything.
- Screenshots of every screen at 375 px and 1280 px in `docs/screens/phase-1/`
  (for the audit).
- ADRs: consent versioning, PIN reset, active child selection.
- Update `TACHES.md`. Final report in French: what and why, how to test it by
  hand, test results, deviations.

---

## Décisions prises pour exécuter ce brief

| Sujet                             | Décision                                                                                     | Où c'est écrit                                            |
| --------------------------------- | -------------------------------------------------------------------------------------------- | --------------------------------------------------------- |
| Versionnement des CGU             | Table `legal_documents`, consentement lié aux versions exactes, republication ⇒ re-consentir | [ADR 0010](adr/0010-consentement-versionne.md)            |
| Code parental oublié              | Réinitialisation si la connexion par mot de passe a moins de 5 minutes (vérifié en base)     | [ADR 0011](adr/0011-reinitialisation-du-code-parental.md) |
| Enfant actif                      | Cookie signé contenant l'identifiant seul, `httpOnly`, sans donnée personnelle               | [ADR 0012](adr/0012-enfant-actif-cookie-signe.md)         |
| Bandeau cookies                   | **Non nécessaire** : cookies strictement nécessaires uniquement, aucun traceur               | [ADR 0013](adr/0013-pas-de-bandeau-cookies.md)            |
| Nombre maximal d'enfants          | **6**, lu dans `app_settings` (modifiable sans migration), appliqué par trigger              | [ADR 0014](adr/0014-limite-enfants-reglage.md)            |
| Longueur minimale du mot de passe | 10 caractères, réglé dans `supabase/config.toml`                                             | `supabase/config.toml`                                    |
