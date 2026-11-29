# ADR 0057 — Mode gratuit : brouillon d'abord, une seule exécution par PR

**Date :** 2026-11-29 · **Statut :** accepté · **Phase :** transverse (CI)

## Contexte

Depuis le 2026-11-29, GitHub refuse de démarrer les jobs du dépôt : « recent
account payments have failed or your spending limit needs to be increased ».
Aucune _pull request_ n'est vérifiée par la CI. La décision d'Ibrahima est de
**rester sur le quota gratuit** d'Actions plutôt que de relancer une facture,
et de travailler en local en attendant qu'il reparte
(`docs/brief-mode-gratuit-et-apple.md`).

**Un quota gratuit ne se comporte pas comme une facture.** Une facture
s'allonge ; un quota s'arrête. Épuisé, il n'y a plus de vérification du tout
jusqu'au 1er du mois — pas une ligne de plus à payer. La différence change ce
qu'on optimise : il ne s'agit plus de dépenser moins, mais de **ne jamais
dépenser pour rien**, parce que ce qui est dépensé pour rien manque à une
vraie vérification.

Or l'essentiel de la dépense inutile ne venait pas des jobs : elle venait du
**moment** où ils tournaient. Une _pull request_ est relue, corrigée, repoussée.
Chaque poussée relançait dix-huit minutes sur un code dont l'auteur savait déjà
qu'il n'était pas fini. `concurrency: cancel-in-progress` n'en récupérait
qu'une partie — seulement quand la poussée suivante arrivait pendant
l'exécution, et jamais les minutes déjà consommées.

L'[ADR 0056](0056-ne-pas-reverifier-un-arbre-deja-verifie.md) avait traité le
gaspillage **après** la fusion (un arbre vérifié deux fois). Celui-ci traite le
gaspillage **avant** la relecture.

## Décision

### 1. Toute pull request s'ouvre en brouillon, et un brouillon ne coûte rien

Les cinq jobs de `ci.yml` portent la même garde :

```yaml
if: ${{ github.event.pull_request.draft != true }}
```

Un job sauté ne démarre aucun coureur : une poussée sur un brouillon crée une
exécution à **zéro minute**.

L'enchaînement est donc : ouvrir en brouillon → jouer la suite complète **en
local** → coller sa sortie réelle dans la description → marquer la _pull
request_ prête. Ce clic, et lui seul, dépense des minutes.

### 2. `ready_for_review` est ajouté aux types de l'événement

```yaml
on:
  pull_request:
    types: [opened, synchronize, reopened, ready_for_review]
```

**Sans ce type, le mécanisme serait mort-né.** Par défaut, `pull_request`
n'écoute que `opened`, `synchronize` et `reopened` : le passage de brouillon à
« prête » n'est aucun des trois. Une PR ouverte en brouillon n'aurait alors
jamais d'exécution — ses jobs sautent tant qu'elle est un brouillon, et rien ne
se déclencherait au moment où elle cesse de l'être. La CI ne tournerait jamais,
et l'absence d'une vérification ne ressemble à rien : la case est verte parce
qu'il n'y a rien dedans.

### 3. `!= true`, et non `== false`

Appelée par `deploy.yml` en `workflow_call`, cette CI n'a **pas d'objet
`pull_request` du tout**. L'expression vaut alors `null != true`, donc vrai, et
les jobs tournent normalement sur chaque fusion.

Écrite `== false`, elle aurait fait sauter la CI de **chaque mise en ligne** :
une garde d'économie qui désarme la vérification du déploiement. C'est le genre
de défaut qui ne se voit pas, parce que son symptôme est une CI verte.

### 4. `e2e` porte la garde, et ce n'est pas une redondance

`e2e` dépend du job `changes` et son `if` est écrit pour **tourner quand
`changes` tombe** (sortie vide) : une panne de la détection ne doit pas désarmer
la vérification. Mais un `changes` **sauté** donne exactement la même sortie
vide. Sans sa propre garde, le job le plus cher du fichier — dix minutes —
tournerait sur tous les brouillons.

### 5. Rétentions d'artefacts : 3 jours pour le rapport, 30 pour le marqueur

Le stockage d'artefacts est compté comme les minutes, et il est plus vite
épuisé : 500 Mo sur le palier gratuit, et un rapport Playwright pèse des
dizaines de mégaoctets (captures, traces, vidéos).

- **rapport Playwright : 3 jours** (il n'est écrit qu'en cas d'échec). Passé
  trois jours, le code a bougé : on relance plutôt qu'on ne lit un rapport
  périmé ;
- **marqueur `arbre-verifie-…` : 30 jours**, inchangé. Il pèse quelques octets,
  et c'est sa **durée de vie** qui fait l'économie de l'ADR 0056 — un marqueur
  expiré est lu comme absent, donc la CI retourne.

### 6. La garde est vérifiée mécaniquement

`.github/forme-des-workflows.test.sh` échoue si un job de `ci.yml` n'a pas la
garde. Raison : un job ajouté sans elle ne casse rien de visible. Il dépense, en
silence, le quota du mois. Le contrôle tourne en une seconde, sans Actions et
sans `pnpm install` — comme le filtre de chemins, et pour la même raison : c'est
la seule validation disponible quand les minutes sont bloquées.

### 7. iOS ne consomme aucune minute

Décision portée par l'[ADR 0054](0054-ci-ios-job-filtre-puis-xcode-cloud.md),
rappelée ici parce qu'elle est la plus grosse économie du mode gratuit : une
minute macOS compte **dix** minutes de quota. `swift test` et `xcodebuild test`
tournent en local, puis chez Xcode Cloud, sur des heures déjà payées à Apple.

## Conséquences

- **Une PR non marquée prête n'est pas vérifiée.** C'est le point à tenir : la
  liste des contrôles d'un brouillon est vide, pas verte, mais l'interface de
  GitHub ne crie pas. La règle de fusion du projet (fusion locale, jamais depuis
  l'interface) rend l'oubli peu probable, et `main` n'a aucune protection de
  branche qui pourrait être trompée.
- **Le local devient la vraie barrière** pendant toute la durée du quota
  bloqué. Ce que ça veut dire concrètement : `supabase test db`, `pnpm verify`,
  Playwright et le webhook sont joués à la main, et **leur sortie réelle est
  collée dans la PR**. Une sortie recopiée de mémoire ne prouve rien.
- **Le budget est écrit** : `docs/environnements.md`, section « Budget de
  minutes » — coût par job, coût des trois sortes de cycles, limite du mois, et
  les trois pages où le vérifier.
- **Si une protection de branche arrive un jour**, elle ne doit pas exiger un
  job de `ci.yml` : sur un brouillon, tous sont `skipped`, et une vérification
  requise et sautée bloque la fusion pour toujours. Exiger `Recette /
deja-verifie`, qui tourne toujours (déjà noté dans `docs/environnements.md`).
- **À défaire quand la facturation repart ?** Non. Le brouillon d'abord est un
  bon régime même payé : il n'y a aucune raison de vérifier un code que son
  auteur sait inachevé. Ce qui se défera, le jour venu, c'est l'obligation de
  coller des sorties locales — pas la garde.

## Voir aussi

- [ADR 0056](0056-ne-pas-reverifier-un-arbre-deja-verifie.md) — ne pas
  revérifier un arbre déjà vérifié
- [ADR 0054](0054-ci-ios-job-filtre-puis-xcode-cloud.md) — aucun coureur macOS
  chez GitHub
- `docs/environnements.md`, section « Budget de minutes »
