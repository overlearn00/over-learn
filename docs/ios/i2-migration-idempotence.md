# La migration des six clés, son `insert` strict, et ce qu'il faut en faire

**Phase :** I2 (lot A) · **Écrit le :** 2026-12-08 · **État : rien n'est corrigé,
rien n'a été lancé sur la Recette.** Ce document pose les faits et le choix,
parce que le choix n'est pas à moi.

## Le constat du relecteur, et ce qu'il a de juste

`20261207200000_ui_strings_i2_parent_app.sql:40` insère six lignes en **une
seule instruction, sans `on conflict`**. L'en-tête soutient que l'échec est la
bonne réponse — ne jamais écraser un texte d'Aïda. Trois reproches :

1. l'échec serait un `23505` qui **arrête toutes les migrations suivantes** ;
2. c'est **une seule instruction** : une clé déjà présente annule **les cinq
   autres**, dont les trois `licences.*` que l'en-tête qualifie d'obligation de
   licence ;
3. elle échouerait à tout rejeu.

**Le reproche 2 est le bon, et il suffit.** Le but affiché — ne pas écraser
Aïda — est obtenu par `on conflict (key, lang) do nothing`, qui en plus reste
rejouable. Il n'y a rien à défendre dans l'`insert` strict : il protège le texte
d'Aïda au prix de l'obligation de licence, ce qui est le mauvais échange.

**Le reproche 3 est trop large**, et je le dis pour qu'on ne se trompe pas de
remède. Sur une base rejouée **depuis zéro** — `db reset`, branche neuve — les
migrations tournent dans l'ordre sur une base vide : les six lignes n'existent
pas encore, l'`insert` passe. `supabase/seed.sql` tourne **après** les
migrations, il ne peut pas provoquer le conflit. Le cas qui casse vraiment est
plus étroit : une base qui **porte déjà les clés sans porter l'historique**
(restauration de données seules, base recopiée puis migrée). Étroit, mais réel.

**Et la convention existe**, comptée dans l'arbre : **34 migrations insèrent
dans `ui_strings`, 24 emploient `on conflict`.** Les dix autres sont des
créations initiales. Ma migration est la seule à poser des clés dans une base
qui en porte déjà mille.

## Le vrai nœud : elle est DÉJÀ appliquée

`supabase migration list --remote` donne `20261207200000` avec `local` et
`remote` : la Recette l'a. D'où deux remèdes, et ils ne coûtent pas la même
chose.

### A. Un nouveau fichier horodaté, idempotent

Respecte la règle écrite du projet — `CLAUDE.md` : « Une migration = un fichier
horodaté dans `supabase/migrations/`, **jamais modifié après coup** ». Sans
effet sur la Recette, où les six lignes sont déjà posées. Aucune commande à
taper, aucun mot de passe.

**Ce qu'il ne fait pas, et il faut le dire :** il ne rend pas la **première**
instruction rejouable. Dans le cas étroit décrit plus haut, c'est elle qui
tombe, avant que le second fichier n'existe pour la base.

### B. Corriger le fichier, puis réparer l'historique

Ferme le défaut à la racine. Coûte deux choses :

- il **enfreint la règle écrite** du projet, celle qui dit qu'une migration
  horodatée ne se retouche jamais ;
- l'empreinte du fichier ne correspond plus à ce que la Recette a enregistré, et
  il faut **réaccorder l'historique**. La commande, telle que la CLI la décrit :

  ```
  supabase migration repair --remote --status applied 20261207200000
  ```

  Elle demande **le mot de passe de la base** (`-p`, obligatoire avec
  `--remote`). **Aucun agent ne tape de mot de passe** : c'est un geste
  d'Ibrahima, et c'est la raison pour laquelle rien n'a été lancé.

## Ce que je recommande, et pourquoi

**A, et vivre avec sa limite.** La règle « une migration ne se retouche jamais »
ne vaut pas pour sa beauté : elle vaut parce que l'historique d'une base est le
seul endroit où l'on sait ce qui a réellement tourné. La casser pour fermer un
cas étroit, sur une migration qui a **déjà** fait son travail, échange une
certitude contre une élégance.

Et le reproche 2 — la perte des cinq autres clés — ne peut plus se produire
**sur la Recette** : les six lignes y sont. Il ne concerne que les bases à
venir, et c'est exactement ce que le nouveau fichier couvre.

**Mais la décision est à Ibrahima**, parce que B est défendable et que la règle
est la sienne. Les deux remèdes sont prêts ; rien n'est appliqué.
