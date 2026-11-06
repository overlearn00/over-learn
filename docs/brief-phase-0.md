# Over'Learn — Brief Phase 0 (Fondations)

> Rédigé le 2026-11-05 à partir de : contexte produit donné par Ibrahima, `docs/sources/Fonctionnalités MVP de l'app.pdf`, `docs/sources/Parcours.pdf`, `docs/sources/Pitch.docx`.
> **Statut : à valider par Ibrahima avant exécution.**

## 0. Ce qu'est la phase 0

Phase 0 = les fondations techniques sur lesquelles tourneront les 3 clients (web, iOS, Android).
**Aucun écran de fonctionnalité.** Pas d'avatar, pas d'exercice jouable, pas de réservation de tuteur, pas de paiement.

Le seul écran produit est une **page de preuve** (`/foundations`) dont le seul rôle est de démontrer que la plomberie marche : les tokens s'appliquent, les textes viennent de la base, la langue bascule, `app_now()` répond, un enfant n'est visible que par son parent.

**Pourquoi commencer par là.** Les règles non négociables (rien en dur, RLS partout, temps simulable) sont des choses qu'on ne peut pas ajouter après coup : si un seul écran contient une couleur en dur ou un `now()`, la règle est déjà morte et on la paiera 3 fois (web + iOS + Android). On pose donc les contraintes d'abord, et on les rend **vérifiables par la CI**, pas par la discipline.

## 1. Périmètre technique

- **Monorepo** pnpm + Turborepo, TypeScript strict.
- **Web** : Next.js (App Router) sur Vercel.
- **Backend unique** : Supabase (Postgres + Auth + Storage + Edge Functions), **région EU** (Francfort ou Paris).
- **Règles métier en Postgres** (fonctions SQL, RLS, triggers) ou Edge Functions. Jamais dans Next.js.

## 2. Livrables

### A. Monorepo

```
over-learn/
├─ apps/
│  └─ web/                   # Next.js : landing + app familles + admin (plus tard)
├─ packages/
│  ├─ design-tokens/         # tokens.json = source unique + générateurs
│  ├─ i18n/                  # chargement ui_strings, fallback fr, formatage locale
│  ├─ db/                    # types TS générés depuis Postgres + factories de clients
│  └─ config/                # tsconfig / eslint / prettier partagés
├─ supabase/
│  ├─ migrations/            # SQL versionné, une migration = un fichier horodaté
│  ├─ functions/             # Edge Functions
│  └─ seed.sql               # contenu de démo
├─ docs/
│  ├─ brief-phase-0.md
│  └─ adr/                   # décisions d'architecture, une par fichier
├─ CLAUDE.md
└─ TACHES.md
```

**Pourquoi un monorepo** : `design-tokens` et `i18n` doivent être exportables vers Swift et Kotlin. Un seul dépôt = une seule version de vérité, et un changement de token se propage en un commit au lieu de trois.

**Pourquoi `packages/db` séparé de `apps/web`** : iOS et Android n'importeront pas le code TypeScript, mais ils liront le **même schéma**. Le package force à écrire les requêtes contre le schéma, pas contre des helpers Next.js.

### B. Design tokens

- Source unique : `packages/design-tokens/tokens.json`.
- Thème **gris neutre de remplacement** (la charte arrive plus tard). Aucune couleur de marque inventée.
- Structure en 3 couches, pour que le changement de charte ne touche qu'une couche :
  1. **primitives** : `grey.50 … grey.900`, échelle d'espacement, échelle typographique, rayons, durées ;
  2. **sémantiques** : `surface.page`, `surface.card`, `text.primary`, `text.muted`, `border.default`, `feedback.success|error|info`, `focus.ring` ;
  3. **composants** : `button.primary.bg`, `card.padding`, etc.
- Générateurs (`pnpm tokens:build`) :
  - `tokens.css` — variables CSS, thème clair + sombre ;
  - `tailwind-preset.ts` — le thème Tailwind **remplace** la palette par défaut (pas d'extension), pour que `bg-blue-500` n'existe simplement pas ;
  - stubs `tokens.swift` / `Tokens.kt` produits dès la phase 0, même inutilisés : si l'export casse, on le voit maintenant.
- **Fond papier, jamais blanc pur** (exigence d'accessibilité dys) : `surface.page` = gris très chaud, pas `#fff`.
- Contrôle automatique de contraste : un script échoue si une paire texte/fond sémantique passe sous WCAG AA (4.5:1 texte courant, 3:1 texte large).

**Pourquoi 3 couches** : quand la charte arrivera, on remappe les sémantiques sur les nouvelles primitives. Les composants ne bougent pas. Sans cette couche du milieu, chaque composant référence une couleur et la refonte devient un chantier.

### C. Internationalisation

- Table `ui_strings` : `key` (texte, ex. `home.cta.start`), `lang`, `value`, `context`, `updated_at`. PK `(key, lang)`.
- Champs traduisibles des tables de contenu : **JSONB par langue** (`{"fr": "...", "en": "..."}`), avec contrainte **`fr` obligatoire et non vide**.
- Langue par défaut `fr`. Traduction manquante → repli `fr` (jamais la clé brute à l'écran).
- **Fallback embarqué** : `pnpm i18n:pull` exporte le français depuis la base vers `packages/i18n/fallback.fr.json`, committé. Sert au premier chargement et hors-ligne.
- Formatage via `Intl` (dates, nombres, prix) à partir de la locale, jamais de format écrit à la main.
- **Compatible RTL** (arabe plus tard) : propriétés logiques CSS uniquement (`margin-inline-start`, `padding-inline`, `inset-inline`), jamais `left`/`right`. Règle ESLint qui refuse les propriétés physiques.
- Helper `t(key)` qui **ne prend pas de texte par défaut** en argument : impossible d'écrire un texte en dur par distraction.

**Pourquoi une table plutôt que des fichiers JSON** : Aïda doit pouvoir corriger un texte depuis l'admin sans déploiement. Le fichier de fallback est une **conséquence** de la base, généré, pas une seconde source à maintenir.

### D. Schéma Postgres + sécurité

Tables de la phase 0 (le minimum pour exercer les règles, pas le MVP complet) :

| Table              | Rôle                                                                                                                                                |
| ------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------- |
| `parents`          | 1-1 avec `auth.users`, compte propriétaire                                                                                                          |
| `children`         | profil élève : **prénom + niveau scolaire uniquement**                                                                                              |
| `school_levels`    | référentiel CP → Terminale, avec `is_active`                                                                                                        |
| `subjects`         | français, anglais, mathématiques                                                                                                                    |
| `staff_members`    | rôles `admin` / `editor` / `tutor` / `support`                                                                                                      |
| `consents`         | consentement parental : horodatage, version des CGU acceptée, version de la politique de confidentialité                                            |
| `ui_strings`       | textes d'interface                                                                                                                                  |
| `exercises`        | `type` (`reformulation` / `comprehension` / `positioning`), contenu JSONB, **explication obligatoire**, `status` (`draft` / `review` / `published`) |
| `texts`            | textes thématiques de compréhension, mêmes statuts                                                                                                  |
| `badges`           | récompenses, libellés JSONB                                                                                                                         |
| `app_time_offsets` | décalage horaire par compte, **comptes de test uniquement**                                                                                         |

Règles appliquées :

1. **RLS activée sur chaque table, sans exception, deny par défaut.** Aucune table ne sort du lot « c'est juste du référentiel ».
2. Un parent ne voit que **ses** enfants et leurs données (`children.parent_id = auth.uid()` via `parents`).
3. Les clients ne lisent que le contenu `published`. `draft` / `review` réservés à `editor` / `admin`.
4. Toute fonction `SECURITY DEFINER` déclare `set search_path = ''` et qualifie ses noms (`public.x`) — sinon un schéma pirate dans le `search_path` de l'appelant peut détourner la fonction.
5. La **clé service_role ne quitte jamais le serveur**. Un test de CI échoue si une variable sans préfixe `NEXT_PUBLIC_` est lue dans un composant client.
6. **Niveau scolaire = référentiel, pas enum.** Le document de référence est le **Pitch : CP → Terminale**, et les douze niveaux sont actifs dans le contenu de démonstration. La table + `is_active` permet malgré tout d'ouvrir ou de fermer un niveau par une écriture, sans migration ni déploiement.

Fonctions :

- `app_now(p_parent_id uuid) returns timestamptz` — `now()` + décalage éventuel du compte. **Toute** logique métier (séries de jours, badges, expiration d'abonnement) l'utilise. Un décalage non nul n'est accepté que si le compte est marqué de test.
- `delete_account(p_parent_id uuid)` — suppression complète en cascade (RGPD, droit à l'effacement), avec trace de la suppression sans donnée personnelle.
- `current_staff_role()` — rôle du staff appelant, utilisée par les politiques RLS.

**Pourquoi `app_now` plutôt que `now()`** : les séries de jours, les badges et l'expiration d'abonnement ne sont testables qu'en avançant le temps. Sans ce point d'entrée unique, « tester 7 jours de série » veut dire attendre 7 jours ou toucher l'horloge système.

### E. Tests de sécurité (pgTAP)

Phase 0 livre des tests qui **tentent** l'accès interdit et vérifient l'échec :

- parent A ne lit pas l'enfant de parent B ;
- client anonyme ne lit aucun exercice `draft` ;
- un parent ne peut pas s'attribuer un rôle staff ;
- une table sans RLS fait échouer la suite (test générique sur `pg_catalog`) ;
- `app_now` refuse un décalage sur un compte non-test.

**Pourquoi des tests plutôt qu'une relecture** : une politique RLS se casse silencieusement. On veut que la CI refuse le commit, pas qu'on s'en aperçoive en production avec des données de mineurs.

### F. Auth et rôles (plomberie seulement)

- Supabase Auth, e-mail + mot de passe, **parent uniquement** (les enfants n'ont pas de compte : le parent choisit le profil dans l'app).
- Trigger de création : nouvelle ligne `auth.users` → ligne `parents`.
- Rôles staff portés par `staff_members`, lus côté base — pas par un booléen dans le JWT que le client pourrait fabriquer.
- Pas d'écran d'inscription en phase 0 : un script de seed crée un parent de démo, deux enfants, un éditeur.

### G. Page de preuve `/foundations`

Un seul écran, non public (protégé, hors sitemap) qui affiche :
tokens rendus (palette, échelles) · textes tirés de `ui_strings` avec bascule fr/en · `app_now()` réel vs décalé · résultat des requêtes RLS en tant que parent A puis parent B · test de bascule RTL · réglage de taille de texte.

**Pourquoi** : c'est le livrable démontrable de la phase 0. Sans lui, « les fondations sont posées » n'est pas vérifiable par toi.

### H. CI (GitHub Actions)

Barrières qui échouent :

- lint + typecheck + build ;
- **drift des tokens** : `tokens:build` ne doit produire aucune différence non committée ;
- **drift du fallback fr** : idem pour `fallback.fr.json` ;
- **pas de texte en dur** : règle ESLint sur les littéraux de chaîne dans le JSX ;
- **pas de couleur/espacement en dur** : refus de `#rrggbb`, `rgb(`, `px` arbitraires hors tokens ;
- **pas de propriété physique** (`left`/`right`) dans les styles ;
- migrations Supabase appliquées sur une base jetable + suite pgTAP ;
- contraste WCAG AA ;
- `supabase db lint`.

### I. Environnement local et docs

- `.env.example` documenté, `.env.local` ignoré par git.
- `pnpm dev` démarre web + Supabase local.
- `supabase/seed.sql` : contenu de démo minimal (3 exercices de reformulation, 1 texte de compréhension, 2 badges, en fr et en).
- README : installation, commandes, région EU.
- ADR (une décision par fichier) : monorepo, Supabase, tokens 3 couches, `ui_strings` en base, `app_now`, RLS deny par défaut.
- `TACHES.md` initialisé (En cours / À faire / Idées).

## 3. Hors phase 0 (volontairement)

Avatar et personnalisation · écrans d'exercice · tableau de bord de progression, badges, séries · espace et réservation tuteur, visioconférence, enregistrements · Stripe et abonnements · admin pour Aïda · import en masse de contenu · lecture à voix haute · clients iOS/Android · landing publique.

Ces briques ont toutes besoin des fondations ci-dessus. Les tokens et `ui_strings` sont néanmoins conçus pour les accueillir sans refonte.

## 4. Définition du « fini »

1. `pnpm install && pnpm dev` démarre web + Supabase local sans intervention manuelle.
2. `/foundations` affiche tokens, textes fr/en, `app_now` décalé, et prouve l'isolation RLS entre deux parents.
3. `pnpm test` : suite pgTAP verte, y compris les tentatives d'accès interdit.
4. CI verte, et **rouge** si on introduit volontairement une couleur en dur, un texte en dur, ou une table sans RLS (vérifié une fois à la main).
5. `delete_account()` supprime un parent de démo et tout ce qui en dépend, vérifié par un test.
6. ADR écrits, `TACHES.md` à jour.

## 5. Décisions ouvertes (ne bloquent pas la phase 0)

| Sujet                       | Situation                                                         | Impact                                               |
| --------------------------- | ----------------------------------------------------------------- | ---------------------------------------------------- |
| Niveaux du MVP              | **tranché : CP→Terminale (Pitch)**, les douze niveaux sont actifs | aucun : référentiel + `is_active`                    |
| Compréhension écrite        | « anglais au MVP ou après 9 mois ? »                              | aucun : `texts` est multilingue par construction     |
| Tuteurs                     | ton doc suggère de les repousser après la phase 100 % exercices   | aucun en phase 0 ; le rôle `tutor` existe, inutilisé |
| Lecture à voix haute        | technique non tranchée                                            | aucun en phase 0                                     |
| Nom et marque               | dépôt à faire                                                     | nom de dépôt `over-learn`, renommable                |
| Parrainage / tirage au sort | MVP ou V2 ?                                                       | hors phase 0                                         |
| Région Supabase             | Francfort ou Paris                                                | à confirmer à la création du projet                  |

## 6. Après validation

Ordre d'exécution : A → B → C → D → E → F → G → H → I.
A, B, C sont faisables sans projet Supabase distant (Supabase local via CLI). Seul le déploiement demandera tes identifiants Supabase et Vercel ; rien ne sera créé chez eux sans ton accord explicite.
