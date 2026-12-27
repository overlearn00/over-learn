# ADR 0073 — JUnit 5 pour `core`, Compose UI pour les parcours, et des captures qui ne sont pas des tests

**Date :** 2026-12-09 · **Statut :** accepté · **Phase :** A0

## Contexte

Le projet a trois niveaux de test, et ils ne se remplacent pas
([ADR 0053](0053-tests-ios-et-vecteurs-de-pluriels-partages.md)) :

- **pgTAP** (`supabase/tests/`) tente les accès interdits et vérifie l'échec.
  C'est là que vivent les règles, donc les tests qui comptent.
- **Playwright** (`apps/web/e2e/`) parcourt l'application dans un vrai navigateur.
- **Des tests purs** : `00-pluriels.spec.ts` et `00-typographie.spec.ts`, qui
  n'ouvrent aucun navigateur, et qui lisent depuis I1 les vecteurs partagés
  `packages/i18n/test-vectors/icu.json` et `typographie.json`.

Le portage Android n'ajoute **aucune** règle métier, donc aucun test pgTAP. Il
ajoute des **portages** de fonctions pures (ICU, typographie, formats, codes
d'erreur) et des **parcours** dans une application. Et il ajoute une famille de
cas qu'iOS n'a pas : la pile de retour, la recréation d'activité et la mort du
processus.

[ADR 0053](0053-tests-ios-et-vecteurs-de-pluriels-partages.md) avait prévu la
suite : « Les vecteurs serviront une troisième fois à Android
(`kotlinx.serialization` lit le même JSON). C'est la raison d'avoir choisi un
format neutre. »

## Décision

### 1. JUnit 5 pour `:core`, sur la JVM

`apps/android/core/src/test/kotlin/` : ICU, typographie française, formats,
traducteur et ordre des replis, traduction des codes d'erreur, machine d'états
d'appareil. **Pas d'appareil, pas d'émulateur**, quelques secondes, donc
exécutable sur un coureur Linux à chaque PR
([ADR 0074](0074-ci-android-job-filtre-sur-linux.md)).

JUnit 5 (Jupiter) et non JUnit 4, pour la même raison qui a fait choisir Swift
Testing : **les cas paramétrés y sont de première classe**
(`@ParameterizedTest` + `@MethodSource`), et c'est exactement ce dont un fichier
de vecteurs a besoin — un cas par ligne, **nommé**, avec son propre échec
lisible. Un `for` dans un seul `@Test` donne un échec qui ne dit pas lequel des
quarante cas a cassé.

**Ce que cela coûte, et il faut le dire** : le plugin Gradle d'Android câble ses
tâches de test unitaire sur JUnit 4. Faire tourner Jupiter demande le plugin
`de.mannodermaus.android-junit5` (ou un module Kotlin pur, sans plugin Android,
pour `:core`). **À trancher en A1**, avec une préférence : si `:core` peut être
un module **Kotlin pur** — ce qui est le cas si rien dedans ne touche au
`Context` — alors pas de plugin du tout, et `:core:test` est un test JVM
ordinaire. La seule chose qui pourrait l'en empêcher est le `SecureStore`
([ADR 0071](0071-stockage-de-session-android.md)), qui a besoin du `Keystore` :
il se range alors derrière une interface, l'implémentation Android vivant dans un
petit module `core-android`. C'est la découpe à viser.

### 2. Les vecteurs partagés, troisième consommateur

| Suite                                          | Ce qu'elle lit                           |
| ---------------------------------------------- | ---------------------------------------- |
| `apps/web/e2e/00-pluriels.spec.ts`             | `icu.json`                               |
| `apps/web/e2e/00-typographie.spec.ts`          | `typographie.json`                       |
| `OverlearnKitTests` (Swift Testing, paramétré) | les deux                                 |
| **`:core:test` (JUnit 5, paramétré)**          | **les deux, par le même chemin relatif** |

Le nom du cas affiché par JUnit vient du champ `cas` du vecteur, pas d'un
compteur. Et la règle qui tient le dispositif, inchangée : **un cas s'ajoute
toujours au fichier, jamais dans une seule des trois suites.** Un pluriel corrigé
sur Android doit faire échouer le web et iOS s'ils ont le même défaut — c'est
tout l'intérêt.

Les caractères invisibles restent écrits en échappement JSON (espace fine
insécable, insécable ordinaire) : un littéral recopié d'un éditeur à l'autre se
perd.

### 3. Compose UI tests pour les parcours — et ils restent sur JUnit 4

`apps/android/app/src/androidTest/kotlin/` : les parcours **qui portent une
garde**, pas un parcours par écran. La liste minimale reprend celle d'iOS, qui
reprend celle des parcours Playwright ayant déjà attrapé des défauts :

- connexion et déconnexion ;
- mise en route (consentement, code parental) ;
- **code parental** : bon code, mauvais code, verrou (`02-code-parental`) ;
- **entrée et sortie du mode enfant** (`05-mode-enfant-verrou`) ;
- une **série d'exercices** (`06-entrainement`) ;
- **suppression du compte** (`04-suppression-du-compte`) ;
- une **lecture paginée**.

Plus quatre cas **propres à Android**, et ce sont les plus intéressants :

1. **la pile de retour en mode enfant** : après être entré en mode enfant, le
   retour ne ramène ni à « qui joue ? » ni à l'espace parent
   ([ADR 0072](0072-verrou-parental-et-mode-enfant-android.md), règles 1 à 3) ;
2. **le retour depuis la porte du code** ramène en mode enfant (règle 5) ;
3. **la recréation d'activité** : `ActivityScenario.recreate()` au milieu d'un
   écran chargé ne relance pas tous les appels et ne perd pas l'état affiché
   ([ADR 0070](0070-compose-viewmodel-coroutines.md)) ;
4. **la mort du processus** : l'application relancée sur le même écran attend la
   restauration de la session avant son premier appel
   ([ADR 0069](0069-supabase-kt-comme-client.md), écart n° 4).

**Deux lanceurs, et c'est assumé.** Le lanceur instrumenté d'AndroidX est
**JUnit 4** (`AndroidJUnit4`) : les tests d'appareil restent donc en JUnit 4
pendant que `:core` est en JUnit 5. Ce n'est pas une incohérence à cacher : ce
sont deux modules, deux outils, chacun le meilleur de son côté. L'écrire ici
évite qu'on « harmonise » un jour vers le plus pauvre des deux.

### 4. Robolectric pour le sous-ensemble qui peut tourner sans appareil

Les tests des drapeaux d'appareil et de la pile de retour n'ont pas besoin d'un
émulateur : ils ont besoin d'un `Context` et d'un arbre Compose. Robolectric les
fait tourner **sur la JVM**, donc sur un coureur Linux, donc à chaque PR.

Décision : **oui pour ce sous-ensemble, non comme règle générale.** Un parcours
complet (connexion réelle, base de recette, synthèse vocale) demande un vrai
appareil, et Robolectric qui simule tout finit par tester sa propre simulation.
La frontière : si le test touche au réseau, à la voix ou au rendu, il va sur
appareil.

### 5. Ce qui remplace la passe de captures XCUITest

**Rien ne la « remplace », parce que ce n'était pas un test.**
[ADR 0053](0053-tests-ios-et-vecteurs-de-pluriels-partages.md) l'a tranché :
« Aucun test de capture d'écran par comparaison d'images. Un test qui échoue
parce qu'une ombre a bougé d'un pixel apprend à ignorer les échecs. Les captures
servent à la **revue humaine**, ce qui n'est pas la même chose qu'un test. » La
règle est la même sur Android, et elle doit être redite parce que l'écosystème
Android propose deux outils très séduisants pour faire exactement l'inverse.

- **Paparazzi** et **Roborazzi** : capture de composables sans appareil, avec
  comparaison d'images de référence. **Refusés comme barrière de CI**, pour la
  raison ci-dessus, et pour une seconde : des images de référence versionnées
  pour chaque écran × deux thèmes × trois tailles de police, c'est un dépôt qui
  grossit de plusieurs mégaoctets à chaque retouche de couleur.
- **Ce que nous faisons à la place**, et qui est déjà au plan (A6, « captures de
  chaque écran sous `docs/screens/android/` ») : une capture **produite**, lue
  par un humain dans la PR. Deux moyens, les deux acceptables :
  - un test Compose instrumenté qui écrit les PNG (`captureToImage()`), rejoué à
    la demande et non à chaque PR ;
  - `adb exec-out screencap -p`, ce qui ne demande aucun code.
- **Et une chose qui, elle, mérite une assertion** : qu'**aucun élément
  interactif n'ait d'étiquette vide**. Une traversée de l'arbre sémantique
  Compose vérifie que tout nœud cliquable porte un texte ou une
  `contentDescription`. C'est utile, c'est automatisable, et **cela ne dit pas si
  l'étiquette a du sens** — seule la traversée à l'oreille avec TalkBack le dit,
  et c'est la phase A6.

### 6. Ce que ce dispositif ne couvre pas, et qui le couvre

- Les **règles métier** : pgTAP, inchangé. **Aucun test Android ne doit vérifier
  qu'un badge est attribué ou qu'un code se verrouille après cinq échecs** : ce
  serait tester la base depuis un client, donc tester deux choses à la fois, et
  rougir pour la mauvaise raison.
- La **RLS** : pgTAP, inchangé.
- Le **contraste** : `check-contrast.mjs` sur `tokens.json`, une fois pour les
  trois plateformes.
- **TalkBack, les grandes tailles de police, les tablettes, l'appareil ancien** :
  phase A6, par un parcours humain.

### 7. L'horloge de test, et c'est une condition de validité

Les tests des bornes de durée d'
[ADR 0072](0072-verrou-parental-et-mode-enfant-android.md) ne valent que si
l'horloge est **injectée** : une interface `Horloge` (`maintenant()`,
`tempsContinu()`) dont le test fournit l'implémentation. Et la règle apprise par
iOS au prix de deux erreurs : **un test qui déplace l'heure murale et le temps
continu séparément ne prouve rien**, parce qu'aucun appareil ne sait les bouger
séparément. Chaque cas déplace les deux, ensemble, et le dit dans son nom.

## Conséquences

- **Les barrières « rien en dur » ne couvrent pas encore Kotlin — ni Swift.**
  `scripts/check-no-hardcoded.mjs` déclare ses six règles sur les extensions
  `.ts`, `.tsx`, `.css` et `.sql` **seulement** : `couleur-en-dur`,
  `taille-en-dur`, `propriete-physique` et `lisibilite-dys` ne regardent aucun
  fichier `.swift` ni `.kt`. C'est un trou réel, et il n'est pas propre à
  Android. **A1 ajoute les règles Kotlin** :
  | Règle                                                                     | Motif à attraper en `.kt`                                                                                      |
  | ------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------- |
  | couleur en dur                                                            | `Color(0x…)`, `Color(red =`, `#rrggbb` dans une chaîne                                                         |
  | taille en dur                                                             | un littéral numérique suivi de `.dp` ou `.sp` hors du fichier de tokens                                        |
  | lisibilité dys                                                            | `FontStyle.Italic`, `TextAlign.Justify`, `.uppercase()`, `textTransform`                                       |
  | propriété physique                                                        | `Alignment.*Start`/`*End` sont bons ; `absoluteLeft`, `absoluteRight`, `Modifier.absolutePadding` sont refusés |
  | Le trou côté Swift est **à signaler à la session de pilotage** : il ne se |
  | comble pas dans un lot Android.                                           |
- _Depuis le 2026-12-27, les tests instrumentés tournent aussi dans la CI
  ([ADR 0094](0094-les-tests-d-interface-android-se-jouent-chez-github.md)). La ligne
  qui suit est d'origine._
- `:core:test` tourne **à chaque PR** dans la CI ; les tests instrumentés
  tournent **en local**, et leur sortie réelle est collée dans la description de
  la PR, comme pour iOS ([ADR 0074](0074-ci-android-job-filtre-sur-linux.md)).
- `packages/i18n/test-vectors/` reste du **contenu écrit à la main** : pas de
  garde de dérive, mais une relecture.
- Le jour où une troisième langue arrive (l'arabe a trois catégories plurielles
  de plus), elle s'ajoute **dans le fichier**, et les **trois** suites échouent
  ensemble jusqu'à ce que les trois implémentations la gèrent. C'est le
  comportement voulu.

## Voir aussi

- [ADR 0053](0053-tests-ios-et-vecteurs-de-pluriels-partages.md) — la décision
  iOS, dont celle-ci est la relecture
- [ADR 0074](0074-ci-android-job-filtre-sur-linux.md) — ce qui tourne chez
  GitHub, et ce qui tourne sur le Mac
