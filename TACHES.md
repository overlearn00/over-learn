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
- [x] 2026-11-06 — **Audit de sécurité traité** : `EXECUTE` repris à `anon`
      (il pouvait appeler `delete_account`), privilèges par défaut coupés,
      `app_now` vérifie l'appelant, dernier administrateur protégé —
      **41 tests pgTAP** au vert
- [x] 2026-11-06 — CI : actions mises à jour (checkout v7, setup-node v7,
      pnpm v6, supabase v3), `@types/node` dans `packages/db`, clés lues
      depuis `supabase status -o env`
- [x] 2026-11-06 — Document de référence rétabli : le Pitch, **CP→Terminale**,
      les douze niveaux actifs
- [x] 2026-11-06 — **Contournement du verrou fermé** : `set_parent_pin` rend
      `ok` ou `wrong_current_pin` au lieu de lever une exception, qui annulait
      l'échec enregistré — **87 tests pgTAP**, preuve aussi par l'API REST
- [x] 2026-11-06 — **Code parental durci** : `pin_hash` n'est plus lisible
      (privilèges de colonne), changer le code exige le code actuel,
      cinq échecs verrouillent quinze minutes sur l'heure applicative,
      contrôle de dérive du schéma appliqué par la base — **79 tests pgTAP**
- [x] 2026-11-06 — **Point 4 de l'audit livré** : contenu d'exercice en
      `content` JSONB validé par schéma JSON versionné (`pg_jsonschema`,
      `packages/content-schema`), `schema_version`, `is_demo`, `publish_at`,
      statut `archived`, `content_revisions` et son trigger, avatar et
      préférences de lecture sur `children`, code parental haché sur `parents`,
      `delete_demo_content()` — **67 tests pgTAP**

## À faire — phase 1 (plan daté : docs/plan-tables-restantes.md)

- [ ] Tables restantes : `themes`, `media`, `attempts`, `student_badges`,
      `avatar_items`, `avatar_messages` (phase 1), `subscriptions` et
      `tutor_leads` (phase 2) — chacune avec l'écran qui l'utilise
- [ ] Décisions préalables : ce que mesure `attempts`, le protocole d'alerte
      des `avatar_messages` (mineurs en détresse), la liste réelle des thèmes

## À faire — mise en ligne

- [ ] Appliquer les migrations sur le projet distant Paris (`supabase link` puis
      `supabase db push`) — **sans le seed** : les comptes de démonstration
      n'ont rien à faire sur une base distante
- [ ] Donner au CLI Supabase l'accès au projet `over-learn` (il est authentifié
      sur le compte perso d'Ibrahima, qui ne voit pas ce projet)
- [ ] Déploiement Vercel
- [ ] Lancer la CI sur GitHub et constater qu'elle passe

## Décisions à trancher

- [x] ~~Niveaux du MVP~~ — **tranché le 2026-11-06 : CP→Terminale**, le Pitch
      fait référence. Les douze niveaux sont actifs dans le contenu de démo ;
      fermer un niveau reste une écriture sur `is_active`, sans migration.
- [ ] Compréhension écrite en anglais dès le MVP ou plus tard ?
- [ ] Tuteurs repoussés après la phase 100 % exercices ?
- [x] ~~Technique de lecture à voix haute~~ — **tranché le 2026-11-06** :
      synthèse vocale du terminal (Web Speech API sur le web, TTS natif sur
      iOS et Android). Aucun fichier audio, aucun envoi à un tiers.
- [ ] Nom et dépôt de marque
- [ ] Parrainage / tirage au sort : MVP ou V2 ?
- [ ] Région Supabase : Francfort ou Paris
- [ ] Police `Atkinson Hyperlegible` (libre, pensée pour la basse vision) :
      à valider avec l'orthophoniste, ou remplacer par une police dys dédiée

## Idées

- (vide)
