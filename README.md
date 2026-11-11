# Over'Learn

Application éducative pour élèves français (français, anglais, mathématiques).
Un compte parent, des profils enfants, un avatar-tuteur, des exercices qui
vérifient la compréhension réelle.

**État : phase 1 (comptes familles) livrée en local.** Inscription,
consentement parental, profils enfants, code parental, espace parent, réglages
et coquille du mode enfant. Les exercices arrivent en phase 2.
Périmètre : [`docs/brief-phase-1.md`](docs/brief-phase-1.md) —
avancement : [`TACHES.md`](TACHES.md) —
captures : [`docs/screens/phase-1/`](docs/screens/phase-1/).

## Pile technique

| Brique      | Choix                                                                                |
| ----------- | ------------------------------------------------------------------------------------ |
| Monorepo    | pnpm workspaces + Turborepo                                                          |
| Web         | Next.js 16 (App Router), React 19, Tailwind v4                                       |
| Langage     | TypeScript 5.9 strict ([pourquoi pas 7](docs/adr/0007-typescript-5-plutot-que-7.md)) |
| Backend     | Supabase : Postgres, Auth, Storage, Edge Functions — **région EU**                   |
| Hébergement | Vercel (web)                                                                         |

## Démarrage

Prérequis : Node 24+, pnpm 12+, Supabase CLI 3+, Docker en marche.

```bash
pnpm install
cp .env.example apps/web/.env.local
supabase start                 # affiche les clés locales
# coller la clé publiable dans .env.local
pnpm db:reset                  # migrations + contenu de démonstration
pnpm db:types                  # types TypeScript depuis le schéma
pnpm i18n:pull                 # repli français depuis ui_strings
pnpm dev                       # http://localhost:3000
```

Page de preuve des fondations : <http://localhost:3000/foundations>
(nécessite `OVERLEARN_FOUNDATIONS_PAGE=enabled`).

La charte graphique (design v1) est appliquée : une seule palette, celle de la
charte v2 d'Aïda (`docs/sources/design/`). Les trois directions provisoires de
la design v0 ont été retirées, avec la page `/dev/themes` et le cookie de
thème. Les captures de tous les écrans, aux quatre tailles, sont dans
`docs/screens/design-v2/` ; la décision de palette est écrite dans l'ADR 0038,
et les quatre comparaisons maquette/écran restent dans
`docs/screens/design-v1/`.

Les courriels envoyés en local (confirmation d'adresse, réinitialisation de mot
de passe) ne partent nulle part : ils s'ouvrent dans la boîte de test,
<http://127.0.0.1:54324>.

## Les écrans de la phase 1

| Chemin                       | Écran                                             |
| ---------------------------- | ------------------------------------------------- |
| `/`                          | Accueil public                                    |
| `/mentions/cgu`              | Conditions générales (version publiée)            |
| `/mentions/confidentialite`  | Politique de confidentialité                      |
| `/inscription`, `/connexion` | Création de compte, connexion                     |
| `/mot-de-passe-oublie`       | Demande de réinitialisation                       |
| `/bienvenue`                 | **Porte de consentement** (rien avant elle)       |
| `/bienvenue/code`            | Création obligatoire du code parental             |
| `/bienvenue/enfant`          | Premier profil enfant                             |
| `/qui-joue`                  | « Qui joue ? »                                    |
| `/enfant`                    | Mode enfant (coquille)                            |
| `/espace-parent/verrou`      | Saisie du code parental                           |
| `/espace-parent`             | Vue d'ensemble, derrière le code                  |
| `/espace-parent/enfants`     | Profils : liste, ajout, modification, suppression |
| `/espace-parent/reglages`    | Nom, langue, mot de passe, code, suppression      |
| `/espace-parent/code/oublie` | Code oublié (connexion de moins de 5 min exigée)  |

## Commandes

| Commande            | Rôle                                                          |
| ------------------- | ------------------------------------------------------------- |
| `pnpm verify`       | Tout ce que la CI vérifie, en une fois                        |
| `pnpm tokens:build` | Régénère CSS / TS / Swift / Kotlin depuis `tokens.json`       |
| `pnpm tokens:check` | Contraste WCAG AA sur les paires déclarées                    |
| `pnpm guards`       | Barrières « rien en dur » (couleurs, px, left/right, `now()`) |
| `pnpm db:reset`     | Rejoue migrations + seed sur la base locale                   |
| `pnpm db:test`      | Tests pgTAP, dont les tentatives d'accès interdit             |
| `pnpm db:types`     | Régénère `packages/db/src/database.types.ts`                  |
| `pnpm i18n:pull`    | Régénère `packages/i18n/fallback.fr.json`                     |
| `pnpm e2e`          | Parcours Playwright contre la base locale                     |
| `pnpm screens`      | Recapture `docs/screens/phase-1/` en 375 px et 1280 px        |

## Structure

```
apps/web                  Next.js : landing, app familles, admin (plus tard)
packages/design-tokens    tokens.json = source unique du style + générateurs
packages/i18n             langues, formatage Intl, repli français
packages/db               clients Supabase + types générés du schéma
packages/config           tsconfig et ESLint partagés (barrières anti-dur)
supabase/migrations       schéma, RLS, fonctions
supabase/tests            pgTAP : tentatives d'accès interdit
apps/web/e2e              Playwright : parcours complets dans un navigateur
docs/screens              Captures d'écran par phase, pour l'audit
docs/adr                  décisions d'architecture
```

## Règles du projet

Elles sont dans [`CLAUDE.md`](CLAUDE.md) et ne sont pas facultatives : la CI
échoue sur une couleur en dur, un texte dans le JSX, une propriété physique
`left`/`right`, une table sans RLS, un contraste sous AA, ou une sortie générée
non régénérée. Le raisonnement derrière chaque règle est dans `docs/adr/`.

## Entrer dans l'administration

L'administration est à `/admin`. Elle est **fermée tant qu'un second facteur
n'est pas inscrit** : un compte d'équipe donne accès au contenu que lisent des
enfants, aux réglages et aux adresses des familles.

```bash
pnpm db:reset && pnpm dev
```

1. **Se connecter** : `/connexion`, avec `admin@overlearn.test` /
   `demo-admin` (base locale uniquement).
2. **Inscrire le second facteur** : `/admin/securite` → « Inscrire un second
   facteur ». La clé s'affiche en texte ; dans votre application
   d'authentification, choisissez « saisir une clé » plutôt que « scanner un
   code ». Entrez le code à six chiffres, confirmez.
   En local, un code valable se génère sans téléphone :

   ```bash
   python3 -c "import base64,hmac,struct,time,sys; k=base64.b32decode(sys.argv[1].upper()); print(str((lambda h: (int.from_bytes(h[h[19]&15:h[19]&15+4],'big')&0x7fffffff)%1000000)(hmac.new(k, struct.pack('>Q', int(time.time())//30), 'sha1').digest())).zfill(6))" LA_CLE_AFFICHEE
   ```

3. **Inscrire une SECONDE clé**, sur un autre appareil : c'est le seul moyen de
   récupération. Avec une clé unique, un appareil perdu ferme l'administration
   à son titulaire — et s'il est le dernier administrateur, à tout le monde
   ([`docs/recuperation-second-facteur.md`](docs/recuperation-second-facteur.md)).
4. **Importer un fichier** : `/admin/import` → télécharger un modèle (textes,
   exercices, leçons), le remplir dans un tableur, l'enregistrer en CSV et le
   déposer. Le rapport est rendu **avant** toute écriture, ligne par ligne.
   Tout ce qui est importé entre en **brouillon**.
5. **Publier** : ouvrir l'élément, lire le motif de non-publication s'il y en a
   un, corriger, puis « Publier ». L'historique permet de revenir en arrière
   sans republier en silence.

Le guide complet, écrit pour Aïda et sans vocabulaire de développeur, est dans
[`docs/guide-admin.md`](docs/guide-admin.md).

Sur une base **neuve** — la production, ou une base locale sans le jeu de
données — personne n'est administrateur et `grant_staff_role` refuse de nommer
qui que ce soit : il faut d'abord un premier administrateur, nommé à la main une
seule fois. La procédure est dans
[`docs/premier-admin.md`](docs/premier-admin.md).

## Comptes de démonstration (base locale uniquement)

| Compte                                      | Rôle                                                    |
| ------------------------------------------- | ------------------------------------------------------- |
| `parent.a@overlearn.test` / `demo-parent-a` | parent **de test** (temps décalé de 2 jours), 2 enfants |
| `parent.b@overlearn.test` / `demo-parent-b` | parent normal, 1 enfant                                 |
| `editeur@overlearn.test` / `demo-editeur`   | rôle `editor`                                           |
| `admin@overlearn.test` / `demo-admin`       | rôle `admin`                                            |

Ces comptes n'existent que dans `supabase/seed.sql`, rejoué à chaque
`pnpm db:reset`. Jamais en production.

## Vie privée

Pas d'analytics, pas de publicité, pas de traceur. Données enfant : prénom et
niveau scolaire, rien d'autre. Consentement parental horodaté avec la version
exacte des textes acceptés ([ADR 0010](docs/adr/0010-consentement-versionne.md)).
Suppression complète du compte depuis les réglages, par `delete_account()`.

Quatre cookies, tous strictement nécessaires — session, verrou parental, enfant
actif, langue — donc **aucun bandeau de consentement** :
[ADR 0013](docs/adr/0013-pas-de-bandeau-cookies.md).
