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

## Les clous, et ce que chacun vaut

Un chemin de connexion automatique est une porte dérobée s'il s'échappe. Ce
qu'il faut écrire honnêtement, c'est ce que chaque garde ferme **et ce qu'il ne
ferme pas** — une garantie décrite trop largement est pire qu'une garantie
absente.

| Clou                                                         | Ce qu'il ferme                                                                                                                                          | Ce qu'il ne ferme pas                                            |
| ------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------- |
| **`#if DEBUG`**, fichier entier                              | Le type n'existe pas dans un binaire Release : rien à atteindre, pas même par réflexion                                                                 | Rien — c'est le seul qui ne dépend d'aucune valeur à l'exécution |
| **La forme de l'adresse** (`ios-recette+…@example.com`)      | Même armé, le chemin ne peut pas connecter l'application au compte d'une **vraie famille**. `example.com` est réservé par la RFC 2606 et ne reçoit rien | Il n'empêche pas de créer un compte de cette forme ailleurs      |
| **La référence du projet** (`OVERLEARN_RECETTE_PROJECT_REF`) | L'**environnement** : ni le script ni l'application n'acceptent d'agir devant un projet qui n'est pas la recette                                        | Il ne dit rien de ce qui se passe À L'INTÉRIEUR de la recette    |
| **L'égalité de l'hôte** (`OL_RECETTE_HOST`)                  | Le **désaccord** : un compte préparé sur le projet X et une application compilée pour le projet Y ne se rencontrent pas                                 | Seul, il ne garde rien — voir ci-dessous                         |

**Le clou du projet a d'abord manqué, et son absence était maquillée par une
explication fausse.** La première version n'avait que l'égalité de l'hôte, et
son commentaire expliquait doctement que ce dépôt « ne nomme aucun projet
Supabase », donc que le garde ne pouvait être qu'un contrôle de cohérence.
C'était faux : `docs/environnements.md` écrit `rpqlcqtzoeqyaajoxlrz` en clair
depuis le début, **en précisant que ce n'est pas un secret**, et `TACHES.md`
aussi. Le garde comparait donc deux valeurs tirées de la même source — l'hôte
configuré, et l'hôte que le script en avait déduit — et ne gardait rien. Une
compilation DEBUG pointée sur la production s'y serait armée sans un mot, et le
script y aurait créé un compte parent **avec la clé secrète**. Relevé par une
relecture neuve le 2026-12-08.

La référence attendue vit donc maintenant dans l'`xcconfig` **versionné**, lue
par l'`Info.plist` côté application et par le script côté shell. Elle dit où
l'on a le DROIT d'aller, quand `OVERLEARN_SUPABASE_HOST` dit seulement où l'on
va. Une valeur attendue absente **refuse** : l'ignorer rouvrirait la porte sur
toute compilation dont l'`xcconfig` est incomplet, c'est-à-dire exactement
quand on ne sait pas où l'on est.

**La leçon, qui dépasse ce fichier** : un garde dont le commentaire explique
pourquoi il ne peut pas garder grand-chose mérite une relecture de sa prémisse
avant d'être accepté. L'honnêteté sur une faiblesse ne la corrige pas, et elle
peut même la faire passer pour un choix.

**Et un cinquième garde, qui n'est pas dans l'application** :
`scripts/check-ios-recette-debug.mjs`, dans `pnpm guards`, donc dans `pnpm
verify`, donc dans le travail `quality` de la CI. Il échoue si une seule
mention des symboles surveillés sort d'un `#if DEBUG` **actif** — le `#else`
d'un `#if DEBUG` compte comme dehors, puisqu'il est compilé en Release, et
c'est le piège qu'un `grep` ne voit pas. `#if DEBUG` se perd par accident, en
résolvant un conflit, pas par malveillance ; et le jour où il se perd, rien ne
change à l'écran tant que les variables sont absentes. Personne ne le verrait.

**Cette barrière s'est elle-même laissé ouvrir, et c'est le pire des cas : une
barrière qu'on contourne est pire que pas de barrière, parce qu'elle rassure.**
Deux fuites, toutes deux reproduites sur l'arbre réel par la relecture du
2026-12-08 :

1. `#else // Release` n'était pas reconnu, le `#else` étant comparé en texte
   EXACT. La branche Release passait pour protégée et la barrière sortait 0
   pendant que le symbole fuyait ;
2. un `#if DEBUG` écrit DANS une chaîne multi-lignes ou dans un commentaire
   était lu comme une vraie directive : une fausse ouverture suffisait.

Deux trous de portée s'y ajoutaient : un dossier nommé `DerivedData` **à
n'importe quelle profondeur** était sauté (`apps/ios/Overlearn/DerivedData/`
n'était jamais lu), et un symbole reconstruit par morceaux
(`"OL_RECETTE_" + "EMAIL"`) échappait à la liste des noms complets.

La barrière neutralise désormais commentaires et littéraux de chaîne par un
vrai parcours lexical AVANT de lire les directives, n'ignore que des racines de
compilation nommées en chemin exact, surveille la sous-chaîne `OL_RECETTE` et
toute lecture d'environnement dans le code expédié. **Et elle porte ses
épreuves** : les cinq fuites et quatre cas justes sont rejoués à chaque
exécution, avant qu'elle ne regarde le dépôt. Si elle cesse de les attraper,
elle échoue sans rendre de verdict. Une barrière qui ne prouve pas qu'elle
attrape ce qu'elle prétend attraper est une intention, pas un garde.

**Et un sixième, minuscule** : `RecetteCredentials` rend `<redacted>` dans
`description` et `debugDescription`. Sans cela, un `print(credentials)` écrit
un jour pour déboguer autre chose sortirait le mot de passe en clair, dans une
ligne qui n'a pas l'air de parler de lui.

## La sortie d'un outil n'est pas une donnée propre

Mesuré le 2026-12-09 avec la CLI Supabase 3.0.0, après que la première recette
s'est arrêtée sur `jq: parse error: Invalid numeric literal` :

- sur la **sortie standard** seule, `--output-format json` rend du JSON pur,
  sur une ligne ;
- l'avis de mise à jour (« A new version of Supabase CLI is available », deux
  lignes) part sur la **sortie d'erreur** ;
- `--log-level none` **ne l'éteint pas**. Il n'est donc pas la ceinture
  espérée, et il risquerait d'étouffer le message qui sert au diagnostic : il
  n'est pas employé.

Deux fautes, pas une. La première : un `2>&1` qui versait l'avis dans la
variable qu'on allait analyser. La sortie d'erreur sert au diagnostic **quand
la commande échoue** ; elle va maintenant dans un journal, lu seulement dans ce
cas. La seconde, plus durable : analyser directement ce qu'un outil tiers écrit.
Le texte capturé passe par un filtre qui cherche le premier bloc **JSON
valide**, en partant de chaque ligne qui commence par `{` ou `[`. Ni `head -1`
ni `tail -1` : les deux parient sur la place du bruit, et une version suivante
de la CLI peut l'écrire ailleurs.

Cinq formes sont rejouées à chaque exécution, sur des clés factices dont une
publiable nommée `service_role` — JSON seul, JSON puis avis, avis puis JSON,
avis des deux côtés, JSON indenté entre deux avis. Les trois pannes probables
ont été jouées pour voir les épreuves tomber : `tail -1` (3 épreuves),
`head -1` (3) et un tri par le nom au lieu de la valeur (5). Même leçon qu'au
point 2 de l'audit de la barrière : **ce qui n'est pas rejoué à chaque
exécution se remet à mentir.**

## Conséquences

- Ibrahima ne tape plus rien pour une recette iOS, et aucun compte ne subsiste
  entre deux recettes. Le mot de passe n'existe nulle part et personne ne le
  connaît — pas même pendant qu'il existe.
- `ios.recette@test.overlearn.fr` n'a plus de raison d'être : à supprimer, et
  sa rotation de mot de passe disparaît de la liste des choses à faire.
- Un échec du nettoyage **nomme le compte survivant** et renvoie vers
  Authentication → Users. Un nettoyage muet laisserait un compte parent vivant
  que personne ne saurait chercher.

## Risque résiduel accepté, et nommé

**Le mot de passe du compte éphémère passe dans l'ENVIRONNEMENT de
l'application lancée.** Il n'est pas dans `argv`, qui est lisible par tout le
monde — mais tout processus du même utilisateur peut le lire par `ps -E` tant
que l'application tourne.

C'est accepté, et il faut dire exactement à quelles conditions : la machine est
celle d'Ibrahima, le compte vit quelques minutes, il est effacé ensuite, et son
mot de passe n'existe alors plus nulle part. Le chemin B (lien de connexion à
usage unique) le supprimerait ; il coûte un schéma d'URL et sa vérification,
pour un gain nul dans ce cadre.

**Ce qui le rendrait inacceptable**, et ce sont les conditions à relire le jour
où elles changent : une machine partagée, un compte qui survit à la recette, ou
un passage de ce mécanisme hors du poste d'un développeur. Au même titre que la
lecture de la clé par le runner dans
l'[ADR 0065](0065-le-compte-de-fumee-est-ephemere.md), ce risque est écrit ici
pour être retrouvé, pas pour être oublié.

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
- **Garder le repli sur le NOM de la clé** (`service_role` / `anon`) que porte
  le job `fumee`. Il n'y existe que pour la génération PRÉCÉDENTE de clés, qui
  sont des JWT sans préfixe. Ici, un nom est écrit par un humain et peut
  mentir : une clé publiable nommée « service_role » passerait pour la clé
  secrète. Pas de `sb_secret_` ni de `sb_publishable_` → sortie 1.
