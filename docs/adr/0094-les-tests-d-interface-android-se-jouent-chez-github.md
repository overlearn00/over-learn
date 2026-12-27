# ADR 0094 — Les tests d'interface Android se jouent chez GitHub, sur un émulateur

**Date :** 2026-12-27 · **Statut :** accepté, amende
l'[ADR 0074](0074-ci-android-job-filtre-sur-linux.md)
**Phase :** lot A6 Android, demandé par la session de tête
([brief](../brief-a6-emulateur-android.md))

## Contexte

L'[ADR 0074](0074-ci-android-job-filtre-sur-linux.md) refusait tout émulateur dans la
CI, pour deux raisons : les minutes facturées, et des démarrages réputés capricieux.
Les tests instrumentés se jouaient donc à la main, sur le Mac. Il demandait un nouvel
ADR le jour où un émulateur deviendrait nécessaire, « avec les minutes sous les yeux ».

Ce jour est arrivé :

- **plus personne ne les jouait.** Le Mac n'a pas la place de faire tourner un
  téléphone, et aucun écran de l'administration Android n'avait jamais été vu ;
- **le dépôt est public.** Les coureurs standards n'y sont pas facturés ;
- **les coureurs Linux donnent KVM.** L'émulateur y démarre vite.

La première exécution complète a donné raison à cette inquiétude : sur 221 tests
existants, 7 échouaient. Six étaient des tests devenus faux, et un disait vrai : le
réglage d'interligne d'un enfant ne changeait rien à son texte.

## Décision

**Un job `emulateur` dans `ci.yml` joue TOUTE la suite instrumentée à chaque pull
request qui touche à Android, et garde les captures de l'administration.**

- **À part du job `android`**, qui répond en quelques minutes sans l'attendre. Mêmes
  conditions : pull request seulement, hors brouillon, même filtre de chemins.
- **Ni dans `deploy.yml`, ni dans les `needs` de `marqueur`** : un émulateur en panne
  ne bloque jamais une migration ni le site (raisons d'ADR 0074, inchangées).
- **Les outils du SDK, aucune action tierce.** Tout est dans
  `.github/emulateur-android.sh` : ouvrir KVM, installer l'image, démarrer, attendre le
  vrai démarrage, couper les animations, jouer.
- **Aucun secret, aucune adresse, aucune clé.** Le serveur est joué par les tests
  (`FausseEquipe`), et rien n'est écrit nulle part.
- **Aucune relance d'un test qui échoue.** Un test instable se comprend ou se signale ;
  relancé en silence, il apprend à ne plus lire les échecs.
- **Un téléphone courant** : Pixel 7, 1080 × 2400, Android 16 (API 36), en français,
  thème clair.
- **La limite est de 30 minutes**, et la suite n'est pas découpée tant qu'elle tient
  sous 20.

### Les captures sont aussi des vérifications

Chaque capture de l'administration porte le nom de sa jumelle sur iPhone
(`admin-...`), pour les comparer côte à côte. En la prenant, le test vérifie qu'aucun
texte n'est coupé, qu'aucune clé brute n'est affichée, que chaque cible fait au moins
44, et que l'image n'est pas vide. Aucune image n'est comparée à une référence :
[ADR 0073](0073-tests-android.md) refuse cela, et ce refus tient.

Deux écrans protégés par le système, la clé du second facteur et la création d'une
famille de test, sont photographiés avec une clé fictive et des champs secrets vides.
Le test vérifie d'abord que la protection est bien posée.

## Ce que cela coûte, mesuré

Sur un coureur `ubuntu-latest`, exécution
[52042675113](https://github.com/overlearn00/over-learn/actions/runs/52042675113) :

| Étape                                     | Temps           |
| ----------------------------------------- | --------------- |
| Compiler l'application et ses tests       | 1 min 34 s      |
| Installer l'image système et le téléphone | 51 s            |
| Démarrer le téléphone                     | 50 s            |
| Jouer 256 tests, dont 128 captures        | 12 min 21 s     |
| **Total**                                 | **env. 16 min** |

Le téléphone a démarré aux cinq exécutions qui ont joué la suite, en moins d'une minute.
Un seul test a été instable, réussi une fois et raté la suivante : le clavier s'ouvrait
après la saisie, l'écran se resserrait, et l'appui suivant tombait à côté. Les parcours
de l'administration se jouent donc sans le clavier du système.

L'image du coureur porte le SDK mais pas l'image système : son téléchargement est
compris dans l'installation. Le cache de Gradle est écrit depuis `main` seulement, donc
la première compilation d'une branche est entière.

## Conséquences

- Un écran Android cassé se voit dans la pull request, plus seulement le jour où
  quelqu'un pense à lancer la suite.
- Les tests instrumentés ne sont plus « en local seulement » (ADR 0073 et 0074). Ils
  se lancent toujours à la main, avec la même commande.
- L'artefact `captures-android` porte les captures, le rapport et les journaux de
  l'appareil. Il est gardé sept jours.
- Si le dépôt redevient privé, ces minutes seront comptées : c'est la première chose à
  revoir.
- Un seul téléphone est couvert. Un petit écran, une tablette, le thème sombre et les
  grands textes ne le sont pas.
