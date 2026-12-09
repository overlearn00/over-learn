# Les états d'appareil, et ce que chaque événement leur fait

**Phase :** I2 · **Écrit le :** 2026-12-03 · **Exigé par :**
[ADR 0050](../adr/0050-verrou-parental-et-mode-enfant-sur-un-appareil.md)

L'ADR 0050 demandait « un tableau unique, écrit en I2 ». Le voici. Il existe
parce que ces trois drapeaux se lisent et s'écrivent depuis sept écrans, et
qu'une règle répartie sur sept écrans n'est vérifiable nulle part : on la lit
juste à chaque endroit, et fausse dans l'enchaînement.

## Les trois drapeaux

Ils vivent dans le **Trousseau** (`kSecClassGenericPassword`,
`WhenUnlockedThisDeviceOnly`, sans groupe d'accès), jamais dans `UserDefaults` :
un verrou parental écrit dans un fichier de préférences se change avec un câble
et un ordinateur. Code :
[`DeviceFlags.swift`](../../apps/ios/OverlearnKit/Sources/OverlearnKit/Parent/DeviceFlags.swift).

| Drapeau                | Service                  | Durée      | Ce qu'il contient                                                                                               |
| ---------------------- | ------------------------ | ---------- | --------------------------------------------------------------------------------------------------------------- |
| Profil qui joue        | `fr.overlearn.child`     | 30 jours   | l'**identifiant** du profil, l'identifiant du compte, l'échéance, la référence de démarrage, la date d'écriture |
| Espace parent ouvert   | `fr.overlearn.unlocked`  | 30 minutes | idem, valeur `"ok"`                                                                                             |
| Un enfant a eu la main | `fr.overlearn.childLock` | 30 jours   | idem, valeur `"engaged"`                                                                                        |

**Aucun prénom d'enfant n'est écrit sur l'appareil** : un identifiant, et la
base rend le prénom. C'est la règle « prénom + niveau, rien d'autre » appliquée
au stockage local.

Un drapeau est **fermé** (lu comme absent) dans quatre cas, et la lecture elle
seule décide : absent ; écrit pour un **autre compte** ; **échu** ; ou
**incohérent** avec l'horloge. La tolérance est d'une seconde partout.

Les quatre contrôles sont les **mêmes pour les trois drapeaux** depuis le
2026-12-08, et la section « Trois horloges » plus bas dit pourquoi : un enfant
qui recule l'horloge de l'iPhone ne gagne **rien**, et **referme** tout ce qui
est posé. Seule différence : un redémarrage ferme l'espace parent et laisse
vivre les deux drapeaux de trente jours. En cas de doute sur l'heure, on
redemande le code.

## Le tableau des transitions

`—` : inchangé. Les trois dernières colonnes sont l'état **après** l'événement.

| Événement                                 | Où                                           | Profil qui joue | Espace parent     | Marqueur enfant                                          |
| ----------------------------------------- | -------------------------------------------- | --------------- | ----------------- | -------------------------------------------------------- |
| Connexion par mot de passe                | `SignInView` (I1)                            | —               | —                 | —                                                        |
| Consentement enregistré                   | `ConsentView`                                | —               | —                 | —                                                        |
| Code choisi à la mise en route            | `CreatePinView` → `createPin`                | —               | **ouvert 30 min** | **fermé**                                                |
| Premier profil enfant créé                | `FirstChildView` → `createChild`             | **ce profil**   | —                 | —                                                        |
| Profil créé alors qu'il y en a déjà       | `ChildFormView` → `createChild`              | —               | —                 | —                                                        |
| Profil modifié                            | `ChildFormView` → `updateChild`              | —               | —                 | —                                                        |
| Code parental vérifié (porte)             | `PinGateView` → `verifyPin`                  | —               | **ouvert 30 min** | **fermé**                                                |
| Code faux, ou code bloqué (OL001)         | `PinGateView`                                | —               | —                 | —                                                        |
| Code changé (code actuel exigé)           | `ChangePinView` → `changePin`                | —               | **ouvert 30 min** | **fermé**                                                |
| Code remplacé après connexion fraîche     | `ForgotPinView` → `resetPin`                 | —               | **ouvert 30 min** | **fermé**                                                |
| Bouton « mode enfant » (quitter l'espace) | `ParentAreaView` → `leaveParentArea`         | —               | **refermé**       | —                                                        |
| Profil choisi dans « Qui joue ? »         | `ChildPickerView` → `selectChild`            | **ce profil**   | **refermé**       | **posé 30 j**                                            |
| Profil refusé par la base (autre famille) | `selectChild`                                | —               | —                 | —                                                        |
| Sortie du mode enfant                     | `ChildModeView`                              | —               | —                 | — (la porte du code suit, et c'est **elle** qui referme) |
| Profil actif supprimé                     | `ChildFormView` → `deleteChild`              | **vidé**        | —                 | —                                                        |
| Autre profil supprimé                     | `ChildFormView` → `deleteChild`              | —               | —                 | —                                                        |
| Mot de passe changé                       | `SettingsView` → `changePassword`            | —               | —                 | —                                                        |
| Déconnexion                               | `ParentAreaView`                             | **tout effacé** | **tout effacé**   | **tout effacé**                                          |
| Reconnexion volontaire (OL004)            | `DeleteAccountCard` → `signOutForFreshLogin` | **tout effacé** | **tout effacé**   | **tout effacé**                                          |

**La ligne « Bouton mode enfant » manquait, et son absence a coûté le verrou.**
Le bouton rendait la main à l'enfant en changeant d'écran, sans toucher au
drapeau : l'espace parent restait ouvert pour ses trente minutes restantes.
L'enfant arrivait sur « Qui joue ? », touchait « Espace parent » et entrait
**sans code** — adresse du compte, prénoms, niveaux, métriques, badges,
abonnement, et de quoi écrire le nom affiché et la langue.

Le verrou se referme désormais **au départ**, et non au choix du profil. Les
deux moments ne sont pas le même : entre eux, le téléphone change de mains.
Fermer tôt coûte un code à retaper au parent qui se ravise ; fermer tard coûte
l'espace parent en entier.

Et la leçon sur ce tableau lui-même : **une transition absente du tableau est
une transition que personne ne relève.** Le trou ne se voyait pas en lisant
l'écran, il se voyait en cherchant la ligne qui aurait dû exister ici.
| Compte supprimé | `DeleteAccountCard` → `deleteAccount` | **tout effacé** | **tout effacé** | **tout effacé** |
| Redémarrage de l'appareil | — | — | **fermé** | — |
| Horloge reculée | — | **fermé** | sans effet | **fermé** |
| 30 minutes d'appareil allumé | — | — | **fermé** | — |
| 30 jours passés | — | **fermé** | **fermé** | **fermé** |

## Trois horloges, et celle qui ne se règle pas

Corrigé le **2026-12-03**, **re-corrigé le 2026-12-07**, puis **mesuré le
2026-12-08**. Les trois versions sont décrites ici, parce que les deux
premières sont le genre d'erreur qu'on refait — et parce que la troisième a
démoli une phrase que le code affirmait sur lui-même.

### Ce qui a été mesuré le 8 décembre

Ibrahima a reculé l'horloge de son Mac de dix minutes, lu `kern.boottime` avant,
pendant et après, puis remis l'heure (écart résiduel avec `time.apple.com` :
−0,0001 s).

```
AVANT    { sec = 1795106336 }   Thu Nov 19 17:38:56 2026
PENDANT  { sec = 1795105689 }   Thu Nov 19 17:28:09 2026
APRES    { sec = 1795106336 }   Thu Nov 19 17:38:56 2026
```

Le `boottime` a reculé de **647 secondes** : les 600 du réglage, plus les 47
perdues parce que `date` remet les secondes à zéro. Conclusion :

> **`kern.boottime` n'est pas une mesure du démarrage. C'est « l'heure actuelle
> moins le temps écoulé », RECALCULÉE à chaque réglage de l'horloge.**

Donc la détection de redémarrage d'avant comparait **deux horodatages muraux**,
c'est-à-dire deux valeurs que l'enfant règle lui-même dans les Réglages. Il
redémarre, attend que le temps écoulé porte la bonne valeur, règle l'horloge, et
`kern.boottime` retombe sur l'ancien : le code conclut « pas de redémarrage ».

### Les trois repères, et ce que chacun vaut

| Repère                         | Se règle ?       | Compte le sommeil ? | Au redémarrage |
| ------------------------------ | ---------------- | ------------------- | -------------- |
| Horloge murale (`Date()`)      | **oui**          | oui                 | continue       |
| `kern.boottime`                | **oui** (mesuré) | —                   | change         |
| `mach_continuous_time()`       | **non**          | oui                 | repart de zéro |
| ~~`ProcessInfo.systemUptime`~~ | non              | **non**             | repart de zéro |

`systemUptime` n'est plus appelé : il ne compte que le temps **éveillé**, donc
une nuit de veille ne consommait pas la fenêtre de trente minutes. C'est
`mach_continuous_time` qui l'a remplacé — même catégorie au manifeste de
confidentialité (`NSPrivacyAccessedAPICategorySystemBootTime`, raison 35F9.1).

### La parade : la marque haute de l'horloge

La plus grande heure murale jamais vue sur **cet appareil**, dans sa propre
entrée de Trousseau. À chaque lecture, l'heure lue est comparée à elle : si elle
lui est antérieure, **l'horloge a reculé**, et aucun drapeau ne vaut plus rien.

Pourquoi elle tient là où les autres cèdent : elle ne compare pas deux
horodatages **entre eux** — elle compare l'heure lue à une trace. Un recul se
voit, quel que soit le repère que le recul a servi à forger.

Trois précisions, et c'est là qu'on se trompe :

1. **Dans le Trousseau**, comme les drapeaux : un `UserDefaults` s'édite.
2. **Pas réécrite à chaque lecture** : seulement quand l'heure dépasse la marque
   d'une minute, sinon chaque affichage écrirait dans le Trousseau. Le prix est
   dit franchement : un recul de moins d'une minute reste invisible, et il
   rapporte une minute.
3. **Par appareil, pas par compte.** Elle vit hors de `DeviceFlagKind.allCases`,
   donc `clearAll()` ne l'efface pas : sinon il suffirait de se déconnecter pour
   la remettre à zéro.

**Et une sortie de secours, sans laquelle la parade serait un piège.** Une
horloge franchement fausse — téléphone neuf, pile vide, retour de voyage —
placerait l'heure sous la marque et refermerait tout, indéfiniment : le parent
retaperait son code en boucle sans jamais entrer. Seul `unlockParentArea` peut
rabaisser la marque, et seulement parce que la **base** vient de vérifier le
code ou le mot de passe. Choisir un profil, lui, ne la rabaisse pas : un enfant
déclenche ce chemin-là en touchant un prénom.

### Le redémarrage se détecte par DEUX repères, et il faut les deux

- **L'écart négatif du compteur continu.** Il repart de zéro au redémarrage, et
  aucun réglage ne l'atteint. Mais il ne voit plus rien dès qu'il a **rattrapé**
  sa valeur d'écriture : l'enfant n'a qu'à attendre.
- **`kern.boottime` différent.** Il prend le relais après, parce qu'il change à
  chaque démarrage. Mais il se forge en réglant l'horloge — ce que la marque
  haute surveille.

Aucun des deux seul ; les deux ensemble, chacun couvrant le trou de l'autre.

**Conséquence à connaître** : `kern.boottime` suivant l'horloge, tout réglage de
plus de cinq secondes se lit comme un redémarrage et **referme la fenêtre de
trente minutes**. Un parent qui change l'heure retape son code. C'est le prix,
et il est accepté.

### La durée de vie est portée DEUX fois, sur deux horloges

**L'échéance murale** d'abord, pour les trois drapeaux. Elle le peut parce que
la marque haute rend l'horloge infalsifiable — ce qui n'était pas le cas avant
le 8 décembre, et c'est pourquoi la version d'avant faisait porter l'échéance
par des horloges différentes selon le drapeau.

**L'écart du compteur continu** ensuite, sur la même durée. Elle avait été
écrite, puis retirée dans la journée au motif qu'aucune chronologie ne
l'atteignait — « la preuve étant que la supprimer ne faisait rougir aucun
test ». C'était le renversement exact de la leçon de la veille : **un garde sans
test rouge n'est pas un garde inutile, c'est un garde non testé.** Remise le
même jour, avec le test qui manquait.

La chronologie qu'elle couvre, et que ni la marque ni l'échéance ne voient — la
marque ne monte que quand l'application **observe** l'heure :

```
T        le code est tapé          marque = T, échéance = T+30 min
         le téléphone dort trois heures, sans aucune lecture
T+3 h    l'enfant règle l'horloge sur T+1 min
         (au-dessus de la marque, en dessous de l'échéance)
T+3 h    il ouvre l'application
```

Sans elle, ce qui ferme la porte est `kern.boottime`, déplacé par le réglage :
**un seul garde**, pour une fenêtre prolongée de trois heures — et la détection
de redémarrage a déjà été refaite deux fois en une semaine. Un test l'isole en
neutralisant `kern.boottime`, et il dit dans son nom que cette neutralisation
n'est pas une chronologie possible.

### Les deux drapeaux de trente jours

Ils doivent survivre à un redémarrage : les refermer là rendrait le marqueur
« un enfant a eu la main » effaçable par un simple redémarrage, l'inverse de ce
qu'il garde. C'est la **seule** différence entre les deux familles
(`DeviceFlagKind.closesOnReboot`) ; tout le reste — marque haute, échéance
murale — leur est commun.

Le recoupement d'avant — temps mural contre temps d'éveil — n'était plus
calculable après un redémarrage, et c'est par ce trou qu'un recul de cinq jours
passait.

### Les deux trous d'avant, et lesquels étaient réels

Rejoués sur le code du 7 décembre, avec les gestes qu'un vrai téléphone permet
(régler l'horloge déplace **aussi** `kern.boottime`) :

| Scénario                                                   | Code du 7 déc. |
| ---------------------------------------------------------- | -------------- |
| Redémarrage puis `kern.boottime` ramené à sa valeur        | **ouvert**     |
| Drapeau de 30 jours, recul de 5 jours après un redémarrage | **ouvert**     |
| Horloge reculée d'une semaine puis dix heures de sommeil   | fermé          |
| Redémarrage ordinaire (non-régression)                     | fermé          |

Le troisième n'était **pas** un trou, contrairement à ce qu'on a d'abord écrit :
reculer l'horloge déplaçait `kern.boottime`, donc le code lisait un redémarrage
et fermait. Le premier essai de preuve le croyait rouge parce qu'il déplaçait
l'heure **sans** déplacer `kern.boottime` — un état qu'aucun téléphone ne peut
produire. C'est exactement le reproche que la suite de tests avait reçu, refait
en voulant y répondre.

## Les cinq points que le tableau tranche

**1. Entrer en mode enfant REFERME l'espace parent.** C'est la règle de l'ADR
0050, et c'est la ligne « Profil choisi ». Sans elle : le parent tape son code,
rend l'appareil, l'enfant touche « espace parent » et entre **sans code**,
puisque la fenêtre de trente minutes est encore ouverte. Le marqueur
« un enfant a eu la main » est posé pour la même raison, et il dure trente
jours : il survit à la fenêtre, donc à l'oubli.

**2. Sortir du mode enfant n'efface rien par lui-même.** La sortie mène à la
porte du code, et c'est la **vérification** qui referme le marqueur. Un bouton
« sortir » qui effacerait le marqueur lui-même rendrait l'enfant capable de
l'effacer, ce qui est exactement ce que le marqueur sert à empêcher.

**3. Choisir, changer ou remplacer un code OUVRE la fenêtre.** Dans les trois
cas, quelqu'un vient de prouver qu'il tient le compte : à la mise en route
parce qu'il le choisit, au changement parce qu'il connaît l'actuel, à l'oubli
parce que la base exige une connexion de moins de cinq minutes. Le redemander
dans la seconde n'ajouterait aucune sécurité et apprendrait au parent que le
code se tape pour rien. Le web fait de même.

**4. Le compteur d'échecs n'est PAS sur l'appareil.** Les cinq essais et le
verrou de quinze minutes sont en base (`verify_parent_pin`). Tuer
l'application, la réinstaller ou effacer le Trousseau ne remet rien à zéro :
le compteur est sur le **compte**. La ligne « Code faux » ne touche donc aucun
drapeau — il n'y a rien à toucher.

**5. Un drapeau porte l'identifiant du compte.** Deux parents qui se partagent
un iPad ne s'ouvrent pas la porte l'un à l'autre : un drapeau écrit pour le
compte A est lu comme absent par le compte B. Et une déconnexion efface tout,
plutôt que de laisser des drapeaux périmés attendre trente jours.

## Ce que ce tableau ne dit pas

Il décrit l'**appareil**. Les règles d'accès (abonnement, essai, nombre
d'enfants couverts) sont en base et ne touchent aucun drapeau : un appareil
verrouillé ou non ne change rien à ce qu'un compte a le droit de lire.
