# ADR 0048 — `supabase-swift`, et ce que nous n'en prenons pas

**Date :** 2026-11-29 · **Statut :** accepté · **Phase :** I0

## Contexte

Le backend est unique ([ADR 0002](0002-supabase-backend-unique.md)) : Postgres,
Auth (GoTrue), Storage, Edge Functions. Le web passe par `@supabase/ssr` et
`@supabase/supabase-js`. L'app iOS doit faire trois choses : tenir une session,
appeler des fonctions SQL (PostgREST `/rpc/`), lire des fichiers du seau privé
par adresse signée.

Trois options :

1. **`URLSession` à la main.** Tout faire soi-même : signature des en-têtes,
   rafraîchissement du jeton, stockage sécurisé, décodage des erreurs
   PostgREST. Le rafraîchissement de jeton est le piège : il est concurrent, il
   doit être unique, et une file d'attente mal faite déconnecte un enfant au
   milieu d'une série.
2. **Un client tiers non officiel.** Non : la couche d'authentification est la
   dernière chose qu'on confie à un paquet non maintenu.
3. **`supabase-swift`**, le client officiel (paquet Swift, plusieurs modules).

## Décision

**`supabase-swift`**, par Swift Package Manager, et **seulement trois de ses
modules**.

### Ce que nous utilisons

| Module        | Pour quoi                                                                                                                            |
| ------------- | ------------------------------------------------------------------------------------------------------------------------------------ |
| **Auth**      | Connexion par mot de passe, déconnexion, réinitialisation, changement de mot de passe, rafraîchissement du jeton, session persistée. |
| **PostgREST** | **Tous** les appels de données : `rpc(...)` pour les fonctions SQL, `from(...)` pour les lectures simples (`children`, `badges`, …). |
| **Storage**   | Uniquement les **adresses signées** des médias (illustration d'un texte, visuel du bandeau). Jamais d'envoi de fichier depuis l'app. |

La session est stockée dans le **Trousseau** (le client le fait, avec
`accessGroup` non partagé) : jamais dans `UserDefaults`, jamais dans un fichier.

### Ce que nous n'utilisons pas, et pourquoi c'est écrit ici

- **Realtime.** Aucun écran de la partie famille n'a besoin d'un flux poussé :
  chaque page est `force-dynamic` et relit à l'affichage. Ouvrir un WebSocket
  permanent pour un enfant qui lit un texte, c'est de la batterie et une
  connexion de plus à surveiller, pour rien.
- **Functions (Edge Functions).** Aucune n'est appelée par la partie famille
  aujourd'hui. Le jour où l'abonnement in-app arrive (phase I8), ce module
  reviendra dans la discussion — avec sa propre ADR.
- **La clé `service_role`.** Jamais dans l'application, sous aucune forme, y
  compris « pour déboguer ». L'app n'emporte que la clé publiable
  (`anon` / publishable), celle qui est déjà dans le navigateur de chaque
  visiteur.
- **L'authentification par fournisseur externe.** « Se connecter avec Apple » est
  prévu à terme ([ADR 0011](0011-reinitialisation-du-code-parental.md) accepte
  déjà `oauth` comme méthode fraîche), mais ce n'est pas la V1 : un parcours
  d'identité de plus veut dire un parcours de consentement de plus à vérifier.
  Décision séparée, quand elle se posera.
- **Aucun autre SDK tiers.** Pas d'analytics, pas de rapport de plantage
  commercial, pas de bannière de consentement. La règle du projet — « aucun
  analytics, aucune publicité, aucun traceur » — s'applique telle quelle, et
  s'étend à tout paquet qui appelle un serveur qui n'est pas le nôtre.

### Les deux pièges connus, à traiter en I1

1. **Les codes d'erreur.** Le web traduit les erreurs PostgREST et GoTrue en
   clés `ui_strings` (`lib/errors.ts` : `dbErrorKey`, `authErrorKey`,
   `rpcErrorKey`). Ce fichier est la table de correspondance de référence, et
   le port Swift doit en être la copie fidèle — y compris le fait qu'une erreur
   inconnue retombe sur une clé générique, jamais sur le message brut du
   serveur.
2. **Les fonctions qui rendent un statut.** `verify_parent_pin` et
   `set_parent_pin` rendent `ok` / `wrong` / `locked` **sans lever
   d'exception** — parce qu'une exception annulerait la transaction, donc
   l'échec qu'elles viennent de compter. Un code Swift qui ne regarde que
   « est-ce que l'appel a réussi ? » ouvrirait l'espace parent sur un mauvais
   code. C'est le défaut le plus grave que ce portage peut introduire, et il
   tient en une ligne oubliée.

## Conséquences

- Une version de `supabase-swift` est **épinglée** dans `Package.resolved`, et sa
  montée est une PR à part, relue — c'est la dépendance qui porte
  l'authentification.
- `PrivacyInfo.xcprivacy` doit déclarer ce que l'app collecte vraiment, et
  `supabase-swift` n'ajoute aucune collecte : il parle à **notre** serveur.
  À écrire en I1, à vérifier en I6.
- Aucune invite ATT (suivi publicitaire) : nous ne suivons personne, donc il n'y
  a rien à demander.
- Le jour d'Android, `supabase-kt` jouera le même rôle, avec la même liste de
  modules refusés — à redire explicitement là-bas, parce qu'un module activé
  « au cas où » ne se désactive jamais.
