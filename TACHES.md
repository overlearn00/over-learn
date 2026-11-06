# Over'Learn — Tâches

## En cours

- [ ] **Phase 0 — vérification base de données bloquée par Docker.**
      Le démon Docker ne répond plus (`docker ps` reste muet), donc
      `supabase db reset`, `supabase test db`, `pnpm db:types` et `pnpm i18n:pull`
      n'ont pas pu tourner. Tout le code est écrit ; il reste à l'exécuter.
      → Redémarrer Docker Desktop, puis :
      `supabase start && pnpm db:reset && pnpm db:test && pnpm db:types && pnpm i18n:pull`

## Fait

- [x] 2026-11-05 — Lecture des documents produit, rédaction de `CLAUDE.md`,
      `docs/brief-phase-0.md` et `TACHES.md`
- [x] 2026-11-06 — **A. Monorepo** : pnpm workspaces + Turborepo, `apps/web`,
      `packages/{design-tokens,i18n,db,config}`, prettier, git initialisé
- [x] 2026-11-06 — **B. Design tokens** : `tokens.json` en 3 couches, générateurs
      CSS (Tailwind v4, palette par défaut supprimée) / TS / Swift / Kotlin,
      contrôle de contraste **30 paires AA conformes** en clair et sombre
- [x] 2026-11-06 — **C. i18n** : `locale`/`format`/`strings`/`load`, repli en
      cascade (langue → fr base → fr embarqué), `Intl`, RTL via `getDirection`
- [x] 2026-11-06 — **D. Schéma** : 13 tables, RLS deny par défaut, privilèges
      au niveau colonne, `app_now()`, `delete_account()`, triggers _(écrit, pas
      encore appliqué)_
- [x] 2026-11-06 — **E. Tests pgTAP** : 5 fichiers, 29 assertions dont les
      tentatives d'accès interdit _(écrit, pas encore exécuté)_
- [x] 2026-11-06 — **F. Auth** : trigger de création de parent, rôles staff,
      seed avec 4 comptes de démonstration _(écrit, pas encore appliqué)_
- [x] 2026-11-06 — **G. Page de preuve** : `/foundations` (et non `/_foundations` :
      un dossier préfixé `_` est privé dans l'App Router et n'est pas routé)
- [x] 2026-11-06 — **H. CI** : deux jobs GitHub Actions, barrières anti-dur,
      dérive des sorties générées, pgTAP
- [x] 2026-11-06 — **I. Docs** : README, `.env.example`, 7 ADR
- [x] 2026-11-06 — Chaîne locale verte : `pnpm verify` (tokens, contraste,
      barrières, format, lint, typecheck, build)

## À faire (après déblocage de Docker)

- [ ] Appliquer migrations + seed, exécuter les tests pgTAP
- [ ] Régénérer `database.types.ts` et `fallback.fr.json` (aujourd'hui `{}`)
- [ ] Ouvrir `/foundations` et constater les 4 preuves (tokens, textes, heure
      décalée, cloisonnement RLS)
- [ ] Vérifier à la main qu'une couleur en dur, un texte dans le JSX et une
      table sans RLS font bien **échouer** la CI
- [ ] Premier commit (rien n'est committé pour l'instant)

## Décisions à trancher

- [ ] Niveaux du MVP : CP→Terminale (pitch) ou 4e/3e d'abord (doc MVP) ?
      _Le seed active 6e→3e ; ouvrir un niveau = passer `is_active` à true._
- [ ] Compréhension écrite en anglais dès le MVP ou plus tard ?
- [ ] Tuteurs repoussés après la phase 100 % exercices ?
- [ ] Technique de lecture à voix haute
- [ ] Nom et dépôt de marque
- [ ] Parrainage / tirage au sort : MVP ou V2 ?
- [ ] Région Supabase : Francfort ou Paris
- [ ] Police `Atkinson Hyperlegible` (libre, pensée pour la basse vision) :
      à valider avec l'orthophoniste, ou remplacer par une police dys dédiée

## Idées

- (vide)
