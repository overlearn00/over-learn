# ADR 0053 — Swift Testing, XCUITest, et un fichier de vecteurs lu par les deux langages

**Date :** 2026-11-29 · **Statut :** accepté · **Phase :** I0

## Contexte

Le projet a trois niveaux de test, et ils ne se remplacent pas :

- **pgTAP** (`supabase/tests/`) tente les accès interdits et vérifie l'échec.
  C'est là que vivent les règles, donc les tests qui comptent.
- **Playwright** (`apps/web/e2e/`, 28 fichiers) parcourt l'application dans un
  vrai navigateur.
- **Des tests purs**, écrits avec Playwright faute d'un second outil :
  `00-pluriels.spec.ts` et `00-typographie.spec.ts` n'ouvrent aucun navigateur.
  Le commentaire du premier le dit : « Aucun navigateur ici […] ces tests
  tournent avec le même outil que les parcours, parce que le projet n'en a
  qu'un. »

Le portage iOS n'ajoute **aucune** règle métier, donc aucun test pgTAP. Il ajoute
deux choses : des **portages** de fonctions pures (ICU, typographie, formats) et
des **parcours** dans une application.

Et il crée un risque précis : deux implémentations d'un même format. Un pluriel
résolu différemment en Swift et en TypeScript donne « Tu as réussi 1 questions
sur 2 » sur un seul des deux clients — exactement le défaut que la phase D avait
corrigé, revenu par la fenêtre.

## Décision

### 1. Swift Testing pour le paquet, XCUITest pour l'application

- **Swift Testing** (`@Test`, `#expect`) dans
  `apps/ios/OverlearnKit/Tests/` : ICU, typographie française, formats,
  traducteur et ordre des replis, traduction des codes d'erreur, machine d'états
  d'appareil. Pas de simulateur, quelques secondes, et donc exécutable à chaque
  PR ([ADR 0054](0054-ci-ios-job-filtre-puis-xcode-cloud.md)).

  Swift Testing et non XCTest : c'est l'outil qu'Apple fait avancer, les cas
  paramétrés (`arguments:`) y sont de première classe — et c'est **exactement**
  ce dont un fichier de vecteurs a besoin : un cas par ligne, nommé, avec son
  propre échec lisible.

- **XCUITest** pour les parcours : connexion, mise en route, code parental,
  entrée et sortie du mode enfant, une série d'exercices, une lecture paginée.
  Pas un parcours par écran — les parcours **qui portent une garde**. La liste
  minimale reprend celle des parcours Playwright qui ont déjà attrapé des
  défauts : `02-code-parental`, `05-mode-enfant-verrou`, `06-entrainement`,
  `04-suppression-du-compte`.

- **Aucun test de capture d'écran par comparaison d'images.** Un test qui échoue
  parce qu'une ombre a bougé d'un pixel apprend à ignorer les échecs. Les
  captures servent à la **revue humaine** (règle du plan : captures dans chaque
  PR), ce qui n'est pas la même chose qu'un test.

### 2. Un fichier de vecteurs, lu par les deux suites

```
packages/i18n/test-vectors/icu.json           // pluriels, variables, nombres
packages/i18n/test-vectors/typographie.json   // espaces fines françaises
```

**Où, et pourquoi là.** Dans `packages/i18n`, le paquet qui porte
l'implémentation de référence. Un dossier `shared/` à la racine aurait l'air
plus juste et serait pire : personne ne saurait qui le fait vivre, et un
répertoire sans propriétaire finit périmé.

**Forme d'un cas** — tout est explicite, y compris la locale :

```json
{
  "cas": "français : 0 et 1 au singulier",
  "gabarit": "Tu as réussi {correct, plural, one {# question} other {# questions}} sur {total}.",
  "variables": { "correct": 0, "total": 2 },
  "locale": "fr",
  "attendu": "Tu as réussi 0 question sur 2."
}
```

Les caractères invisibles sont écrits en échappement JSON (` ` pour l'espace
fine insécable, ` ` pour l'insécable ordinaire). Un littéral recopié d'un
éditeur à l'autre se perd, et un test qui compare deux espaces différentes
échoue sans rien expliquer.

**Qui le consomme, nommément** :

| Suite                                          | Ce qu'elle lit                       |
| ---------------------------------------------- | ------------------------------------ |
| `apps/web/e2e/00-pluriels.spec.ts`             | `icu.json`, en boucle sur les cas    |
| `apps/web/e2e/00-typographie.spec.ts`          | `typographie.json`                   |
| `OverlearnKitTests` (Swift Testing, paramétré) | les deux, par le même chemin relatif |

Les dix cas aujourd'hui écrits en dur dans `00-pluriels.spec.ts` **deviennent**
le contenu initial d'`icu.json` : français 0/1/2, anglais 0/1/2 (où 0 est
pluriel), valeur passée en chaîne, `=N` qui passe devant la catégorie, variables
imbriquées dans une branche, variable absente qui laisse le bloc intact,
`Intl.NumberFormat` (« 1 000 » contre « 1,000 »), et `{constructor}` /
`{toString}` qui ne doivent **jamais** se résoudre. Ce dernier cas n'est pas une
curiosité : c'est un défaut corrigé, et le seul moyen qu'il ne revienne pas en
Swift est qu'un cas l'interdise.

**Une règle qui tient le dispositif** : un cas s'ajoute **toujours** au fichier,
jamais dans une seule des deux suites. Une correction de pluriel trouvée sur iOS
doit faire échouer le web si le web a le même défaut — c'est tout l'intérêt.

### 3. Ce que ce dispositif ne couvre pas, et qui le couvre

- Les **règles métier** : pgTAP, inchangé. Aucun test Swift ne doit vérifier
  qu'un badge est attribué ou qu'un code se verrouille après cinq échecs : ce
  serait tester la base depuis un client, donc tester deux choses à la fois.
- La **RLS** : pgTAP, inchangé.
- Le **contraste** : `check-contrast.mjs` sur `tokens.json`, une fois pour les
  trois plateformes.
- Le **Dynamic Type et VoiceOver** : la phase I6 du plan, par un parcours
  humain. Un test automatique ne dit pas si une étiquette VoiceOver a du sens, il
  dit seulement qu'elle existe. On peut vérifier la seconde chose en XCUITest
  (aucun élément interactif sans étiquette), et c'est utile — mais cela ne
  remplace pas la traversée à l'oreille.

## Conséquences

- La PR qui crée les fichiers de vecteurs est une **PR web** (elle réécrit deux
  specs Playwright sans changer leur couverture) et doit tomber en **I1**, avant
  le port Swift : écrire le port d'abord, c'est écrire les cas qui lui
  conviennent.
- `packages/i18n/test-vectors/` est du **contenu écrit à la main**, pas une
  sortie de générateur : pas de garde de dérive, mais une relecture.
- Les vecteurs serviront une troisième fois à Android (`kotlinx.serialization`
  lit le même JSON). C'est la raison d'avoir choisi un format neutre plutôt
  qu'un fichier de cas Swift.
- Le jour où une troisième langue arrive (l'arabe a trois catégories plurielles
  de plus), elle s'ajoute **dans le fichier**, et les deux suites échouent
  ensemble jusqu'à ce que les deux implémentations la gèrent. C'est le
  comportement voulu.
