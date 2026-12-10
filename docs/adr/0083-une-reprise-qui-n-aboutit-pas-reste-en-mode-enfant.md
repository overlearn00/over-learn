# ADR 0083 — Une reprise du mode enfant qui n'aboutit pas reste en mode enfant

**Date :** 2026-12-10 · **Statut :** accepté · **Phase :** N4 (défauts d'I4)

## Le défaut

L'[ADR 0076](0076-mode-enfant-survit-a-la-mort-de-l-app-ios.md) a fermé une
porte : une application tuée par le système repartait sur « Qui joue ? », donc
l'enfant sortait du mode enfant **sans avoir tapé le code**. La correction relit
l'identifiant dans le Trousseau, puis **redemande le profil à la base** par
`child_for_device(id)` — c'est cette lecture qui prouve l'appartenance, et c'est
elle qui nomme l'enfant à l'écran, parce que le Trousseau ne garde aucun prénom.

Le repli choisi quand cette lecture échoue était « Qui joue ? ». Le code le
disait en toutes lettres : « quand la relecture échoue, on va à _Qui joue ?_,
jamais à l'espace parent ». La seconde moitié de la phrase est juste. La
première **rouvre la porte que l'ADR 0076 venait de fermer** : « Qui joue ? »
est l'écran où un enfant voit les prénoms de sa fratrie et peut jouer sous un
autre profil, sans code.

C'est le défaut **D4** de [l'audit rétroactif d'I4](../ios/audit-i4.md).

**Où la fuite s'ouvre vraiment, et pourquoi elle est passée inaperçue.** Elle ne
s'ouvre pas sur un refus : `error.forbidden` veut dire que le profil n'existe
plus ou n'est pas de ce compte, il n'y a plus rien à reprendre, et le marqueur
tombe. Elle ne s'ouvre pas non plus sur une panne **totale** de réseau : le
sélecteur a besoin du même réseau pour afficher le moindre prénom, donc il
n'affiche rien. Elle s'ouvre dans **l'entre-deux** — `child_for_device` qui
n'aboutit pas (délai dépassé, 503, un relais muet) pendant que la lecture de la
liste réussit. L'entre-deux n'est pas un cas rare : c'est l'ordinaire d'un
téléphone qui entre en tunnel, ou d'un Wi-Fi qui répond encore à moitié.

## La décision

**Un échec de reprise qui n'est pas un refus garde l'enfant dans le mode
enfant**, sur un écran d'attente qui propose de réessayer. La seule autre sortie
de cet écran est la porte du code, comme depuis l'accueil de l'enfant.

Les quatre fins possibles d'une reprise sont nommées
(`ChildModeResume`) et chacune a sa destination
(`ChildModeResumeDestination`) :

| Ce qui s'est passé                                | Marqueur   | Destination     |
| ------------------------------------------------- | ---------- | --------------- |
| Aucun marqueur, aucun profil actif (`notEngaged`) | —          | « Qui joue ? »  |
| Le profil est relu (`resumed`)                    | gardé      | mode enfant     |
| La base refuse (`refused`)                        | **effacé** | « Qui joue ? »  |
| La demande n'est jamais arrivée (`unreachable`)   | **gardé**  | écran d'attente |

Le marqueur **doit** continuer de tomber sur un refus : sans cela, chaque
lancement retenterait la même lecture perdue, et l'appareil resterait coincé
devant un profil qui n'existe plus. Fermer une fuite en ouvrant un piège ne
serait pas une correction.

**L'écran d'attente ne montre ni prénom ni niveau** — c'est justement le profil
qui n'a pas pu être relu —, et il reprend le motif posé par le lot I9 :
`StatusMessage` porte le message (`error.offline`, avec repli sur
`error.generic` tant qu'Aïda ne l'a pas écrite) et le bouton « Réessayer »
(`common.retry`, même traitement). Aucune clé nouvelle n'est demandée pour cet
écran. **Pas de nouvelle tentative automatique** : c'est un geste, pas une
boucle — un écran qui se relance seul devant un réseau coupé vide la batterie et
n'apprend rien à l'enfant.

## La décision, deuxième moitié : où cette décision est écrite

**La destination est décidée dans `OverlearnKit`, pas dans la vue.**

Ce n'est pas un rangement. `ParentFlowView` vit dans la cible de
l'application : rien de ce qu'elle décide n'est atteignable par `swift test`,
qui ne compile que le paquet. Une décision écrite là n'est donc pas éprouvée —
et c'est exactement ce qui s'est produit : deux épreuves tenaient la reprise
(`childModeResumesAfterRelaunch`, `deletedProfileDoesNotTrapTheDevice`), elles
sont restées vertes pendant que le repli d'un troisième cas ouvrait une fuite,
parce que ce repli était un `return` dans une vue.

La vue ne fait plus que traduire trois destinations en surfaces, par un `switch`
**exhaustif** que le compilateur tient : ajouter un cas sans décider de son
écran ne compile pas.

**Conséquence pour la suite** : toute décision qui protège une porte — quelle
surface après quel échec — descend dans la trousse. La vue affiche.

## Ce que cela coûte

- **Un enfant hors ligne attend.** Il ne peut ni jouer ni changer de profil
  jusqu'au retour du réseau. C'est le prix voulu : l'alternative est de lui
  montrer sa fratrie. L'application n'a de toute façon aucun contenu hors ligne
  à lui servir — la bibliothèque, l'exercice du jour et le confort de lecture
  viennent tous de la base.
- **Un parent hors ligne doit taper son code** pour atteindre ses réglages
  depuis cet écran. Le bouton est là, et il devait l'être : la règle 5.1.1(v) de
  l'App Store exige qu'un compte créé dans l'application puisse y être supprimé
  **sans condition**, et « attendez que le réseau revienne » est une condition.
- **Une surface de plus** dans `ParentFlowView`, donc une surface de plus à
  regarder sur un appareil (captures, VoiceOver) — listé dans la PR.

## Ce que cela ne couvre pas

- **La persistance réelle du Trousseau** à travers la mort du processus. Les
  épreuves emploient `InMemoryDeviceFlagStorage` : elles prouvent la **logique**
  de la reprise, pas que les trois drapeaux survivent à un `simctl terminate`.
  C'est déjà la réserve de l'ADR 0076, et elle n'a pas bougé.
- **Le web porte le même défaut, et il n'est pas corrigé ici.** Vérifié, pas
  supposé : `activeChild` (`apps/web/lib/session.ts`) appelle `child_for_device`
  avec `const { data } = await client.rpc(…)`, et `supabase-js` ne lève pas — il
  rend `{ data, error }`. Un délai dépassé donne donc `data` nul **comme un
  refus**, l'`error` est jetée, et `apps/web/app/enfant/page.tsx:67` fait
  `redirect('/qui-joue')`. La correction n'est pas un `if` : une page rendue par
  le serveur n'a pas d'état d'attente, donc il faut décider ce que `/enfant`
  rend quand la lecture échoue sans refus. Ce lot porte sur iOS, et `apps/web/`
  était tenu par une autre session au même moment.
- **Android.** `ChildModeResume` est un type Swift, et le mode enfant d'Android
  ([ADR 0072](0072-verrou-parental-et-mode-enfant-android.md)) ne relit pas le
  profil par un appel à part : il le retrouve **dans la liste du modèle parent**
  (`Navigation.kt`, `SurfaceFamille`). L'entre-deux décrit ici ne s'y présente
  donc pas sous la même forme — le cas à examiner est une lecture de la LISTE
  qui échoue alors que le marqueur est posé. Non examiné ici : la session de
  tête en décidera.
- **L'apparence de l'écran d'attente**, qui demande un appareil.
