# ADR 0056 — Ne pas revérifier un arbre déjà vérifié

**Date :** 2026-11-29 · **Statut :** accepté · **Phase :** hors phase (outillage)

## Contexte

Le 2026-11-29, GitHub Actions a cessé de démarrer des jobs sur ce dépôt :
« recent account payments have failed or your spending limit needs to be
increased ». La facturation se répare ; la consommation, elle, avait grossi plus
vite que le projet. Ce document enregistre ce qu'on coupe, et surtout **ce qu'on
cesse de prouver en le coupant**.

Le dépôt est **privé** : chaque minute de coureur est comptée, et GitHub facture
**une minute entamée comme une minute pleine, par job**. Un job de six secondes
coûte donc une minute. C'est cette règle, et non la durée réelle, qui décide de
la facture.

Les durées réelles, relevées sur sept exécutions du dépôt entre le 2026-11-07 et
le 2026-11-29 (`gh run view`) :

| Job        | Durée observée      | Facturé |
| ---------- | ------------------- | ------- |
| `changes`  | 6 s à 10 s          | 1 min   |
| `quality`  | 1 min 10 à 1 min 31 | 2 min   |
| `database` | 3 min 18 à 3 min 34 | 4 min   |
| `e2e`      | 8 min 07 à 9 min 41 | 9–10    |
| `migrate`  | 24 s à 27 s         | 1 min   |
| `deploy`   | 1 min 07 à 1 min 10 | 2 min   |

Soit **17 minutes** pour une pull request qui touche du code, et **20 minutes**
pour la fusion qui suit. `e2e` pèse à lui seul 59 % de la facture d'une pull
request.

Et la fusion qui suit vérifie, dans l'immense majorité des cas, **exactement le
même contenu**. Ibrahima fusionne depuis son Mac (le plan Hobby de Vercel l'y
oblige, [ADR 0040](0040-mise-en-ligne-base-avant-application.md)) ; après la
fusion, l'arborescence de `main` est celle que la pull request venait de faire
passer au vert, byte pour byte. Le commit, lui, est neuf : un SHA de commit ne
peut donc servir à rien pour le constater.

## Décision

### 1. Comparer des arbres, pas des commits

Un **arbre** Git (`git rev-parse HEAD^{tree}`) est l'empreinte du **contenu** :
même arbre, mêmes fichiers, aux mêmes chemins, au même octet. Un commit de
fusion porte toujours un SHA neuf, même pour un arbre identique — c'est
précisément pourquoi la comparaison se fait sur l'arbre.

### 2. Un marqueur posé par l'exécution qui a réellement vérifié

Le job `marqueur` de `ci.yml` téléverse un artefact nommé
`arbre-verifie-<arbre>` **si et seulement si** `quality`, `database` **et** `e2e`
sont verts. Le job `deja-verifie` de `deploy.yml` demande à l'API Actions si cet
artefact existe pour l'arbre de `main` ; s'il existe, le job `ci` est sauté.

**Pourquoi un artefact et pas autre chose** — les trois autres pistes ont été
écartées pour des raisons précises, et il faut les connaître avant de « simplifier » :

- **un cache** (`actions/cache`) ne traverse pas les branches. Un cache écrit
  depuis une pull request est rangé sous `refs/pull/N/merge` ; une exécution sur
  `main` ne le voit pas. Le mécanisme serait mort-né ;
- **un statut ou un check** sur le commit demanderait `statuses: write` ou
  `checks: write` à un workflow qui exécute du code tiers (toutes les
  dépendances du monorepo). `ci.yml` s'en tient à `contents: read`, et c'est une
  décision de sécurité qu'on ne défait pas pour économiser des minutes ;
- **interroger l'API** pour « une exécution verte sur un commit de même arbre »
  serait **faux**. Sur une pull request, la CI vérifie l'arbre du commit de
  **fusion** (`github.sha`), pas celui du sommet de la branche — et l'API ne
  donne que le second (`head_sha`). On aurait conclu « vérifié » pour un arbre
  que personne n'a testé. C'est l'erreur qui aurait été la plus facile à
  écrire, et la plus difficile à voir.

`actions/upload-artifact` s'authentifie avec `ACTIONS_RUNTIME_TOKEN` et non avec
`GITHUB_TOKEN` : écrire ce marqueur **n'élargit aucune permission**. La lecture,
côté `deploy.yml`, demande `actions: read` sur ce seul job.

### 3. Les trois garanties, et comment elles sont tenues

**Un arbre qui n'est passé nulle part tourne toujours en entier.** Le marqueur
n'existe que s'il a été écrit par une exécution verte sur cet arbre exact. Sont
donc vérifiés normalement : une fusion qui a résolu un conflit (l'arbre produit
n'existait nulle part), un correctif poussé directement sur `main`, une fusion
dont la base a bougé depuis l'exécution de la pull request, un `main` reconstruit
par `rebase`, et tout arbre dont la CI avait sauté `e2e`.

**`migrate` et `deploy` tournent à chaque fusion.** Appliquer une migration et
mettre en ligne ne sont pas des vérifications : rien ne les remplace, et rien ne
les saute. `migrate` démarre quand `needs.ci.result` vaut `success` **ou**
`skipped`, jamais sur `failure` ni `cancelled`.

**Le même repli s'applique au filtre de chemins.** Le job `e2e` est conditionné
par `!cancelled() && needs.changes.outputs.web != 'false'`, et non par
`== 'true'` : si le job `changes` **tombe**, sa sortie est vide, et `== 'true'`
aurait fait sauter `e2e` — une panne de la détection aurait désarmé la
vérification en silence. L'exécution 46222497306 l'a montré en vrai : `changes`
refusé par la facturation, `e2e` sauté. C'était déjà le comportement de la
version précédente du fichier, et ce n'était pas voulu.

**Une défaillance de la détection fait tourner la suite, jamais l'inverse.** Le
job `deja-verifie` ne s'arrête jamais en erreur : `set +e`, chaque commande
gardée, `ignorer=false` par défaut, et `exit 0` en sortie. Et le `if` de `ci` est
`!cancelled() && needs.deja-verifie.outputs.ignorer != 'true'` : une sortie vide
— API muette, jeton refusé, `jq` absent, job entièrement perdu — vaut
« différent de `true` », donc la CI tourne. Sans `!cancelled()`, un
`deja-verifie` en échec **ferait sauter** `ci` par le jeu normal des `needs` :
c'est-à-dire sauter la vérification sur une panne. C'est le piège de ce
mécanisme, et c'est ce mot-clé qui l'évite.

### 4. Le filtre de chemins sort du YAML

Le classement chemin par chemin vit maintenant dans
`.github/filtre-chemins.sh`, appelé par le job `changes`, et
`.github/filtre-chemins.test.sh` le vérifie sur dix-neuf cas — **sur un Mac, en
une seconde, sans GitHub Actions**. C'est la seule façon de relire un filtre de
chemins quand les minutes sont bloquées, et un filtre qui se trompe ne casse
rien de visible : il saute silencieusement une vérification.

Le job gagne une seconde sortie, `ios`, pour le job macOS prévu en I1
([ADR 0054](0054-ci-ios-job-filtre-puis-xcode-cloud.md)) : le filtre est écrit,
relu et discuté une seule fois, même si son consommateur n'existe pas encore.

**L'ordre des motifs est la règle.** `supabase/` et `packages/` passent **avant**
la documentation : un `README.md` sous `packages/` n'est pas un texte, c'est un
paquet qui a bougé. Un changement dans `.github/workflows/` ou dans le filtre
lui-même fait tout tourner — une barrière qui change peut déplacer n'importe
quoi, y compris la décision de sauter.

### 5. `concurrency`

`ci.yml` prend deux régimes, et la clé change de forme :

- sur une pull request, groupe `ci-pr-<numéro>`, `cancel-in-progress: true` —
  une nouvelle poussée rend la précédente sans objet ;
- appelée par `deploy.yml`, groupe `ci-appel-<run_id>` (unique),
  `cancel-in-progress: false`.

L'ancienne clé, `${{ github.workflow }}-${{ github.ref }}`, valait
`Recette-refs/heads/main` pour toute CI appelée : deux fusions rapprochées se
partageaient le groupe et la seconde **annulait la CI de la première** — alors
que `deploy.yml` sérialise justement ses mises en ligne. Les deux préfixes
rendent de plus toute collision entre une exécution de pull request et une
exécution de `main` impossible à écrire, pas seulement improbable.

`deploy.yml` garde `cancel-in-progress: false`, et ce n'est pas un oubli : entre
`migrate` et `deploy`, il existe un instant où la base distante est migrée et
l'application pas encore déployée. Annuler là laisserait une base en avance et
une application en retard — précisément l'incident du 2026-11-06 que
l'[ADR 0040](0040-mise-en-ligne-base-avant-application.md) répare.

## Ce que la chaîne cesse de prouver — la limite, et pourquoi on l'accepte

C'est le paragraphe à lire d'abord après un incident.

**Avant**, une mise en ligne était précédée d'une exécution de la suite **sur le
coureur, sur l'arbre de `main`, à cet instant**. **Après**, elle peut être
précédée d'une exécution faite **plus tôt**, sur le **même arbre**, mais dans un
**autre environnement de coureur**.

Ce qui n'est donc plus prouvé au moment de la mise en ligne :

1. **que la suite passe encore aujourd'hui.** Entre les deux, l'image
   `ubuntu-latest` a pu changer de version, `pnpm install --frozen-lockfile` a pu
   tirer un paquet retiré du registre, `supabase/setup-cli@v3` a pu bouger de
   patch, Playwright a pu installer un Chromium différent. L'arbre est le même ;
   le monde autour, pas forcément. En pratique, la fenêtre est de **quelques
   minutes** — le temps d'une fusion locale — et pas de quelques jours ;
2. **que la même fusion refaite aujourd'hui donnerait le même arbre.** Elle n'a
   pas à le donner : on ne saute la CI que si l'arbre réellement présent sur
   `main` a un marqueur. Si la fusion a produit autre chose, il n'y a pas de
   marqueur ;
3. **rien sur la base distante.** La suite tourne contre une base **jetable**
   reconstruite depuis `supabase/migrations/`. Qu'elle soit passée hier ou
   maintenant ne dit rien de l'état réel du projet Paris — et ne l'a jamais dit.
   `migrate` continue de tourner à chaque fusion, et c'est lui qui rencontre la
   vraie base.

**Pourquoi c'est acceptable.** Ce que la seconde exécution apportait, c'était la
détection d'une **panne d'environnement**, pas d'une régression du code : le code
était identique. Or une panne d'environnement se voit aussi sur la pull request
suivante, à la minute où elle apparaît, et elle ne casse pas une mise en ligne —
elle la refuse. Payer dix-sept minutes par fusion pour avancer de quelques
minutes la découverte d'un paquet retiré du registre n'est pas un arbitrage
raisonnable sur un dépôt dont la facturation vient d'être suspendue.

**Comment forcer la suite complète quand on la veut quand même** — avant une
mise en ligne sensible, ou pendant un incident. Attention : un commit vide
(`git commit --allow-empty`) ne suffit pas, puisqu'il laisse l'arbre inchangé, et
`workflow_dispatch` sur « Recette » saute aussi la CI pour un arbre marqué. La
seule façon est de **retirer le marqueur** : page de l'exécution qui l'a écrit →
section **Artifacts** → supprimer `arbre-verifie-<arbre>`, puis **Run workflow**
sur « Recette ». L'arbre de `main` se lit en une commande :

```bash
git rev-parse main^{tree}
```

À essayer une fois à froid, pour savoir le faire, et pas le jour de l'incident.

## Conséquences

**Minutes facturées, mesurées sur les durées ci-dessus.**

| Forme                                            | Avant | Après  | Écart     |
| ------------------------------------------------ | ----- | ------ | --------- |
| Pull request « documentation seule »             | 7     | 7      | 0         |
| Pull request qui touche du code web              | 17    | **18** | **+1**    |
| Pull request `apps/ios` seul (à partir de I1)    | 17    | 7      | −10       |
| Fusion dans `main`, arbre déjà vérifié en entier | 20    | **4**  | **−16**   |
| Fusion dans `main`, arbre jamais vérifié         | 20    | 21     | +1        |
| **Cycle réel : une PR web + sa fusion**          | 37    | **22** | **−40 %** |

Le +1 sur la pull request est le job `marqueur` ; le +1 sur une fusion non
marquée est le job `deja-verifie`. **La pull request paie une minute pour que la
fusion en économise seize.** Une fusion « documentation seule » coûte une minute
de plus qu'avant (pas de marqueur, car `e2e` avait été sauté) : c'est assumé, le
levier qui l'effacerait est listé plus bas.

**Autres conséquences.**

- Un artefact par exécution verte, de quelques centaines d'octets, retenu
  **30 jours**. Un marqueur expiré est lu comme absent : la suite retourne. Les
  rapports Playwright en échec pèsent 4 Mo chacun — ce sont eux qui occupent le
  stockage d'artefacts, pas les marqueurs.
- **Protection de branche** : `main` n'en a aucune aujourd'hui (vérifié par
  l'API). Si elle arrive, le job `ci` sauté apparaîtra `skipped` et non
  `success` : une vérification **requise** bloquerait alors toute fusion dont
  l'arbre est déjà vérifié. Il faudra exiger `Recette / deja-verifie`, pas
  `Recette / ci / …`.
- `ci.yml` expose une sortie `arbre` par `workflow_call` : purement
  informative, pour lire dans les traces ce qui a été vérifié.
- **Rien dans cette ADR n'a été vérifié par une exécution d'Actions** : la
  facturation du dépôt était bloquée le jour où elle a été écrite. Deux
  contrôles tournent néanmoins hors Actions, et ils sont les seuls :
  `.github/filtre-chemins.test.sh` (dix-neuf cas) et
  `.github/forme-des-workflows.test.sh` (forme des deux fichiers).
- **Un point de validation inattendu** : en poussant la branche, GitHub a créé
  des exécutions qu'il a refusées en trois secondes pour cause de facturation
  (46221849079, 46222497306). La seconde montre néanmoins que GitHub a **analysé
  le fichier et construit le graphe des cinq jobs** : la syntaxe, les
  expressions `concurrency` (`format()`, `cancel-in-progress` conditionnel), les
  références `needs.changes.outputs.web` et le `if` multiligne de `marqueur`
  sont acceptés. **Aucune étape n'a tourné** : rien du comportement n'est
  vérifié, seulement la forme du fichier.
- **Ce second contrôle existe à cause d'un défaut réel de la PR qui porte cette
  ADR**, trouvé à la relecture par une autre session : une ligne
  `run: supabase stop` a été **perdue** en recomposant `ci.yml`, et l'étape
  gardait son `name` et son `if`. GitHub valide un fichier de workflow **en
  entier** et refuse une étape sans `run` ni `uses` : la CI aurait échoué au
  démarrage dès la reprise de la facturation, **sur chaque pull request**, pas
  seulement sur celle-là. La leçon n'est pas « mieux relire » — une ligne
  manquante ne ressemble à rien — mais : quand la seule validation disponible
  est mécanique, elle doit être écrite et versionnée, pas improvisée.

## Les leviers qu'on ne tire pas, et pourquoi

Posés ici pour qu'on ne les redécouvre pas, et qu'on ne les tire pas par réflexe.

1. **Sauter `database` sur un changement de documentation seule** (−4 min par
   pull request de documentation). Techniquement juste : un `.md` ne peut pas
   casser une politique RLS. Non fait parce que `database` est la barrière qui
   tient la règle non négociable n° 4 du `CLAUDE.md`, et qu'un filtre qui se
   trompe la désarmerait en silence. Le gain est de quatre minutes sur la forme
   la moins fréquente.
2. **Un marqueur « partiel »**, écrit quand `quality` et `database` sont verts et
   que `e2e` a été sauté par filtre, que `deploy.yml` accepterait après avoir
   rejoué le filtre sur sa propre base (−7 min par fusion de documentation).
   Non fait : cela demande que la décision du filtre soit recalculée sur `main`,
   avec une base de comparaison différente de celle de la pull request — et
   l'exécution 46215128878 montre que les deux bases ne donnent pas toujours le
   même verdict. Deux sortes de marqueurs pour sept minutes, dans une PR que la
   CI ne peut pas vérifier : non.
3. **Mettre `e2e` en matrice sur plusieurs machines.** Cela raccourcit le mur
   d'horloge et **augmente** la facture : chaque job entamé compte pour une
   minute pleine.
4. **Cacher `node_modules` entre jobs.** `setup-node` avec `cache: pnpm` le fait
   déjà ; l'installation n'est pas le poste coûteux, les 143 parcours
   Playwright le sont.

## Correctif du 2026-12-02 : `success()` regarde tout l'amont

Le saut de vérification décrit ici a eu un effet de bord qu'on n'avait pas vu,
et qui a tenu quatre fusions (#33, #32, #34, #35) : **la base était migrée,
l'application ne partait jamais en ligne**, et l'exécution était verte.

La cause est une règle de GitHub Actions. La condition implicite d'un job qui a
des `needs` est `success()`, et `success()` n'est pas « mes `needs` directs ont
réussi » : il est vrai quand **tous les jobs en amont, de proche en proche**, ont
réussi. Dans `deploy.yml` :

- `ci` est sauté dès qu'un marqueur existe — c'est tout l'objet de cet ADR ;
- `migrate` s'en protège, puisqu'il porte `needs.ci.result == 'skipped'` dans son
  propre `if`, et il tournait bien ;
- `deploy` n'avait que `needs: migrate`. Son `success()` implicite remontait
  jusqu'à `ci`, le voyait sauté, et sautait `deploy` aussi.

Rien n'était rouge : un job sauté n'est pas un job en échec. Le symptôme s'est vu
côté produit, pas côté CI — les écrans de l'application appelaient encore des
fonctions SQL que les lots 1 à 3 avaient remplacées.

Deux changements :

1. `deploy` porte sa condition en entier,
   `if: ${{ !cancelled() && needs.migrate.result == 'success' }}` : seul le
   résultat de `migrate` décide ;
2. `.github/forme-des-workflows.test.sh` gagne un sixième contrôle — **tout job
   qui dépend, transitivement, d'un job portant un `if` doit porter un `if`** —
   et les deux tests de forme sont désormais lancés par le job `quality`. Ils ne
   vivaient qu'en local, à la main : c'est exactement pour cela que le défaut a
   survécu à quatre fusions. Un test qui n'est jamais lancé ne garde rien.

La leçon généralise celle de la section précédente : dans un workflow où un job
peut être sauté volontairement, **aucun job en aval ne doit laisser `success()`
décider à sa place**.

Reste l'autre moitié du problème : rien n'était rouge pendant ces quatre
fusions, et les 143 parcours Playwright ne pouvaient pas le voir — ils jouent le
web et la base du même commit. C'est l'objet de l'ADR 0060, qui ajoute un test
de fumée après le déploiement.
