# Ce qui écrit dans la base, sans qu'un humain le décide

Depuis l'[ADR 0091](adr/0091-une-seule-base-assumee.md), il n'y a **qu'une
base**, et elle portera les familles. Ce document recense **tout ce qui y écrit
sans intervention humaine**, et pour chacun : ce qu'il crée, comment il le
nomme, comment il le retrouve, comment il l'efface — et **ce qui reste exposé**,
sans l'adoucir.

Il est tenu à jour quand un de ces chemins change. Un écrivain automatique qui
n'est dans aucune liste est un écrivain qu'on découvre le jour où il casse
quelque chose.

## Vue d'ensemble

| Écrivain                     | Quand                                | Ce qu'il écrit                                       | Ce qu'il efface       |
| ---------------------------- | ------------------------------------ | ---------------------------------------------------- | --------------------- |
| `migrate` (`deploy.yml`)     | **chaque fusion dans `main`**        | le schéma, les référentiels, les textes              | rien                  |
| `fumee` (`deploy.yml`)       | **chaque fusion dans `main`**        | un compte parent éphémère et son profil              | ce compte, en cascade |
| `scripts/recette-ios.sh`     | à la main, ou en CI (lot iOS)        | un compte parent éphémère et son parcours            | ce compte, en cascade |
| `scripts/recette-android.sh` | à la main, ou `captures-android.yml` | un compte parent éphémère et son parcours            | ce compte, en cascade |
| `scripts/demo-video-ios.sh`  | à la main                            | un compte parent éphémère pour le film               | ce compte, en cascade |
| `captures-web.yml`           | à la demande                         | **rien à distance** — base locale (`supabase start`) | —                     |

Deux choses qu'on croit parfois écrivains et qui ne le sont pas : le job
`deploy` ne parle qu'à Vercel, et `captures-web.yml` monte sa propre base
locale. Et une qu'on oublie : **`migrate` est le plus gros écrivain de tous**.

## 1. `migrate` — le schéma, chez les familles, à chaque fusion

**Ce qu'il crée.** Tout ce que portent les fichiers de `supabase/migrations/` :
tables, politiques RLS, fonctions, et les `insert` de référentiels et de
`ui_strings` que ces migrations contiennent.

**Comment il le nomme et le retrouve.** Par l'historique de migrations de la
base (`supabase_migrations.schema_migrations`) : chaque fichier horodaté n'est
appliqué qu'une fois.

**Comment il l'efface.** Il n'efface rien, et c'est la règle du projet : une
migration n'est jamais modifiée après coup, une correction est une migration de
plus.

**Ce qui reste exposé, et c'est la conséquence centrale de l'ADR 0091.** Il
n'existe aucune base de répétition : **une migration fusionnée s'applique
directement chez les familles**. Une migration qui verrouille une table, qui
réécrit des lignes, ou qui échoue à mi-chemin, le fait sur leurs données. Les
trois barrières qui restent sont la revue de la pull request, les tests pgTAP
qui tournent sur une base locale neuve avant la fusion, et le fait que
`migrate` s'arrête avant d'écrire si l'environnement et `.github/cibles.json`
ne s'accordent pas. Ce sont des barrières réelles, mais aucune n'est une
répétition générale.

## 2. `fumee` — un compte parent éphémère, à chaque fusion

C'est la seule preuve que le site **déployé** fonctionne vraiment, de bout en
bout, avec un vrai compte sur la vraie base. Cette preuve vaut plus cher, pas
moins, maintenant qu'il y a des utilisateurs : il reste donc en place
([ADR 0065](adr/0065-le-compte-de-fumee-est-ephemere.md)).

**Ce qu'il crée.** Un compte parent, confirmé d'office, avec un mot de passe et
un code parental tirés au hasard dans le runner et connus de personne ; puis,
par l'interface du site, un consentement, un code parental et un profil enfant
`[QA]`.

**Comment il le nomme.** `fumee+<exécution>-<tentative>-<16 hex>@example.com`.
Les seize chiffres hexadécimaux tirés au hasard sont du lot P2 : sans eux,
l'adresse se devinait (un identifiant d'exécution GitHub s'incrémente), et
quelqu'un qui aurait inscrit cette adresse d'avance aurait fait échouer la
création — après quoi le nettoyage, qui cherche alors par adresse, aurait trouvé
**son** compte. `example.com` est réservé par la RFC 2606 : personne ne peut y
recevoir de courrier, donc aucune vraie famille ne porte une adresse de cette
forme.

**Comment il le retrouve.** Par son identifiant, écrit dans le journal dès la
création. Si cet identifiant manque — création réussie côté serveur et perdue
côté client, job annulé entre les deux —, il retombe sur l'adresse, qui est
sortie **avant** la création précisément pour ce cas.

**Comment il l'efface.** `DELETE /auth/v1/admin/users/<id>`, dans une étape
`if: always()`, donc même quand le test échoue. `parents.id` référence
`auth.users (id) on delete cascade` : le parent, ses enfants et tout leur
travail partent avec. Trois verrous ajoutés par le lot P2 avant que ce `DELETE`
ne parte :

1. **la forme de l'adresse** est exigée (`fumee+…-<16 hex>@example.com`) ; une
   variable vide, tronquée ou remplacée s'arrête avant le moindre appel ;
2. **la fiche est relue** et son adresse doit être exactement celle attendue.
   Jusqu'ici, un identifiant connu partait directement au `DELETE` : une valeur
   erronée aurait emporté un compte quelconque **en cascade**. L'adresse
   trouvée n'est jamais affichée — si elle ne correspond pas, c'est peut-être
   celle d'une vraie famille ;
3. la recherche par adresse **ne journalise plus la réponse**, même en échec :
   seuls les champs d'erreur de GoTrue sortent.

**Ce qui reste exposé, nommément.**

- Entre la création et la suppression — quelques minutes — la base des familles
  porte **un compte parent de plus**. Un échec du nettoyage le laisse, et le
  journal le dit en rouge avec l'identifiant à supprimer à la main.
- Pendant deux étapes, le runner détient la **clé secrète** du projet, lue à la
  demande par l'API Management. Cette clé contourne la RLS : elle peut tout lire
  et tout écrire dans la base des familles. Elle n'est jamais écrite dans
  `GITHUB_ENV`, donc jamais dans l'environnement de `pnpm fumee` ni de ses
  dépendances, et le runner est une machine jetable détruite à la fin du job.
- Plus large que la clé : le secret `SUPABASE_ACCESS_TOKEN` vit **au niveau du
  dépôt** et sait révéler cette clé à tout moment. Donc **tout workflow de ce
  dépôt qui nomme ce secret peut lire la base des familles en entier.**
  Aujourd'hui trois le nomment (`migrate`, `fumee`, `captures-android`). C'est
  la plus grande surface de ce dépôt, et elle n'est tenue que par la revue des
  pull requests.
- Quand l'identifiant manque, `fumee` appelle `GET /auth/v1/admin/users` — un
  point d'entrée de **liste** — avec la clé secrète. Le filtre porte l'adresse
  entière, désormais imprévisible, donc la réponse ne devrait contenir que ce
  compte ; rien n'en est journalisé, et seules les correspondances exactes sont
  retenues. Il reste que c'est un appel de liste sur la table des comptes des
  familles. GoTrue n'offre pas de « chercher un utilisateur par adresse exacte »
  : c'est cela, ou laisser des comptes orphelins derrière les échecs.

## 3, 4 et 5. Les marches de recette et la vidéo de démonstration

`scripts/recette-ios.sh`, `scripts/recette-android.sh` et
`scripts/demo-video-ios.sh` font tous les trois la même chose, sur un simulateur
ou un émulateur : ils lisent la clé secrète du projet, créent un compte parent
éphémère, jouent un parcours complet dans l'application, photographient les
écrans, puis effacent le compte.

**Comment ils le nomment.** `ios-recette+<horodatage>-<pid>-<16 hex>@example.com`,
`android-recette+…`, `ios-recette+demo-…`. Les seize chiffres au hasard sont du
lot P2, pour la même raison que ci-dessus. Le préfixe compte aussi côté iOS :
`RecetteSignIn.swift` refuse de connecter l'application à une adresse qui ne le
porte pas — même armé, ce chemin ne peut pas rejoindre le compte d'une vraie
famille.

**Comment ils l'effacent.** Comme `fumee` : par identifiant, avec repli sur
l'adresse, dans un `trap`, donc même en cas d'échec. `recette-android.sh` va
plus loin et **vérifie la cascade côté serveur** : après la suppression faite
depuis l'application, l'API d'administration doit répondre « user not found ».

**Ce qui reste exposé, et c'est le point le plus désagréable de ce document.**
Le garde-fou de ces trois marches, `scripts/lib/cible-de-recette.sh`, vérifie
que l'hôte visé est **exactement** celui du projet de recette. Il faisait son
travail : il empêchait de lancer une recette devant la production. **Depuis
l'ADR 0091, la production EST la recette.** Le garde-fou n'est donc plus une
protection contre « écrire chez les familles » : il ne protège plus que contre
un hôte frauduleux — c'est lui qui refusait
`rpqlcqtzoeqyaajoxlrz.supabase.co.exemple-pirate.net` —, et c'est tout ce qu'il
peut faire. Il n'a pas été affaibli ; c'est le monde autour de lui qui a changé.

Concrètement : lancer `bash scripts/recette-ios.sh` crée un compte parent dans
la base des familles et met la clé secrète du projet dans un shell du Mac
d'Ibrahima, le temps de la marche.

`captures-android.yml` fait la même chose depuis un runner, sur demande
explicite (`workflow_dispatch`).

### Une décision qui n'est pas la mienne

Ces trois marches pourraient tourner contre une **base locale**
(`supabase start`), ce qui retirerait d'un coup toute écriture automatique dans
la base des familles en dehors de `migrate` et `fumee`.

Ce que cela coûterait, et c'est pourquoi la décision revient à Ibrahima : elles
ne prouveraient plus rien du **vrai** backend. Une recette iOS contre une base
locale ne voit ni les politiques telles qu'elles sont déployées, ni les
migrations telles qu'elles ont réellement été appliquées, ni la latence du
réseau. Elles deviendraient des tests d'application, pas des recettes.

Ma lecture : `fumee` doit rester tel quel, parce qu'il est bref, qu'il est
borné, et qu'il est la seule preuve du site en ligne. Les trois marches, elles,
sont **longues** (plusieurs minutes de parcours), elles écrivent beaucoup, et
elles tournent à la demande d'un humain — ce sont celles qu'on peut le plus
facilement basculer en local le jour où le nombre de familles rendra l'idée de
« créer un compte chez elles pour faire des captures » franchement
désagréable. Je ne le fais pas dans ce lot : ce serait refaire trois marches
qui marchent, sur la foi de mon seul avis.

## Et ce qui n'écrit rien, pour qu'on cesse de se poser la question

- `captures-web.yml` monte sa propre base avec `supabase start` et écrit
  dedans : rien ne part vers le projet distant.
- Les tests pgTAP (`supabase test db`) tournent sur une base locale neuve, dans
  une transaction annulée à la fin.
- Le travail `Maintien de la base` (`maintien-base.yml`) **lit** — une seule
  requête, avec la clé publiable, sur `public.school_levels`. Il n'écrit rien et
  ne peut rien écrire : `anon` n'a aucun privilège d'écriture, et
  `supabase/tests/P2_lecture_anonyme_niveaux.sql` le lui fait refuser.
- `scripts/sauvegarde-base.sh` **lit** avec `pg_dump`, depuis le Mac.

## Voir aussi

- [ADR 0091](adr/0091-une-seule-base-assumee.md) — une seule base, assumée.
- [ADR 0064](adr/0064-seul-le-deploiement-ecrit-dans-la-recette.md) — seul le
  déploiement écrit, après fusion.
- [ADR 0065](adr/0065-le-compte-de-fumee-est-ephemere.md) — le compte de fumée.
- [ADR 0066](adr/0066-les-recettes-ios-ont-un-compte-ephemere.md) — les marches
  de recette et leur garde-fou.
