# N2 — Compléter le corpus anglais (six clés)

> **Ce brief a été rédigé par Claude, pas par Ibrahima.** Il a été produit par la
> session de tête à partir du pointage de `TACHES.md` du 2026-12-10, puis transmis
> verbatim à la session de lot. Il est recopié ici tel quel, sans retouche, pour
> qu'on sache plus tard ce qui a été demandé — et par qui.

## Brief, verbatim

Six clés sur 1 111 n'ont pas d'anglais. Complète-les.

### Les six, nommées

```
billing.ios.readOnly
licences.title
licences.intro
licences.menu
staff.onWeb.title
staff.onWeb.body
```

Elles viennent d'un pointage fait cette nuit, qui a recompté l'entrée « plusieurs chaînes retombent sur le français » et trouvé exactement six manques. Commence par **vérifier ce compte toi-même** dans les migrations : si tu en trouves d'autres, traite-les aussi et dis-le. Si tu en trouves moins, dis-le aussi — un relevé périmé est précisément ce que ce lot corrige ailleurs.

### Ce que je te demande

**Une migration** qui ajoute la valeur `en` à ces clés, sans toucher au français. Un fichier horodaté, jamais un fichier existant modifié.

**Des traductions qui tiennent.** Ce ne sont pas des textes pédagogiques, ce sont des textes d'interface — mais trois d'entre eux parlent de sujets où un mot approximatif ment :

- `billing.ios.readOnly` concerne l'abonnement vu depuis iOS. Les règles d'Apple imposent ce que l'application peut dire d'un paiement fait ailleurs ; un texte anglais maladroit ici est lu par un examinateur d'Apple. Regarde le français existant et reste strictement dans ce qu'il dit, sans rien ajouter ni retirer.
- `licences.*` parle de licences de contenu — attribution de sources. Une traduction qui change le sens d'une attribution est un problème juridique, pas un problème de style.
- `staff.onWeb.*` s'adresse à l'équipe, pas aux familles.

Pour chacune : **lis le français en base** (dans les migrations), traduis ce qu'il dit, et **n'invente aucun contenu nouveau**. Si un français est lui-même ambigu, ne tranche pas : pose la valeur anglaise la plus littérale et signale l'ambiguïté dans ta PR, pour Aïda.

**Rappelle dans ta PR qu'Aïda peut tout changer depuis l'administration**, sans migration et sans déploiement. Si ce n'était pas vrai pour ces six clés, c'est un défaut : dis-le.

### Les pièges, nommés

- **Le corpus emploie des apostrophes droites** (`'`). Un sélecteur écrit avec `’` ne trouvera rien, et tu conclurais à tort qu'une clé est absente.
- **`fallback.fr.json` ne s'édite pas à la main.** Ces clés sont anglaises, donc il ne devrait pas bouger ; si `pnpm i18n:pull` le modifie, c'est un signal, pas une formalité : comprends pourquoi avant de committer.
- **N'écris pas dans la base.** Ta migration sera appliquée par le workflow de déploiement après fusion, pas par toi.
- **Une autre session peut ajouter des clés `ui_strings` après toi** pour l'export de l'administration. Annonce dans ta PR l'horodatage de ton fichier de migration, pour qu'on voie l'ordre.

### Comment tu prouves que c'est fait

- **montre les six valeurs françaises que tu as traduites**, en regard de tes valeurs anglaises, dans le corps de la PR : c'est la seule façon pour moi de juger une traduction sans relire toute la migration ;
- **prouve qu'il n'en reste aucune** : la même requête de recensement qui en trouvait six doit en trouver zéro après ta migration, et montre-la tourner dans les deux sens ;
- un test, pgTAP ou autre, qui **échouerait si une clé repassait sans anglais** — et montre-le échouer avant de le faire passer ;
- `pnpm guards`, `pnpm lint`, `pnpm typecheck`, les tests, chacun nommé avec son résultat.

### Pour finir

Recopie ce brief VERBATIM dans `docs/brief-n2-corpus-anglais.md`, en notant en tête qu'il a été rédigé par Claude et non par Ibrahima.

N'écris pas dans `TACHES.md` : la session de tête le tient. Ne fusionne pas. Et dis dans ton rapport, en français, tout ce que tu n'as pas pu faire, avec la raison.

## Contexte transmis avec le brief, verbatim

Over'Learn est une application éducative pour élèves français (CP à Terminale), en français, anglais et mathématiques. V1 web d'abord (Next.js sur Vercel), puis iOS natif (SwiftUI) et Android natif (Compose). Backend unique : Supabase (Postgres + Auth + Storage + Edge Functions), région EU, projet nommé « Recette ». Un compte parent possède un ou plusieurs profils enfants ; les enfants n'ont pas de compte.

Le contenu est géré par Aïda, qui n'est pas développeuse, depuis l'administration. Donc : rien qui exige une migration ou un déploiement pour corriger un texte. Ce lot pose des valeurs initiales en base ; Aïda doit pouvoir les changer ensuite depuis l'administration, sans développeur et sans déploiement. Dis-le dans ta PR, c'est la garantie qui rend ce lot acceptable.

Règles non négociables du projet :

- **Aucun texte d'interface dans le code.** Tout vient de la table `ui_strings` (`key` → texte par langue). Les champs traduisibles en base sont des **JSONB par langue** (`{"fr": "...", "en": "..."}`), `fr` obligatoire. Langue par défaut `fr` ; traduction manquante → repli `fr`, jamais la clé brute à l'écran.
- Le repli français `packages/i18n/fallback.fr.json` est **généré depuis la base** par `pnpm i18n:pull`, **jamais édité à la main**. La CI échoue sur son drift.
- **RTL** (arabe plus tard) : propriétés logiques CSS uniquement. Jamais `left` / `right`.
- **Aucune couleur en dur, aucun `px` arbitraire.** Source unique : `packages/design-tokens/tokens.json`.
- **Jamais `now()` dans la logique métier** : `app_now(parent_id)`.
- **RLS activée sur chaque table, deny par défaut**, référentiels compris. Les clients ne lisent que le contenu `published`. Toute fonction `SECURITY DEFINER` : `set search_path = ''` + noms qualifiés (`public.x`).
- **Une migration = un fichier horodaté dans `supabase/migrations/`**, jamais modifié après coup. **Seul le workflow de déploiement écrit dans la base de Recette, après fusion dans `main`** : aucun `db push`, aucun éditeur SQL, aucune écriture MCP ou REST sur le projet distant, depuis aucune session. C'est une règle écrite après un incident ; elle n'a pas d'exception.
- **La clé `service_role` ne quitte jamais le serveur. Aucun agent ne lit ni ne stocke un identifiant**, dans aucun fichier.
- **Tout passe par une pull request.** Aucune poussée directe sur `main`.
- Tests de sécurité en **pgTAP** : ils tentent l'accès interdit et vérifient l'échec.
- Le corpus `ui_strings` emploie des **apostrophes droites** (`'`), pas des apostrophes typographiques : un sélecteur typographique ne trouve rien.
- Commits en anglais, impératif, portée courte (`feat(i18n): ...`), terminés par `Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>`. Corps de PR terminés par `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.
- Rapport final en français, listant chaque point du brief non livré avec sa raison.

La machine est un Mac de 16 Go partagé avec un autre projet qui compile du natif. Environ 43 Go libres, mémoire à 30 % libre. N'ouvre ni émulateur, ni simulateur, ni Docker, ni `supabase start`. Deux autres sessions travaillent en parallèle : l'une sur l'export de l'administration (elle pourrait ajouter des clés `ui_strings` après toi), l'autre sur un audit en lecture seule.

## Message complémentaire de la session de tête, verbatim

> Reçu après la première pull request, le 2026-12-10. Rédigé par Claude (session
> de tête « Over'Learn project lead orchestration »), pas par Ibrahima.

**Une septième clé à traiter dans ta migration : `error.offline`, et son cas est différent des six autres.**

Elle ne manque pas en anglais : **elle n'existe pas du tout** dans `ui_strings`. Elle est nommée au § 5 de `docs/ios/depot-app-store.md`, qui dit qu'elle relève d'Aïda seule.

Pourquoi elle compte, et pourquoi elle arrive chez toi : cette nuit, un lot a rendu la lecture des textes capable de survivre à une base injoignable — le site sert désormais le français embarqué au lieu de répondre 500. Mais **l'écran n'a aucun texte pour dire à l'utilisateur qu'il est hors ligne**, parce que la clé qui le dirait n'existe pas. Un repli qui fonctionne sans pouvoir s'annoncer laisse l'utilisateur devant une page qui a l'air normale et qui est vieille de quelques heures.

Ajoute-la dans la même migration, avec `fr` **et** `en` :

- le français est obligatoire, c'est la règle du schéma ;
- écris un texte qui dit l'état sans accuser l'utilisateur ni promettre un délai, et qui vaut pour un parent comme pour un enfant — cet écran peut apparaître dans les deux modes ;
- **n'invente pas un message d'erreur technique** : ni code, ni nom de table, ni « Supabase ». Un enfant de huit ans peut le lire.

Deux choses à dire dans ta PR :

1. **que c'est Aïda qui tranchera le texte final** depuis l'administration, et que ta valeur est une valeur initiale — pas une décision de produit ;
2. **qui doit afficher cette clé, et où**. Toi tu poses la clé ; tu ne câbles pas l'écran. Si tu vois que personne ne la lit encore, dis-le clairement : ce sera un lot, et il faut qu'il soit écrit noir sur blanc, sinon on aura une clé en base que rien n'affiche et on croira le problème réglé.

Le reste de ton brief ne change pas. Dans ta preuve de recensement, compte-la à part : six clés sans anglais, **plus une clé absente**. Deux problèmes différents, deux preuves différentes.
