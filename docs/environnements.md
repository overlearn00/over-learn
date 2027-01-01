# Environnements, variables et mise en ligne

Ce fichier dit **où tourne Over'Learn**, **quelles variables chaque
environnement exige**, et **comment une fusion dans `main` arrive en ligne**.
Aucune valeur de secret n'y figure, et aucune n'y figurera jamais. Deux raisons,
et la première est devenue la plus grave : **`overlearn00/over-learn` est un
dépôt PUBLIC** (vérifié le 2026-12-22). Et même privé, un secret recopié dans un
fichier survit à sa rotation.

## UNE SEULE BASE, ET LES DEUX CIBLES LA PARTAGENT

**Décision d'Ibrahima du 2026-12-22, prise en connaissance de cause :
[ADR 0091](adr/0091-une-seule-base-assumee.md).** Il n'y a **qu'un projet
Supabase et qu'un projet Vercel**, et il n'y en aura pas d'autre tant que le
produit n'est pas rentable. Le projet actuel, déclaré « Recette » depuis le plan
design v2, **sert aussi de production** : c'est lui qui portera les familles.

|                          | Les deux cibles, `recette` **et** `production`                                     |
| ------------------------ | ---------------------------------------------------------------------------------- |
| Web                      | <https://over-learn.vercel.app> (projet Vercel `over-learn`)                       |
| Supabase                 | projet `over-learn`, `rpqlcqtzoeqyaajoxlrz`, Paris (`eu-west-3`), **plan gratuit** |
| Familles                 | **les vraies familles**, à côté des comptes de test                                |
| Inscriptions publiques   | **fermées** jusqu'au jour du lancement                                             |
| Outils de simulation     | `simulation_enabled` à **faux**, et pour toujours                                  |
| Contenu de démonstration | chargé, `is_demo`, supprimable d'un clic                                           |

`.github/cibles.json` déclare bien **deux cibles**, et les deux portent la même
`ref_supabase` et le même projet Vercel. Ce ne sont pas deux endroits : ce sont
deux **décisions** — « je fusionne » et « j'ouvre aux familles » —, et elles
atterrissent au même endroit. Le fichier le dit en tête, et chaque cible porte
un champ `base_partagee_avec` que `.github/forme-des-workflows.test.sh` vérifie
contre les `ref_supabase` déclarées : un champ redondant que personne ne
contrôle finit par mentir.

### Ce que cela change, et qu'il ne faut pas oublier

**TOUTE FUSION DANS `main` APPLIQUE SES MIGRATIONS ET DÉPLOIE SON CODE CHEZ LES
FAMILLES.** Il n'existe aucune base de répétition : ce qui part de `main` arrive
chez elles. Les barrières qui restent sont la revue de la pull request, les
tests pgTAP joués sur une base locale neuve avant la fusion, et le refus de
`migrate` quand l'environnement et la table ne s'accordent pas. Ce sont des
barrières réelles ; aucune n'est une répétition générale.

**Le verrou de déploiement découle de la base, pas du nom de la cible.** Le
groupe de concurrence de `deploy.yml` est une **constante**
(`deploiement-base-unique`). Un groupe par nom de cible ouvrirait deux couloirs
vers une seule base, et deux exécutions — une fusion et une mise en production
demandée à la main — pourraient migrer **en même temps**. Le test de forme des
workflows exige cette constante tant que deux cibles partagent une base, et
exigera l'inverse le jour où chacune aura la sienne.

**Des comptes de test vivent dans la base des familles.** `fumee` en crée un à
chaque fusion et l'efface ; trois marches de recette en créent à la demande.
Tout est recensé, avec ce qui reste exposé, dans
[ecrivains-automatiques.md](ecrivains-automatiques.md).

**Aucune sauvegarde du côté de Supabase.** Le plan gratuit n'en a pas, et les
exports ne s'y téléchargent même pas. La seule copie est celle que le Mac
d'Ibrahima fabrique chaque nuit : [sauvegarde.md](sauvegarde.md), avec ses deux
limites écrites franchement — jusqu'à 24 h de données perdues, et pas de copie
hors site.

**Le projet peut être mis en pause.** Un projet gratuit « peut » être suspendu
après une semaine de faible activité, et Supabase ne dit pas ce qu'est une
faible activité. `.github/workflows/maintien-base.yml` fait une vraie lecture
par jour ; il ne garantit rien, et il le dit lui-même.

### Ce que l'ancienne version de ce fichier disait, et pourquoi il ne le dit plus

Jusqu'au 2026-12-22, ce paragraphe décrivait **deux projets** : la recette ici,
la production « à créer », et le raisonnement qui veut qu'un environnement où
l'on casse des choses ne soit pas celui des familles. Ce raisonnement reste
juste — il n'a simplement pas été retenu, faute de budget, et la décision a été
prise en sachant ce qu'elle coûte. Le dire ici évite qu'une session suivante
« corrige » la table des cibles en croyant réparer un oubli.

### La CLI Supabase appelle ce projet `production`, et ce n'est plus un piège

Toute commande liée termine sa réponse par
`"target":{...,"project_name":"over-learn","environment":"production"}`. C'est le
vocabulaire de **branches** de Supabase : la branche principale d'un projet s'y
nomme toujours `production`. `supabase branches list` répond `{"branches":[]}`,
et `supabase projects list` ne rend **qu'un projet** — `over-learn`,
`eu-west-3`. Autrefois cette étiquette était trompeuse (le projet était la
recette et se disait production) ; depuis l'ADR 0091 elle dit la vérité. La
prudence qu'elle appelait reste la bonne : **une commande destructrice lancée
ici tombe chez les familles.**

---

## Variables d'environnement de l'application web

Toutes sont lues en **un seul endroit** : `apps/web/lib/env.ts`. Une règle
ESLint interdit `process.env` ailleurs — sans cela, une clé secrète finirait un
jour lue depuis un composant client, donc envoyée au navigateur.

### Obligatoires

| Variable                               | Où la prendre                                     | Pourquoi elle est obligatoire                                                                                                                                                                                                                       |
| -------------------------------------- | ------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `NEXT_PUBLIC_SUPABASE_URL`             | Supabase → Project Settings → Data API            | Adresse de la base. Publique par nature.                                                                                                                                                                                                            |
| `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` | Supabase → Project Settings → API Keys            | Clé publiable. **Publique par construction** : ce n'est pas elle qui protège les données, c'est la RLS.                                                                                                                                             |
| `SUPABASE_SECRET_KEY`                  | Supabase → Project Settings → API Keys (`secret`) | **Contourne la RLS.** Ne quitte jamais le serveur : aucun préfixe `NEXT_PUBLIC_`, et `createServiceClient()` refuse de s'exécuter dans un navigateur. Sert à l'invitation d'un membre d'équipe et au webhook Stripe.                                |
| `OVERLEARN_COOKIE_SECRET`              | à générer : `openssl rand -base64 48`             | Signe le verrou parental et le choix du profil enfant. **En production, l'application refuse de démarrer sans lui** (32 octets minimum) : sans signature, un enfant qui ouvre les outils de développement écrit `deverrouille=1` et passe la porte. |
| `OVERLEARN_APP_URL`                    | `https://over-learn.vercel.app`                   | URL écrite dans les liens envoyés par courriel. Sans elle, Vercel fournit `VERCEL_URL`, qui change à chaque déploiement : un lien d'invitation pointerait sur une URL de prévisualisation.                                                          |

### Optionnelles, et ce que coûte leur absence

| Variable                | Absente ?                                                             |
| ----------------------- | --------------------------------------------------------------------- |
| `STRIPE_SECRET_KEY`     | Le paiement est indisponible, et l'écran le dit. Le reste fonctionne. |
| `STRIPE_WEBHOOK_SECRET` | Idem. Un webhook non signé est refusé.                                |

### À ne JAMAIS poser en ligne

| Variable                                                       | Pourquoi                                                                                                 |
| -------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------- |
| `OVERLEARN_DEMO_PARENT_A_EMAIL` / `…_PASSWORD`, `…_PARENT_B_…` | Comptes de la base locale, mots de passe triviaux.                                                       |
| `OVERLEARN_FOUNDATIONS_PAGE`                                   | Ouvre `/foundations`, qui se connecte à ces comptes.                                                     |
| `OVERLEARN_TUTOR_PREVIEW`                                      | Ouvre deux maquettes d'une fonction de la V2. Un parent qui les trouve en conclut que le tutorat existe. |

> **Vérifier `OVERLEARN_COOKIE_SECRET` sur Vercel avant tout.** C'est la seule
> variable obligatoire qui n'existe nulle part ailleurs : elle se génère, donc
> personne ne pense à la poser. Son absence ne casse pas l'accueil — elle casse
> le premier écran qui signe un cookie (`/qui-joue`, le verrou parental). Dans
> Vercel : Project Settings → Environment Variables → Production. Après l'avoir
> ajoutée, **relancer un déploiement** : les variables sont lues à la
> construction.

---

## Mise en ligne : la base d'abord, l'application ensuite

Deux fichiers dans `.github/workflows/` :

- **`ci.yml`** — les barrières. Se déclenche sur chaque _pull request_, et est
  appelé (`workflow_call`) par le workflow de déploiement. Trois jobs : `quality`
  (tokens, textes en dur, format, lint, types, build), `database` (migrations
  sur une base jetable, `supabase db lint`, tests pgTAP, dérive des types et du
  repli français), `e2e` (parcours dans un vrai navigateur). Deux jobs de
  service l'encadrent : `changes`, qui décide ce que le changement touche, et
  `marqueur`, qui enregistre l'arbre vérifié quand les trois sont verts.
- **`deploy.yml`** (« Déploiement ») — se déclenche sur `push` dans `main`, et
  à la main pour la production : `cible` → `deja-verifie` → `ci` → `migrate`
  (`supabase db push`) → `deploy` (`vercel deploy --prod`) → `fumee`. Chaque
  étape attend la précédente. **Le job `cible` nomme l'environnement visé** —
  toujours `recette` sur une fusion — et refuse de démarrer si la cible n'est
  pas déclarée en entier dans `.github/cibles.json` (ADR 0089).

**Pourquoi cet ordre, et pourquoi Vercel ne déploie plus tout seul.** Un
déploiement Git part dès que `main` bouge ; la base, elle, n'avance que si
quelqu'un lance `supabase db push`. L'application neuve rencontrait donc
l'ancienne base : colonne absente, fonction inconnue, écrans en erreur le temps
que la migration soit jouée à la main. Le déploiement automatique de Vercel est
donc coupé par `apps/web/vercel.json` :

```json
{ "git": { "deploymentEnabled": { "main": false } } }
```

Ce réglage ne concerne que les déploiements **issus de Git** : `vercel deploy`
par jeton continue de fonctionner, et c'est ce que fait le workflow.

**Effet de bord bienvenu.** Le plan Hobby de Vercel refuse un déploiement Git
dont l'auteur du commit n'est pas membre de l'équipe — c'est ce qui bloquait la
mise en ligne le 2026-11-07, et ce qui obligeait à fusionner depuis une seule
machine. Un déploiement par jeton ne passe pas par cette vérification.

**Minutes d'Actions.** Le dépôt est public : les minutes ne sont pas comptées
aujourd'hui. Tant qu'il était privé, elles l'étaient, et le redeviendraient :
GitHub facture alors **une minute entamée comme une minute pleine, par job** : un job
de six secondes coûte une minute. Cinq économies, dans l'ordre où elles ont
été posées :

1. `ci.yml` ne se déclenche plus sur `push: main` (il y était appelé par
   `deploy.yml`, donc tournait deux fois) ;
2. la construction de l'application est faite par Vercel, pas par le coureur ;
3. le job `e2e` est sauté quand le changement ne touche ni le web ni rien
   d'exécutable. Le classement vit dans `.github/filtre-chemins.sh` ;
4. la CI n'est **pas rejouée** sur `main` quand l'arbre fusionné est celui qui
   vient de passer au vert sur la _pull request_ — dix-sept minutes qui ne
   reprouvaient rien. `migrate` et `deploy` tournent, eux, à chaque fusion.
   [ADR 0056](adr/0056-ne-pas-reverifier-un-arbre-deja-verifie.md) dit ce que la
   chaîne cesse de prouver et comment forcer la suite complète quand on la veut.
5. **toute _pull request_ s'ouvre en BROUILLON, et les cinq jobs sautent tant
   qu'elle l'est.** La suite complète est jouée en local, sa sortie réelle est
   collée dans la description, puis la _pull request_ est marquée prête — et ce
   clic déclenche l'exécution unique. Une PR relue en trois poussées coûtait
   jusqu'à trois exécutions ; elle en coûte une.
   [ADR 0057](adr/0057-mode-gratuit-brouillon-d-abord.md).

**Les deux contrôles qui tournent sans GitHub Actions.** À lancer avant de
toucher à `.github/` — ils ne demandent ni Actions ni `pnpm install` :

```bash
bash .github/filtre-chemins.test.sh
```

```bash
bash .github/forme-des-workflows.test.sh
```

Le premier vérifie, sur dix-neuf cas, ce qu'un changement déclenche. Le second
vérifie la forme des deux workflows : toute étape a un `run` ou un `uses`, tout
job un `runs-on` ou un `uses`, aucun identifiant de job en double — et, dans
`ci.yml` seulement, que **chaque job porte la garde de brouillon**. Il existe
parce qu'une ligne `run: supabase stop` a été perdue en recomposant `ci.yml` —
l'étape gardait son `name` et son `if`, et GitHub aurait refusé **le fichier
entier** au premier démarrage, sur chaque _pull request_. Une ligne manquante ne
ressemble à rien à la relecture.

> **Protection de branche.** `main` n'en a aucune aujourd'hui. Si elle arrive,
> attention : les jobs d'un workflow appelé sont préfixés par le workflow
> appelant (`Déploiement / ci / quality`, `… / ci / database`, `… / ci / e2e`) —
> mais ces trois-là apparaissent `skipped` quand l'arbre est déjà vérifié, et
> une vérification **requise** et sautée bloque la fusion. Exiger
> `Déploiement / deja-verifie`, qui tourne toujours.

### Budget de minutes

Le projet tourne sur le **quota gratuit** d'Actions, et non sur une facture : la
facturation du compte est bloquée depuis le 2026-11-29 (« recent account
payments have failed or your spending limit needs to be increased »). Un quota
gratuit ne se dépasse pas — il s'arrête. Un mois épuisé, c'est une _pull
request_ qui ne peut plus être vérifiée du tout, pas une ligne de plus sur une
facture. D'où ce budget.

#### Ce qu'une _pull request_ coûte, job par job

Mesuré sur les exécutions réelles de novembre 2026, arrondi comme GitHub
arrondit — **à la minute pleine, par job** :

| Job            | Durée observée      | Facturé |
| -------------- | ------------------- | ------- |
| `changes`      | 6 à 10 s            | 1 min   |
| `quality`      | 1 min 10 à 1 min 31 | 2 min   |
| `database`     | 3 min 18 à 3 min 34 | 4 min   |
| `e2e`          | 8 min 07 à 9 min 41 | 10 min  |
| `marqueur`     | quelques s          | 1 min   |
| `deja-verifie` | quelques s          | 1 min   |
| `migrate`      | 24 à 27 s           | 1 min   |
| `deploy`       | 1 min 07 à 1 min 10 | 2 min   |

Trois cycles, de la poussée à la mise en ligne :

| Cycle                                  | Détail                               | Minutes |
| -------------------------------------- | ------------------------------------ | ------- |
| PR qui touche le web, puis fusion      | 18 (CI + marqueur) + 4 (fusion)      | **22**  |
| PR de documentation seule, puis fusion | 7 (`e2e` sauté) + 4                  | **11**  |
| PR `apps/ios/` seule, puis fusion      | 7 (`e2e` sauté, hors jobs macOS) + 4 | **11**  |

**Zéro minute** pour : une poussée sur un brouillon, une relecture, un
commentaire. Le coût part au clic sur « Ready for review ».

**Ce que le mode gratuit change vraiment.** Avant, chaque poussée sur une PR
ouverte relançait les dix-huit minutes ; `cancel-in-progress` n'en récupérait
qu'une partie, et seulement si la poussée arrivait pendant l'exécution. Une PR
relue en trois poussées pouvait coûter cinquante minutes. Elle en coûte
dix-huit.

#### La limite du mois

|             | Minutes incluses par mois | Stockage d'artefacts |
| ----------- | ------------------------- | -------------------- |
| GitHub Free | **2 000**                 | 500 Mo               |
| GitHub Pro  | 3 000                     | 1 Go                 |

Le compteur **se remet à zéro le 1er du mois**, à l'heure UTC. Les coureurs
Linux comptent **au tarif simple** ; macOS compte **dix fois**, Windows deux
fois. **Ce compteur ne vaut que pour un dépôt privé** : le dépôt est public, et
les coureurs standard y sont gratuits, macOS compris. C'est ce qui a permis
d'ajouter les jobs iOS (`ios-compilation`, `ios-parcours`), que
l'[ADR 0054](adr/0054-ci-ios-job-filtre-puis-xcode-cloud.md) écartait du temps
où le dépôt était privé. S'il le redevenait, dix minutes de Mac coûteraient
**cent minutes** de quota : ces jobs seraient à revoir en premier.

À 22 minutes le cycle complet, 2 000 minutes valent **environ 90 cycles par
mois** — trois par jour, tous les jours. Le projet en est loin, et c'est le but :
la marge sert aux jours où l'on reprend une PR quatre fois.

**Le stockage compte aussi**, et il est plus vite épuisé que les minutes : un
rapport Playwright pèse des dizaines de mégaoctets (captures, traces, vidéos).
D'où les rétentions :

- **rapport Playwright : 3 jours**, et seulement en cas d'échec. Passé trois
  jours, le code a bougé : on relance plutôt qu'on ne lit ;
- **marqueur `arbre-verifie-…` : 30 jours**, et c'est voulu. Il pèse quelques
  octets, et c'est sa durée de vie qui fait l'économie — un marqueur expiré est
  lu comme absent, donc la CI retourne.

#### Où regarder

1. **Le compteur du mois** — <https://github.com/settings/billing>, section
   _Plans and usage_ → _Actions_ : minutes consommées sur minutes incluses, et
   la date de remise à zéro. C'est la seule page qui dit la vérité sur le quota
   restant ; le dépôt, lui, n'affiche que ses propres exécutions.
2. **Ce que chaque exécution a coûté** — onglet _Actions_ du dépôt → une
   exécution → _Usage_ (en bas du résumé) : le temps facturé job par job. C'est
   là qu'on vérifie un chiffre du tableau ci-dessus plutôt que de le croire.
3. **Le stockage** — même page de facturation, section _Storage_. Un pic
   signifie presque toujours des rapports Playwright accumulés.

**Quand le quota approche de la fin** : les leviers, dans l'ordre, sont de
sauter `database` sur une PR de documentation seule (−4 min), de ne garder
`e2e` que sur la PR et jamais sur la fusion, et de relire en local plutôt que de
marquer prête une PR qu'on sait incomplète. Aucun de ces leviers ne touche aux
tests pgTAP : ce qui prouve que la base refuse un accès interdit ne s'économise
pas.

### Où tourne le serveur de l'application

`apps/web/vercel.json` épingle la région de calcul :

```json
{ "regions": ["cdg1"] }
```

`cdg1` est Paris. Sans cette ligne, Vercel place les fonctions dans sa région
par défaut (Washington), et la promesse de la page d'accueil — « Hébergé en
France » — ne serait vraie que de la BASE. Or le serveur de l'application lit
les prénoms des enfants et les adresses des familles à chaque rendu : il est
tout autant concerné.

La base, elle, est déjà en EU (`eu-west-3`, Paris) depuis la création du
projet Supabase. Les deux moitiés sont maintenant dans le même pays, et la
phrase du site est exacte.

### Règle de fusion : qui signe le commit de fusion

**On ne fusionne JAMAIS une pull request depuis l'interface de GitHub ni avec
`gh pr merge`.** La fusion se fait en local, puis se pousse :

```bash
git checkout main && git pull --ff-only
git merge --no-ff <branche> && git push
```

**Pourquoi.** Une fusion faite par GitHub crée un commit dont l'auteur est le
compte connecté — ici `ibou1003`, qui n'est pas propriétaire du projet Vercel.
Le plan Hobby de Vercel **refuse** un déploiement dont l'auteur du commit n'est
pas membre du dépôt privé, et un dépôt privé sur ce plan n'accepte aucun
collaborateur. Le déploiement part alors dans un état qui ne se résout jamais :
le 2026-11-08, le job `deploy` a attendu **six heures** avant que GitHub ne le
tue, sans un mot d'erreur dans le journal.

Une fusion locale, elle, porte l'identité configurée dans ce dépôt — celle du
propriétaire :

```bash
git config user.email   # doit répondre overlearn00@gmail.com
```

Le workflow ne se contente plus de faire confiance : il crée le déploiement
avec `--no-wait`, puis interroge l'API de Vercel toutes les dix secondes et
échoue au bout de dix minutes, ou dès que l'état devient `ERROR` ou `CANCELED`.
Un déploiement refusé coûte désormais dix minutes, pas six heures.

### Les six secrets GitHub (et une variable), pas à pas

À créer **par Ibrahima**. Les valeurs ne passent ni par cette conversation, ni
par un fichier du dépôt : une fois collées dans GitHub, elles ne sont plus
lisibles, même par leur auteur.

**Depuis le lot P1 (2026-12-11), ils ne vivent pas tous au même endroit**, et
la distinction n'est pas cosmétique. Trois désignent une **cible** et vivent
dans l'**environnement GitHub** qui porte son nom
(`Settings → Environments → <cible> → Environment secrets`) :
`SUPABASE_PROJECT_REF`, `SUPABASE_DB_PASSWORD`, `VERCEL_PROJECT_ID`. Trois
désignent un **compte** et restent au niveau du dépôt
(`Settings → Secrets and variables → Actions`) : `SUPABASE_ACCESS_TOKEN`,
`VERCEL_TOKEN`, `VERCEL_ORG_ID`.

Un secret qui désigne une cible et qui vit au niveau du dépôt est une **cible
cachée** : tout job le reçoit, quel que soit l'environnement qu'il prétend
viser. C'est ainsi qu'un déploiement de production aurait migré la recette en
s'annonçant production. `migrate` et `fumee` comparent donc la référence que
leur rend l'environnement à celle que déclare `.github/cibles.json`, et
s'arrêtent avant d'écrire si elles diffèrent —
[ADR 0089](adr/0089-la-cible-du-deploiement-est-nommee-et-verifiee.md).

**Les deux cibles visant la même base, les trois secrets de cible ont la même
valeur dans les deux environnements** (`recette` et `production`). Ce n'est pas
une duplication inutile : c'est ce qui permet à `migrate` et `fumee` de
comparer, et c'est la divergence éventuelle entre les deux qui sert de barrière.
Un environnement `production` créé sans ses propres secrets retomberait sur ceux
du dépôt, et le job s'arrêterait — en le disant.

La marche à suivre complète, dans l'ordre, et ce qu'on voit à chaque étape :
[mise-en-production.md](mise-en-production.md).

| Secret                  | Où le prendre                                                                                                                                                                                                                                              |
| ----------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `SUPABASE_ACCESS_TOKEN` | **Dépôt.** <https://supabase.com/dashboard/account/tokens> → _Generate new token_, nommé `github-actions-recette`. Visible **une seule fois**. Ce jeton porte le compte, donc les deux cibles.                                                             |
| `SUPABASE_DB_PASSWORD`  | **Environnement de la cible.** Mot de passe de la base du projet (celui donné à la création). Perdu : Project Settings → Database → _Reset database password_. Le réinitialiser **invalide les chaînes de connexion en cours**.                            |
| `SUPABASE_PROJECT_REF`  | **Environnement de la cible.** `rpqlcqtzoeqyaajoxlrz` pour la recette — la référence du projet, lisible dans son URL. Pas un secret : elle est aussi déclarée en clair dans `.github/cibles.json`, et c'est l'accord entre les deux que `migrate` vérifie. |
| `VERCEL_TOKEN`          | **Dépôt.** <https://vercel.com/account/settings/tokens>, **connecté avec le compte `overlearn00@gmail.com`** (propriétaire du projet), portée _Over_Learn_, nommé `github-actions-recette`.                                                                |
| `VERCEL_ORG_ID`         | **Dépôt.** Vercel → Team Settings → General → _Team ID_.                                                                                                                                                                                                   |
| `VERCEL_PROJECT_ID`     | **Environnement de la cible.** Vercel → projet `over-learn` → Settings → General → _Project ID_. Le NOM du projet, lui, est déclaré dans `.github/cibles.json`, et `deploy` le compare.                                                                    |

Et **une variable**, qui n'est pas un secret :

| Variable                   | Où la poser, et pourquoi ce n'est pas un secret                                                                                                                                                                                                                                                                                 |
| -------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `SUPABASE_PUBLISHABLE_KEY` | **`Settings → Environments → recette → Variables`.** La clé publiable du projet (Project Settings → API Keys). C'est celle que le site sert déjà à chaque visiteur : la ranger en « secret » ne protégerait rien et donnerait une valeur de plus à faire tourner. Seul `maintien-base.yml` l'emploie, pour une lecture anonyme. |

#### Aucun secret pour le test de fumée : le compte est éphémère

Le job `fumee` de `Déploiement` joue deux parcours sur le site **réellement en
ligne** de la cible, après le déploiement : supprimer un profil enfant, et enregistrer une
préférence de lecture. Ce sont les deux gestes que les lots 1 à 3 ont déplacés
en Postgres, et les deux qui sont restés cassés quatre fusions durant sans que
rien ne devienne rouge (ADR 0060).

**Il n'y a rien à poser.** Le compte de fumée n'existe plus entre deux
exécutions : le job le crée, s'en sert, puis l'efface — même quand le test
échoue (ADR 0065).

| Ce dont le job a besoin  | D'où ça vient                                                                                                                                                                                                                                                                                                     |
| ------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| La clé secrète du projet | Lue à la demande par l'API Management, avec `SUPABASE_ACCESS_TOKEN`, celui que `migrate` possède déjà. Masquée par `::add-mask::` avant tout usage, jamais écrite dans `GITHUB_ENV`.                                                                                                                              |
| Un mot de passe          | `openssl rand -hex 24`, tiré dans le runner, masqué, jeté avec le compte.                                                                                                                                                                                                                                         |
| Un code parental         | Six chiffres tirés de `/dev/urandom`, masqués.                                                                                                                                                                                                                                                                    |
| Une adresse              | `fumee+<exécution>-<tentative>-<16 hex>@example.com`, confirmée d'office — `example.com` est réservé par la RFC 2606 et ne reçoit aucun courriel. Les seize chiffres au hasard sont du lot P2 : un identifiant d'exécution se devine, et une adresse devinable peut être inscrite d'avance par quelqu'un d'autre. |

**Personne ne connaît ces valeurs, pas même pendant qu'elles existent**, et
aucun identifiant de recette n'est stocké nulle part. C'est la règle de
`CLAUDE.md` tenue par la suppression de l'objet à protéger, et non par la
discipline de celui qui le garde.

L'ordre des étapes est une mesure de sécurité : dépendances et navigateur
AVANT, test APRÈS. La clé secrète ne vit que dans le shell de l'étape qui
prépare le compte et dans celui du nettoyage — jamais dans l'environnement de
`pnpm fumee`, ni d'aucune dépendance qu'il charge.

Le nettoyage est en `always()`, et il a **deux chemins** : par identifiant, ou
— si la création a réussi côté serveur et échoué côté client — par l'adresse,
qui est connue avant la création. `parents.id` référence
`auth.users (id) on delete cascade`, donc effacer l'utilisateur efface le
parent, ses enfants et tout ce qui pend dessous. S'il échoue malgré tout, il
écrit en clair qu'un compte est resté, et lequel.

**Depuis le lot P2, trois verrous précèdent ce `DELETE`**, parce qu'il tombe
désormais dans la base des familles : la forme de l'adresse est exigée, la fiche
du compte est **relue** et son adresse comparée (l'adresse trouvée n'est jamais
affichée — elle peut être celle d'une vraie famille), et la réponse de la
recherche par adresse n'est plus journalisée, même en échec. Le détail, et ce
qui reste exposé, sont dans
[ecrivains-automatiques.md](ecrivains-automatiques.md).

La trace Playwright est **éteinte** sur ce parcours : elle enregistrerait le
jeton du compte et le code tapé, dans une pièce jointe déposée avant le
nettoyage.

Un échec de `fumee` ne défait rien — la base est migrée et l'application est en
ligne ; c'est une alarme, pas une barrière.

Une fois les secrets de déploiement posés : onglet **Actions** → workflow
**Déploiement** → _Run workflow_ → cible **recette**. Il doit nommer sa cible,
passer les trois jobs de CI, afficher « Migrations à appliquer » (vide si tout
est déjà en place), puis déployer.

**Si `migrate` échoue** sur l'authentification, le secret en cause est
`SUPABASE_ACCESS_TOKEN` ou `SUPABASE_DB_PASSWORD` ; sur une migration, lire son
message : elle n'a rien appliqué, et l'application n'a pas été déployée — c'est
exactement le but de l'ordre.

---

## Réglages du projet Supabase (recette ET production : c'est le même)

Ces réglages ne sont pas dans le dépôt : ils vivent dans le tableau de bord du
projet. À vérifier après chaque intervention.

1. **TOTP activé** — Authentication → Multi-Factor → _TOTP (App Authenticator)_.
   Sans lui, personne ne peut inscrire de second facteur, et comme `is_staff()`
   exige `aal2`, **l'administration est fermée à tout le monde**.
2. **Inscriptions publiques fermées** — Authentication → Sign In / Up →
   _Allow new users to sign up_ décoché. C'est la décision du plan design v2 :
   les visiteurs passent par la démonstration, les familles de test sont créées
   depuis `/admin/simulation`, l'équipe est invitée depuis `/admin/equipe`.
   Fermer côté projet et non côté application, c'est fermer aussi l'API : un
   appel direct à `/auth/v1/signup` est refusé lui aussi.
3. **URL d'authentification** — Site URL `https://over-learn.vercel.app`,
   redirections autorisées `…/auth/callback` **et** `…/auth/callback**`. La
   seconde est nécessaire parce que l'application ajoute `?next=/chemin`, et
   qu'un `*` simple ne franchit pas les barres obliques.
4. **Seau `media` privé** — Storage → `media` → pas de lecture publique. Les
   images sont servies par URL signée.
5. **Modèle de courriel d'invitation** — Authentication → Email Templates →
   _Invite user_. Remplacer le lien `{{ .ConfirmationURL }}` par :

   ```
   {{ .SiteURL }}/auth/callback?token_hash={{ .TokenHash }}&type=invite&next=%2Fnouveau-mot-de-passe
   ```

   **Ce n'est pas cosmétique.** `ConfirmationURL` ramène la session dans le
   _fragment_ de l'URL (`#access_token=…`), et un fragment ne part jamais vers
   le serveur : `/auth/callback` ne voit alors ni `code` ni `token_hash`, et la
   personne invitée tombe sur « ce lien n'est plus valable ». Avec
   `token_hash`, le serveur vérifie lui-même le jeton. Le contenu français du
   message est dans `supabase/templates/invite.html` — recopier son corps dans
   le tableau de bord, qui n'a pas accès au dépôt. La pile locale lit ce
   fichier depuis `supabase/config.toml`, et un test de bout en bout suit le
   lien jusqu'à l'écran du second facteur.

6. **Modèle de courriel « mot de passe oublié »** — Authentication → Email
   Templates → _Reset password_. Même remplacement, avec `type=recovery` :

   ```
   {{ .SiteURL }}/auth/callback?token_hash={{ .TokenHash }}&type=recovery&next=%2Fnouveau-mot-de-passe
   ```

   Les applications iOS et Android demandent ce courriel, et son lien s'ouvre
   dans le navigateur : sans `token_hash`, il ne peut pas être vérifié. Corps du
   message dans `supabase/templates/recovery.html`.

   Sur un appareil où ce compte n'est pas ouvert, le site montre d'abord son
   adresse et demande de continuer (ADR 0096).

7. **`simulation_enabled` à faux** — c'est sa valeur de migration, donc rien à
   faire, mais c'est à **vérifier** : ouvert, il donnerait accès au travail des
   enfants des comptes de test et à leur horloge.

---

## Courriels sortants : SMTP dédié (Brevo)

**Pourquoi c'est bloquant, et pas un raffinement.** Le serveur de courriel
intégré de Supabase est limité à quelques messages par heure et n'est pas prévu
pour la production : il est explicitement destiné aux tests. Les invitations
d'équipe, la confirmation d'adresse et la réinitialisation de mot de passe
passent par lui. Trois invitations d'affilée, et la quatrième est refusée avec
`over_email_send_rate_limit` — l'écran dira « trop de tentatives », ce qui est
vrai sans être utile.

**Fournisseur proposé : Brevo** (ex-Sendinblue), société française, serveurs en
Europe — cohérent avec le choix de la région EU pour la base, et avec le RGPD
puisque les adresses des familles transitent par ce service. Palier gratuit :
300 courriels par jour, largement au-delà de ce que la recette consomme.

**Le compte est créé par Ibrahima** (rien n'est créé chez un tiers sans son
accord). Ensuite :

1. Brevo → _Senders, Domains & Dedicated IPs_ → **authentifier un domaine**
   (ou, en recette, déclarer l'adresse d'expédition et valider le courriel de
   vérification). L'authentification de domaine demande d'ajouter des
   enregistrements **DKIM** et **SPF** chez le registraire : sans eux, les
   courriels partent en indésirables, ce qui est pire qu'une limite de débit —
   l'invitation semble envoyée et n'arrive jamais.
2. Brevo → _SMTP & API_ → onglet **SMTP** : relever le serveur
   (`smtp-relay.brevo.com`), le port (`587`), l'identifiant (l'adresse du
   compte) et **créer une clé SMTP**. La clé est affichée une seule fois.
3. Supabase → Project Settings → Authentication → **SMTP Settings** →
   _Enable custom SMTP_, puis : hôte, port 587, identifiant, clé SMTP comme mot
   de passe, adresse d'expédition (`no-reply@` du domaine authentifié) et nom
   d'expéditeur `Over'Learn`.
4. Authentication → Rate Limits : relever la limite d'envoi, qui reste basse
   tant que le SMTP intégré est en place.
5. **Éprouver avant d'en avoir besoin** : inviter une adresse à soi depuis
   `/admin/equipe`, et vérifier que le courriel arrive, que le lien ramène sur
   `https://over-learn.vercel.app`, et qu'il n'est pas classé en indésirable.

> Les **modèles** de courriel (Authentication → Email Templates) sont encore
> ceux de Supabase, en anglais. Ils seront à traduire — ce n'est pas du contenu
> `ui_strings` : ils vivent dans le projet Supabase, et leur traduction est une
> tâche à part.

---

## Pour mémoire : ce qui n'est pas automatisé, et pourquoi

- **Nommer le premier administrateur** : une écriture SQL faite une seule fois
  par le propriétaire du projet (`docs/premier-admin.md`). Une migration
  donnerait l'administration à une adresse personnelle sur **toute** base où
  les migrations tournent, celle de la CI comprise.
- **Charger le contenu de démonstration** :
  `supabase/snippets/contenu-demo.sql`, à jouer dans le SQL Editor. Du contenu
  n'est pas du schéma, et il doit pouvoir partir d'un clic
  (`/admin/simulation` → supprimer le contenu de démonstration).
- **Les réglages du tableau de bord Supabase** ci-dessus : ils n'ont pas de
  représentation dans le dépôt. D'où cette liste.
- **La sauvegarde de la base** : le script est versionné, mais c'est Ibrahima
  qui pose l'entrée du Trousseau et charge l'agent `launchd`
  ([sauvegarde.md](sauvegarde.md)). Aucun agent n'installe un `launchd` sur la
  machine de quelqu'un d'autre, et aucun ne connaît le mot de passe de la base.
- **Le réveil d'un projet mis en pause** : à la main, depuis le tableau de bord.
  Supabase ne documente aucune façon de le faire autrement.
