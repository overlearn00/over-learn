# ADR 0071 — La session va dans le `Keystore`, et **pas** dans `EncryptedSharedPreferences`

**Date :** 2026-12-09 · **Statut :** accepté · **Phase :** A0

> **Écart assumé par rapport au brief d'A0.** Le brief demandait
> « `Keystore` et `EncryptedSharedPreferences`, face au trousseau iOS ».
> `EncryptedSharedPreferences` est **déprécié**, sans remplaçant officiel, et
> c'est la couche qui porterait l'authentification. Le `Keystore` reste ; la
> seconde moitié est refusée, et cette ADR dit pourquoi et par quoi elle est
> remplacée. C'est une décision, donc elle s'écrit ; elle est à confirmer ou à
> renverser par Ibrahima.

## Contexte

Sur iOS, la session vit dans le **Trousseau**, posée par `supabase-swift`, avec
deux attributs qui répondent chacun à une menace
([ADR 0048](0048-supabase-swift-comme-client.md),
[ADR 0050](0050-verrou-parental-et-mode-enfant-sur-un-appareil.md)) :
`kSecAttrAccessibleWhenUnlockedThisDeviceOnly` (illisible appareil verrouillé,
jamais dans une sauvegarde ni dans iCloud) et **aucun groupe d'accès partagé**.

Sur Android, il n'y a pas de trousseau. Il y a :

- un **`Keystore` matériel** (`AndroidKeyStore`), qui garde des **clés** non
  exportables — le matériel de clé ne quitte jamais l'environnement sécurisé, et
  l'application ne peut que demander à chiffrer ou déchiffrer ;
- un **répertoire de données privé** par application, isolé par l'UID Linux de
  l'application, où l'on range ce qu'on veut ;
- et **aucune primitive de haut niveau maintenue** pour « ranger un secret », ce
  qui est précisément le trou que cette ADR comble.

Et un point de départ à corriger avant tout le reste : **le mécanisme par défaut
de `supabase-kt` écrit la session dans les préférences partagées, en clair.**
C'est l'implémentation `SessionManager` livrée avec la bibliothèque
(`multiplatform-settings` → `SharedPreferences`). Lisible par
`adb backup`/`adb shell run-as` sur un appareil débogable, et **sauvegardée dans
le nuage** si la sauvegarde automatique reste active.

## Les options, et pourquoi quatre sont refusées

1. **Le `SessionManager` par défaut.** Un jeton de rafraîchissement en clair dans
   un fichier de préférences. Refusé sans discussion.
2. **`EncryptedSharedPreferences` (`androidx.security:security-crypto`)** — la
   réponse évidente, celle du brief, et celle de tous les tutoriels. **Refusée.**
   La bibliothèque Jetpack Security Crypto est **dépréciée** : l'ensemble de ses
   API l'est dans la version stable 1.1.0, Android annonce qu'il n'y aura **pas
   de version suivante**, et Google déconseille de l'employer dans une nouvelle
   application. Adopter le jour 1, pour la couche qui porte
   l'authentification, une bibliothèque déjà fermée, c'est se garantir une
   migration forcée — et une migration de stockage de session **déconnecte tout
   le monde** le jour où elle rate. Le projet a déjà payé une fois le prix d'une
   primitive adoptée sans la mesurer
   ([ADR 0050](0050-verrou-parental-et-mode-enfant-sur-un-appareil.md),
   `kern.boottime`).
3. **Un remplaçant communautaire compatible** (SafeBox, Ackee Guardian). Refusé
   par la règle d'[ADR 0048](0048-supabase-swift-comme-client.md) : « la couche
   d'authentification est la dernière chose qu'on confie à un paquet non
   maintenu ». Ces projets sont sérieux ; ils ne sont pas une garantie.
4. **Tink (`com.google.crypto.tink:tink-android`)**, la bibliothèque de Google
   qu'`EncryptedSharedPreferences` employait sous le capot. Maintenue, correcte,
   et elle enlève la manipulation du vecteur d'initialisation. **Refusée pour
   l'instant**, et c'est le refus le plus discutable de cette ADR : elle apporte
   un _keyset_ à gérer, une notion de rotation de clé et environ un mégaoctet de
   dépendance, pour **un** secret de quelques centaines d'octets. Et le `Keystore`
   donne déjà la seule chose qui compte : une clé non exportable.
5. **`Keystore` + `javax.crypto`, le texte chiffré dans un `DataStore`.**
   Retenue.

## Décision

**Une interface `SecureStore` dans `core`, et une implémentation unique :
AES-256-GCM, clé dans l'`AndroidKeyStore`, texte chiffré dans un
`DataStore<Preferences>` du répertoire privé de l'application.**

```
core/api/session/
  SecureStore.kt            interface : lire(cle), ecrire(cle, valeur), effacer(cle)
  KeystoreSecureStore.kt    l'implémentation, ~80 lignes
  OverlearnSessionManager.kt le SessionManager donné à supabase-kt, qui délègue
```

La clé :

- alias `fr.overlearn.session`, générée à la première écriture ;
- `KeyGenParameterSpec` : `AES` / 256 bits, mode **GCM**, `NoPadding` ;
- **`setUserAuthenticationRequired(false)`**. Exiger le déverrouillage de
  l'appareil à chaque lecture reviendrait à demander un code système pour ouvrir
  l'application : ce n'est pas ce que fait l'app iOS, et ce n'est pas ce que le
  produit protège (voir « la garantie, dite franchement » ci-dessous) ;
- **`setRandomizedEncryptionRequired(true)`**. Ce n'est pas un détail de
  configuration : cela force le fournisseur à produire lui-même un vecteur
  d'initialisation neuf à chaque chiffrement, et **interdit** d'en fournir un.
  Réemployer un vecteur avec la même clé en GCM ne dégrade pas la sécurité, il la
  supprime. Le réglage transforme cette faute en exception ;
- **pas de `setIsStrongBoxBacked(true)` inconditionnel** : tous les appareils n'ont
  pas de StrongBox, et un `StrongBoxUnavailableException` à la première écriture
  bloquerait la connexion sur l'appareil ancien que nous visons justement
  ([ADR 0068](0068-version-minimale-android-api-26.md)). On l'essaie, et on
  retombe sur le `Keystore` ordinaire.

Le texte chiffré, lui : **vecteur d'initialisation + texte chiffré**, concaténés
et encodés en base 64, dans un `DataStore<Preferences>`. Le vecteur n'est pas un
secret ; il doit seulement être **unique**. `DataStore` plutôt que
`SharedPreferences` parce que son écriture est atomique et son API est
`suspend` — donc elle ne bloque pas le fil principal, ce que
`SharedPreferences.commit()` fait.

### Les quatre pannes à traiter, parce qu'aucune n'est théorique

Chacune a son test en A1. Une seule non traitée donne un **plantage au
lancement**, c'est-à-dire une application qui ne démarre plus du tout.

| Panne                                                             | Ce qui arrive                                        | Ce qu'il faut faire                                              |
| ----------------------------------------------------------------- | ---------------------------------------------------- | ---------------------------------------------------------------- |
| La clé a disparu (`Keystore` vidé par une mise à jour du système) | `KeyPermanentlyInvalidatedException` ou alias absent | effacer le texte chiffré, **pas de session**, écran de connexion |
| Un texte chiffré restauré d'une sauvegarde, sans sa clé           | `AEADBadTagException` au déchiffrement               | idem : effacer, pas de session, connexion                        |
| Deux écritures concurrentes                                       | texte chiffré tronqué                                | une seule écriture à la fois (`Mutex` dans le `SecureStore`)     |
| Le `DataStore` est illisible (disque plein, fichier corrompu)     | `IOException`                                        | idem : pas de session, et **jamais** de plantage                 |

La règle commune, et c'est elle qu'il faut retenir : **un stockage illisible veut
dire « pas de session », jamais « erreur fatale ».** Le pire cas acceptable est
que le parent retape son mot de passe.

### Les sauvegardes : coupées, et par les deux mécanismes

```xml
<application
    android:allowBackup="false"
    android:dataExtractionRules="@xml/regles_extraction_donnees"
    ...>
```

Les deux, parce qu'ils ne couvrent pas les mêmes systèmes :
`android:allowBackup` gouverne le mécanisme historique (jusqu'à l'API 30), et
`android:dataExtractionRules` est lu **à partir de l'API 31**, avec deux sections
distinctes — sauvegarde dans le nuage **et** transfert d'appareil à appareil. Les
deux sont vides de tout ce qui nous appartient.

Deux raisons, dans cet ordre :

1. **La même qu'`…ThisDeviceOnly` sur iOS** : un drapeau « espace parent ouvert »
   restauré sur un autre appareil serait absurde
   ([ADR 0050](0050-verrou-parental-et-mode-enfant-sur-un-appareil.md)) ;
2. un texte chiffré restauré **sans sa clé** est du bruit : la clé du `Keystore`
   n'est jamais sauvegardée. Autoriser la sauvegarde ne restaurerait donc rien
   d'utile, et produirait exactement la deuxième panne du tableau ci-dessus à
   chaque restauration de téléphone.

### Ce qui arrive au jeton quand l'application est réinstallée

**Réponse nette : il disparaît, et le parent retape son mot de passe.**

La désinstallation supprime le répertoire privé de l'application (donc le
`DataStore`, donc le texte chiffré) **et** les entrées du `Keystore` liées à
l'application. Il ne reste rien à déchiffrer, et rien pour déchiffrer. Avec la
sauvegarde coupée, aucune restauration ne ramène quoi que ce soit.

Trois conséquences à dire franchement :

- **Les trois drapeaux d'appareil partent aussi** — enfant actif, verrou
  parental, marqueur « mode enfant engagé »
  ([ADR 0072](0072-verrou-parental-et-mode-enfant-android.md)). Un enfant qui
  désinstalle et réinstalle efface donc la trace de son passage, exactement comme
  celui qui recule l'horloge (addendum du 2026-12-08 d'
  [ADR 0050](0050-verrou-parental-et-mode-enfant-sur-un-appareil.md)). Ce n'est
  pas un défaut à corriger : ce drapeau porte un **indice**, pas un droit.
- **Le comptage des codes faux ne repart pas à zéro**, parce qu'il est **dans la
  base**, sur le compte (`verify_parent_pin`). C'est précisément le raisonnement
  qui l'y a mis. Réinstaller ne fait gagner que de retaper un mot de passe.
- **C'est peut-être un écart avec iOS, et il n'est pas mesuré.** Sur iOS, la
  réputation veut que les entrées du Trousseau d'une application **survivent** à
  sa suppression et soient retrouvées à la réinstallation (même identifiant de
  paquet). Si c'est vrai, un parent qui réinstalle sur iPhone reste connecté et
  le même parent sur Android doit se reconnecter — une différence visible de
  produit. **À mesurer**, pas à supposer : réinstaller l'app iOS sur un appareil
  réel et regarder. C'est la règle sortie d'
  [ADR 0050](0050-verrou-parental-et-mode-enfant-sur-un-appareil.md) : « une
  primitive du système sur laquelle repose un contrôle d'accès se mesure avant
  d'être employée. » À inscrire dans la recette d'A6 et d'I6.

### Ce que le cycle de vie Android change par rapport à iOS

Cinq différences, et chacune a une règle :

1. **Le système recrée l'`Activity`** (rotation, bascule clair/sombre,
   changement de la taille de police du système, fenêtre redimensionnée). Donc :
   **aucun drapeau d'appareil n'est gardé en mémoire**. Chaque lecture passe par
   le `SecureStore`, et chaque lecture revérifie les bornes de durée. Un drapeau
   mis en cache dans un `ViewModel` qui survit à la recréation survivrait aussi à
   un recul d'horloge.
2. **Le système tue le processus** et relance l'application **sur le même écran**.
   Donc : `Auth` est reconstruit, la session est relue, et l'application
   **attend** cette restauration avant son premier appel authentifié
   ([ADR 0069](0069-supabase-kt-comme-client.md), écart n° 4). Sans cette
   attente, un écran d'enfant relancé après une mort de processus se croit
   déconnecté.
3. **`onDestroy` n'est pas garanti.** iOS a des points de sortie à peu près
   fiables ; Android n'en a pas. Donc : **rien d'important ne s'écrit à la
   fermeture.** Le verrou parental se ferme par l'**écoulement du temps mesuré à
   la lecture**, jamais par un « nettoyage à la sortie ».
4. **Le retour au premier plan est l'événement qui compte**, et c'est `ON_RESUME`
   sur l'`Activity` unique — pas `onCreate`, qui ne se produit pas lorsque
   l'application revient d'arrière-plan. Le cas résiduel d'
   [ADR 0050](0050-verrou-parental-et-mode-enfant-sur-un-appareil.md) — une
   application tenue au premier plan plus de trente minutes sans interruption
   garde sa fenêtre — est **identique** sur Android, avec la même parade possible
   (une minuterie) et la même question ouverte.
5. **Le multi-fenêtre existe** : deux applications visibles côte à côte, et
   depuis Android 10 deux activités peuvent être « reprises » en même temps. Une
   `Activity` unique ([ADR 0070](0070-compose-viewmodel-coroutines.md)) rend la
   question sans objet, et c'est une raison de plus de n'en avoir qu'une.

### Le temps continu : `elapsedRealtimeNanos`, le pendant de `mach_continuous_time`

[ADR 0050](0050-verrou-parental-et-mode-enfant-sur-un-appareil.md) a conclu, après
mesure, que les trente minutes se comptent en **temps continu** et non en temps
mural. Le pendant Android existe et a exactement les trois propriétés
nécessaires : **`SystemClock.elapsedRealtimeNanos()`** avance pendant le sommeil,
ne se règle pas, et **repart de zéro au redémarrage**. Un écart négatif entre la
valeur écrite et la valeur lue est donc la preuve d'un redémarrage, produite par
le compteur lui-même.

Pour les trente **jours** (enfant actif, marqueur mode enfant), le temps continu
ne peut rien borner : on garde la **marque haute** de la plus grande heure murale
jamais observée, dans le `SecureStore`, **par appareil et non par compte**. Même
mécanisme, mêmes trois précautions qu'iOS. Le détail des transitions est dans
[ADR 0072](0072-verrou-parental-et-mode-enfant-android.md).

**Ne pas employer `System.nanoTime()`** : il ne compte pas le sommeil profond, et
une tablette posée toute la nuit garderait sa fenêtre de trente minutes ouverte.
C'est exactement l'erreur que `systemUptime` avait produite côté iOS en décembre.

## La garantie de sécurité, dite franchement

**Ni plus, ni moins qu'iOS**, et [ADR 0050](0050-verrou-parental-et-mode-enfant-sur-un-appareil.md)
l'a déjà écrit en entier. Contre quelqu'un qui tient physiquement l'appareil et
peut y exécuter ce qu'il veut (appareil déverrouillé par `root`, build modifié,
débogueur branché), ce stockage ne garantit rien : il lit, il écrit, il efface.

Ce qui tient quand même : les données sont fermées par la **RLS** côté Postgres,
le code parental est vérifié et compté **par le serveur**, ouvrir une session
demande le **mot de passe du compte**, et l'administration **n'existe pas dans
l'application**. Un attaquant qui force les drapeaux locaux obtient les données du
parent dont il a déjà la session : rien de plus.

Ce que ce stockage protège, en une phrase : **le jeton de session contre une
lecture passive** — une sauvegarde dans le nuage, un transfert d'appareil, un
`adb` sur un appareil débogable, une application qui lirait le disque. Pas un
attaquant déterminé.

Deux choses que nous n'ajoutons **pas** en V1, avec leur raison :

- **La biométrie à la place du code parental.** Même refus, mot pour mot, qu'
  [ADR 0050](0050-verrou-parental-et-mode-enfant-sur-un-appareil.md) : le code
  parental est une **règle de la base** (`verify_parent_pin` compte les échecs,
  verrouille quinze minutes). La remplacer par une empreinte locale déplacerait
  une règle du serveur vers l'appareil, et les trois clients cesseraient de se
  comporter pareil. Elle pourrait devenir un **raccourci** vers la saisie du
  code : décision à part.
- **`FLAG_SECURE` sur les écrans.** Il empêcherait la vignette du sélecteur de
  tâches et les captures d'écran. Refusé : le champ de code est déjà masqué, donc
  la vignette ne montre rien ; et le drapeau empêcherait aussi une famille de
  faire une capture de ses propres badges, **et notre propre passe de captures
  d'A6**. On ne ferme pas une porte qui ne protège rien au prix d'une qui sert.

## Conséquences

- **`OverlearnSessionManager` est livré en A1**, et le `SessionManager` par
  défaut de `supabase-kt` n'est **jamais** employé, même « pour un premier essai
  qui compile ». Un essai qui écrit un jeton en clair laisse un fichier en clair.
- Le thème et la langue **ne vont pas** dans le `SecureStore` : ils ne décident
  d'aucun accès, donc `DataStore` ordinaire — le même critère qu'iOS (`UserDefaults`)
  et que le cookie non signé `ol_theme`. **On protège ce qui ouvre une porte.**
- Le **prénom de l'enfant n'est jamais stocké sur l'appareil**, seulement son
  identifiant : règle d'[ADR 0012](0012-enfant-actif-cookie-signe.md), tenue mot
  pour mot.
- Si Ibrahima préfère Tink, le remplacement tient dans **un fichier**
  (`KeystoreSecureStore.kt`) parce que tout passe par l'interface `SecureStore`.
  C'est la raison d'être de cette interface.
- Rien de tout cela n'est une donnée personnelle, donc le formulaire **Data
  safety** n'a rien à déclarer de ce côté — à vérifier tout de même en A6, parce
  qu'un identifiant lié à un appareil mérite d'être regardé deux fois.

## Sources

- [« EncryptedSharedPreferences is Dead: Here's What You Should Use Instead » (Include Security)](https://blog.includesecurity.com/2026/08/encryptedsharedpreferences-is-dead-heres-what-you-should-use-instead/)
- [OWASP MASTG — Shared Preferences](https://mas.owasp.org/MASTG/knowledge/android/MASVS-STORAGE/MASTG-KNOW-0036/)
- [« Goodbye EncryptedSharedPreferences: A 2026 Migration Guide »](https://daily.dev/posts/goodbye-encryptedsharedpreferences-a-2026-migration-guide-u7qca7ln0)

La dépréciation est à **relire sur la page officielle d'Android** (notes de
version de `androidx.security`) au début d'A1, avant d'écrire la première ligne :
c'est la règle sortie d'[ADR 0050](0050-verrou-parental-et-mode-enfant-sur-un-appareil.md).
