# Brief P2 — une seule base, assumée et protégée

> **Ce brief a été rédigé par Claude, pas par Ibrahima.** Il a été écrit par la
> session de tête à partir de la décision d'Ibrahima — « une seule base
> Supabase, pas de budget pour une seconde tant que le produit n'est pas
> rentable », et « les sauvegardes sur mon Mac, pas sur GitHub » — puis donné
> tel quel à la session de lot. Il est recopié ici **verbatim**, conformément
> au CLAUDE.md : sans cela, on ne sait plus ce qui a été demandé.
>
> Recopié le 2026-12-22.

---

Lot P2 : assumer qu'il n'y a qu'une seule base, et la protéger.

**Avant de coder, recopie ce brief** dans `docs/brief-p2-une-seule-base.md` avec en tête la mention qu'il a été rédigé par Claude et non par Ibrahima, et fais-en ton premier commit.

## 1. Déclarer la cible, sans mentir sur ce qu'elle est

Remplis la cible `production` de `.github/cibles.json` avec **ce projet-ci**. Les deux cibles désignent donc la même base, et c'est exactement ce qu'il faut rendre impossible à ignorer : quelqu'un qui lit ce fichier dans six mois doit comprendre en une ligne que `production` et `recette` sont **la même base**, pas deux. Choisis la forme qui le dit le mieux — un champ qui le déclare, un commentaire dans le document, les deux — et écris-le aussi dans `docs/environnements.md`.

**Un piège technique à ne pas manquer.** `deploy.yml` tire son groupe de concurrence de la cible. Si les deux cibles portent des noms différents mais la même base, deux déploiements peuvent appliquer des migrations **en même temps sur la même base**. Le groupe de concurrence doit donc être dérivé de la **base visée**, pas du nom de la cible. Vérifie-le, corrige-le si besoin, et prouve-le.

**Ne touche pas au garde de P1** et ne l'affaiblis pas : `scripts/lib/cible-de-recette.sh` doit continuer de refuser tout hôte qui n'est pas exactement celui attendu — c'est lui qui refusait `rpqlcqtzoeqyaajoxlrz.supabase.co.exemple-pirate.net`. Son test doit rester vert sans être modifié pour l'être.

**Réécris `docs/mise-en-production.md`.** Il décrit aujourd'hui la création d'un second projet. C'est devenu faux, et un document faux sur une mise en ligne est pire que pas de document.

## 2. Empêcher la mise en pause

Un projet gratuit est mis en pause après **une semaine sans activité**. Le critère officiel est « sufficient user database activity », et il n'est pas détaillé. Un signal documenté : une discussion du dépôt Supabase rapporte un avertissement de mise en pause **malgré 87 appels de maintien quotidiens tous répondus en 200**. Donc : écris le ping, mais **ne promets nulle part qu'il garantit quoi que ce soit** — dis ce qu'on sait, et ce qu'on ne sait pas.

Contraintes :

- un **cron GitHub Actions**, pas un service de plus ;
- une **vraie lecture en base** par PostgREST, pas un appel de santé. `public.school_levels` est lisible sans compte (la politique RLS ne montre que les niveaux actifs) : une lecture anonyme y est une vraie requête SQL et ne rend **aucune donnée personnelle**. Vérifie-le toi-même avant de t'en servir ;
- **jamais la clé secrète** : la clé publiable suffit pour une lecture anonyme. Si tu te surprends à vouloir `service_role` pour un ping, c'est que le ping est mal conçu ;
- le travail ne doit **rien journaliser du contenu** lu ;
- il doit **échouer visiblement** s'il ne lit rien : un ping qui réussit en silence alors que la base dort ne sert à rien.

## 3. La sauvegarde, sur le Mac d'Ibrahima

Écris le script. Il est versionné, mais **c'est Ibrahima qui l'installe et le lance** — un agent n'installe pas d'agent `launchd` sur sa machine, et le CLAUDE.md rappelle qu'un `launchd` cassé occupe une machine toute la nuit.

- un `supabase db dump` complet, **écrit hors du dépôt et hors de tout dossier synchronisé** ;
- une **rotation** : sept quotidiennes, quatre hebdomadaires, le reste effacé. Garder sans limite des exports de données d'enfants est en soi un manquement — écris la rotation comme une règle de conservation, pas comme du ménage de disque ;
- **le mot de passe lu dans le Trousseau à l'exécution** (`security find-generic-password`), jamais dans un fichier, jamais dans l'environnement d'un autre processus, jamais connu d'un agent. Le script ne doit pas pouvoir être lancé sans Trousseau ;
- une **barrière qui refuse un chemin de sauvegarde à l'intérieur du dépôt**, plus l'entrée `.gitignore` correspondante : un export de `auth.users` commité dans un dépôt public est le pire accident possible de ce projet ;
- un **fichier `plist` d'exemple** et la commande d'installation, dans la documentation, à exécuter par Ibrahima ;
- le script doit **vérifier que son export n'est pas vide** avant d'effacer la plus ancienne sauvegarde. Une rotation qui tourne sur des fichiers vides détruit la seule copie valable.

Documente les deux limites, sans les adoucir : jusqu'à 24 h de données perdues (le plan gratuit n'a pas de restauration à l'instant près), et une sauvegarde sur le Mac n'est **pas hors site**.

## 4. Trier ce qui écrit dans cette base

Maintenant que des familles réelles y vivront, recense **tout ce qui écrit dans cette base sans intervention humaine** : le compte éphémère que `fumee` crée et efface à chaque fusion, ceux des scripts de recette iOS et Android, ceux des captures. Pour chacun : ce qu'il crée, comment il le nomme, comment il le retrouve, et comment il l'efface.

Mon analyse, à vérifier plutôt qu'à reprendre : `fumee` est **bien bâti** — il retrouve son compte par adresse exacte (`select(.email == $a)`) avant d'effacer, donc il ne supprimera pas un vrai parent. Mais il **liste les comptes du projet avec la clé secrète** quand l'identifiant lui manque, et sur une base de production cette liste, ce sont des familles.

**Ne supprime pas `fumee`** : c'est la seule preuve que le site déployé fonctionne vraiment, et cette preuve vaut plus cher une fois qu'il y a des utilisateurs. Resserre ce qui peut l'être — en particulier qu'une adresse éphémère ne puisse **jamais** entrer en collision avec celle d'un vrai parent — et écris noir sur blanc ce qui reste exposé. Si tu conclus qu'un de ces écrivains automatiques doit disparaître, dis-le avec sa mesure et laisse la décision à la session de tête.

## Limites qui ne se négocient pas

- **Aucune écriture sur la base distante depuis cette session** : pas de `db push`, pas d'éditeur SQL, pas de MCP, pas de REST (ADR 0064). Seul le workflow de déploiement écrit, après fusion dans `main`.
- **Tu ne lis ni n'écris aucun identifiant**, nulle part, même temporairement. Le mot de passe de la base est à Ibrahima seul.
- **Tu n'installes rien sur la machine** : pas d'agent `launchd`, pas de cron local, pas de clé dans le Trousseau.
- **Tout passe par une pull request.** Ne touche pas à `TACHES.md` (la session de tête le tient).
- Toute règle de Supabase que tu cites : **va la lire sur la documentation officielle**, avec sa date de consultation. Ces règles changent.
- Machine : 118 Go libres, c'est confortable. Ne lance ni émulateur ni simulateur (une autre session en a un).

**Conventions** : commits en anglais, impératif, portée courte (`feat(deploy): ...`), chaque message terminé par `Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>`. Description de PR terminée par `🤖 Generated with [Claude Code](https://claude.com/claude-code)`. Un ADR pour la décision « une seule base, assumée » : prends le **0091**.

**Rapport final en français**, listant chaque point non livré avec sa raison. Ouvre la PR et donne-moi son numéro : je l'audite, et c'est moi qui fusionne.

---

## Contexte donné avec le brief (également verbatim)

Over'Learn est une application éducative pour familles françaises (élèves du CP à la Terminale). Trois clients — `apps/web` (Next.js sur Vercel), `apps/ios` (SwiftUI), `apps/android` (Compose) — et un backend unique : Supabase en région EU. Un compte parent possède des profils enfants ; les enfants n'ont pas de compte. Les données d'enfant collectées sont le prénom et le niveau scolaire, rien d'autre. Aucun analytics, aucune publicité, aucun traceur. Monorepo pnpm + Turborepo, TypeScript strict.

Lis `CLAUDE.md` à la racine avant toute chose, puis `docs/adr/0064-*`, `docs/adr/0089-*`, `docs/environnements.md` et `docs/mise-en-production.md`.

**La décision qui commande tout ce lot, et qui est celle d'Ibrahima, pas la tienne.** Le projet a UNE seule base Supabase (`rpqlcqtzoeqyaajoxlrz`, `eu-west-3`, **plan gratuit**), et il n'y en aura pas d'autre : pas de budget tant que le produit n'est pas rentable. Cette base est aujourd'hui déclarée comme la Recette dans `.github/cibles.json` ; elle servira aussi de production. Je lui ai exposé les conséquences — migrations appliquées directement chez les familles, comptes éphémères créés dans la même base, pas de sauvegarde automatique sur le plan gratuit, mise en pause après une semaine d'inactivité — et il a tranché en connaissance de cause. **Ne rediscute pas cette décision, et n'écris nulle part qu'il faudrait un second projet** : écris ce qui est vrai de l'architecture telle qu'elle est.

Pour les sauvegardes, il a choisi son Mac. **Pas GitHub** : le dépôt `overlearn00/over-learn` est **public** (vérifié), un export contient `auth.users` — adresses des parents, empreintes de mots de passe — et les prénoms des enfants ; et même en dépôt privé, l'historique git rendrait impossible l'effacement qu'un parent peut demander. Son Mac a FileVault actif et son Bureau n'est pas synchronisé iCloud.

Le lot P1 (PR #115, ADR 0089) vient de poser la notion de cible de déploiement : `.github/cibles.json`, un travail `cible` dans `deploy.yml` qui refuse une cible incomplète, `scripts/lib/cible-de-recette.sh` et son test. La cible `production` y est déclarée avec ses trois champs **vides**, ce qui bloque aujourd'hui tout déploiement vers elle. C'est ce vide que ton lot remplit — honnêtement.
