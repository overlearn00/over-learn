# La boîte de confirmation d'iOS 26 n'expose qu'une action

**Phase :** I2 · **Relevé le :** 2026-12-03 · **Statut :** constat, pas encore
corrigé — **demande une décision**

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

## Ce qui n'a PAS été fait, et pourquoi

Aucune correction n'a été écrite. La raison est que les trois corrections
possibles sont des **décisions de produit**, pas des détails d'implémentation :

- **remplacer la boîte système par une feuille écrite à la main** : on maîtrise
  alors les deux boutons, leur identifiant et leur lecture par VoiceOver — au
  prix d'un composant de plus à tenir, et d'un écran qui ne ressemble plus aux
  autres boîtes d'iOS ;
- **garder la boîte et ajouter l'annulation AVANT elle** (un bouton « Finalement
  non » sur l'écran lui-même) : honnête, mais c'est reconnaître que la boîte ne
  suffit pas ;
- **ne rien faire si le bouton est bien dessiné** et se contenter du constat
  d'accessibilité, en le corrigeant à la passe VoiceOver de **I6**.

Trancher demandait de regarder les captures avec Ibrahima, et le brief de I2
demandait de s'arrêter plutôt que d'inventer. La suppression fonctionne, est
gardée par trois conditions côté base, et refuse comme elle doit : ce constat
porte sur la **sortie de secours**, pas sur la garde.

## À vérifier au moment de décider

- Le même relevé sur **iOS 17 et 18** (cible minimale : 17.0, ADR 0046). Le
  comportement peut être propre à iOS 26 ; dans ce cas la correction est une
  rustine pour une version et doit le dire.
- La même boîte sur **iPad** (ADR 0047), où un `confirmationDialog` se présente
  en popover.
- Le passage VoiceOver, qui dira si le bouton existe mais n'est pas lu.
