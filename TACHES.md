# Over'Learn — Tâches

## En cours

- [ ] **Phase 0 terminée et vérifiée.** Prochaine étape à décider avec Ibrahima :
      phase 1 (premiers écrans) ou mise en ligne (migrations vers le projet Paris + Vercel).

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
- [x] 2026-11-06 — Docker redémarré, base locale montée : 7 migrations + seed
      appliqués sans erreur
- [x] 2026-11-06 — **30 tests pgTAP au vert**, dont 3 corrections de tests faux
      (anonyme refusé par les privilèges et non par la RLS ; comptages pollués
      par le seed ; écriture RLS sans effet plutôt qu'en erreur)
- [x] 2026-11-06 — `database.types.ts` (408 lignes) et `fallback.fr.json`
      (21 textes) générés depuis la base
- [x] 2026-11-06 — **Page `/foundations` vérifiée** : heure décalée de 2 jours,
      famille A 2 enfants / famille B 1 enfant / lecture croisée 0 / anonyme 0,
      3 exercices publiés et 0 brouillon, repli français en page anglaise
- [x] 2026-11-06 — Barrières prouvées : couleur, `px` et texte en dur font
      échouer `pnpm guards` et `pnpm lint`
- [x] 2026-11-06 — Projet Supabase distant `over-learn` créé (Paris, eu-west-3,
      ref `rpqlcqtzoeqyaajoxlrz`) et dépôt privé `overlearn00/over-learn` poussé
- [x] 2026-11-06 — Correction : `.env.local` vit dans `apps/web/`, pas à la
      racine — Next.js lit les variables depuis le dossier de l'app

## À faire

- [ ] Appliquer les migrations sur le projet distant Paris (`supabase link` puis
      `supabase db push`) — **sans le seed** : les comptes de démonstration
      n'ont rien à faire sur une base distante
- [ ] Donner au CLI Supabase l'accès au projet `over-learn` (il est authentifié
      sur le compte perso d'Ibrahima, qui ne voit pas ce projet)
- [ ] Déploiement Vercel
- [ ] Lancer la CI sur GitHub et constater qu'elle passe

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
