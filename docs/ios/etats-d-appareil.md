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

L'échéance ne se mesure pas sur la même horloge selon le drapeau, et c'est la
section « Deux horloges » plus bas qui dit pourquoi : un enfant qui recule
l'horloge de l'iPhone ne gagne **rien** sur l'espace parent, et **referme** les
deux drapeaux de trente jours. En cas de doute sur l'heure, on redemande le
code.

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

## Deux horloges, et pourquoi elles ne sont pas la même

Corrigé le **2026-12-03**, puis **re-corrigé le 2026-12-07** — la première
version fermait un trou en en ouvrant un plus large. Les deux sont décrits ici,
parce que le second est le genre d'erreur qu'on refait.

### Le verrou parental répond à DEUX bornes, et la plus courte gagne

**L'uptime empêche de prolonger.** L'horloge murale se règle à la main dans les
Réglages, et il suffisait de la reculer **sans franchir l'instant de
l'écriture** pour repartir :

- 10 h 00 — le code est tapé. Échéance : 10 h 30.
- 10 h 25 — l'enfant ramène l'horloge à 10 h 05.
- 10 h 05 est encore **après** 10 h 00, donc le contrôle « l'horloge a-t-elle
  reculé avant l'écriture ? » se taisait. Le verrou repartait pour vingt-cinq
  minutes, **autant de fois qu'on voulait**.

**L'échéance murale, elle, borne tout.** La première correction l'avait
retirée, en croyant l'uptime suffisant. Il ne l'était pas : l'uptime **repart de
zéro** à chaque démarrage, donc il repasse par la valeur enregistrée à
l'écriture, et là l'entrée redevenait valide pour trente minutes de plus.

- le parent tape le code dix minutes après un démarrage ;
- l'enfant éteint le téléphone — **éteindre ne demande aucun code** — et le
  rallume ;
- dix minutes plus tard il ouvre l'application et touche « espace parent » :
  c'était **ouvert, sans code**. Et le même enchaînement arrive tout seul : un
  téléphone rangé quinze jours puis rallumé rouvrait l'espace parent.

Les deux bornes sont donc en ET, et c'est la plus courte qui ferme.

### Le redémarrage se détecte par `kern.boottime`, et pas autrement

L'instant de démarrage du système est écrit dans la charge et comparé à la
lecture, à cinq secondes près : différent → fermé. C'est la lettre de l'ADR
0050, et c'est la seule mesure qui ne revienne jamais sur ses pas.

**Ne pas remplacer par `now - uptime`.** `ProcessInfo.systemUptime` compte le
temps **éveillé**, pas le temps écoulé : chaque mise en veille creuse l'écart
entre les deux. Un verrou qui s'y fierait se refermerait à chaque fois que
l'écran s'éteint, et le parent retaperait son code toute la journée.

Même raison pour l'autre moitié : **les trente minutes d'uptime sont du temps
éveillé**. Un téléphone posé sur la table en veille ne les consomme pas — ce
qui, seul, laisserait la fenêtre ouverte bien plus de trente minutes de temps
réel. C'est l'échéance murale qui ferme ce cas-là. Encore les deux bornes.

### Les deux drapeaux de trente jours gardent l'horloge murale

Ils doivent survivre à un redémarrage : un uptime qui repart de zéro les
effacerait tous les soirs. Ce qui les protège est un **recoupement** — si le
temps écoulé sur l'horloge est nettement inférieur au temps écoulé sur l'uptime,
l'horloge a été reculée, et le drapeau se referme. Après un redémarrage, ce
recoupement n'est plus calculable et on retombe sur l'horloge seule. C'est
acceptable, et l'ADR 0050 le dit déjà : ces deux drapeaux gardent un **usage**,
pas une donnée — les forger ne fait approcher aucune donnée de plus, la RLS les
tient.

C'est aussi pourquoi un redémarrage **ne referme pas** le marqueur « un enfant a
eu la main » : le refermer là le rendait effaçable par un simple redémarrage,
l'inverse de ce qu'il garde.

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
