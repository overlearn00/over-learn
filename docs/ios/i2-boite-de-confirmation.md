# La boîte de confirmation d'iOS 26 n'expose qu'une action

**Phase :** I2 · **Relevé le :** 2026-12-03 · **Corrigé le :** 2026-12-07

> **Corrigé.** Les deux boîtes destructives sont passées de
> `confirmationDialog` à `alert`, qui rend ses deux boutons. Le contournement
> `dy: 0.97` a disparu des tests : ils pressent le vrai bouton « Annuler », par
> son identifiant. Ce document reste parce que le constat vaut pour les
> prochaines boîtes, et parce qu'une question reste ouverte (en bas).

## Le constat

Les deux gestes irréversibles de I2 — supprimer un profil enfant, supprimer le
compte — passent par un `confirmationDialog` de SwiftUI, avec deux boutons
écrits dans le code : l'action destructrice et `Button(role: .cancel)`.

À l'exécution, sur **iPhone 17 Pro / iOS 26** (simulateur, Xcode de décembre
2026), l'arbre d'accessibilité de la boîte ne contient **que l'action
destructrice**. Relevé brut, `app.debugDescription` pris boîte ouverte :

```
Sheet, label: 'Supprimer le compte'
  ScrollView
    StaticText, label: 'Supprimer le compte'
    StaticText, label: 'Tout est effacé : le compte, les profils de vos enfants…'
  ScrollView
    Button, identifier: 'confirmer-suppression-compte',
            label: 'Supprimer définitivement mon compte'
```

Aucun bouton « Annuler », ni par identifiant, ni par libellé, ni dans la seconde
fenêtre de l'application. La boîte mesure 172 points de haut — la place d'un
titre, d'un message et d'**un** bouton.

## Pourquoi ça compte, et pourquoi ce n'est pas qu'un ennui de test

Deux choses différentes, et la seconde est la vraie :

1. **Le test.** `ParentAreaUITests` ne pouvait pas toucher « Annuler ». Il
   ferme donc la boîte en touchant à côté, et vérifie ce qui compte vraiment :
   qu'après la boîte, **rien n'a été supprimé**. Le refus à la casse près, lui,
   est éprouvé par un autre test, qui ne dépend pas de la boîte système.
2. **Un parent devant un écran de suppression de compte.** S'il n'y a vraiment
   aucun bouton « Annuler » À L'ÉCRAN, le seul moyen de reculer est de toucher
   à côté de la boîte — ce que personne n'a appris, et surtout pas quelqu'un qui
   vient de lire « c'est définitif ». Un relecteur de l'App Store regarde
   exactement cet écran (règle 5.1.1(v)).

L'arbre d'accessibilité et le rendu ne sont pas la même chose : **un bouton peut
être dessiné sans être exposé**, et ce serait alors un défaut d'accessibilité
(VoiceOver ne le lirait pas non plus). Les captures
`docs/screens/ios/i2/confirmation-de-suppression-{light,dark}.png` montrent
l'écran tel qu'il est ; c'est là qu'on tranche entre les deux cas.

## Ce qui a été fait

`.alert(_:isPresented:)` à la place de `.confirmationDialog`, pour les deux
gestes : supprimer un profil enfant, supprimer le compte. Une alerte rend tous
ses boutons, donc « Annuler » existe à l'écran **et** dans l'arbre
d'accessibilité, donc VoiceOver l'annonce.

Ce qu'on y perd : le bouton destructeur de l'alerte est rouge **sur fond
clair**, là où l'action sheet le dessinait en rouge plein. C'est un prix
acceptable — le bouton de l'écran, lui, reste pleinement rouge
(`DangerButtonStyle`), et c'est celui qu'on voit en premier. Captures :
`docs/screens/ios/i2/confirmation-de-suppression-{light,dark}.png`.

Les deux autres pistes (une feuille écrite à la main, une annulation posée sur
l'écran avant la boîte) n'ont pas été prises : l'alerte système suffit, et elle
ne demande aucun composant de plus à tenir.

## Ce qui reste à décider, en une ligne

**Faut-il aussi un « Annuler » sur l'écran lui-même**, avant la boîte ? Mon avis
est non : l'alerte a sa sortie, l'ajouter ferait deux annulations pour un seul
geste. C'est le seul point que je porte à Ibrahima.

## À vérifier à la passe de I6

- Le même écran sur **iOS 17 et 18** (cible minimale, ADR 0046) : la boîte y
  était peut-être déjà correcte, auquel cas rien ne change.
- La même alerte sur **iPad** (ADR 0047).
- Le passage VoiceOver complet, qui est de toute façon au programme de I6.
