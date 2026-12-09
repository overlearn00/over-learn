# ADR 0081 — Les tests unitaires tournent sur Node, sans bundler et sans dépendance de test

**Date :** 2026-12-10 · **Statut :** accepté · **Phase :** repli i18n

## Le problème

Le dépôt n'avait aucun test unitaire. Trois niveaux de preuve existaient, et
aucun ne pouvait montrer qu'une **panne de lecture de `ui_strings`** dégrade la
page au lieu de l'éteindre :

| ce qui existe              | ce que ça prouve                      | pourquoi pas ici                                                                    |
| -------------------------- | ------------------------------------- | ----------------------------------------------------------------------------------- |
| pgTAP (`supabase test db`) | la base refuse les accès interdits    | il faut une base — et la panne à simuler est justement l'absence de base            |
| Playwright (`pnpm e2e`)    | les parcours marchent de bout en bout | demande `supabase start`, donc Docker ; et rien n'y permet de **casser** la lecture |
| les barrières `.mjs`       | aucun texte ni couleur en dur         | elles lisent des fichiers, elles n'exécutent pas de code                            |

Il fallait exécuter `loadUiStrings` avec un client qui rend une erreur. Sans
base, sans navigateur, sans Docker — sur une machine de 16 Go partagée dont le
disque était à 18 Go libres.

## La décision

**`node --test` sur les sources TypeScript, et un crochet de résolution pour
aligner Node sur le bundler. Aucune dépendance ajoutée.**

```
"test": "node --import ../../scripts/crochet-tests-node.mjs --test \"src/**/*.test.ts\""
```

Node 24 — la version du dépôt et des trois jobs de CI — exécute le TypeScript
en enlevant les types, et porte son propre lanceur de tests. Il reste deux
écarts avec la façon dont le dépôt écrit ses imports, et un seul fichier les
comble (`scripts/crochet-tests-node.mjs`, `registerHooks`, synchrone, même fil) :

- `import x from './locale'` — sans extension ; Node veut `./locale.ts` ;
- `import j from '../fallback.fr.json'` — Node veut `with { type: 'json' }`.

### Pourquoi le crochet plutôt que réécrire les imports du produit

L'autre voie consistait à ajouter `with { type: 'json' }` dans `strings.ts`.
Elle fait porter au **code de production** la contrainte d'un outil de test, et
elle n'est vérifiable que par un `next build` complet — impossible à lancer
ici : la règle de sobriété de la machine interdit un build sous 30 Go libres.
Un changement non vérifiable sur l'unique import que **toutes** les pages
traversent n'était pas un échange raisonnable contre neuf lignes de crochet.

Le crochet a de plus une propriété que le bundler ne donne pas : le test lit
**exactement le fichier qui partira en production**, sans étape de compilation
intermédiaire.

### Pourquoi pas Vitest

Vitest ferait tout cela sans crochet. Il ajoute une dépendance et son arbre à
un dépôt qui s'était tenu à trois outils de preuve, pour un paquet et dix cas.
Si un jour plusieurs paquets veulent des tests unitaires avec des mocks, des
instantanés ou de la couverture, ce sera le bon moment — et ce sera un autre
ADR, pas un effet de bord de celui-ci.

### Où le test s'exécute

`pnpm test` à la racine (turbo), inséré dans `pnpm verify`, et une marche de CI
**avant** le build, dans le job qui ne démarre pas de base. Un test unitaire qui
n'a besoin de rien doit échouer tôt et vite.

## La règle qui va avec

**Un test qu'on n'a pas vu échouer ne prouve rien** (leçon de l'ADR 0078,
appliquée ici). Les dix cas ont été joués contre quatre versions du code :

| version du code                                        | résultat                                                     |
| ------------------------------------------------------ | ------------------------------------------------------------ |
| le `load.ts` d'origine, tel quel                       | **6 échecs**, dont l'erreur du 2026-11-06 mot pour mot       |
| le repli servi **tout le temps** (base saine ignorée)  | **6 échecs** — sinon on aurait pu rendre le fichier toujours |
| pluriel et typographie repassés à la langue de la page | **1 échec**                                                  |
| le code livré                                          | 10 succès                                                    |

La deuxième ligne est la plus importante : elle est ce qui distingue un repli
d'un fichier statique déguisé en base.

## Ce que cet ADR ne couvre pas

- **Le rendu d'une page Next.** Les cas s'arrêtent à `createServerTranslator`,
  par lequel passent toutes les pages. Rendre un composant serveur demanderait
  un bundler, donc exactement la dépendance qu'on évite.
- **Les tests qui ont besoin d'une base ou d'un navigateur**, qui restent en
  pgTAP et en Playwright.
- **La couverture**, qu'aucun outil ne mesure ici et que personne n'a demandée.

## Les traces

- Le crochet, commenté : `scripts/crochet-tests-node.mjs`.
- Les dix cas : `packages/i18n/src/load.test.ts`.
- La marche de CI : `.github/workflows/ci.yml`, « Tests unitaires ».
