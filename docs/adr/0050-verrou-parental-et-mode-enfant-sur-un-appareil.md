# ADR 0050 — Verrou parental et mode enfant sur un appareil : trois drapeaux dans le Trousseau

**Date :** 2026-11-29 · **Statut :** accepté · **Phase :** I0 ·
**Amendé le 2026-12-07** (les deux bornes de la fenêtre de trente minutes) ·
**Amendé le 2026-12-08** (mesure de `kern.boottime` : la parade de décembre
reposait sur une fausse hypothèse — voir « Une régression franche par rapport au
web, et sa parade »)

## Contexte

Le web porte **trois états d'appareil**, chacun dans un cookie signé
(`lib/signed-cookie.ts`, `lib/cookie-names.ts`,
[ADR 0012](0012-enfant-actif-cookie-signe.md)) :

| Cookie               | Contenu                 | Durée      | Ce qu'il garde                                                  |
| -------------------- | ----------------------- | ---------- | --------------------------------------------------------------- |
| `ol_child`           | l'identifiant du profil | 30 jours   | qui joue sur CET appareil                                       |
| `ol_parent_unlocked` | `ok`                    | **30 min** | l'espace parent                                                 |
| `ol_child_lock`      | `engaged`               | 30 jours   | l'administration (« un enfant a eu la main sur ce navigateur ») |

Les trois sont scellés par HMAC-SHA256 sur `valeur + identifiant du compte +
date d'expiration`, comparés en **temps constant**, `httpOnly`, `SameSite=Lax`,
`secure` en production. Le secret (`OVERLEARN_COOKIE_SECRET`) ne quitte jamais le
serveur, et l'application refuse de servir sans lui en production.

Deux ADR disent déjà pourquoi ces états vivent sur l'appareil et pas en base :
[0012](0012-enfant-actif-cookie-signe.md) (« la tablette du salon et le
téléphone du parent ne jouent pas le même enfant ») et
[0011](0011-reinitialisation-du-code-parental.md) (« l'attaquant n'est pas un
inconnu sur Internet : c'est l'enfant, qui tient le téléphone »).

Sur iOS, la question est différente, et il faut la poser franchement :
**l'application est à la fois celle qui écrit le drapeau et celle qui le
vérifie.** Il n'y a plus de serveur entre les deux. Une signature n'a donc plus
le même sens : la clé serait dans le binaire, à côté de la valeur qu'elle
protège.

## Décision

**Trois entrées dans le Trousseau (Keychain)**, qui reprennent exactement les
trois rôles ci-dessus, et **aucune signature**.

| Entrée                   | Contenu                                                                              |
| ------------------------ | ------------------------------------------------------------------------------------ |
| `fr.overlearn.child`     | identifiant du profil + identifiant du compte + échéance                             |
| `fr.overlearn.unlocked`  | identifiant du compte + échéance (30 min) + référence d'éveil + instant de démarrage |
| `fr.overlearn.childLock` | identifiant du compte + échéance                                                     |

Attributs, et chacun répond à une menace précise :

- **`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`** : illisible appareil
  verrouillé, **jamais** dans une sauvegarde ni dans iCloud. Un drapeau
  « espace parent ouvert » restauré sur un autre appareil serait absurde.
- **pas de groupe d'accès partagé** : aucune autre application, même d'un futur
  nous, ne lit ces entrées.
- **l'identifiant du compte est dans la charge**, comme dans les cookies : un
  drapeau laissé par un compte ne vaut rien pour le compte suivant. C'est la
  même raison qu'[ADR 0012](0012-enfant-actif-cookie-signe.md), et elle
  s'applique telle quelle.
- **`UserDefaults` est exclu** : lisible dans une sauvegarde non chiffrée,
  modifiable sans effort, et synchronisé par mégarde si on s'en remet aux
  réglages gérés.

**Le prénom de l'enfant n'est jamais stocké** — seulement son identifiant, et le
prénom affiché vient d'une lecture soumise à la RLS. C'est le point le plus
important de l'[ADR 0012](0012-enfant-actif-cookie-signe.md), et il tient mot
pour mot : le prénom et le niveau scolaire sont les deux seules données que nous
collectons sur un enfant ; les écrire sur l'appareil les expose à quiconque
l'ouvre.

### Pourquoi pas de signature

Sur le web, la signature empêche **le client** de fabriquer un état
d'autorisation, parce que c'est **le serveur** qui vérifie et qui seul détient le
secret. Sur un appareil, il n'y a qu'un acteur : signer reviendrait à cacher la
clé sous le tapis de la porte qu'elle ferme. Écrire une signature ici donnerait
l'apparence d'une garantie sans la garantie — pire que rien, parce qu'on cesse
alors de se demander ce qui protège vraiment.

Ce qui protège, c'est le Trousseau lui-même (illisible par une autre
application, chiffré au repos, lié à l'appareil déverrouillé) et, pour ce qui
compte, **le serveur**.

### Le détour `/enfant/entrer` disparaît

Sur le web, une page rendue côté serveur **ne peut pas écrire de cookie** : d'où
un gestionnaire de route qui referme le verrou, pose le marqueur, puis renvoie à
l'écran demandé. Sur iOS, une vue écrit son drapeau et navigue. **Ne pas
reproduire ce détour par mimétisme** : c'est une contrainte de Next.js, pas une
règle du produit.

Ce qui reste, en revanche, est une règle du produit et doit être porté
littéralement : **entrer en mode enfant referme l'espace parent.** Sans cela,
l'enfant revient à « qui joue ? », touche « espace parent » et entre sans code,
dans la fenêtre de trente minutes ouverte par la connexion du parent.

### Les transitions, à écrire une fois et à tenir

`docs/ios/logique-a-deplacer.md` (lot **S2**) relève que ces transitions sont
décidées en dix endroits différents du web et écrites nulle part. La décision
ici : **un tableau unique** `docs/ios/etats-d-appareil.md`, écrit en **I2**, de
la forme « événement → (enfant actif, verrou parental, marqueur mode enfant) »,
couvrant au minimum : connexion par mot de passe, mot de passe changé, code
parental validé, code parental changé, code réinitialisé, code créé à
l'inscription, choix d'un profil, sortie du mode enfant, suppression du profil
actif, déconnexion, suppression du compte. Les deux plateformes le testent.

### Une régression franche par rapport au web, et sa parade

Sur le web, la date d'expiration du cookie est vérifiée **par le serveur**, sur
son horloge. Sur un appareil, c'est l'horloge de l'appareil — qu'un enfant peut
reculer dans les Réglages pour prolonger les trente minutes.

#### Ce que nous avons cru, et ce que la mesure a dit

La parade écrite en novembre, et resserrée le 7 décembre, tenait sur deux bornes
— l'échéance murale et le temps d'éveil (`ProcessInfo.processInfo.systemUptime`)
— plus une **détection de redémarrage** par `sysctlbyname("kern.boottime")`. Le
raisonnement : l'uptime ne se règle pas, et `kern.boottime` dit si l'on est
encore dans la même session de démarrage.

**La seconde moitié était fausse, et nous l'avons mesurée le 8 décembre 2026** au
lieu de continuer à la supposer. Horloge du Mac reculée de dix minutes à la main,
lecture avant et pendant :

```
AVANT    { sec = 1795106336 }   Thu Nov 19 17:38:56 2026
PENDANT  { sec = 1795105689 }   Thu Nov 19 17:28:09 2026
APRES    { sec = 1795106336 }   Thu Nov 19 17:38:56 2026
```

`kern.boottime` a reculé de 647 secondes : exactement le décalage appliqué. D'où
le fait, à retenir avant toute autre ligne de cette section :

> **`kern.boottime` n'est pas une mesure du démarrage. C'est « l'heure actuelle
> moins l'uptime », recalculée à chaque réglage de l'horloge.** Le comparer à une
> valeur écrite revient à comparer deux horodatages muraux, c'est-à-dire deux
> valeurs que l'enfant contrôle depuis les Réglages.

Conséquence : la détection de redémarrage se **falsifie**. L'enfant redémarre,
règle l'horloge à l'instant où l'uptime porte la bonne valeur, et
`boottime = heure réglée − uptime` retombe sur la valeur écrite. Le code conclut
« pas de redémarrage » ; l'écart d'uptime, négatif après un redémarrage, passe la
borne haute ; l'espace parent s'ouvre sans code, et de façon répétable.

Le test censé couvrir ce cas passait, parce qu'il déplaçait l'horloge et l'instant
de démarrage **séparément** — un état qu'aucun appareil ne peut produire, comme la
mesure vient de l'établir.

#### La parade, revue, et elle n'est pas la même selon la durée du drapeau

C'est le point sur lequel une lecture rapide se trompera : les trois drapeaux
n'ont pas le même rapport au redémarrage. `unlocked` **doit** fermer quand
l'appareil redémarre ; `child` et `childLock` **doivent** survivre un mois,
redémarrages compris. Un mécanisme unique ne peut donc pas les servir tous.

| Drapeau              | Borne de durée               | Ce qui détecte la fraude            |
| -------------------- | ---------------------------- | ----------------------------------- |
| `unlocked` (30 min)  | `mach_continuous_time()`     | le compteur lui-même                |
| `child`, `childLock` | l'échéance murale (30 jours) | une **marque haute** de l'heure vue |

**`mach_continuous_time()` pour les trente minutes.** Il avance pendant le
sommeil, ne se règle pas, et **repart de zéro au redémarrage**. Un écart négatif
entre la valeur écrite et la valeur lue est donc la preuve d'un redémarrage — une
preuve que le compteur produit lui-même, là où un horodatage mural se fabrique.
`kern.boottime` disparaît de ce chemin : il n'y servait qu'à détecter ce que ce
compteur détecte mieux.

**Une marque haute pour les trente jours.** Le temps continu ne peut pas les
borner, puisqu'un redémarrage légitime le remet à zéro et fermerait un drapeau
qui doit vivre un mois. On conserve donc la plus grande heure murale jamais
observée, et tout drapeau se ferme quand l'heure lue lui est antérieure. Trois
points qui ne sont pas des détails : elle vit **dans le Trousseau**, parce qu'un
`UserDefaults` s'édite ; elle ne se réécrit qu'au-delà d'une marge, pour ne pas
écrire à chaque affichage ; et elle est **par appareil et non par compte**, sans
quoi changer de compte la remettrait à zéro et rouvrirait la porte.

**Conséquence assumée, inchangée : les trente minutes se comptent en temps
continu, pas en temps mural d'horloge réglable.** Un appareil posé une heure
consomme bien sa fenêtre, lui — c'est la différence avec `systemUptime`, et c'est
voulu : un doute sur l'heure ferme la porte, il ne l'ouvre pas, exactement la
règle de l'[ADR 0011](0011-reinitialisation-du-code-parental.md) sur la fraîcheur
d'une connexion.

#### Ce que cette section a coûté, et pourquoi c'est écrit ici

Deux erreurs successives, toutes deux par supposition :

1. en décembre, l'ADR ne disait « deux bornes » nulle part, et une lecture
   littérale a mesuré les trente minutes sur le seul uptime — ce qui rouvrait
   l'espace parent après un redémarrage ;
2. la correction de cette erreur a introduit `kern.boottime` **sans vérifier ce
   qu'il mesure**, et a donc remplacé un trou par un autre, plus difficile à voir.

La règle qui en sort, et qui vaut au-delà de ce fichier : **une primitive du
système sur laquelle repose un contrôle d'accès se mesure avant d'être employée.**
Dix minutes ont suffi. Deux audits et une suite de tests verte n'avaient pas
suffi.

Un test de cette section ne prouve rien s'il ne déplace pas l'horloge et l'instant
de démarrage **ensemble** : l'appareil ne sait pas les bouger séparément.

`app_now()` n'a rien à voir ici ([ADR 0005](0005-app-now.md)) : ces trente
minutes ne sont pas une donnée métier, et les décaler ne simulerait rien.

### Ce que nous n'ajoutons pas en V1

**Face ID / Touch ID à la place du code.** C'est tentant, et ce serait
franchement plus solide contre un enfant — un visage ne se devine pas. Mais le
code parental est une **règle de la base** : `verify_parent_pin` compte les
échecs, verrouille quinze minutes (OL001), et `set_parent_pin` exige le code
actuel. Remplacer cette porte par une biométrie locale, c'est déplacer une règle
du serveur vers l'appareil — exactement ce que `CLAUDE.md` interdit, et les trois
clients cesseraient de se comporter pareil.

La biométrie peut devenir un **raccourci** vers la saisie du code (le code reste
exigé, la biométrie le remplit), ou un second verrou **par-dessus**. Les deux
demandent leur propre décision, et elle n'est pas prise ici.

## La garantie de sécurité, dite franchement

**Contre un attaquant qui tient physiquement l'appareil et peut y exécuter ce
qu'il veut (appareil débridé, build modifié, débogueur branché), ces trois
drapeaux ne garantissent rien.** Il les lit, il les écrit, il les efface. C'est
vrai de tout secret posé sur un appareil, et le prétendre autrement serait
mentir.

Ce qui tient quand même, et c'est ce qui compte :

1. **Les données sont fermées par la RLS**, côté Postgres. Un attaquant qui
   force le mode enfant ou le verrou parental sur l'appareil n'obtient **aucune
   donnée supplémentaire** : il a la session du parent, donc les données de ce
   parent, exactement ce qu'il avait déjà. Il n'approche ni une autre famille,
   ni la clé `service_role`, ni l'administration.
2. **Le code parental est vérifié par le serveur**, qui compte les échecs. Les
   effacer en réinstallant l'application ne remet aucun compteur à zéro : il est
   dans la base, sur le compte. C'est précisément le raisonnement qui a mis ce
   comptage en base plutôt que dans le navigateur.
3. **Ouvrir l'espace parent demande le code**, pas un drapeau. Le drapeau se
   contente de **se souvenir** qu'un code a été tapé il y a moins de trente
   minutes. Le forger fait gagner, au mieux, de ne pas retaper un code que l'on
   connaît déjà.
4. **Ouvrir une session demande le mot de passe du compte** — la seule chose
   qu'un enfant n'a pas, et c'est le socle de
   l'[ADR 0011](0011-reinitialisation-du-code-parental.md).

> **Périmé depuis le 2026-12-26.** Le point 5 ne tient plus : l'administration
> est dans l'application, et le marqueur « mode enfant engagé » la garde comme
> sur le web ([ADR 0092](0092-l-administration-est-native-dans-les-deux-applications.md)).

5. **L'administration n'existe pas dans l'app** (elle reste web, derrière un
   second facteur). Le marqueur « mode enfant engagé », qui sur le web garde
   `/admin`, ne garde donc sur iOS que la cohérence du produit. La menace que le
   web ferme ici n'existe tout simplement pas sur l'appareil.

**Ce que ces drapeaux protègent, en une phrase** : l'usage, contre l'enfant qui
tient le téléphone de son parent et qui n'a ni le code, ni le mot de passe. Pas
le vol d'un appareil, pas un attaquant déterminé — et le produit n'a aucune
donnée qui mériterait cette seconde ambition, puisqu'il n'en collecte que deux
sur un enfant.

C'est le même énoncé que `app/espace-parent/verrou/page.tsx` : « ce n'est pas une
barrière de sécurité au sens de la RLS […] c'est une barrière d'USAGE ». Le
portage ne la rend ni plus forte ni plus faible ; il la met au bon endroit.

## Conséquences

- **Trois entrées de Trousseau, pas une.** Les fusionner en un seul objet JSON
  ferait disparaître la différence de **durée** entre les trente minutes du
  verrou et le mois du choix de profil, qui est une décision de produit.
- **Les deux bornes du verrou sont un ET.** Toute lecture du drapeau `unlocked`
  vérifie l'échéance **et** l'éveil **et** l'instant de démarrage ; un seul de
  ces trois contrôles suffit à fermer, aucun ne suffit à ouvrir. Simplifier cette
  conjonction « parce que l'autre borne la couvre » rouvre l'espace parent sans
  code.
- La déconnexion, la suppression du compte et le changement de compte effacent
  les trois entrées. Un oubli ici laisserait le verrou ouvert pour le compte
  suivant sur le même appareil — c'est déjà écrit dans `signOutAction`, et c'est
  une faille, pas un détail.
- Le **thème** n'est pas dans cette liste : il ne décide d'aucun accès, donc il
  va dans `UserDefaults`, comme le cookie non signé `ol_theme`. La langue non
  plus. Le même critère qu'[ADR 0013](0013-pas-de-bandeau-cookies.md) et
  qu'[ADR 0037](0037-trois-themes-provisoires-et-polices-auto-hebergees.md) :
  on signe ce qui ouvre une porte.
- Aucune de ces trois entrées n'est une donnée personnelle, donc
  `PrivacyInfo.xcprivacy` n'a rien à déclarer de ce côté — à vérifier tout de
  même en I6, parce qu'un identifiant lié à un appareil mérite d'être regardé
  deux fois.
- Android refera ce choix avec le `Keystore` et `EncryptedSharedPreferences`, et
  la même garantie — ni plus, ni moins. À redire là-bas dans ces termes.

---

## Addendum du 2026-12-08 — ce que `kern.boottime` fait quand on règle l'horloge : NON MESURÉ, et pourquoi

Un relecteur a soulevé deux scénarios qui **ne peuvent pas être vrais en même
temps**, et qui dépendent tous deux d'un seul fait : **est-ce que
`kern.boottime` se déplace quand on règle l'horloge à la main sur Darwin ?**

- **S'il ne se déplace pas** : reculer l'horloge ne prolonge pas la fenêtre, il
  **supprime la seule borne que le sommeil consomme** (la borne murale), et il
  reste un budget de 1 800 secondes d'écran **éveillé**, dépensable sur une
  semaine. Code tapé, horloge reculée d'une semaine, le téléphone dort la nuit,
  et au matin l'espace parent s'ouvre sans code.
- **S'il se déplace** : `rebooted` se déclenche et ferme — mais alors un enfant
  qui **redémarre puis règle l'horloge** peut reproduire un `boottime` passé
  (`boottime = heure réglée − uptime`, il contrôle les deux), faire croire
  qu'il n'y a pas eu de redémarrage, et un `uptimeElapsed` négatif passe la
  borne haute.

**La mesure n'a pas pu être faite, et la raison est nette.** Un processus du
simulateur lit le **noyau de l'hôte** :

```
hôte                     kern.boottime: { sec = 1795106336 } Thu Nov 19 17:38:56 2026
processus du simulateur  kern.boottime = 1795106336
```

Même valeur, à la seconde. Régler la date dans les Réglages du simulateur ne
touche donc pas ce que l'application lit, et **le scénario n'est pas
reproductible là**. Y répondre demande l'une des deux choses suivantes :

1. **un appareil réel**, où Réglages ▸ Général ▸ Date et heure agit sur le
   noyau que l'application interroge ;
2. **changer l'horloge du Mac**, ce qui demande un mot de passe d'administrateur
   — donc Ibrahima — et dérange la machine le temps de l'essai.

**Rien n'a été corrigé en attendant, et c'est délibéré.** Corriger « dans les
deux sens pour être sûr » donnerait un verrou que personne ne peut auditer, et
un verrou que personne ne comprend ne protège personne.

Le correctif proposé tient dans les deux cas, et c'est lui qu'il faudra écrire
une fois la mesure faite : **`mach_continuous_time()`** pour la durée écoulée —
elle avance pendant le sommeil et ne se règle pas — **plus une marque haute de
l'heure murale maximale jamais vue**, qui ferme tout drapeau si `now` lui est
antérieure.

**Ce qui est mesuré, en revanche, et corrigé le même jour :** la borne murale de
la branche `.sinceBoot` n'était couverte par **aucun test**. Les deux tests de
redémarrage s'arrêtaient tous deux sur `rebooted`, et le test d'horloge ne
faisait bouger que l'uptime : supprimer la ligne `guard payload.expiresAt > now`
laissait les 154 tests verts. Le test « LE SOMMEIL FERME AUSSI » couvre
désormais le cas le plus banal — le téléphone dort — et rougit si la ligne
disparaît.

---

## Addendum du 2026-12-08 — `childLock` ne décide d'aucun accès : il choisit une phrase

Relevé par la relecture de la PR 41, mesuré avant d'être écrit, et **tranché par
la session de pilotage** : on le DIT maintenant, on décidera ensuite.

### Ce qu'il fait, exactement

Le troisième drapeau — « un enfant s'est servi de cet appareil » — est lu à
**un seul endroit de tout le code** : `ParentStore.pinGateReasonKey`
(`ParentStore.swift:84`), qui choisit entre deux textes sur la porte du code :

| `childLock` | la porte dit                                                         |
| ----------- | -------------------------------------------------------------------- |
| posé        | `pin.gate.why.childMode` — « un enfant a eu la main sur l'appareil » |
| absent      | `pin.gate.why.time` — « la fenêtre s'est refermée »                  |

C'est tout. Il est posé par `enterChildMode` (`DeviceFlags.swift:637`), retiré
par `releaseChildLock` depuis trois endroits (`ParentStore.swift:293`, `324`,
`348`), il dure trente jours et il traverse un redémarrage. **Mais rien ne
repasse en mode enfant une fois le code tapé** : le parent qui sort de l'espace
parent retombe sur « qui joue ? », pas sur l'écran de l'enfant.

Autrement dit, il **n'ouvre ni ne ferme aucune porte**. La section « La garantie
de sécurité, dite franchement » le laissait déjà entendre au point 5 — « ne
garde donc sur iOS que la cohérence du produit » — mais sans dire que cette
cohérence se réduit aujourd'hui au choix d'une phrase.

### Et son seul signal s'efface en reculant l'horloge

Un marqueur de trente jours posé dans le Trousseau donne l'impression d'un
souvenir durable. Il ne l'est pas : comme les deux autres drapeaux, il tombe
quand l'heure murale passe **sous la marque haute** (`DeviceFlags.value(_:)`,
garde `clockWentBackwards`). L'enfant qui recule l'horloge dans les Réglages
efface donc la trace de son propre passage, et la porte du code lui dira « la
fenêtre s'est refermée » au lieu de « un enfant a eu la main sur l'appareil ».

**Ce n'est pas un défaut de la marque haute**, et il ne faut surtout pas
l'exempter : la règle « un doute sur l'heure ferme la porte » est ce qui tient
les deux autres drapeaux, et une exception pour celui-ci ouvrirait précisément
la fenêtre de trente minutes que la marque protège. C'est la conséquence
assumée d'un drapeau qui porte un INDICE et non un DROIT.

### Pourquoi nous ne lui donnons pas d'effet aujourd'hui

Lui en donner un — « sortir de l'espace parent repasse en mode enfant tant que
le marqueur est posé » — **change un comportement de produit**, pas une ligne
d'implémentation : cela modifie ce que voit un parent qui referme l'espace
parent. Cette PR porte déjà cinq correctifs de sécurité ; on ne glisse pas une
décision de produit dedans.

La question reste donc ouverte, avec le cas résiduel du drapeau relu au retour
au premier plan — une application tenue au premier plan sans interruption plus
de trente minutes garde sa fenêtre, et la fermer demande une minuterie. Les
deux sont deux moitiés de la même question : **quand le mode enfant se
restaure-t-il tout seul ?** Elle est posée dans `TACHES.md`, avec ses options.
