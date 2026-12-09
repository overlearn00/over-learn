# ADR 0072 — Verrou parental et mode enfant sur Android : trois drapeaux, et le bouton retour

**Date :** 2026-12-09 · **Statut :** accepté, **complété le 2026-12-09 (A2)** ·
**Phase :** A0

> **Ce qu'A2 a construit, et qui manquait ici : OÙ VIT LA PILE DE NAVIGATION.**
>
> Cet ADR décrit le verrou et les six règles du bouton retour pour le mode
> enfant (A4). A2 a dû trancher une question voisine, que personne n'avait
> écrite : l'espace parent a des écrans qui s'empilent (liste → réglages →
> suppression), et le système Android a un bouton retour qui dépile. Que
> dépile-t-il, exactement ?
>
> **La règle retenue, et elle n'a qu'une phrase : une décision d'accès ne
> s'empile jamais.**
>
> - Les trois portes de la mise en route — consentement, choix du code,
>   premier enfant — **ne sont pas des destinations**. Elles sont choisies par
>   `account_state()` après chaque écriture. Un parent qui vient d'accepter les
>   textes ne peut donc pas « revenir » à l'écran qui les demandait.
> - **Le verrou parental non plus.** Il est un état (`verrouOuvert`), pas une
>   page. Et quitter l'espace parent par le bouton retour **referme le
>   verrou** : sans cela, un appareil posé sur la table rouvrirait l'espace
>   adulte d'un seul geste, ce qui est exactement ce que le verrou doit
>   empêcher.
> - **Ce qui s'empile**, et seulement cela : les écrans INTERNES à l'espace
>   parent, derrière le verrou, où le retour est un geste normal et attendu.
>
> C'est la même règle qu'A1 appliquait déjà à la décision « connecté /
> déconnecté », et elle vient du même raisonnement : empiler une décision
> d'accès, c'est donner au bouton retour le pouvoir de l'annuler.
>
> Techniquement, A2 n'emploie donc **pas** `NavHost` pour cette partie : la
> pile interne est une liste d'états dans la fonction racine de l'espace
> parent, et un `BackHandler` la dépile. Un graphe de navigation aurait rendu
> chaque porte adressable — c'est-à-dire atteignable autrement que par
> `account_state()`.

> **Un mot du brief qui ne se transpose pas.** Le brief d'A0 demande les deux
> marqueurs « signés et liés au compte ». **Liés au compte : oui**, et c'est
> tenu ci-dessous. **Signés : non**, et ce n'est pas un oubli —
> [ADR 0050](0050-verrou-parental-et-mode-enfant-sur-un-appareil.md) a refusé la
> signature sur un appareil, avec un argument qui vaut mot pour mot ici, et qui
> est redit plus bas. Revenir dessus pour Android seul créerait deux garanties
> différentes sur deux clients.

## Contexte

Le web porte **trois** états d'appareil, chacun dans un cookie signé
([ADR 0012](0012-enfant-actif-cookie-signe.md)) :

| Cookie               | Contenu                 | Durée      | Ce qu'il garde                               |
| -------------------- | ----------------------- | ---------- | -------------------------------------------- |
| `ol_child`           | l'identifiant du profil | 30 jours   | qui joue sur CET appareil                    |
| `ol_parent_unlocked` | `ok`                    | **30 min** | l'espace parent                              |
| `ol_child_lock`      | `engaged`               | 30 jours   | « un enfant a eu la main sur ce navigateur » |

Le brief d'A0 en nomme deux ; le troisième vient avec eux, parce qu'il a la même
durée et le même cycle de vie que le premier, et parce que c'est lui qui choisit
la phrase affichée sur la porte du code.

[ADR 0050](0050-verrou-parental-et-mode-enfant-sur-un-appareil.md) a porté ces
trois états sur iOS, et l'a fait trois fois : une décision en novembre, un
resserrement le 7 décembre, une **mesure** le 8 décembre qui a montré que la
parade reposait sur une fausse hypothèse. Android n'a pas à refaire ce chemin —
il a à en reprendre la conclusion, avec ses propres primitives.

Ce qui est **nouveau** sur Android, et qui n'a aucun équivalent iOS : **un bouton
retour système**, présent sur chaque écran, qui n'est pas un bouton de
l'application. C'est l'objet de la seconde moitié de cette ADR, et c'est la
partie qu'une relecture pressée prendra pour un détail d'ergonomie.

## Décision

### 1. Trois entrées dans le `SecureStore`, et aucune signature

Trois clés dans le `SecureStore` d'
[ADR 0071](0071-stockage-de-session-android.md) — donc AES-256-GCM, clé non
exportable dans l'`AndroidKeyStore`, dans le répertoire privé de l'application,
hors de toute sauvegarde :

| Clé                      | Contenu                                                             |
| ------------------------ | ------------------------------------------------------------------- |
| `fr.overlearn.child`     | identifiant du profil + identifiant du compte + échéance (30 jours) |
| `fr.overlearn.unlocked`  | identifiant du compte + échéance (30 min) + repère de temps continu |
| `fr.overlearn.childLock` | identifiant du compte + échéance (30 jours)                         |

Et une quatrième, qui n'est pas un drapeau : `fr.overlearn.horlogeMax`, la
**marque haute** de l'heure murale, **par appareil et non par compte**
([ADR 0071](0071-stockage-de-session-android.md)).

**L'identifiant du compte est dans la charge**, comme dans les cookies : un
drapeau laissé par un compte ne vaut rien pour le compte suivant sur le même
appareil. C'est la moitié « liée au compte » du brief, et elle est tenue.

**Pas de signature, et c'est un raisonnement, pas une économie.** Sur le web, la
signature empêche **le client** de fabriquer un état d'autorisation, parce que
c'est **le serveur** qui vérifie et qui seul détient le secret. Dans une
application, il n'y a qu'un acteur : la clé serait dans le binaire, à côté de la
valeur qu'elle protège. Signer donnerait l'apparence d'une garantie sans la
garantie — pire que rien, parce qu'on cesse alors de se demander ce qui protège
vraiment. Ce qui protège ici, c'est le `Keystore`, et, pour ce qui compte, **le
serveur**.

**Le prénom de l'enfant n'est jamais stocké** — seulement son identifiant. Le
prénom affiché vient d'une lecture soumise à la RLS
([ADR 0012](0012-enfant-actif-cookie-signe.md)).

### 2. Les bornes de durée : un ET, jamais un OU

- **`unlocked` (30 min)** : l'échéance murale **et** l'écart de
  `SystemClock.elapsedRealtimeNanos()`. Un écart négatif prouve un redémarrage,
  et ferme. Un seul des deux contrôles suffit à **fermer** ; aucun ne suffit à
  **ouvrir**.
- **`child` et `childLock` (30 jours)** : l'échéance murale, **plus** la marque
  haute — tout drapeau se ferme si l'heure lue est antérieure à la plus grande
  heure jamais vue.

Simplifier cette conjonction « parce que l'autre borne la couvre » rouvre
l'espace parent sans code. C'est écrit comme tel dans
[ADR 0050](0050-verrou-parental-et-mode-enfant-sur-un-appareil.md), et cela y est
écrit **parce que c'est arrivé**.

Et la règle de test qui va avec, qui a coûté deux erreurs à iOS : **un test de
cette section ne prouve rien s'il ne déplace pas l'horloge et le temps continu
ensemble.** L'appareil ne sait pas les bouger séparément. Sur Android, cela veut
dire injecter une **horloge de test** (une interface `Horloge` avec
`maintenant()` et `tempsContinu()`), pas appeler les primitives du système
depuis le code à tester.

### 3. Le détour `/enfant/entrer` disparaît, comme sur iOS

Sur le web, une page rendue côté serveur **ne peut pas écrire de cookie** : d'où
un gestionnaire de route qui referme le verrou, pose le marqueur, puis renvoie à
l'écran demandé. Dans une application, un écran écrit son drapeau et navigue.
**Ne pas reproduire ce détour par mimétisme** : c'est une contrainte de Next.js,
pas une règle du produit.

Ce qui reste une règle du produit et se porte littéralement : **entrer en mode
enfant referme l'espace parent.** Sans cela, l'enfant revient à « qui joue ? »,
touche « espace parent » et entre sans code, dans la fenêtre de trente minutes
ouverte par la connexion du parent.

### 4. Le tableau des transitions est **partagé**, pas recopié

`docs/ios/etats-d-appareil.md` porte le tableau « événement → (enfant actif,
verrou parental, marqueur mode enfant) ». Il sert **aux deux plateformes**, comme
`docs/ios/parite.md` : il n'y a pas de version Android à écrire, et les deux
suites de tests le vérifient. Si quelque chose y manque, il se complète là.

## Le bouton retour système, et c'est la partie sans équivalent iOS

### Pourquoi c'est un problème de sécurité d'usage, et pas d'ergonomie

Sur le web, **chaque** navigation vers `/enfant/**` repasse par
`mustEnterChildMode(userId)`, côté serveur : le contrôle est rejoué à chaque
requête, y compris quand le navigateur revient en arrière. Une application ne
fait pas cela. Le retour **dépile une destination déjà empilée** : aucun contrôle
ne se rejoue, et l'écran réapparaît tel qu'il était.

Donc : **la pile de retour est la vulnérabilité.** Si « qui joue ? » et les
écrans de l'espace parent sont encore dans la pile au moment où le mode enfant
s'engage, le bouton retour y ramène en deux appuis, sans code — et le verrou
parental n'a rien empêché, parce qu'on ne lui a rien demandé.

### Les six règles, et elles sont toutes vérifiables

1. **Entrer en mode enfant vide la pile.** La destination du mode enfant devient
   la **racine** : `popUpTo(0) { inclusive = true }`. Il n'y a plus rien
   derrière, donc il n'y a plus rien où revenir. C'est la règle principale ; les
   cinq autres en découlent ou la complètent.
2. **À la racine du mode enfant, le retour ne navigue pas** : il met la tâche en
   arrière-plan (`moveTaskToBack(true)`), comme le bouton d'accueil. Pourquoi pas
   `finish()` : un enfant qui appuie par réflexe pendant une lecture perdrait sa
   page. Et au relancement, la machine d'aiguillage repasse — et elle le ramène
   en mode enfant, puisque le verrou est fermé et le marqueur posé.
3. **À l'intérieur du mode enfant, le retour navigue normalement** : lecteur →
   bibliothèque → accueil de l'élève. Ce n'est pas une prison, c'est une pile
   dont la racine est l'accueil de l'élève.
4. **Le retour arrière prédictif ne doit pas mentir.** Depuis Android 13, le
   système montre un aperçu de la destination pendant le geste. Un
   `BackHandler` qui intercepte « à l'ancienne » laisse le système animer un
   aperçu vers un écran où l'on refuse ensuite d'aller. Donc : l'interception
   passe par le mécanisme prévu pour (`PredictiveBackHandler` côté Compose, ou un
   `OnBackPressedCallback` correctement déclaré), et l'application **déclare**
   son comportement au lieu de l'annuler après coup.
5. **La porte du code a son propre retour.** Depuis la porte du code (celle qui
   demande le code parental), le retour ramène **en mode enfant**, jamais
   au-delà. La porte est une destination, pas un passage.
6. **Un lien profond ne contourne pas le contrôle.** Un lien de courriel
   (confirmation d'inscription, réinitialisation de mot de passe) qui arrive
   pendant que le mode enfant est engagé **passe par la machine d'aiguillage**,
   comme n'importe quelle autre entrée. Avec une `Activity` unique
   ([ADR 0070](0070-compose-viewmodel-coroutines.md)) et `launchMode="singleTop"`,
   l'intention arrive dans `onNewIntent` : c'est là que le contrôle se rejoue, et
   nulle part ailleurs.

### Deux choses que le retour ne règle pas, et qu'il faut nommer

- **Le sélecteur de tâches.** Un enfant peut balayer l'application hors des
  tâches récentes et la relancer. Le relancement repasse par la machine
  d'aiguillage, qui le ramène en mode enfant : c'est précisément pour cela
  qu'entrer en mode enfant **referme** l'espace parent. Rien à ajouter, mais
  c'est à **vérifier en recette** (A6), parce que c'est le geste qu'un enfant
  trouve tout seul.
- **Le bouton d'accueil.** Il n'y a rien à intercepter, et rien à vouloir
  intercepter : une application qui empêcherait de sortir serait une application
  en mode kiosque. Ce produit n'en est pas un, et ne le prétend pas.

### Ce que nous n'employons pas : le mode kiosque et l'épinglage d'écran

Android sait épingler une application à l'écran (« Screen pinning »), et un
propriétaire d'appareil peut la mettre en mode tâche verrouillée. C'est la
tentation évidente pour un « mode enfant » et elle est **refusée** :

- l'épinglage est un réglage que **le parent** active depuis le système, pas une
  chose que l'application impose ; le proposer serait honnête, l'imposer serait
  faux ;
- le mode tâche verrouillée demande un appareil **géré**, c'est-à-dire une
  administration d'appareil. Hors de question pour une application familiale ;
- et surtout : cela ne protégerait rien de plus que les drapeaux. Ce que le
  produit protège, c'est l'**usage** — voir ci-dessous.

Ce qui peut être écrit dans l'aide, un jour : « votre appareil sait épingler une
application à l'écran ». Une phrase, pas une fonctionnalité.

## La garantie de sécurité, dite franchement

Identique à iOS, et [ADR 0050](0050-verrou-parental-et-mode-enfant-sur-un-appareil.md)
la dit en entier : **contre quelqu'un qui tient l'appareil et peut y exécuter ce
qu'il veut, ces trois drapeaux ne garantissent rien.** Il les lit, il les écrit,
il les efface.

Ce qui tient quand même :

1. **les données sont fermées par la RLS** : forcer le mode enfant ou le verrou
   n'obtient **aucune donnée supplémentaire** ;
2. **le code parental est vérifié et compté par le serveur** ; réinstaller
   l'application ne remet aucun compteur à zéro
   ([ADR 0071](0071-stockage-de-session-android.md)) ;
3. **ouvrir l'espace parent demande le code**, pas un drapeau — le drapeau se
   contente de **se souvenir** qu'un code a été tapé il y a moins de trente
   minutes ;
4. **ouvrir une session demande le mot de passe du compte** ;
5. **l'administration n'existe pas dans l'application** : le marqueur « mode
   enfant engagé » ne garde ici que la cohérence du produit, et aujourd'hui, très
   précisément, **le choix d'une phrase** sur la porte du code (addendum du
   2026-12-08 d'[ADR 0050](0050-verrou-parental-et-mode-enfant-sur-un-appareil.md)).

**Ce que ces drapeaux protègent, en une phrase** : l'usage, contre l'enfant qui
tient le téléphone de son parent et qui n'a ni le code, ni le mot de passe. Pas
le vol d'un appareil, pas un attaquant déterminé.

Le bouton retour, lui, protège quelque chose de réel et de banal : que l'enfant
**ne tombe pas** par accident ou par curiosité dans l'espace parent en appuyant
deux fois sur une touche qui est là, sur chaque écran, depuis toujours.

## Conséquences

- **Trois entrées, pas une.** Les fusionner en un seul objet ferait disparaître
  la différence de **durée** entre les trente minutes du verrou et le mois du
  choix de profil, qui est une décision de produit.
- **La déconnexion, la suppression du compte et le changement de compte effacent
  les trois entrées.** Un oubli ici laisserait le verrou ouvert pour le compte
  suivant sur le même appareil — c'est une faille, pas un détail.
- **Le thème n'est pas dans cette liste** : il ne décide d'aucun accès, donc
  `DataStore` ordinaire ([ADR 0071](0071-stockage-de-session-android.md)). On
  protège ce qui ouvre une porte.
- **Les six règles de retour ont chacune leur test** : quatre en test Compose
  instrumenté (la pile, la racine, la porte du code, l'intérieur du mode enfant)
  et deux en recette humaine A6 (le sélecteur de tâches, le retour prédictif —
  une animation ne se vérifie pas par assertion). Voir
  [ADR 0073](0073-tests-android.md).
- **Les liens profonds (App Links) demandent un fichier `assetlinks.json` sur le
  domaine**, donc une intervention chez un tiers : **accord d'Ibrahima requis**,
  et la question est posée en A2 avec la confirmation par courriel, exactement
  comme le lien universel iOS l'est en I2.
- La question ouverte d'iOS reste ouverte ici, à l'identique : **quand le mode
  enfant se restaure-t-il tout seul ?** (sortie de l'espace parent, application
  tenue au premier plan plus de trente minutes). Elle se tranchera une fois, pour
  les deux plateformes.

## Amendement du 2026-12-09 (lot A3a) — le mode enfant est un état de l'appareil

Le lot A3a a mis le retour arrière à l'épreuve sur un vrai appareil, et il a
trouvé une porte que cet ADR n'avait pas vue.

**Ce qui s'est passé.** À la racine du mode enfant, le bouton retour appelle
`moveTaskToBack(true)` : l'application passe en arrière-plan, exactement comme
le bouton d'accueil, et elle ne se termine pas. C'est la règle 2, et elle est
tenue. Mais Android tue les applications en arrière-plan dès qu'il a besoin de
mémoire. Au relancement, le mode enfant vivait dans la composition
(`rememberSaveable`) : il n'avait pas survécu, et l'enfant retrouvait
« Qui joue ? ».

**Pourquoi c'est une faille et pas une gêne.** L'enfant était SORTI du mode
enfant sans jamais taper le code parental. Le geste qui l'en fait sortir n'est
pas un code à quatre chiffres : c'est le bouton retour, puis deux minutes de
patience. Et c'est précisément le geste d'un enfant.

**La décision.** Qui joue n'est plus un état d'écran : c'est un **état de
l'appareil**, enregistré dans `DataStore` et relu à chaque lancement. Le mode
enfant se referme sur trois gestes seulement — le bon code parental, la
déconnexion, la suppression du compte — et sur rien d'autre.

**Ce qui est enregistré : l'identifiant du profil, et rien de plus.** Ni le
prénom, ni le niveau. Le profil est relu auprès du serveur, qui reste seul à
savoir qui est cet enfant, et qui ne le rend plus s'il a été supprimé depuis un
autre appareil. Quand cette lecture échoue — hors ligne, par exemple — on
retombe sur « Qui joue ? », jamais sur l'espace parent : c'est l'écran neutre,
celui qui ne montre ni réglages ni suppression de compte.

**Ce que cela ajoute à la liste des trois entrées** : une quatrième, `qui joue`,
sans durée de validité — elle n'expire pas toute seule, puisqu'elle n'ouvre
aucune porte ; elle en ferme une. Elle s'efface avec les autres à la
déconnexion et à la suppression du compte.

**Ce que cela ne tranche pas** : la question ouverte ci-dessus reste ouverte.
Savoir si le mode enfant se RESTAURE tout seul au bout de trente minutes au
premier plan est une autre question que celle-ci, qui ne porte que sur le fait
de ne pas en sortir par accident.

**La sortie du mode enfant ramène à « Qui joue ? », jamais à l'espace parent.**
L'enfant qui a vu le code se taper arriverait sinon sur les réglages du compte
et sur sa suppression. L'espace parent garde son propre verrou, qui se
redemande.
