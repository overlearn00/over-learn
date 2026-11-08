# Design v2 master plan — web-first, everything deployed (Ibrahima's decisions)

Save verbatim as docs/plan-design-v2.md. Execute the phases IN ORDER, one PR per phase, French summary per PR listing anything not delivered. Keep all CLAUDE.md rules (Aïda's charter, tokens, Fraunces/Lexend, one coral accent per screen, dys rules, AA, RTL-safe, no hard-coded text, rules in Postgres).

Merge policy: phases B, C, D, E, G (UI only, no migration): merge yourself once CI is green, then continue. Phases A and F, and ANY PR containing a migration or touching auth/RLS/service role: stop and wait for the audit.

Environment decision: the current Vercel project + Supabase Paris project become the "recette" (staging/demo) environment at https://over-learn.vercel.app. No real families yet. A separate production project will be created later for the real launch. Public sign-up stays OFF; visitors use the demo mode; staff and test families are invited from the admin. Simulation stays off in production.

## A — Deployment pipeline and admin online (stop for audit)

1. Diagnose why main is not live since 2026-11-07 (Vercel build logs) and fix it (OVERLEARN_COOKIE_SECRET and every required env var on Vercel; document them in docs/environnements.md).
2. Apply all missing migrations to the remote project.
3. Pipeline in GitHub Actions on push to main: CI → `supabase db push` to the remote → deploy to Vercel production (disable Vercel's own auto-deploy so the DB is always migrated before the app). Secrets (SUPABASE_ACCESS_TOKEN, SUPABASE_DB_PASSWORD, VERCEL_TOKEN, ids): guide me step by step to create them and add them in GitHub myself; never print or store them.
4. Bootstrap me as first admin on the remote (one-off SQL, documented in docs/premier-admin.md), MFA at /admin/securite.
5. Staff invitations from /admin/equipe: email invite (Supabase auth admin invite, server-side only), choose the role, the invited person sets a password then enrols MFA. Custom SMTP: propose Brevo (EU), I will create the account; document the setup.
6. Load the demo content on the remote (is_demo, deletable from the admin), not the demo accounts.
   Done when: I sign in at https://over-learn.vercel.app/admin with MFA and see content.

## B — Visual foundations

Breakpoints 375/768/1024/1440; container max 1200 px, 12-col grid; spacing 4/8 scale; type scale with clamp(); max text 65ch; shadow and radius tokens. lucide-react icons (ISC licence) on every button/nav item that needs one. Header: logo once, compact language dropdown (globe, switches on select, no "Enregistrer"), account menu. App shells: child (bottom tab bar on mobile → indigo sidebar ≥1024), parent, admin (grouped sidebar with icons, filtered by role, top bar with user/role/MFA status). No control ever under a fixed bar.

## C — Public site

Landing: nav (Comment ça marche, Parents, Établissements, Tarifs, Connexion, coral "Créer un compte" shown only if sign-up is open, else "Essayer la démo"); split hero with Fraunces headline, CTAs and a phone frame showing the real child home + original illustrated avatar; 3 promises with icons; how it works in 3 steps; an interactive sample reformulation question; parents section; schools & local authorities section (from Aïda's Pitch in docs/sources); pricing from settings; FAQ; indigo footer. /etablissements page. Auth pages: desktop split layout with brand panel. **Demo mode** "Essayer la démo": child home, one exercise with explanation, one reading, on static fixtures, no auth, no DB writes, labelled "Démo", controlled by a setting.

## D — Child app (desktop + mobile)

Home (two columns on desktop with a right rail: avatar, streak, badges); exercise in focus layout (progress bar, big answer cards ≥56 px, keys 1–4, coral Valider, feedback panel with state colors + avatar + explanation, Suivant); reading (centered reading column on desktop, toolbar); library, progress, badges, avatar editor (improved provisional avatar: round shapes, 8 skin tones, outfit palettes), settings. "Changer d'enfant"/"Sortir du mode enfant" in the profile menu. Mobile keeps the wireframe layouts.

## E — Parent area

Dashboard: one card per child (subject progress rings, streak, last activity, recent badges); PIN screen with context; settings; subscription page; empty states with original SVG illustrations.

## F — Complete admin (stop for audit)

Dashboard: KPI tiles, coverage matrix subject × level with gaps, quick actions, recent activity from the audit log. Every management screen polished as proper tables (headers, status pills, filters, search, row actions, empty states) and forms: exercises, texts, lessons, import, images, subjects, levels, themes, badges, avatar items, avatar messages, interface texts, legal documents, settings, team (invite/role/remove), families, audit log, security, simulation. **Public site content managed from the admin**: landing and /etablissements copy (ui_strings grouped by page), FAQ items (translatable, ordered table), hero visual from media, pricing from settings. Done when Aïda can change any text, content or setting without a developer.

## G — Final check

Playwright full-page screenshots of every screen at 375, 768, 1280, 1440 in docs/screens/design-v2/ (delete stale design-v1 duplicates); test that nothing overflows at 320 px; Lighthouse accessibility ≥ 95 on landing, child home, exercise, parent area; docs/demo.md with a 5-minute demo script on the live site.

Marketing copy is provisional, in ui_strings, flagged "à valider par Aïda". Original SVG only (no stock photos, no third-party characters or brands). Watch GitHub Actions minutes (private repo quota): skip the e2e job on docs-only changes.
