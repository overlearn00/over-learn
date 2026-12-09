# ADR 0080 — Un secret est refusé avant le commit, et re-refusé en CI

**Date :** 2026-12-10 · **Statut :** accepté · **Phase :** après la bascule du dépôt en public

## Le problème

Le 2026-12-09 au soir, `overlearn00/over-learn` est passé de privé à public : le
quota mensuel d'Actions du plan gratuit était épuisé et GitHub refusait de
démarrer des jobs. Rendre le dépôt public rend les minutes gratuites et
illimitées ; c'était cela ou payer.

Avant la bascule, l'historique complet a été fouillé — 3 473 blobs sur 408
commits, cherchés pour des JWT, des clés Supabase, Stripe, GitHub et Google, et
des blocs PEM. Rien, sauf des valeurs d'épreuve nommées
`FAUSSE_VALEUR_D_EPREUVE`. **L'historique est propre, et ce fait est daté.**

Ce qui a changé n'est pas l'état du dépôt : c'est le **coût de la prochaine
erreur**.

|                                   | dépôt privé            | dépôt public                                                             |
| --------------------------------- | ---------------------- | ------------------------------------------------------------------------ |
| une clé commitée par mégarde      | lue par deux personnes | moissonnée par des robots en quelques minutes                            |
| la retirer dans le commit suivant | suffit                 | **ne suffit pas** : elle reste dans l'historique, et elle est à révoquer |
| délai pour réagir                 | des jours              | des minutes                                                              |

Et l'état des barrières, au moment de la bascule, était l'inversion exacte des
priorités : `pnpm guards` refusait une couleur en dur, un texte en dur, une
propriété CSS physique, une table sans RLS — et aurait laissé passer une clé
`service_role`.

## La question à trancher

Une barrière qui refuse un secret peut vivre à deux endroits, et ils ne
protègent pas la même chose.

**Un hook `pre-commit`** agit avant que le secret n'existe dans un commit. C'est
le seul moment où « retirer » suffit encore, parce qu'il n'y a rien à retirer.
Mais il s'installe sur une machine, il n'existe pas sur un clone neuf, il
n'existe pas dans le worktree d'une session d'agent créé ce matin, et
`git commit --no-verify` le saute en douze caractères.

**Un contrôle de CI** tourne toujours, pour tout le monde, et rien ne le saute.
Mais sur un dépôt public il arrive **après** : la branche de la pull request est
déjà poussée, donc déjà lisible par n'importe qui, y compris par les robots qui
lisent le flux d'événements publics de GitHub. Au moment où le job rougit, le
mal est fait.

La tentation est de choisir « le vrai » des deux. Elle est fausse : **aucun des
deux n'est une barrière, et les deux ensemble n'en font pas une non plus.** Ce
sont trois choses différentes, et il faut les nommer séparément.

## La décision

**Les deux, avec un seul script, et des rôles écrits.**

1. **Un seul code de contrôle** : `scripts/check-secrets.mjs`. Deux modes :
   sans argument il lit tous les fichiers **suivis** ; avec `--staged` il lit
   **l'index**. Un seul code, parce que deux implémentations divergent, et celle
   qu'on ne lance pas est celle qui se trompe.

2. **La CI est la barrière**, au sens où c'est la seule qui tourne toujours.
   Elle est branchée deux fois dans `ci.yml` : une marche dédiée **avant
   `pnpm install`**, et dans `pnpm guards`. La marche dédiée n'est pas un
   doublon : le jour où `pnpm install` échoue pour une raison de registre, le
   job tomberait sans avoir regardé si la pull request porte une clé.

3. **Le hook est la prévention**, et il **n'est pas installé par ce lot**. Le
   fichier est versionné (`scripts/git-hooks/pre-commit`), lisible, relisible en
   revue, et inerte jusqu'à ce qu'Ibrahima le branche :

   ```sh
   git config core.hooksPath scripts/git-hooks
   ```

   Pourquoi ne pas l'installer automatiquement : un hook qui s'installe tout
   seul est du code que le dépôt fait tourner sur la machine de qui clone, sans
   qu'il l'ait demandé. **Sur un dépôt public, c'est la forme d'attaque dont on
   se protège.** Le brancher est une décision, pas un effet de bord.

4. **Ce que la CI apporte même en arrivant tard**, et c'est la raison pour
   laquelle elle n'est pas décorative :
   - elle empêche la fusion dans `main`, donc le déploiement (ADR 0064) ;
   - elle **nomme la clé et dit de la révoquer**, au lieu de laisser croire
     qu'un `git rm` règle l'affaire ;
   - elle est le seul endroit où la règle est écrite pour toutes les sessions
     d'agents à venir, qui ne liront pas la configuration locale d'Ibrahima.

5. **La couche qui manque est chez GitHub, et elle demande l'accord
   d'Ibrahima.** _Secret scanning_ avec _push protection_ est gratuit sur les
   dépôts publics et c'est la **seule** couche qui refuse la poussée côté
   serveur — donc avant que la clé ne soit lisible, sans dépendre d'une machine.
   Elle n'est pas activée par ce lot : rien n'est branché chez un tiers sans
   l'accord écrit d'Ibrahima (`CLAUDE.md`), et de toute façon le réglage demande
   son clic dans _Settings → Code security_. C'est la recommandation de cet ADR,
   pas une action.

Résumé des rôles, et c'est l'ordre dans lequel ils agissent :

| couche                   | quand                         | garantie                              | faiblesse                                      |
| ------------------------ | ----------------------------- | ------------------------------------- | ---------------------------------------------- |
| hook `pre-commit`        | avant que le commit existe    | la seule qui **prévient**             | à brancher à la main, sautée par `--no-verify` |
| _push protection_ GitHub | avant que la clé soit lisible | serveur, rien à installer             | demande l'accord et le clic d'Ibrahima         |
| `pnpm guards` / CI       | avant la fusion               | **tourne toujours**, rien ne la saute | la branche est déjà publique                   |

## La règle qui distingue une vraie clé d'une valeur d'épreuve

C'est la pièce qui décide si cette barrière survit. Le dépôt contient
**délibérément** sept chaînes en forme de clé, qui servent à prouver qu'une clé
mal formée est refusée (`sb_secret_FAUSSE_VALEUR_D_EPREUVE`,
`sb_publishable_xxx`, `sk_test_overlearn_audit_sans_compte_reel`…). Une barrière
qui les refuse sera débranchée en deux jours — c'est la leçon du contrôle
d'empreintes de captures du 2026-12-09, qui aurait alerté à chaque exécution.

Chercher le mot « FAUSSE » ne marche pas : cinq des sept ne le portent pas, et
la prochaine ne le portera pas non plus. La règle retenue ne lit pas le sens,
elle lit la forme :

> **Une vraie clé mélange lettres et chiffres dans un même mot. Un humain qui
> écrit une fausse valeur ne le fait jamais.**

Techniquement : on découpe le corps de la clé sur `_` et `-` ; si **chaque**
morceau est entièrement minuscule, entièrement majuscule ou entièrement
chiffré, c'est une valeur d'épreuve. Un seul morceau qui mêle les casses, ou
lettres et chiffres, et c'est traité comme une clé.

Pourquoi c'est solide dans le sens qui compte : les clés de Supabase, Stripe,
GitHub et Google sont du base62 tiré au hasard sur au moins 24 caractères. Un
tel tirage sans aucun chiffre arrive environ 3 fois sur 100 000 ; avec une seule
casse, moins d'une fois sur 10^15. Le risque résiduel est donc du côté du faux
négatif rarissime — et c'est le bon côté, parce qu'une barrière qui crie au loup
est une barrière morte, tandis qu'une barrière silencieuse à 99,997 % reste une
barrière. La _push protection_ de GitHub, si elle est activée, couvre ce
résidu : elle vérifie la clé auprès du fournisseur au lieu d'en lire la forme.

Deux garde-fous complètent la règle :

- un **plancher de 16 caractères** sur le corps, en dessous duquel aucune vraie
  clé n'existe et où l'on ne trouve que des exemples de documentation ;
- **aucune exemption de forme** pour un bloc PEM ni pour un fichier interdit
  (`.env`, `*.p8`, `*.p12`, `*.pem`, `*.key`, JSON de compte de service) : ce ne
  sont pas des formes qu'on cite en exemple.

Les JWT ne sont pas reconnus par leur forme mais **décodés** : `eyJ` est
simplement `{"` en base64url, donc le début de tout JSON encodé. On exige que le
premier segment décode en un objet JSON portant `alg` — la définition d'un
en-tête JOSE. Aucune règle de forme n'est aussi sûre.

## Ce que cette décision ne protège pas

Il faut l'écrire ici, parce que croire la barrière plus large qu'elle n'est
serait pire que de ne pas l'avoir. La liste détaillée vit dans l'en-tête du
script ; en résumé :

1. **L'historique.** La barrière lit l'arbre courant ou l'index, pas les 408
   commits qui précèdent. La fouille du 2026-12-09 est un fait daté, pas une
   garantie permanente.
2. **Un mot de passe qui ressemble à un mot ordinaire.** Il n'y a aucune forme à
   reconnaître. C'est la règle de `CLAUDE.md` — aucun agent n'écrit un
   identifiant dans un fichier — qui tient cela, par discipline.
3. **Une clé découpée en deux chaînes.** `'sb_secret_' + corps` ne porte aucune
   des formes surveillées. Le script en fait lui-même la démonstration : il
   assemble son propre motif de clé privée en deux morceaux pour que son fichier
   source ne porte pas la forme qu'il refuse.
4. **Une forme de fournisseur inconnue.** La liste est fermée par construction ;
   il n'existe pas de détection générique qui ne crierait pas sur une empreinte
   SHA ou un identifiant de migration.

## Mesure

Sur le dépôt réel, sans aucune exception déclarée : **0 fausse alerte** sur
1 626 fichiers suivis (912 lus, 714 binaires sautés), et 16 occurrences de
valeur d'épreuve laissées passer **par règle de forme, pas par liste**. Dix de
ces seize sont dans les fichiers de ce lot : le brief et cet ADR citent les
valeurs d'épreuve pour les expliquer, et ils passent par la même règle que le
code qu'ils décrivent — pas par une exclusion de chemin. Les trois plus courtes
(`sb_publishable_xxx`, `_recette`, `_test`) n'arrivent même pas à la règle : le
plancher de 16 caractères les écarte avant. La barrière a été
falsifiée dans l'autre sens sur un dépôt jetable hors du projet : 14 refus, un
par forme surveillée et un par famille de fichier interdit, chacun avec son
fichier, sa ligne et son geste correctif. Les deux sens, comme l'exige
l'[ADR 0078](0078-une-commande-qui-attend-ne-mesure-pas.md).

### Le compte de fumée de `deploy.yml` ne déclenche rien, et pas par exemption

La question a été posée explicitement par la session de tête, parce que
`deploy.yml` manipule un mot de passe et un code parental pour le compte de
fumée (ADR 0065), masqués par `::add-mask::`. Vérifié plutôt que supposé :
**`deploy.yml` ne porte aucune forme de clé, pas une seule occurrence.**

La raison est structurelle, et c'est elle qui compte : ce mot de passe et ce
code sont **tirés de `/dev/urandom` à l'exécution** et n'existent que dans des
variables de shell ; les clés du projet sont **lues à la demande par l'API
Management** et n'existent que dans l'environnement du job. Cette barrière lit
le CONTENU DES FICHIERS. Une valeur qui ne vit qu'à l'exécution lui est
invisible par construction — elle n'a donc besoin d'aucune exception, et
`EXCEPTIONS` reste vide.

Les deux mécanismes ne se recouvrent pas, ils se complètent : `::add-mask::`
empêche un secret ENGENDRÉ d'apparaître dans un journal public, cette barrière
empêche un secret ÉCRIT d'entrer dans un fichier. Aucun des deux ne fait le
travail de l'autre.

Un détail de sécurité du rapport : **l'extrait affiché est tronqué à 12
caractères et sa longueur annoncée.** Le journal d'une CI publique est lisible
par tout le monde ; afficher la clé entière pour dire qu'il ne faut pas la
publier serait absurde.

## Les conséquences

- `pnpm guards` commence désormais par la barrière « secrets », donc
  `pnpm verify` et le job `quality` de la CI aussi.
- `pnpm secrets` la lance seule.
- Une valeur d'épreuve nouvelle s'écrit en mots d'une seule casse. C'est la
  seule contrainte que cette décision impose au code existant, et aucun fichier
  n'a eu à changer pour elle.
- Une exception reste possible (`EXCEPTIONS` dans le script), elle porte son
  `pourquoi`, et **une exception morte fait échouer la barrière** : une exclusion
  qui survit à ce qu'elle couvrait couvrirait la chaîne suivante sans que
  personne ne l'ait décidé. Même règle que la liste `GENERES` de
  `check-ios-keys.mjs`, pour la même raison.
- Reste à décider par Ibrahima : brancher le hook, et activer la
  _push protection_ de GitHub.
