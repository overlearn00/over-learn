# ADR 0050 — Verrou parental et mode enfant sur un appareil : trois drapeaux dans le Trousseau

**Date :** 2026-11-29 · **Statut :** accepté · **Phase :** I0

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

| Entrée                   | Contenu                                                            |
| ------------------------ | ------------------------------------------------------------------ |
| `fr.overlearn.child`     | identifiant du profil + identifiant du compte + échéance           |
| `fr.overlearn.unlocked`  | identifiant du compte + échéance (30 min) + référence de démarrage |
| `fr.overlearn.childLock` | identifiant du compte + échéance                                   |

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

Parade retenue, et elle est suffisante : l'entrée `unlocked` garde **aussi** une
référence au démarrage de l'appareil (`ProcessInfo.processInfo.systemUptime`
rapporté à l'instant de l'écriture). Si l'appareil a redémarré, ou si l'horloge a
reculé par rapport à la référence, **le verrou est considéré fermé** et le code
est redemandé. Un doute sur l'heure ferme la porte, il ne l'ouvre pas — c'est
exactement la règle de l'[ADR 0011](0011-reinitialisation-du-code-parental.md)
sur la fraîcheur d'une connexion.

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
