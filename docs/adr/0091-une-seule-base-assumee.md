# ADR 0091 — Une seule base, assumée, et protégée comme telle

**Date :** 2026-12-22 · **Statut :** accepté · **Décidé par Ibrahima**
**Phase :** lot P2, avant la première famille réelle

## Contexte

Le [lot P1](0089-la-cible-du-deploiement-est-nommee-et-verifiee.md) a posé la
notion de **cible de déploiement** : `.github/cibles.json`, un job `cible` qui
refuse une cible incomplète, des secrets rangés par environnement, et la
comparaison qui rend l'héritage impossible. Il a laissé la cible `production`
avec ses trois champs **vides**, ce qui la tenait fermée, et il a écrit noir sur
blanc ce qui restait à faire : « créer le projet Supabase de production, le
projet Vercel, les deux environnements GitHub, et poser les secrets ».

Ce projet Supabase de production ne sera pas créé.

Le plan gratuit de Supabase donne deux projets, donc ce n'est pas une limite de
quota : c'est une décision de coût global. Un second projet veut dire un second
Vercel, un second SMTP, un second jeu de réglages à tenir à jour, et le
basculement de trois clients. **Pas de budget, ni en argent ni en attention,
tant que le produit n'est pas rentable.**

Les conséquences ont été exposées à Ibrahima avant qu'il ne tranche :
migrations appliquées directement chez les familles, comptes éphémères créés
dans la même base, aucune sauvegarde automatique sur le plan gratuit, mise en
pause possible après une semaine d'inactivité. **Il a tranché en connaissance de
cause.** Cet ADR enregistre cette décision et, surtout, ce qu'elle oblige à
faire pour qu'elle soit tenable.

## Décision

**Il n'y a qu'une base, `rpqlcqtzoeqyaajoxlrz` (`eu-west-3`, plan gratuit), et
les deux cibles de déploiement la désignent.** Le même projet Vercel,
`over-learn`, sert les deux. `recette` et `production` ne sont pas deux
endroits : ce sont deux **décisions** — « je fusionne » et « j'ouvre aux
familles » — qui atterrissent au même endroit.

### 1. La table le déclare, et un contrôle l'empêche de mentir

La cible `production` est remplie avec ce projet-ci. Deux choses rendent le
partage impossible à ignorer en lisant `.github/cibles.json` :

- une clé `_avertissement` en tête du document, qui dit en une phrase que les
  deux cibles sont la même base, avec sa conséquence : **toute fusion dans
  `main` applique ses migrations et déploie son code chez les familles** ;
- un champ `base_partagee_avec` par cible, et
  `.github/forme-des-workflows.test.sh` le compare aux `ref_supabase`
  déclarées. Un champ redondant que personne ne contrôle finit par mentir, et
  il ment mieux qu'il n'informe.

### 2. Le verrou de concurrence découle de la BASE, plus du nom de la cible

C'est le piège que cette décision introduit, et il est silencieux. Le lot P1
dérivait le groupe de concurrence de `deploy.yml` du **nom** de la cible, ce qui
était juste tant que deux noms voulaient dire deux bases. Avec une base
partagée, deux noms ouvrent **deux couloirs vers une seule base** : une fusion
dans `main` et une mise en production demandée à la main pourraient appliquer
leurs migrations **en même temps**, et l'historique de migrations entrerait en
course avec lui-même.

Le groupe est donc une **constante**, `deploiement-base-unique` : une base, un
couloir. L'expression de concurrence est évaluée avant tout job et ne peut lire
ni une sortie ni un fichier — elle ne peut donc pas calculer la base
elle-même. C'est le test de forme des workflows qui tient l'accord, **dans les
deux sens** : tant que deux cibles partagent une base, il exige la constante ;
le jour où chacune aura la sienne, il exigera que l'expression du lot P1
revienne. Les trois formes fautives ont été vues refuser avant d'écrire ce
paragraphe.

L'environnement de départ, lui, garde son expression par cible : **une
approbation se demande par décision, un verrou se prend par base.**

### 3. La sauvegarde est sur le Mac, et c'est la seule

Le plan gratuit n'a aucune sauvegarde — « Database backups are not available for
download for Free Plan projects » (<https://supabase.com/docs/guides/platform/going-into-prod>,
lu le 2026-12-22) — et Supabase recommande aux projets gratuits d'exporter
eux-mêmes avec la CLI et de garder des copies hors site
(<https://supabase.com/docs/guides/platform/backups>, même date).

`scripts/sauvegarde-base.sh` produit cette copie, sur le Mac d'Ibrahima, dont le
disque est chiffré par FileVault. **Pas sur GitHub** : `overlearn00/over-learn`
est un dépôt **public**, un export porte les adresses des parents et les prénoms
des enfants, et même en dépôt privé l'historique Git rendrait impossible
l'effacement qu'un parent a le droit de demander.

Trois propriétés du script valent d'être écrites ici parce qu'elles sont des
décisions, pas des détails :

- **`pg_dump` et non `supabase db dump`**, contrairement à ce que le brief
  demandait. Deux raisons vérifiées : `supabase db dump` exige **Docker** (avec
  le démon arrêté, la CLI 3.0.0 répond `DockerRunError`), et le `CLAUDE.md`
  garde Docker pour WebODM seul, jamais la nuit ; et son propre `--dry-run`
  montre qu'il **exclut le schéma `auth`**, donc que sa sortie n'est pas une
  sauvegarde — `public.parents.id` référence `auth.users (id)`, et une
  restauration échouerait sur la clé étrangère.
- **Le mot de passe vient du Trousseau à chaque exécution**, et le script
  s'arrête sans lui : aucun repli par variable, par fichier ni par invite. La
  seule concession, écrite dans le script et non cachée : `pg_dump` n'offre que
  `PGPASSWORD` (environnement), une URL (visible dans `ps`) ou `PGPASSFILE`
  (libpq refuse un tube nommé, donc : un vrai fichier). `PGPASSWORD`, posée pour
  cette seule commande, est la moins mauvaise des trois.
- **Rien n'est effacé avant que l'export du jour n'ait été ouvert** par
  `pg_restore --list` et reconnu (taille, et présence de `auth.users`,
  `public.parents`, `public.children`, `public.school_levels`). Une rotation qui
  tourne sur des exports vides détruit la dernière copie valable, en vert, sans
  une ligne d'erreur. `scripts/sauvegarde-base.test.sh` le fait refuser en CI,
  seize cas, avec des doublures : ni base, ni mot de passe, ni Postgres requis.

La **conservation** — sept quotidiennes, quatre hebdomadaires, le reste effacé —
est une règle, pas du ménage de disque : garder sans limite des exports qui
portent des prénoms d'enfants est en soi un manquement.

### 4. Le maintien éveillé ne promet rien

Un projet gratuit peut être suspendu, et la seule phrase publiée est : « We may
pause applications on the Free Plan that exhibit low activity in a 7-day period
to save on server resources » (même page, lue le 2026-12-22). **« Low activity »
n'est défini nulle part**, et la même page ajoute que la seule garantie est de
passer à Pro.

`.github/workflows/maintien-base.yml` fait donc **une vraie lecture par jour** —
`public.school_levels` par PostgREST, ce qui est un vrai `select` sous RLS, et
non un appel de santé qui ne toucherait pas à Postgres. Avec la clé
**publiable** seulement : ce travail ne détient pas `SUPABASE_ACCESS_TOKEN`, le
jeton de compte qui sait révéler la clé secrète, parce qu'un travail qui tourne
tous les jours est la dernière place où le mettre. Il ne journalise aucun
contenu, et il échoue visiblement — trois pannes, trois messages — plutôt que de
rester vert pendant que la base dort.

**Il ne promet rien, et c'est écrit dans son propre en-tête.** Si Supabase met
le projet en pause malgré tout, ce fichier n'aura pas menti.

`supabase/tests/P2_lecture_anonyme_niveaux.sql` prouve la prémisse au lieu de
l'affirmer : `anon` lit les niveaux ouverts, jamais un niveau fermé, n'écrit
rien, et ne sait lire ni `public.children` ni `public.parents`. Il épingle aussi
les **cinq colonnes exactes** de la table : le jour où une sixième s'ajoute, le
test tombe et oblige à relire la lecture quotidienne avant qu'elle ne parte.

### 5. Ce qui écrit dans cette base est recensé, et `fumee` reste

`docs/ecrivains-automatiques.md` recense tout ce qui écrit sans qu'un humain le
décide, avec pour chacun ce qu'il crée, comment il le nomme, le retrouve et
l'efface — et ce qui reste exposé.

`fumee` **reste** : c'est la seule preuve que le site **déployé** fonctionne
vraiment, et cette preuve vaut plus cher une fois qu'il y a des utilisateurs.
Trois resserrages :

1. l'adresse éphémère porte seize chiffres hexadécimaux tirés au hasard. Un
   identifiant d'exécution GitHub s'incrémente, donc l'ancienne adresse se
   devinait : quelqu'un qui l'aurait inscrite d'avance aurait fait échouer la
   création, après quoi le nettoyage — qui cherche alors par adresse — aurait
   trouvé **son** compte et l'aurait effacé ;
2. avant tout `DELETE`, la forme de l'adresse est exigée, **et la fiche du
   compte est relue** et son adresse comparée. Jusqu'ici un identifiant connu
   partait directement à la suppression : une valeur erronée aurait emporté un
   parent **en cascade**, avec ses enfants et tout leur travail. L'adresse
   trouvée n'est jamais affichée — elle peut être celle d'une vraie famille ;
3. la réponse de la recherche par adresse n'est plus journalisée, même en
   échec : sur cette base, une liste de comptes, ce sont des familles.

## Ce qui reste exposé, et qui n'est pas réparé ici

Un ADR qui n'énumère que ses protections ment par omission.

- **Les migrations arrivent chez les familles sans répétition.** Il n'y a pas de
  base d'essai. Les barrières restantes — revue, pgTAP sur une base locale,
  refus de `migrate` en cas de désaccord — sont réelles, et aucune n'est une
  répétition générale.
- **Le garde-fou des marches de recette ne protège plus la production**, parce
  que la production est la recette. Il n'a pas été affaibli — il refuse toujours
  tout hôte qui n'est pas exactement celui attendu, et son test passe inchangé —
  mais ce qu'il gardait n'existe plus. Lancer `scripts/recette-ios.sh` crée
  désormais un compte parent dans la base des familles.
- **`SUPABASE_ACCESS_TOKEN` vit au niveau du dépôt** et sait révéler la clé
  secrète. Tout workflow de ce dépôt qui le nomme peut lire la base des familles
  en entier. C'est la plus grande surface de ce dépôt, et elle n'est tenue que
  par la revue des pull requests.
- **La sauvegarde n'est pas hors site**, et peut perdre jusqu'à 24 h. Les deux
  sont écrits dans le script, dans sa documentation, et ici.
- **Les fichiers du stockage ne sont pas sauvegardés** : un export SQL porte les
  lignes de `storage.objects`, pas les octets des fichiers.
- **Rien ne garantit l'absence de mise en pause** à part un abonnement.

## Ce qu'on a écarté, et pourquoi

**Un second projet Supabase.** C'est la bonne architecture, et elle n'a pas été
retenue : pas de budget. Ce n'est pas un oubli à corriger — qu'une session
suivante ne « répare » pas la table des cibles en croyant bien faire.

**Un groupe de concurrence qui nommerait la base en dur.** Techniquement, écrire
la référence du projet dans la clé `concurrency` ferait découler le verrou de la
base. Rejeté : c'est exactement la désignation en dur que le lot P1 a retirée de
ce fichier, et le contrôle (a) du test de forme la refuserait. Une constante qui
ne prétend désigner aucune cible, plus un test qui exige qu'elle corresponde à
ce que la table déclare, dit la même chose sans rien écrire en dur.

**Sauvegarder dans le dépôt, même privé.** Deux raisons séparées, et chacune
suffirait : le dépôt est public, et l'historique Git rend un effacement
impossible. Un parent qui demande la suppression de ses données a le droit de
l'obtenir.

**Supprimer `fumee`, ou les marches de recette.** `fumee` est bref, borné, et
c'est la seule preuve du site en ligne : le supprimer coûterait plus cher qu'il
ne rapporte. Les trois marches de recette, elles, pourraient tourner contre une
base locale — ce qui retirerait d'un coup toute écriture automatique chez les
familles en dehors de `migrate` et `fumee`. Elles ne prouveraient alors plus
rien du vrai backend : ni les politiques telles qu'elles sont déployées, ni les
migrations telles qu'elles ont réellement été appliquées. **La question est
posée à Ibrahima dans `docs/ecrivains-automatiques.md`, pas tranchée ici** :
refaire trois marches qui marchent, sur la foi du seul avis d'un agent, serait
la mauvaise façon de le décider.

**Fermer `production` en laissant ses champs vides.** C'était l'état du lot P1,
et il avait un sens tant qu'un second projet était attendu. Le garder
reviendrait à décrire une architecture qui n'existe pas, et le vide se lit
comme un oubli.

## Conséquences

- **`production` est déployable**, et son déploiement ne met rien « de plus » en
  ligne que la dernière fusion. Ce qu'il prouve : que l'environnement est bien
  rempli et que l'approbation est armée. Son intérêt durable est le jour où une
  seconde base existera.
- **La mise en ligne a lieu à chaque fusion dans `main`**, et
  `docs/mise-en-production.md` s'ouvre sur cette phrase. Ce fichier a été
  **entièrement réécrit** : il décrivait la création d'un second projet, ce qui
  est devenu faux, et un document faux sur une mise en ligne est pire que pas de
  document.
- Trois documents nouveaux :
  [sauvegarde.md](../sauvegarde.md),
  [ecrivains-automatiques.md](../ecrivains-automatiques.md), et le brief recopié
  [brief-p2-une-seule-base.md](../brief-p2-une-seule-base.md).
- Deux contrôles mécaniques de plus en CI, sans dépendance : le double sens du
  verrou de concurrence et l'accord de `base_partagee_avec`
  (`forme-des-workflows.test.sh`), et les seize cas de
  `scripts/sauvegarde-base.test.sh`.
- Une variable d'environnement GitHub à poser, `SUPABASE_PUBLISHABLE_KEY` dans
  `recette` : ce n'est pas un secret, c'est la clé que le site sert déjà à
  chaque visiteur.
- Ce que cet ADR **ne fait pas**, et qui reste à Ibrahima : créer les deux
  environnements GitHub, poser cette variable, mettre le mot de passe de la base
  dans le Trousseau et charger l'agent `launchd` de la sauvegarde. Aucun agent
  ne crée rien chez un tiers, n'installe de `launchd`, ni ne voit, tape ou
  stocke un identifiant.

## Voir aussi

- [ADR 0089](0089-la-cible-du-deploiement-est-nommee-et-verifiee.md) — la cible
  du déploiement est nommée, déclarée et vérifiée. Cet ADR-ci en modifie **un**
  point : le groupe de concurrence.
- [ADR 0064](0064-seul-le-deploiement-ecrit-dans-la-recette.md) — seul le
  déploiement écrit dans la base, après fusion dans `main`.
- [ADR 0065](0065-le-compte-de-fumee-est-ephemere.md) — le compte de fumée est
  éphémère.
- [ADR 0066](0066-les-recettes-ios-ont-un-compte-ephemere.md) — les marches de
  recette et leur garde-fou, dont la portée a changé sans qu'une ligne en bouge.
