# Brief — PR G : « la série se lit par une fonction »

Brief reçu de la session de pilotage le 2026-12-09, recopié ici **verbatim**
avant de coder, comme l'exige `CLAUDE.md`. Il a été envoyé en deux fois : le
périmètre d'abord, puis deux rappels au moment de lancer le lot.

## Le périmètre (message du 2026-12-09)

> **PR G — la fonction SQL de la série.** Le brief est celui que je t'ai déjà
> envoyé, inchangé : une fonction qui **conclut** (quelles questions selon le
> `kind`, ce qui est réglé, ce qui est en cours), une migration horodatée, des
> tests pgTAP qui tentent l'accès interdit, et le web **et** iOS qui basculent
> dessus et ne déduisent plus rien.

## Les deux rappels, parce que c'est le premier lot de cette session qui touche la base

> - **tu n'appliques pas la migration.** Pas de `db push`, pas d'éditeur SQL,
>   aucune écriture MCP sur Recette. Tu pousses le fichier ; après fusion, c'est
>   le workflow de déploiement qui l'applique (ADR 0064). Une migration appliquée
>   à la main casse le déploiement suivant — c'est arrivé.
> - **`set search_path = ''` et noms qualifiés** sur toute fonction
>   `SECURITY DEFINER`, et **jamais `now()`** : `app_now(parent_id)` si le temps
>   entre en jeu.

> Côté Android, A2 est fusionnée et A3 est **découpé** : la partie sans série
> (accueil enfant, choix de matière, aide, sortie du mode enfant) part
> maintenant, la partie lecteur attend ta fonction. Donc ton lot débloque
> directement l'autre session — c'est la raison pour laquelle il passe avant I4.

> Tu pousses, CI verte, rapport, **tu t'arrêtes**. J'audite, je fusionne, je
> vérifie que `migrate` a bien appliqué la migration sur Recette, et **I4
> (lecture) suit**.

## Le périmètre détaillé, écrit par la session iOS avant le lot

Il vit dans `docs/ios/logique-a-deplacer.md`, section « PR G », rédigé pendant
le lot A de la phase I3 : forme de retour attendue, les quatre épreuves pgTAP
nommées, et la raison de l'ordre (« avant Android, et non avant I4 »).

## Ce que le lot a livré, et l'écart assumé

Un seul écart avec le rappel ci-dessus, et il est argumenté dans la migration
elle-même : la **fenêtre de publication** se lit avec `now()` et non
`app_now(parent_id)`. La règle 3 porte sur le temps de la FAMILLE (séries,
badges, abonnement) ; `publish_at` est le temps d'Aïda, et il est global. Les
trois endroits qui lisaient déjà cette fenêtre disent la même chose — les
politiques RLS, le commentaire de `PUBLISH_WINDOW` dans `apps/web/lib/content.ts`
et la passerelle iOS. Prendre `app_now` ici aurait rendu une fonction
`security definer` **plus permissive que la RLS qu'elle contourne**. L'exception
est déclarée dans `scripts/check-no-hardcoded.mjs` avec sa raison, à côté des
cinq qui existaient déjà pour le même motif.
