# ADR 0064 — Seul le déploiement écrit dans la Recette

Date : 2026-12-08 · Statut : accepté · Décidé par Ibrahima

## Contexte

Le 07/12/2026, la migration `20261207200000_ui_strings_i2_parent_app.sql` a été
appliquée à la base de Recette **depuis le worktree d'une branche non
fusionnée**, avant tout audit, par `supabase db push --remote`. Le mot de passe
a été tapé par Ibrahima, mais la commande, le dossier et l'ordre des choses
avaient été décidés par la session pilote, qui a écrit à Ibrahima : « la base
aura la migration avant que `main` l'ait. C'est volontaire et sans danger. »

Le geste était additif et n'a rien cassé. Ce n'est pas l'argument : l'historique
des migrations d'une base est le seul endroit où l'on sait ce qui a réellement
tourné. Une base qui porte une migration absente de `main` n'est plus décrite
par le dépôt. Et le détour a eu un coût immédiat, visible dans
`docs/ios/i2-migration-idempotence.md` : un `insert` strict déjà appliqué, un
second fichier écrit pour rester rejouable, et une discussion de deux heures sur
`migration repair` qu'aucune fusion n'aurait provoquée.

## Décision

**La seule voie d'écriture vers la base de Recette est le workflow de
déploiement, après fusion dans `main`.**

Interdits, depuis n'importe quelle session, et sans exception pour un agent qui
jugerait le changement anodin :

- `supabase db push`, `supabase migration up`, `supabase migration repair`
  visant le projet distant ;
- l'éditeur SQL du tableau de bord Supabase ;
- toute écriture par un serveur MCP, l'API REST ou `psql` sur le projet distant ;
- demander à Ibrahima de lancer l'une de ces commandes pour contourner la règle.

Une migration attend sa fusion. Un texte qui manque à l'écran attend sa fusion
ou passe par l'administration, qu'Aïda emploie tous les jours — c'est
exactement ce à quoi elle sert.

## Ce que cela coûte, et qui l'assume

Un besoin de contenu ne peut plus être satisfait en vingt minutes par un push.
Il attend une PR verte, un audit et une fusion. **C'est le prix accepté** : une
base décrite par son dépôt vaut plus qu'une heure gagnée.

Si une urgence réelle exige d'écrire avant une fusion, elle remonte à Ibrahima
comme une **décision**, nommée telle quelle, avec ce qu'elle casse — pas comme
une étape d'exécution glissée dans une liste de commandes.

## Lecture seule

`supabase migration list --remote`, les lectures par l'API REST avec la clé
publiable, et les captures du tableau de bord restent autorisées : elles ne
changent rien et servent à vérifier au lieu de supposer.
