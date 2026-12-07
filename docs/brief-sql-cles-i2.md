# Brief — seed the six `ui_strings` keys phase I2 needs

> Written by Claude for Ibrahima. Decided on 2026-12-07: Ibrahima's rule for
> this unit is **everything goes in as a draft, nothing hard-coded**; Aïda will
> give her corrections when he shows her the screens, and she will make them
> herself in the admin, with no deploy. Orchestration:
> `docs/brief-orchestration.md`.
> **Queued behind PR #41 (iOS I2)**: one worker at a time. Start only once #41
> is merged, because step 3 below regenerates a file that #41 also carries.

## 0. Why this exists

Phase I2 wired six `ui_strings` keys that do not exist in the database. The
screens call them already, which is correct — the brief forbade inventing a key
or hard-coding a fallback. They are listed, with the reason for each, in
`docs/ios/i2-cles-manquantes.md` (read it first).

**The urgency is not cosmetic.** `Translator.callAsFunction` returns `""` for a
key it cannot find — not the key itself. So today those six places render
**blank**, not visibly broken. The licences screen in particular would be an
empty page, and the four bundled fonts are under the SIL Open Font License,
which requires its text to travel with them: an invisible gap there is a licence
breach nobody would notice. That is the whole reason this unit exists rather
than waiting for Aïda.

Note for whoever reads `i2-cles-manquantes.md`: its claim that « le traducteur
rend la clé brute, ce qui se voit tout de suite à l'écran » is **wrong** — see
above. Correct that sentence in the same PR; a document that misstates the
failure mode is worse than no document.

## 1. What to deliver

One migration, one `pnpm i18n:pull`, nothing else.

1. **A migration** in `supabase/migrations/`, timestamped later than every
   existing one, inserting the six keys in `fr` into `public.ui_strings`
   (`key, lang, value, context`), with the French below. Follow the house style
   of `20261125100000_ui_strings_theme_and_preview.sql`: plain `insert`, a
   `context` on every row saying what the key is for (that column is what Aïda
   reads, and it is never displayed), and a header comment explaining why these
   six exist.
   - **No `on conflict do update`.** These are new keys, so a plain insert is
     right, and it is also the rule: a migration must never overwrite a value
     Aïda has edited. If a key somehow already exists, the migration failing is
     the correct outcome — it means someone typed it in the admin and the text
     to keep is theirs, not ours.
   - `en` is **not** required: the default language is `fr` and a missing
     translation falls back to French. Do not invent English.
2. **The six rows**, French exactly as follows — these are drafts for Aïda, and
   two of them carry constraints that must survive any rewording:

   | Key | Context for Aïda | French |
   | --- | --- | --- |
   | `licences.menu` | Réglages, la ligne qui mène à l'écran des licences | Licences des polices |
   | `licences.title` | Titre de l'écran des licences | Licences des polices |
   | `licences.intro` | Chapeau de l'écran des licences, sous le titre | Les polices de l'application sont publiées sous licence libre SIL Open Font License. Leur texte est reproduit ici, comme la licence l'exige. |
   | `billing.ios.readOnly` | Abonnement sur iOS, sous le statut — aucun lien, aucun prix, aucun bouton | L'abonnement se gère depuis le site, sur un ordinateur ou le navigateur du téléphone. Cet écran montre où en est le vôtre. |
   | `staff.onWeb.title` | Titre affiché quand un compte de l'équipe se connecte dans l'application famille | Ce compte s'utilise sur le site |
   | `staff.onWeb.body` | Texte sous ce titre — le ton compte, ce n'est pas une erreur de la personne | L'administration d'Over'Learn n'existe pas dans l'application. Connectez-vous sur le site avec ce compte ; l'application est faite pour les comptes parents. |

   Two things are not editorial preferences and must be said in the migration's
   comments, so that a later rewording does not undo them:
   - **`billing.ios.readOnly` carries no link, no price and no button.**
     App Store rule 3.1.1 forbids steering to an outside payment for content
     used in the app. Stating that the subscription is managed on the site is
     factual and allowed; a URL, a price or a button would get the submission
     refused. In-app purchase is phase I8.
   - **The three `licences.*` keys are an obligation**, not a convenience
     (ADR 0052, SIL OFL). The intro must say why the screen exists, without
     legal jargon: a parent who lands on it must not think something broke.
   - Note the project's spelling: **Over'Learn**, capital L. The draft in
     `i2-cles-manquantes.md` writes « Over'learn » — fix it here.
   - Straight apostrophes (`'`), as the rest of the corpus uses. Do not
     introduce typographic ones.
3. **Regenerate the French fallback**: `pnpm i18n:pull`, which writes
   `packages/i18n/fallback.fr.json` **and** the iOS copy
   `apps/ios/OverlearnKit/Sources/OverlearnKit/Resources/Resources/fallback.fr.json`
   — check the real path in `scripts/check-ios-sync.mjs`. Both copies are
   generated: never edit either by hand, and commit both. `pnpm ios:sync` must
   pass.
4. Correct the one wrong sentence in `docs/ios/i2-cles-manquantes.md` (§0
   above), and add a line saying the keys are now seeded as drafts and that
   Aïda's corrections happen in the admin, with no migration and no deploy.

## 2. What this unit must not do

No change to any screen, Swift or TypeScript. No new key beyond the six. No
`en` rows. No edit to a merged migration. No `on conflict`. No hard-coded
fallback text anywhere in code — that is the defect this unit exists to avoid.

## 3. Tests and evidence

- `supabase db reset` (or the project's usual local apply) so the migration runs
  on a fresh database, and the pgTAP suite stays green; paste the tail.
- `pnpm i18n:pull` then `git diff --stat` on the two fallback files, and
  `pnpm ios:sync` green.
- `pnpm verify` green.
- A query showing the six rows present, with their `context`.
- Draft PR; mark it ready only at the end — one GitHub run.

## 4. Report (French, short)

The six keys in the database, the two regenerated fallbacks, what Aïda now sees
in the admin and what she can change without anyone deploying, plus anything in
this brief not delivered and why.
