# ADR 0066 — Les recettes iOS ont un compte éphémère, et l'application se connecte seule en Debug

**Date :** 2026-12-08 · **Statut :** accepté
**Phase :** I2, recettes iOS

## Contexte

[L'ADR 0065](0065-le-compte-de-fumee-est-ephemere.md) a supprimé, côté web, le
compte durable du test de fumée : le job crée son compte, l'emploie, l'efface,
et aucun secret `FUMEE_*` ne subsiste. Les recettes **iOS** étaient restées en
arrière : `apps/ios/Config/Overlearn.xcconfig` dit qu'aucun agent ne saisit
d'identifiant, donc la connexion réelle s'arrêtait à l'écran de saisie et
Ibrahima tapait lui-même, à chaque recette, sur un compte durable
(`ios.recette@test.overlearn.fr`) dont le mot de passe devait exister quelque
part — il a d'ailleurs séjourné dans un fichier en clair le 8 décembre à 2:47.

`docs/ios/recette-compte-ephemere.md` a posé trois chemins possibles. Décision
d'Ibrahima, le 8 décembre, citée telle quelle :

> Build the ephemeral-account script for iOS Recette runs (same pattern as the
> fumee job: random password and PIN never displayed, account deleted at the
> end, even on failure). Ibrahima types nothing anymore.

Le chemin A est retenu.

## Décision

1. **`scripts/recette-ios.sh` fait le tour complet**, sur le modèle du job
   `fumee` : il lit les clés du projet par l'API Management (choisies à leur
   **préfixe de valeur**, jamais à leur nom), crée un compte éphémère confirmé
   d'office, enregistre son consentement aux versions courantes, pose son code
   parental, compile, installe, lance l'application, puis **efface le compte par
   `trap`** — y compris sur échec et sur Ctrl-C.

2. **Le jeton Management vient du trousseau macOS**
   (`security find-generic-password -w -s overlearn-supabase-token`). Ibrahima
   l'y dépose une fois, à son clavier. Le script ne le demande jamais à
   l'écran, ne l'écrit nulle part, ne l'affiche jamais. Absent, il explique en
   quatre lignes comment l'y mettre et s'arrête.

3. **L'application gagne un chemin de connexion automatique, en `#if DEBUG`
   seulement** (`RecetteAutoSignIn`). Le script passe trois variables par
   `SIMCTL_CHILD_…`, le mécanisme que `scripts/ios-parite.sh` emploie déjà pour
   les captures.

4. **La compilation de recette est SIGNÉE** (« Sign to Run Locally », aucun
   Team ID requis). Mesuré le 8 décembre : avec `CODE_SIGNING_ALLOWED=NO`, le
   trousseau rend `-34018` (`errSecMissingEntitlement`) à chaque lecture, la
   session n'est ni écrite ni relue, et l'application se croit déconnectée en
   permanence — on recetterait les défauts de la compilation, pas ceux du code.

## Les trois clous, et ce que chacun vaut

Un chemin de connexion automatique est une porte dérobée s'il s'échappe. Ce
qu'il faut écrire honnêtement, c'est ce que chaque garde ferme **et ce qu'il ne
ferme pas** — une garantie décrite trop largement est pire qu'une garantie
absente.

| Clou                                                    | Ce qu'il ferme                                                                                                                                          | Ce qu'il ne ferme pas                                            |
| ------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------- |
| **`#if DEBUG`**, fichier entier                         | Le type n'existe pas dans un binaire Release : rien à atteindre, pas même par réflexion                                                                 | Rien — c'est le seul qui ne dépend d'aucune valeur à l'exécution |
| **La forme de l'adresse** (`ios-recette+…@example.com`) | Même armé, le chemin ne peut pas connecter l'application au compte d'une **vraie famille**. `example.com` est réservé par la RFC 2606 et ne reçoit rien | Il n'empêche pas de créer un compte de cette forme ailleurs      |
| **L'égalité de l'hôte** (`OL_RECETTE_HOST`)             | Le **désaccord** : un compte préparé sur le projet X et une application compilée pour le projet Y ne se rencontrent pas                                 | Il **ne sait pas reconnaître la Recette** — voir ci-dessous      |

Le troisième clou mérite d'être nommé pour ce qu'il est. Ce dépôt **ne nomme
aucun projet Supabase** : l'hôte vit dans `apps/ios/Config/Local.xcconfig`, qui
est ignoré par git, et le script le lit justement là pour savoir à quel projet
parler. Les deux valeurs comparées viennent donc de la même source : leur
égalité est un contrôle de **cohérence**, pas un contrôle d'**environnement**.
Pour qu'il devienne un vrai contrôle d'environnement, il faudrait que
l'`xcconfig` versionné nomme l'hôte de la Recette — la valeur est publique,
elle voyage déjà dans chaque navigateur. **C'est une décision d'Ibrahima, elle
n'est pas prise ici.**

**Et un quatrième garde, qui n'est pas dans l'application** :
`scripts/check-ios-recette-debug.mjs`, dans `pnpm guards`, donc dans `pnpm
verify`, donc dans le travail `quality` de la CI. Il échoue si une seule
mention des symboles surveillés sort d'un `#if DEBUG` **actif** — le `#else`
d'un `#if DEBUG` compte comme dehors, puisqu'il est compilé en Release, et
c'est le piège qu'un `grep` ne voit pas. `#if DEBUG` se perd par accident, en
résolvant un conflit, pas par malveillance ; et le jour où il se perd, rien ne
change à l'écran tant que les variables sont absentes. Personne ne le verrait.

## Conséquences

- Ibrahima ne tape plus rien pour une recette iOS, et aucun compte ne subsiste
  entre deux recettes. Le mot de passe n'existe nulle part et personne ne le
  connaît — pas même pendant qu'il existe.
- `ios.recette@test.overlearn.fr` n'a plus de raison d'être : à supprimer, et
  sa rotation de mot de passe disparaît de la liste des choses à faire.
- **Les variables restent visibles dans `ps -E`** du propriétaire du processus
  pendant la vie de l'application. C'est assumé par écrit : la machine est
  celle d'Ibrahima, le compte vit quelques minutes et n'existe plus ensuite.
  Elles ne passent **jamais** par `argv`, qui est lisible par tout le monde.
- Un échec du nettoyage **nomme le compte survivant** et renvoie vers
  Authentication → Users. Un nettoyage muet laisserait un compte parent vivant
  que personne ne saurait chercher.

## Rejeté

- **Le chemin B, un lien de connexion à usage unique** (`admin/generate_link` +
  `simctl openurl`). Plus propre sur le papier et plus cher : l'application ne
  gère aujourd'hui aucun lien profond — ni `onOpenURL`, ni `CFBundleURLSchemes`,
  ni `verifyOtp`. À reprendre quand un lien profond servira à autre chose, la
  réinitialisation de mot de passe par exemple.
- **Le chemin C, écrire la session directement dans le trousseau.** Il faudrait
  reproduire exactement le format interne de `supabase-swift`
  ([ADR 0048](0048-supabase-swift-comme-client.md)), qui peut changer à toute
  mise à jour : la recette se mettrait à mentir le jour où il changerait.
- **Garder un compte durable « le temps de la phase I2 ».** C'est exactement ce
  qui a fait écrire un mot de passe en clair dans un fichier le 8 décembre.
- **Se passer de la barrière de CI**, au motif que le `#if DEBUG` est visible à
  la lecture. Un garde qu'aucune machine ne vérifie n'est pas un garde : c'est
  une intention.
