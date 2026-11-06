# ADR 0018 — L'enfant n'écrit pas à son avatar, et une carte d'aide le remplace

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** 2b

## Contexte

Le document produit de départ prévoyait un échange écrit avec l'avatar, assorti
de « mots-clés d'urgence » : certains mots déclencheraient une alerte vers la
famille.

L'intention est bonne. La mise en œuvre pose des questions auxquelles personne
ici ne peut répondre aujourd'hui :

- **Qui est prévenu ?** Le parent, dans la majorité des cas. Et quand le parent
  est le problème ?
- **Sous quel délai ?** Une alerte lue le lundi matin pour un message écrit le
  vendredi soir n'est pas une alerte.
- **Qui lit, à vingt-trois heures, un samedi ?** Nous sommes deux, sans
  astreinte.
- **Que conserve-t-on, et combien de temps ?** Il s'agirait de confidences
  d'enfants, c'est-à-dire de la donnée la plus sensible qu'un service puisse
  détenir.
- **Que dit-on à l'enfant au moment où il écrit ?** Il doit savoir que ce ne
  sera pas confidentiel. Et sachant cela, il n'écrira pas ce qui compte.
- **Que fait-on des faux positifs ?** « Je vais mourir de rire », « ce contrôle
  m'a tué ».

## Décision

**L'enfant ne tape aucun texte libre dans Over'Learn.** Il choisit parmi des
réponses proposées, prises dans une liste fermée vérifiée en base.

`avatar_messages` ne stocke donc que des messages **émis par l'application** :
une clé `ui_strings`, des paramètres, une date, et éventuellement le choix de
réponse de l'enfant. Aucune colonne ne peut recevoir une phrase écrite par un
mineur, et un test pgTAP vérifie qu'il n'en existe aucune.

En contrepartie, une **carte d'aide** est atteignable depuis l'accueil du mode
enfant, en un clic, sans condition. Elle donne les numéros publics — 119
Enfance en danger, 3114 prévention du suicide, 15 urgences — et elle dit
explicitement ce que l'application **ne fait pas** : elle ne lit rien, elle ne
prévient personne. Elle ne déclenche aucune alerte et ne journalise pas qui
l'ouvre : un enfant qui hésite à l'ouvrir parce qu'« on saura » ne l'ouvrirait
pas.

## Pourquoi c'est mieux qu'une détection imparfaite

Une détection sans personne pour lire derrière est une promesse qu'on ne tient
pas. Elle est **pire** qu'une absence de détection, pour une raison simple : un
enfant qui a parlé et que personne n'a entendu a appris que parler ne sert à
rien. C'est exactement l'inverse de ce qu'on veut lui apprendre.

Les numéros publics, eux, sont tenus par des gens dont c'est le métier, jour et
nuit.

## Conséquences

- Aucune donnée de détresse n'est collectée, donc aucune n'est à protéger, à
  conserver ou à transmettre. Le chapitre RGPD de cette fonction est vide, et
  c'est le but.
- Si l'organisation grandit au point d'avoir une astreinte humaine, la décision
  pourra être reprise. Elle demandera alors un nouvel ADR, un protocole écrit,
  et un texte affiché à l'enfant avant qu'il n'écrive.
- Les numéros vivent dans `ui_strings` : les corriger ou les localiser ne
  demande pas de déploiement.
