# Over'Learn — instructions projet

App éducative pour élèves français (CP → Terminale) : français, anglais, mathématiques.
Lire `docs/brief-phase-0.md` pour le périmètre en cours, `TACHES.md` pour l'état d'avancement.

## Contexte produit (décidé — ne pas changer sans accord d'Ibrahima)

- V1 = **web d'abord** (familles + admin + landing), puis iOS natif (Swift/SwiftUI), puis Android natif (Kotlin/Compose).
- Backend unique : **Supabase** (Postgres + Auth + Storage + Edge Functions), **région EU**. Hébergement web : **Vercel**.
- Un compte **parent** possède un ou plusieurs **profils enfants**. Les enfants n'ont pas de compte.
- Rôles staff : `admin`, `editor`, `tutor` (V2), `support`.
- Le contenu est géré par **Aïda, non développeuse**, depuis l'admin. Donc : rien qui exige une migration ou un déploiement pour corriger un texte ou publier un exercice.
- Types d'exercice : `reformulation`, `comprehension`, `positioning`. Chacun **avec son explication**.
- Types de **ressource de lecture** : `text` (texte thématique) et `lesson` (leçon en sections). Les deux se lisent dans le même écran paginé et vivent dans l'onglet « Cours ».

## Règles non négociables

### 1. Rien en dur — textes

- Aucun texte d'interface dans le code. Tout vient de la table `ui_strings` (`key` → texte par langue).
- Fichier de repli français `packages/i18n/fallback.fr.json` **généré depuis la base** (`pnpm i18n:pull`), jamais édité à la main.
- Langue par défaut `fr`. Traduction manquante → repli `fr`, jamais la clé brute à l'écran.
- Champs traduisibles en base : **JSONB par langue** (`{"fr": "...", "en": "..."}`), `fr` obligatoire.
- Dates, nombres, prix : `Intl` avec la locale. Jamais de format écrit à la main.
- **RTL** (arabe plus tard) : propriétés logiques CSS uniquement (`margin-inline-start`, `padding-inline`, `inset-inline`). Jamais `left` / `right`.

### 2. Rien en dur — style

- Source unique : `packages/design-tokens/tokens.json`. La palette est la **charte graphique v2 d'Aïda** (`docs/sources/design/`) : indigo, corail, lilas, or, papier chaud. Le thème neutre de remplacement a disparu, les trois directions provisoires de la design v0 aussi. **Ne pas inventer de couleur** : une couleur qui manque se décide avec Aïda, puis s'ajoute ici.
- 3 couches : primitives → sémantiques → composants. Un composant ne référence **jamais** une primitive directement.
- Web : variables CSS + preset Tailwind générés. La palette Tailwind par défaut est **remplacée**, pas étendue. Le bloc généré est `@theme static` : un token déclaré existe à l'exécution, même si aucune classe utilitaire ne l'emploie.
- Aucun `#rrggbb`, `rgb()`, ni `px` arbitraire dans le code applicatif.
- Structure exportable vers Swift et Kotlin (stubs générés dès maintenant).
- Fond de page : **gris chaud, jamais blanc pur** (lisibilité dys).
- **Typographie** : Fraunces pour les titres et les moments clés **uniquement**, Lexend pour tout le reste. Les deux sont auto-hébergées (`apps/web/app/fonts/`), jamais appelées sur un CDN.
- **Un seul accent par écran** : le corail habille le bouton qui fait avancer, et lui seul.
- **Règles dys de la charte**, tenues par la CI (barrière `lisibilite-dys`) : ni texte justifié, ni italique, ni capitales dans le code applicatif. Texte courant ≥ 16 px, interligne 1,6 à 1,9, cibles tactiles ≥ 44 px — tous portés par des tokens.

### 3. Temps

- **Jamais `now()` dans la logique métier.** Utiliser `app_now(parent_id)` : `now()` + décalage éventuel du compte.
- Décalage autorisé **uniquement sur les comptes de test**, pour simuler des jours (séries, badges, expiration d'abonnement).

### 4. Sécurité et vie privée (mineurs, RGPD)

- **RLS activée sur chaque table, deny par défaut.** Sans exception, référentiels compris.
- Un parent n'accède qu'aux données de **ses** enfants.
- Les clients ne lisent que le contenu `published`.
- Toute fonction `SECURITY DEFINER` : `set search_path = ''` + noms qualifiés (`public.x`).
- La clé `service_role` **ne quitte jamais le serveur**. Aucune variable sensible sans préfixe `NEXT_PUBLIC_` lue côté client.
  Un runner de CI est du côté serveur : il peut la lire par l'API Management, à la demande, masquée, et seulement dans les deux étapes qui en ont besoin — jamais par `GITHUB_ENV` (ADR 0065). Un navigateur, un appareil, le téléphone d'un parent, la machine d'Aïda : jamais.
- **Aucun agent ne stocke ni ne lit un identifiant, même temporairement** : ni mot de passe, ni code, ni jeton, dans aucun fichier, même en dehors du dépôt. Un mot de passe est choisi et tapé par Ibrahima, et aucun agent ne le connaît. Cette règle porte sur les **identifiants d'un compte** : la clé de projet qu'un runner lit à la demande ci-dessus n'en est pas un, et le mot de passe d'un compte éphémère, tiré puis effacé dans la même exécution, n'est connu de personne (ADR 0065).
- **Aucun analytics, aucune publicité, aucun traceur.**
- Données enfant collectées : **prénom + niveau scolaire, rien d'autre**.
- Consentement parental horodaté + version des CGU acceptée, stockés.
- Suppression complète du compte en cascade disponible comme fonction SQL (`delete_account`).

### 5. Accessibilité

Contraste **WCAG AA** avec le thème neutre · navigation clavier complète · taille de texte réglable · police pensée pour les dys.

## Où vit la logique

Les règles métier vivent dans **Postgres** (fonctions SQL, RLS, triggers) ou dans des **Edge Functions**.
**Pas dans Next.js** : web, iOS et Android partagent le même backend, une règle écrite côté web ne serait appliquée que sur un client sur trois.

Next.js est une couche de présentation : rendu, formulaires, appels. Pas de calcul de badge, de série, de droit d'accès ni de prix côté app.

## Façon de travailler avec Ibrahima

- Ibrahima est développeur autodidacte : **expliquer le pourquoi** des choix importants, pas seulement le comment.
- **Résumé final en français.** Il liste aussi **chaque point du brief non livré, avec la raison**.
- **Tout brief reçu d'Ibrahima est recopié VERBATIM dans `docs/brief-phase-<n>.md`** avant de coder.
  Un brief rédigé par Claude le dit en tête : sans cela, on ne sait plus ce qui a été demandé.
- Une décision d'architecture → un fichier dans `docs/adr/`.
- Ne rien créer chez un tiers (projet Supabase, Vercel, dépôt distant, nom de domaine) sans accord explicite.
- Fin de session : mettre `TACHES.md` à jour. Idée hors sujet → section Idées, jamais démarrée sans accord.

## Conventions techniques

- pnpm + Turborepo, TypeScript **strict**.
- Une migration = un fichier horodaté dans `supabase/migrations/`, jamais modifié après coup.
- **Seul le workflow de déploiement écrit dans la base de Recette, après fusion dans `main`** (ADR 0064). Aucun `db push`, aucun éditeur SQL, aucune écriture MCP ou REST sur le projet distant, depuis aucune session.
- Tests de sécurité en **pgTAP** : ils tentent l'accès interdit et vérifient l'échec.
- La CI doit **échouer** sur : couleur en dur, texte en dur, propriété physique, table sans RLS, drift des tokens ou du fallback fr, contraste sous AA.
- Commits en anglais, impératif, portée courte (`feat(tokens): ...`).
- **Tout passe par une pull request, la documentation comprise.** Aucune poussée directe sur `main`, par personne, depuis aucune session. Un commit de doc poussé sans PR ne rencontre aucune barrière : c'est ainsi que `main` est resté rouge trois commits sans que rien ne le dise, et que `migrate` et `deploy` ont été sautés à chaque fusion (le 2026-12-08).
- **Rien n'est branché chez un tiers sans l'accord écrit d'Ibrahima**, même quand un ADR dit de le faire : un ADR enregistre une décision, il ne la prend pas. Xcode Cloud, Vercel, App Store Connect, Stripe, un nom de domaine — l'accord d'abord.
