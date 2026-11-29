# ADR 0049 — L'état : `@Observable` et Swift Concurrency, sans cadre tiers

**Date :** 2026-11-29 · **Statut :** accepté · **Phase :** I0

## Contexte

Le web n'a **aucun état client** à réhydrater : chaque page est rendue par le
serveur, en `force-dynamic`, et les formulaires sont des actions serveur qui
redirigent. C'est une architecture qui a un mérite inhabituel : **il n'y a rien
à porter.** Aucun magasin d'état, aucune machine de cache à reproduire.

Une application iOS, elle, doit garder quelque chose entre deux affichages : la
session, le profil enfant actif, le réglage de thème, et l'état de chargement de
chaque écran. La question est donc : avec quoi ?

Trois options :

1. **Un cadre d'architecture tiers** (TCA et équivalents). Puissant, et
   répandu. Mais : une dépendance lourde au cœur de l'application, une courbe
   d'apprentissage qui compte double pour un développeur autodidacte qui
   découvre Swift, et un vocabulaire (réducteurs, effets, environnement) qui
   n'aide pas à relire le produit. Surtout : ces cadres brillent sur les états
   **complexes et locaux**, et le nôtre est pauvre — parce que la logique est en
   base.
2. **`ObservableObject` + Combine.** L'ancienne voie. Fonctionnerait, mais Apple
   ne la fait plus évoluer, et elle oblige à annoter chaque propriété
   (`@Published`) tout en réaffichant plus large que nécessaire.
3. **`@Observable` (framework `Observation`, iOS 17) + `async`/`await`.**

## Décision

**`@Observable` et Swift Concurrency. Aucun cadre d'architecture tiers.**

### La forme, en trois règles

1. **Un modèle observable par écran**, marqué `@MainActor`, qui porte l'état de
   cet écran et rien d'autre : les données chargées, l'état de chargement,
   l'erreur éventuelle (sous forme de **clé `ui_strings`**, jamais de message
   brut).
2. **Les appels réseau sont `async`**, lancés par `.task { }` et annulés
   naturellement quand la vue disparaît. Pas de `Combine`, pas de
   `DispatchQueue`, pas de drapeau « est-ce que j'ai déjà chargé ? » écrit à la
   main.
3. **Trois objets observables de longue vie**, et seulement trois, injectés par
   l'environnement :
   - la **session et l'état du compte** (`account_state`) ;
   - le **traducteur** (`ui_strings` + repli, voir
     `docs/ios/etat-des-generateurs.md`) ;
   - l'**état d'appareil** : enfant actif, verrou parental, marqueur « mode
     enfant engagé » ([ADR 0050](0050-verrou-parental-et-mode-enfant-sur-un-appareil.md)).

### Ce qui est interdit, et c'est le vrai contenu de cette ADR

**Aucun cache de données métier.** Pas de « on garde la liste des badges pour
éviter un appel », pas de série d'exercices tenue en mémoire, pas de nombre
recalculé localement. Les écrans du web relisent la base à chaque affichage, et
ce n'est pas une paresse : c'est ce qui fait que le parent et l'enfant lisent le
même nombre (revue de la phase D, défaut n° 15, où deux écrans comptaient
différemment).

Un modèle observable qui garderait l'état d'une série serait **le** moyen
d'introduire une règle métier en Swift sans s'en apercevoir : dès qu'on garde
« il reste deux essais », on décide quelque chose que `record_attempt` est seul à
pouvoir décider. L'état de la série se redemande par
`rpc('attempt_session_state')` à chaque affichage, comme sur le web.

**Les deux seules choses mises en cache** : les textes `ui_strings` (avec repli
embarqué, c'est le but) et les tokens (compilés dans le binaire).

## Conséquences

- `@Observable` exige iOS 17 : c'est l'argument principal de
  [l'ADR 0046](0046-version-minimale-ios-17.md).
- Swift 6 et son contrôle de concurrence strict seront activés dès I1, pendant
  qu'il n'y a presque rien à corriger. L'activer plus tard sur une application
  écrite coûte dix fois plus.
- Pas de dépendance d'architecture à faire monter de version, à expliquer, ni à
  retirer un jour.
- Le modèle d'un écran est **testable sans simulateur** s'il vit dans
  `OverlearnKit` ([ADR 0045](0045-organisation-du-depot-pour-ios.md)) : les
  écrans gardent la vue, le paquet garde la décision de chargement.
- Si un écran devient réellement complexe (le lecteur de texte avec sa synthèse
  vocale et son mot touchable est le candidat), la réponse n'est pas un cadre
  tiers mais une machine à états écrite à la main, dans le paquet, avec ses
  tests. Et une ADR si elle change la forme générale.
