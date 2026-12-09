# ADR 0069 — `supabase-kt` 3.9.0, et les six choses qui ne se comportent pas comme en Swift

**Date :** 2026-12-09 · **Statut :** accepté · **Phase :** A0

## Contexte

Le backend est unique ([ADR 0002](0002-supabase-backend-unique.md)). L'app
Android doit faire les trois mêmes choses que l'app iOS : tenir une session,
appeler des fonctions SQL (PostgREST `/rpc/`), lire des fichiers du seau privé
par adresse signée.

[ADR 0048](0048-supabase-swift-comme-client.md) a tranché la question pour iOS et
sa dernière phrase pose celle-ci : « Le jour d'Android, `supabase-kt` jouera le
même rôle, avec la même liste de modules refusés — à redire explicitement là-bas,
parce qu'un module activé "au cas où" ne se désactive jamais. »

Les options n'ont pas changé : tout écrire à la main sur Ktor (et refaire le
rafraîchissement de jeton concurrent, qui est le piège), un client tiers non
officiel (non : la couche d'authentification ne se confie pas à un paquet non
maintenu), ou `supabase-kt`.

## Décision

**`supabase-kt`, version `3.9.0`, épinglée dans
`apps/android/gradle/libs.versions.toml`, et trois modules seulement.**

### La version, et pourquoi pas la 4

- **`3.9.0`** est la dernière 3.x, publiée le 2026-11-04, groupe Maven
  `io.github.jan-tennert.supabase`.
- Une **4.0.0-alpha** existe : c'est la première version officielle de Supabase,
  qui déplace le groupe Maven et les paquets vers `io.supabase`. L'API publique y
  est annoncée compatible avec la 3.9.0, et la 3.x reste disponible.
- **Nous prenons la 3.9.0.** Une version _alpha_ porte ici
  l'**authentification** ; c'est précisément la dépendance dont
  [ADR 0048](0048-supabase-swift-comme-client.md) dit que sa montée est « une PR
  à part, relue ». Attendre une 4.x stable ne coûte rien : le renommage de groupe
  et de paquets est un `sed` dans un catalogue de versions et quelques imports,
  pas une réécriture.
- La montée de version est donc **une PR à part**, relue, avec la suite de
  `:core:test` jouée dessus.

### Ce que nous utilisons

| Module        | Pour quoi                                                                                                                            |
| ------------- | ------------------------------------------------------------------------------------------------------------------------------------ |
| **Auth**      | Connexion par mot de passe, déconnexion, réinitialisation, changement de mot de passe, rafraîchissement du jeton, session persistée. |
| **Postgrest** | **Tous** les appels de données : `rpc(...)` pour les fonctions SQL, `from(...)` pour les lectures simples (`children`, `badges`, …). |
| **Storage**   | Uniquement les **adresses signées** des médias (illustration d'un texte, visuel du bandeau). Jamais d'envoi de fichier depuis l'app. |

Plus le moteur HTTP **Ktor OkHttp** (`ktor-client-okhttp`), parce que c'est le
moteur de référence sur Android et qu'il réutilise les connexions.

### Ce que nous n'utilisons pas — la même liste qu'iOS, redite exprès

- **Realtime.** Aucun écran de la partie famille n'a besoin d'un flux poussé :
  chaque écran relit la base à l'affichage. Un WebSocket permanent pour un enfant
  qui lit un texte, c'est de la batterie et une connexion de plus à surveiller,
  pour rien. Sur Android, c'est pire que sur iOS : un socket ouvert en arrière-plan
  croise les restrictions de batterie du système, et le diagnostiquer coûte des
  heures.
- **Functions (Edge Functions).** Aucune n'est appelée par la partie famille
  aujourd'hui. Reviendra avec l'abonnement in-app (phase A8), avec sa propre ADR.
- **La clé `service_role`.** Jamais dans l'application, sous aucune forme, y
  compris « pour déboguer ». L'app n'emporte que la clé publiable, celle qui est
  déjà dans le navigateur de chaque visiteur.
- **L'authentification par fournisseur externe** (« Se connecter avec Google »).
  Pas la V1 : un parcours d'identité de plus veut dire un parcours de
  consentement de plus à vérifier. Décision séparée, quand elle se posera.
- **Aucun autre SDK tiers.** Pas d'analytics, pas de rapport de plantage
  commercial, pas de Firebase, pas de bannière de consentement. La règle du
  projet — « aucun analytics, aucune publicité, aucun traceur » — s'applique
  telle quelle, et s'étend à tout paquet qui appelle un serveur qui n'est pas le
  nôtre. **À dire pour Android en particulier** : le réflexe du monde Android est
  d'ajouter Firebase Crashlytics au premier jour. Non.

## Les six écarts avec `supabase-swift`, et ce qu'ils coûtent si on les ignore

C'est le vrai contenu de cette ADR. Chacun est à **vérifier contre l'API réelle
de la 3.9.0 en A1**, par un test ; aucun ne se règle en lisant ce fichier.

### 1. La forme des erreurs : le code OL n'est pas un champ de l'exception

En Swift, PostgREST rend un `PostgrestError` décodé, avec `code`, `message`,
`details`, `hint` : `lib/errors.ts` se porte presque littéralement
(`rpcErrorKey(error.code)`).

En Kotlin, un appel qui échoue **lève** une `RestException` (ses sous-classes
suivent le statut HTTP : requête invalide, non autorisé, non trouvé, inconnu).
Le `code` que nos fonctions lèvent — `OL001`…`OL071`, c'est-à-dire le SQLSTATE —
arrive dans le **corps de la réponse JSON**, pas dans une propriété nommée de
l'exception.

**Conséquence** : `core/api/` doit porter une fonction qui **désérialise le corps
de l'erreur** (`{code, message, details, hint}`) avant de chercher la clé
`ui_strings`. Un code lu depuis le `message` par expression régulière serait un
piège : le message, lui, change.

**Ce qu'il faut vérifier, et comment.** Un test d'intégration en A1, contre la
base locale, qui **provoque réellement** au moins ces codes et vérifie la clé
obtenue :

| Code      | Comment on le provoque                                                         |
| --------- | ------------------------------------------------------------------------------ |
| **OL001** | cinq codes parentaux faux de suite, puis un sixième (verrou quinze minutes)    |
| **OL002** | ajouter un enfant au-delà de `max_children_per_account`                        |
| **OL004** | `reset_parent_pin` avec une connexion de plus de cinq minutes                  |
| **OL010** | appeler un RPC avec l'identifiant d'un profil ou d'une série d'un autre compte |
| **OL012** | répondre à un exercice dépublié pendant la série                               |
| **OL068** | mot de confirmation de suppression qui ne correspond pas                       |
| **OL069** | ouvrir une série sur un niveau qui n'est pas celui de l'enfant                 |

Et la règle qui tient tout : **une erreur inconnue retombe sur `error.generic`,
jamais sur le message brut du serveur.** C'est déjà la règle du web
(`apps/web/lib/errors.ts`) et d'iOS ; la redire parce qu'un
`catch (e: Exception) { show(e.message) }` est la ligne la plus naturelle du
monde à écrire en Kotlin.

### 2. Les fonctions qui rendent un statut sans lever — le défaut le plus grave

`verify_parent_pin` et `set_parent_pin` rendent `ok` / `wrong` / `locked`
**sans lever d'exception**, parce qu'une exception annulerait la transaction,
donc l'échec qu'elles viennent de compter. Même chose pour `delete_child` et
`delete_account` ([ADR 0055](0055-suppressions-de-la-famille-derriere-le-code-parental.md)).

En Swift, le danger est de regarder « est-ce que l'appel a réussi ? ». **En
Kotlin il est plus grand**, parce qu'un appel réussi ne produit littéralement
rien : pas d'exception, pas de valeur à ignorer si l'on écrit
`postgrest.rpc("verify_parent_pin", …)` sans `.decodeAs<…>()`. L'espace parent
s'ouvre alors sur un mauvais code, et la ligne oubliée est **invisible**.

**Parade, à tenir en A1** : ces quatre RPC passent par des fonctions dédiées de
`core/api/` qui rendent un type scellé
(`sealed interface PinResult { object Ok; object Wrong; object Locked }`), de
sorte qu'un `when` exhaustif **ne compile pas** s'il oublie un cas. C'est le seul
mécanisme de la plateforme qui transforme cet oubli en erreur de compilation.

### 3. `kotlinx.serialization` refuse un champ inconnu — `JSONDecoder` l'ignore

`JSONDecoder` en Swift ignore les champs qu'il ne connaît pas. `kotlinx.serialization`
**lève** par défaut. Conséquence directe : **le jour où Aïda, ou une migration,
ajoute une colonne à `children` ou un champ à un retour de RPC, l'application
Android plante et l'application iOS ne bronche pas.**

Décision : le `Json` du client est configuré **une fois, dans `core`**, avec
`ignoreUnknownKeys = true`, `explicitNulls = false`, `coerceInputValues = false`.
Et `coerceInputValues` reste à `false` exprès : coercer, c'est remplacer une
valeur inattendue par une valeur par défaut sans le dire — c'est-à-dire la même
faute que les préférences de lecture « ramenées » au lieu d'être refusées
([ADR 0059](0059-preferences-de-lecture-ecrites-par-la-base.md)).

### 4. Le rafraîchissement de jeton, et la mort du processus

iOS garde un processus vivant tant que l'application est en mémoire.
**Android tue le processus** quand le système a besoin de mémoire, puis le
relance sur le même écran. Deux conséquences :

- le client Supabase est construit **une fois**, dans l'`Application`, et
  l'application **attend l'initialisation de `Auth`** (la restauration de la
  session depuis le stockage) avant son premier appel authentifié. Sans cette
  attente, le premier écran après une mort de processus part sans jeton et reçoit
  un 401 — qui, mal traduit, devient un écran de connexion alors que la session
  est valide ;
- la boucle de rafraîchissement automatique vit dans une portée de coroutine.
  Elle ne doit **pas** tourner pendant que l'application est en arrière-plan :
  rien à rafraîchir pour personne, et c'est de la batterie. `supabase-kt` 3.9.0 a
  justement ajouté des rappels de cycle de vie côté Apple ; **ce que la
  bibliothèque fait d'elle-même sur Android est à lire dans son code en A1**, et
  à compléter si besoin par un observateur de `ProcessLifecycleOwner`.

### 5. L'annulation d'une coroutine n'est pas une erreur

Quand l'utilisateur quitte un écran, le `viewModelScope` est annulé et l'appel en
cours lève une `CancellationException`. Un `catch (e: Exception)` l'attrape — et
affiche « Une erreur est survenue » sur un écran que personne ne regarde plus, ou
pire, **empêche l'annulation de se propager**.

Règle : tout `catch` autour d'un appel réseau **relance** la
`CancellationException` avant de traduire quoi que ce soit. Sur iOS, `Task`
annulée lève `CancellationError` et le problème existe en théorie ; en Kotlin il
est systématique, parce que l'annulation **est** une exception qui traverse tout.

### 6. Les codes d'authentification (GoTrue)

Le web tient une table de correspondance explicite (`AUTH_CODES` dans
`apps/web/lib/errors.ts`) : `invalid_credentials`, `email_not_confirmed`,
`user_already_exists`, `weak_password`, `signup_disabled`,
`over_email_send_rate_limit`, `reauthentication_needed` → `error.OL004`, etc.
`supabase-kt` expose ces codes sous une forme typée (énumération de codes
d'erreur portée par l'exception d'authentification) plutôt que sous forme de
chaîne. La table doit donc être **réécrite sur cette énumération**, pas copiée
telle quelle — et un code que l'énumération ne connaît pas retombe sur
`auth.error.generic`.

Un cas à ne pas perdre, parce qu'il a déjà été corrigé une fois sur le web :
`signup_disabled` et `email_provider_disabled` doivent donner
`auth.error.signUpClosed`, et non le message générique « réessayez » — qui invite
à refaire ce qui ne peut pas réussir.

## Conséquences

- **La session n'est pas stockée par le mécanisme par défaut de la
  bibliothèque.** Le `SessionManager` livré écrit dans les préférences partagées
  **en clair**. Il est remplacé : voir
  [ADR 0071](0071-stockage-de-session-android.md). C'est la ligne la plus
  importante de cette ADR.
- La table « code → clé `ui_strings` » vit dans `core/api/`, elle est **la copie
  fidèle** de `apps/web/lib/errors.ts`, et elle a ses tests JUnit
  ([ADR 0073](0073-tests-android.md)).
- Aucune permission réseau exotique : `android.permission.INTERNET` seule. Pas de
  `ACCESS_NETWORK_STATE` tant qu'on ne s'en sert pas — une permission déclarée et
  inutilisée apparaît dans la fiche Play et il faudra l'expliquer.
- Le **formulaire Data safety** de Google devra dire ce que l'application
  collecte vraiment ; `supabase-kt` n'ajoute aucune collecte, il parle à **notre**
  serveur. Voir `docs/android/depart.md`.
- La liste des modules refusés ci-dessus est **exhaustive et volontaire**. Un
  module ajouté « au cas où » ne se retire jamais : il s'ajoute par une ADR.

## Sources

- [Releases de `supabase-kt` (GitHub)](https://github.com/supabase-community/supabase-kt/releases)
- [`supabase-kt` sur Maven Central (versions et dates)](https://mvnrepository.com/artifact/io.github.jan-tennert.supabase/supabase-kt)
- [Annonce de la 4.x alpha et du déplacement vers `io.supabase`](https://supabase.com/changelog/supabase-kt-v4-alpha)
