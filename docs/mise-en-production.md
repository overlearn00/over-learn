# Mettre Over'Learn en production

Ce fichier dit, dans l'ordre, ce qu'Ibrahima fait pour qu'Over'Learn cesse de
tourner sur la base de recette. Il est écrit pour être suivi un soir de
fatigue, sans rien connaître du lot qui l'a produit. Chaque étape dit **ce
qu'on voit quand elle a marché** : si ce n'est pas ce qui s'affiche, ne pas
continuer — l'étape suivante échouerait plus loin, avec un message qui ne
parlerait plus de la vraie cause.

Compter une heure et demie, dont une bonne moitié d'attente (création du
projet Supabase, premier déploiement). Les étapes 1 à 6 peuvent se faire un
soir et les suivantes un autre : rien ne se casse entre les deux, parce que
tant que `.github/cibles.json` n'est pas rempli, **la production n'est pas
déployable** et une fusion continue d'aller en recette comme avant.

---

## Pourquoi ce document existe, en trois phrases

Tout vit sur **Recette** : le site public, l'administration d'Aïda, et la clé
publiable qu'emporte l'application iOS. Une application distribuée qui parle à
cette base met les prénoms et les niveaux des premières familles — des données
de mineurs — là où les tests écrivent et effacent. Ce n'est pas une panne
qu'on verrait : techniquement l'app fonctionne, et c'est précisément ce qui la
rend dangereuse.

Le deuxième danger est plus discret, et le lot P1 l'a traité avant tout le
reste : jusqu'au 2026-12-11, **le workflow de déploiement ne savait pas où il
allait**. Les six secrets vivaient au niveau du dépôt, donc un déploiement
« production » aurait hérité de la référence du projet de recette et aurait
migré la recette en l'annonçant comme la production. Lire
[ADR 0089](adr/0089-la-cible-du-deploiement-est-nommee-et-verifiee.md) pour le
détail ; ici, il suffit de savoir que la cible est désormais **nommée**, et
que le déploiement **refuse de partir** si elle n'est pas déclarée en entier.

---

## Ce qui est déjà en place, et qu'il n'y a pas à refaire

- `.github/workflows/deploy.yml` prend une **cible** en entrée. Une fusion dans
  `main` vise toujours `recette` ; la production ne part que d'un
  _Run workflow_ à la main.
- `.github/cibles.json` est la **table versionnée** des cibles. La ligne
  `recette` est remplie ; celle de `production` est vide, et c'est ce qui tient
  la production fermée aujourd'hui.
- `migrate` et `fumee` comparent la référence que leur rend l'environnement
  GitHub à celle que déclare cette table, et **s'arrêtent avant d'écrire** si
  les deux diffèrent. C'est la barrière qui rend l'héritage impossible.
- Les marches de recette (`scripts/recette-ios.sh`,
  `scripts/recette-android.sh`, `scripts/demo-video-ios.sh`) refusent de
  tourner devant autre chose que la recette, et le refus est contrôlé en CI par
  `scripts/garde-cible-recette.test.sh`.

**Ce qui n'est pas en place** : le projet Supabase de production, le projet
Vercel de production, les deux environnements GitHub, et les secrets. Tout cela
se crée à la main, par Ibrahima — aucun agent ne crée quoi que ce soit chez un
tiers, et aucun agent ne voit, ne tape ni ne stocke un mot de passe.

---

## Les deux familles de secrets, et pourquoi la distinction compte

| Secret                  | Où il vit                       | Ce qu'il désigne          |
| ----------------------- | ------------------------------- | ------------------------- |
| `SUPABASE_PROJECT_REF`  | **l'environnement** de la cible | une **cible**             |
| `SUPABASE_DB_PASSWORD`  | **l'environnement** de la cible | une **cible**             |
| `VERCEL_PROJECT_ID`     | **l'environnement** de la cible | une **cible**             |
| `SUPABASE_ACCESS_TOKEN` | le **dépôt**                    | un **compte** (le tien)   |
| `VERCEL_TOKEN`          | le **dépôt**                    | un **compte** (le tien)   |
| `VERCEL_ORG_ID`         | le **dépôt**                    | l'**organisation** Vercel |

Un secret qui désigne une cible et qui vit au niveau du dépôt est une cible
cachée : tout job le reçoit, quel que soit l'environnement qu'il prétend
viser. Un secret qui désigne un compte, au contraire, est le même pour les deux
cibles — le dupliquer dans chaque environnement créerait deux valeurs à faire
tourner au lieu d'une.

**GitHub ne proteste pas si un secret manque dans un environnement** : il rend
celui du dépôt. C'est exactement pour cela que `migrate` compare, et refuse.

---

## Étape 1 — Ranger les trois secrets de cible dans l'environnement `recette`

À faire **d'abord**, avant que la production existe : c'est le même geste que
pour la production, mais sur une cible déjà déployée des dizaines de fois, donc
celui dont on voit tout de suite s'il a marché.

GitHub → dépôt `overlearn00/over-learn` → **Settings** → **Environments** →
**recette** → _Environment secrets_ → **Add secret**, trois fois :
`SUPABASE_PROJECT_REF`, `SUPABASE_DB_PASSWORD`, `VERCEL_PROJECT_ID`. Les
valeurs sont celles qui sont déjà dans les secrets du dépôt — et comme un
secret posé n'est plus lisible, les reprendre à leur source :

| Secret                 | Où la reprendre                                                                                                                                                     |
| ---------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `SUPABASE_PROJECT_REF` | `rpqlcqtzoeqyaajoxlrz` — ce n'est pas un secret, c'est dans l'URL du projet et dans `.github/cibles.json`.                                                          |
| `SUPABASE_DB_PASSWORD` | Le mot de passe de la base du projet de recette. Perdu : Project Settings → Database → _Reset database password_ (cela invalide les chaînes de connexion en cours). |
| `VERCEL_PROJECT_ID`    | Vercel → projet `over-learn` → Settings → General → _Project ID_.                                                                                                   |

Puis **supprimer les trois secrets du même nom au niveau du dépôt** (Settings →
Secrets and variables → Actions). Garder les trois autres :
`SUPABASE_ACCESS_TOKEN`, `VERCEL_TOKEN`, `VERCEL_ORG_ID`. Aucun autre workflow
ne lit les trois premiers — vérifié le 2026-12-11 : `captures-android.yml` ne
lit que `SUPABASE_ACCESS_TOKEN`, et `ci.yml` aucun secret.

Puis relancer un déploiement de recette sans pousser de commit : onglet
**Actions** → workflow **Déploiement** → _Run workflow_ → cible **recette** →
**Run**.

Il n'y a **rien à créer pour `recette-depart`** : GitHub crée tout seul un
environnement nommé dans un workflow et qui n'existe pas, sans aucune règle de
protection — ce qui est exactement ce qu'on veut pour la recette, qui se
déploie à chaque fusion sans demander la permission. Il apparaîtra dans la
liste des environnements après la première exécution. **Ne rien y ajouter.**

> **Réussi quand** : le job `cible` écrit en annotation
> « Cible : Recette (recette) — web https://over-learn.vercel.app, projet
> Vercel over-learn, projet Supabase rpqlcqtzoeqyaajoxlrz », et l'étape
> « La cible est bien celle que la table déclare » de `migrate` affiche
> « Cible « recette » : la référence de l'environnement et celle de la table
> s'accordent. » Les jobs `migrate`, `deploy` et `fumee` finissent verts.

**Si `migrate` échoue** sur « Aucun SUPABASE_PROJECT_REF pour « recette » » :
le secret a été supprimé du dépôt sans être posé dans l'environnement. Le
reposer dans l'environnement `recette`. Rien n'a été migré.

**Si `migrate` échoue** sur « La référence Supabase que rend l'environnement
« recette » n'est PAS celle que déclare `.github/cibles.json` » : le secret
`SUPABASE_PROJECT_REF` ne vaut pas `rpqlcqtzoeqyaajoxlrz`. C'est la valeur que
`docs/environnements.md` documente depuis le 2026-11-08 et celle que porte
`apps/ios/Config/Overlearn.xcconfig`, mais aucun agent ne peut lire un secret
pour le confirmer. Si elle diffère, c'est la **table** qu'il faut corriger —
`ref_supabase` de la cible `recette` — dans une pull request. Rien n'a été
migré, et c'est le but de la barrière.

---

## Étape 2 — Créer le projet Supabase de production

<https://supabase.com/dashboard> → organisation **Over'Learn** → **New
project** :

| Champ             | Quoi mettre                                                                                            |
| ----------------- | ------------------------------------------------------------------------------------------------------ |
| Name              | `over-learn-prod`                                                                                      |
| Database Password | **tapé par toi**, et rangé dans ton gestionnaire de mots de passe avant de valider                     |
| Region            | **West EU (Paris) `eu-west-3`** — la même que la recette, et c'est une obligation RGPD, pas un confort |
| Plan              | **Free** — décision d'Ibrahima du 2026-12-11, « gratuit pour l'instant »                               |

**La région ne se change pas après coup.** La vérifier avant de cliquer vaut
mieux qu'un second projet dans trois semaines.

Le mot de passe de la base : tu le tapes, tu le gardes. Aucun agent ne le voit,
ne le fabrique ni ne le stocke — c'est la règle de `CLAUDE.md`, et c'est celle
qui a coûté le plus cher à tenir.

### Le plan gratuit met le projet en pause au bout d'une semaine sans activité

C'est le fait à connaître avant de cliquer, et il concerne la **production**,
pas la recette : un projet Supabase du plan Free est mis en pause après **sept
jours sans requête**. Une semaine calme suffit.

**À quoi on le voit** : le projet est marqué `PAUSED` ou _Project paused_ dans
le tableau de bord. Côté application, les appels à la base échouent — l'hôte
répond, mais aucune requête n'aboutit. Un parent qui ouvre l'application ce
jour-là ne voit pas une maintenance annoncée : il voit une application qui ne
marche pas.

**Comment on le réveille** : tableau de bord Supabase → le projet →
**Restore project** (ou _Resume_). La restauration prend quelques minutes, et
les données sont intactes. Il n'y a rien à redéployer : ni migration, ni
déploiement Vercel.

> **Réussi quand** : le projet repasse `ACTIVE_HEALTHY`, et
> `https://<vingt-lettres>.supabase.co/rest/v1/` répond `401` au lieu d'une
> erreur de connexion. Le `401` est la bonne réponse : il dit que le service
> répond et demande une clé.

**Ce qui déclenchera le passage à Pro — une question à reposer, pas une
décision prise ici.** Deux moments la rendent d'actualité, et c'est à Ibrahima
de trancher le jour où l'un arrive :

- **la première famille réelle** qui crée un compte : à partir de là, une pause
  est un service éteint pour quelqu'un, pas une gêne interne ;
- **le premier abonnement payé** : à partir de là, une pause est une
  interruption de service facturé.

Le mot qui compte dans « gratuit pour l'instant » est _pour l'instant_. Quand
l'un des deux moments arrive, reposer la question avant qu'un parent ne la
pose.

> **Réussi quand** : le projet apparaît `ACTIVE_HEALTHY` dans le tableau de
> bord, et son URL est de la forme `https://<vingt-lettres>.supabase.co`.
> Relever ces vingt lettres : c'est le `SUPABASE_PROJECT_REF` de la production,
> et il servira deux fois (étape 5 et étape 6).

**Ne rien importer depuis la recette.** La base de production commence vide :
les migrations y seront appliquées par le déploiement, et le contenu sera
publié par Aïda depuis l'administration. Copier la recette y amènerait les
comptes de test, le contenu `is_demo` et les horloges décalées.

---

## Étape 3 — Créer le projet Vercel de production

<https://vercel.com> → compte **overlearn00@gmail.com** → équipe **Over_Learn**
→ **Add New** → **Project** → importer le dépôt `overlearn00/over-learn` :

| Champ            | Quoi mettre       |
| ---------------- | ----------------- |
| Project Name     | `over-learn-prod` |
| Framework Preset | Next.js           |
| Root Directory   | `apps/web`        |

**Et tout de suite après la création** : Settings → **Git** → désactiver le
déploiement automatique sur `main` (_Ignored Build Step_, ou retirer la
connexion Git). Sans cela, Vercel déploierait la production à chaque fusion,
avant la migration de la base — c'est exactement l'incident que
[ADR 0040](adr/0040-mise-en-ligne-base-avant-application.md) répare, et la raison pour
laquelle `deploy.yml` existe.

> **Réussi quand** : le projet `over-learn-prod` existe, Settings → General →
> _Project ID_ affiche un identifiant `prj_…`, et une fusion dans `main` ne
> déclenche **aucun** déploiement de ce projet. Relever le Project ID.

---

## Étape 4 — Créer l'environnement d'approbation `production-depart`

C'est **le seul endroit qui porte l'approbation humaine**, et c'est lui qui
fait qu'un déploiement de production attend quelqu'un.

Settings → **Environments** → **New environment** → nom exact
**`production-depart`** → **Configure** → cocher **Required reviewers** →
t'ajouter toi-même → **Save protection rules**.

Ne **rien** mettre d'autre dans cet environnement : aucun secret, aucune
variable. Il n'existe que pour demander « est-ce que tu veux vraiment aller en
production ? », une fois, avant tout le reste.

**Pourquoi un environnement séparé de `production`.** GitHub demande
l'approbation à **chaque** job qui nomme un environnement protégé. Si la
protection vivait sur `production` — celui qui porte les secrets, et que
`migrate`, `deploy` et `fumee` doivent nommer pour les lire — il faudrait
approuver trois fois, et il serait possible d'approuver `migrate` puis de
s'arrêter : base migrée, application pas déployée. La décision se prend donc
une fois, et elle ouvre toute la chaîne.

> **Réussi quand** : la liste des environnements montre `production-depart`
> avec la mention « 1 reviewer », et aucun secret.

---

## Étape 5 — Créer l'environnement `production` et y poser les trois secrets

Settings → **Environments** → **New environment** → nom exact
**`production`** → **Configure**. **Aucune règle de protection ici** : c'est
`production-depart` qui protège.

Puis _Environment secrets_ → **Add secret**, trois fois :

| Secret                 | Valeur                                      |
| ---------------------- | ------------------------------------------- |
| `SUPABASE_PROJECT_REF` | les vingt lettres relevées à l'étape 2      |
| `SUPABASE_DB_PASSWORD` | le mot de passe de la base tapé à l'étape 2 |
| `VERCEL_PROJECT_ID`    | le `prj_…` relevé à l'étape 3               |

> **Réussi quand** : l'environnement `production` montre **trois** secrets et
> **aucune** règle de protection, et `production-depart` montre **un**
> reviewer et **aucun** secret. Si les deux listes sont inversées, le
> déploiement de production partira sans approbation : refaire les étapes 4
> et 5.

---

## Étape 6 — Déclarer la production dans `.github/cibles.json`

Tant que cette étape n'est pas faite, la production **n'est pas déployable** :
le job `cible` s'arrête en disant quels champs sont vides. C'est volontaire —
une cible de production qui pointe sur rien est exactement le genre de chose
qu'on oublie branchée.

Dans une **branche**, remplir le bloc `production` :

```json
  "production": {
    "titre": "Production",
    "url_web": "https://over-learn-prod.vercel.app",
    "projet_vercel": "over-learn-prod",
    "ref_supabase": "<les vingt lettres de l'étape 2>",
    "environnement_de_depart": "production-depart",
    "approbation_requise": true
  }
```

`url_web` est l'adresse que le site de production sert — celle que Vercel
affiche en haut du projet, ou le nom de domaine définitif quand il existera.
`projet_vercel` est le **nom** du projet, pas son identifiant : le workflow
demande son nom à Vercel et compare, pour attraper un `VERCEL_PROJECT_ID` qui
désignerait un autre projet.

Puis **pull request, relecture, fusion**. Tout passe par une pull request, la
documentation comprise : c'est la règle du projet, et c'est aussi ce qui fait
que ces quatre valeurs sont relues par quelqu'un avant de devenir une cible.

> **Réussi quand** : la fusion déclenche un déploiement de **recette** (pas de
> production — une fusion ne vise jamais la production), et `pnpm` n'a rien à
> voir là-dedans : le contrôle qui compte est
> `bash .github/forme-des-workflows.test.sh`, vert dans le job `quality`, qui
> vérifie que la table et le menu du workflow déclarent les mêmes cibles.

---

## Étape 7 — Le premier déploiement de production

Onglet **Actions** → workflow **Déploiement** → **Run workflow** → _Use
workflow from_ `main` → **cible : production** → **Run workflow**.

> **Réussi quand** : l'exécution démarre et s'arrête aussitôt sur le job
> `cible`, avec le bandeau jaune **« Review pending deployments »** et
> « production-depart » en attente. **Si elle ne s'arrête pas**, l'approbation
> n'est pas armée : annuler l'exécution immédiatement et refaire l'étape 4.

Cliquer **Review deployments** → cocher `production-depart` → **Approve and
deploy**.

> **Réussi quand**, dans l'ordre :
>
> 1. `cible` écrit « Cible : Production (production) — web …, projet Vercel
>    over-learn-prod, projet Supabase <vingt lettres> » ;
> 2. `migrate` affiche « Cible « production » : la référence de l'environnement
>    et celle de la table s'accordent », puis la liste complète des migrations
>    à appliquer (toutes, c'est une base neuve), puis les applique ;
> 3. `deploy` affiche « Cible « production » : le projet Vercel est bien
>    « over-learn-prod » », puis « En ligne : https://… » ;
> 4. `fumee` crée un compte éphémère, joue les deux gestes, et l'efface.

**Si `migrate` échoue** sur « La référence Supabase que rend l'environnement
« production » n'est PAS celle que déclare `.github/cibles.json` » : le secret
`SUPABASE_PROJECT_REF` manque dans l'environnement `production`, et c'est donc
celui du dépôt — la recette — qui est sorti. **Rien n'a été migré, et c'est
tout l'objet de cette barrière.** Reposer le secret dans l'environnement
(étape 5), et relancer.

**Si `fumee` échoue** sur « Aucun texte juridique publié » : c'est normal sur
une base neuve, et cela n'a rien défait — la base est migrée et l'application
est en ligne. `fumee` est une alarme, pas une barrière. Reprendre après
l'étape 9, qui publie les textes.

---

## Étape 8 — Les variables d'environnement Vercel de production

Vercel → projet `over-learn-prod` → Settings → **Environment Variables** →
portée **Production**. La liste complète et le détail de chacune sont dans
[environnements.md](environnements.md) ; voici ce qui change par rapport à la
recette :

| Variable                               | Valeur de production                                                         |
| -------------------------------------- | ---------------------------------------------------------------------------- |
| `NEXT_PUBLIC_SUPABASE_URL`             | `https://<vingt lettres>.supabase.co` du projet de production                |
| `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` | la clé publiable **du projet de production**                                 |
| `SUPABASE_SECRET_KEY`                  | la clé secrète **du projet de production**                                   |
| `OVERLEARN_COOKIE_SECRET`              | une valeur **neuve** : `openssl rand -base64 48`, jamais celle de la recette |
| `OVERLEARN_APP_URL`                    | l'`url_web` déclarée à l'étape 6                                             |

**Et aucune des variables de la section « À ne JAMAIS poser en ligne »** de
`environnements.md` : `OVERLEARN_DEMO_PARENT_*`, `OVERLEARN_FOUNDATIONS_PAGE`,
`OVERLEARN_TUTOR_PREVIEW`. La dernière ouvre deux maquettes d'une fonction de
la V2 : un parent qui les trouve en conclut que le tutorat existe.

Les variables sont lues **à la construction**. Après les avoir posées,
relancer un déploiement de production (étape 7, l'approbation est à redonner).

> **Réussi quand** : la page d'accueil de l'`url_web` s'ouvre, et `/qui-joue`
> accepte de poser le verrou parental. Cet écran est le premier qui signe un
> cookie : s'il échoue, c'est `OVERLEARN_COOKIE_SECRET` qui manque.

---

## Étape 9 — Les réglages du projet Supabase de production

Ces réglages ne vivent pas dans le dépôt. La liste de référence est la section
« Réglages du projet Supabase de recette » de
[environnements.md](environnements.md) ; en production, trois diffèrent :

| Réglage                  | Production                                                         |
| ------------------------ | ------------------------------------------------------------------ |
| Inscriptions publiques   | **ouvertes** le jour du lancement, fermées jusque-là               |
| `simulation_enabled`     | **faux, et pour toujours** — c'est l'outil qui décale les horloges |
| Contenu de démonstration | **aucun**. Rien de `is_demo` dans la base des vraies familles      |

Puis, dans cet ordre, les gestes qui ne sont pas des réglages :

1. **Le SMTP** — sans lui, Supabase limite les courriels à trois par heure, et
   une famille sur quatre n'aura jamais son lien de confirmation. Voir
   `environnements.md`.
2. **Le premier administrateur** — [premier-admin.md](premier-admin.md).
3. **Les textes légaux**, publiés depuis l'administration par Aïda : sans eux,
   `record_consent` refuse tout consentement (OL005), donc personne ne peut
   créer de compte.

> **Réussi quand** : créer un compte parent de bout en bout sur l'`url_web`
> fonctionne — courriel de confirmation reçu, consentement accepté, un profil
> enfant créé. Puis **supprimer ce compte** : la production n'a pas de compte
> de test.

---

## Étape 10 — Basculer les clients sur la production

À faire **en dernier**, et seulement après l'étape 9 : une application qui
parle à une base sans textes légaux ne laisse créer aucun compte.

- **Web** : rien de plus. Les deux projets Vercel servent deux adresses.
- **iOS** : `apps/ios/Config/Local.xcconfig`, hors du dépôt →
  `OVERLEARN_SUPABASE_HOST = <vingt lettres>.supabase.co`. La clé publiable
  n'est pas écrite dans un fichier : elle est demandée à l'API Management au
  lancement. **Ne pas toucher `OVERLEARN_RECETTE_PROJECT_REF`** : cette valeur
  dit devant quel projet une **recette** a le droit de tourner, et les marches
  de recette refusent de démarrer si le fichier local y touche.
- **Android** : même principe, voir `scripts/recette-android.sh`.

> **Réussi quand** : l'application lancée sur un appareil crée un compte qui
> apparaît dans le tableau de bord de **production**, et rien n'apparaît dans
> celui de recette.

**Et les marches de recette continuent de viser la recette**, par construction :
elles lisent `OVERLEARN_RECETTE_PROJECT_REF` dans le fichier **versionné**, et
refusent si le `Local.xcconfig` prétend la redéfinir. Pour le vérifier :

```bash
bash scripts/garde-cible-recette.test.sh
```

> **Réussi quand** : « 11 cas, tous conformes. Viser autre chose que la recette
> depuis une marche de recette est refusé avant la moindre lecture de clé. »

---

## Après quoi

- Déployer la production **à la main**, cible par cible, chaque fois. Une
  fusion dans `main` ne déploie que la recette : c'est voulu, et cela veut dire
  qu'une mise en production est toujours une décision, jamais une conséquence.
- Le jour où un nom de domaine arrive, il change `url_web` dans
  `.github/cibles.json` et `OVERLEARN_APP_URL` sur Vercel — dans une pull
  request, comme le reste.
- La recette reste la recette : comptes de test, contenu `is_demo`, horloges
  décalées. C'est ce qui la rend utile, et ce qui interdit d'y mettre une
  famille réelle.
- **Le plan de la production est Free, donc elle se met en pause après sept
  jours sans requête** (étape 2). La question du passage à Pro se repose à la
  première famille réelle ou au premier abonnement payé, selon ce qui arrive
  d'abord.
