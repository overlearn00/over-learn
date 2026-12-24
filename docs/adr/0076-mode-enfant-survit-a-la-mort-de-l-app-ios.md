# ADR 0076 — Sur iOS, le mode enfant survit à la mort de l'application

**Date :** 2026-12-09 · **Statut :** accepté · **Phase :** I4

## Le défaut

Trouvé d'abord par la session Android (amendement du 2026-12-09 à
l'[ADR 0072](0072-verrou-parental-et-mode-enfant-android.md)), et vérifié
identique sur iOS.

Le mode enfant était une **surface affichée** : `ParentFlowView` tenait un
`@State private var surface`, qui repartait de `.picker` à chaque lancement.
Or iOS tue une application passée en arrière-plan dès qu'il a besoin de
mémoire, sans prévenir, et sans que l'enfant ait rien fait d'autre que toucher
le bouton d'accueil. Au relancement, l'enfant se retrouvait devant
« Qui joue ? ».

**Pourquoi c'est une porte et pas une gêne.** L'enfant était sorti du mode
enfant **sans avoir tapé le code parental**. Le geste de sortie n'était plus
quatre chiffres : c'était « bouton d'accueil, puis un peu de patience » — et
c'est précisément le geste d'un enfant.

## Ce qui était déjà juste, et qu'il ne faut pas défaire

iOS ne partait pas de rien, et c'est ce qui limite la portée du défaut :

- les trois drapeaux (`activeChild`, `parentUnlocked`, `childLock`) vivent dans
  le **Trousseau**, signés et liés au compte : ils survivaient déjà
  ([ADR 0050](0050-verrou-parental-et-mode-enfant-sur-un-appareil.md)) ;
- `enterChildMode` referme l'espace parent **et** pose le marqueur, et seul un
  code valide le retire (`verifyPin`).

L'enfant ne pouvait donc pas atteindre les données du parent après une relance :
l'espace parent redemandait le code. Ce qu'il pouvait faire, en revanche :
**voir la liste des profils de la fratrie** (prénoms et niveaux) et **jouer sous
le profil d'un autre**, dont les tentatives seraient comptées pour lui.

## La décision

Au lancement, après la lecture d'aiguillage, l'application **reprend le mode
enfant** si — et seulement si — le marqueur est posé et un profil est actif.

**La condition est le marqueur, pas le profil actif.** Le profil actif survit à
une sortie par le code (c'est lui qui permet de revenir en arrière depuis la
porte) ; le marqueur, lui, tombe dès qu'un adulte a prouvé qu'il tient le
compte. Les deux ensemble disent : « un enfant jouait, et personne n'a prouvé le
contraire depuis ».

**Le Trousseau ne garde que l'identifiant.** Ni prénom, ni niveau — la même
ligne que le cookie du web (`lib/session.ts` : « Le cookie ne contient QUE
l'identifiant du profil »). Le prénom affiché vient de `child_for_device(id)`,
c'est-à-dire de la lecture qui **prouve l'appartenance**. Un prénom gardé sur
l'appareil serait une donnée personnelle d'un mineur déposée là, lisible par qui
ouvre le téléphone.

**Quand la relecture échoue, on va à « Qui joue ? », jamais à l'espace parent.**
Un profil supprimé depuis un autre appareil, ou un réseau absent, ne doit pas
ouvrir ce que le code protège. Un refus de la base (`error.forbidden`) efface en
plus le drapeau, sinon chaque lancement retenterait la même lecture perdue ; une
panne de réseau le laisse en place, et l'enfant reprend sa partie quand la
connexion revient.

## Ce que cela ne couvre pas, écrit plutôt que découvert

- **La désinstallation** efface le Trousseau avec l'application. Il n'y a pas de
  geste moins coûteux que celui-là pour un enfant, et le compte reste protégé
  par le mot de passe du parent à la réinstallation.
- **Une série en cours n'est pas reprise.** Le modèle du mode enfant est
  refabriqué : l'enfant revient à l'accueil de son profil, pas sur la question
  qu'il avait sous les yeux. C'est voulu — l'état de la série vit en base, et
  `practice_session_view` le rendra tel qu'il est au moment où il rouvre sa
  série ([ADR 0075](0075-la-serie-se-lit-par-une-fonction.md)).

## Conséquences

- trois épreuves dans `ParentStoreTests` : une application tuée ne fait pas
  sortir du mode enfant ; un code valide empêche la reprise ; un profil supprimé
  ailleurs ne retient pas l'appareil ;
- une course de données a été trouvée en passant dans la doublure de
  `ChildStoreTests` : le journal des appels était écrit par plusieurs tâches
  concurrentes (`openChooser` interroge les matières dans un groupe de tâches)
  sans verrou. Les épreuves passaient par chance. Le journal est protégé.

## Changer d'enfant demande le code (décision d'Ibrahima, 2026-12-24)

Tant qu'un enfant a la main, « Qui joue ? » est derrière le code parental, sur le site, Android et iOS.
« Changer d'enfant » reste affiché : il ouvre la porte du code, puis « Qui joue ? » ; annuler ramène chez l'enfant en cours.
Une relecture en panne garde le mode enfant ([ADR 0083](0083-une-reprise-qui-n-aboutit-pas-reste-en-mode-enfant.md)) ; un profil disparu passe lui aussi par le code.
