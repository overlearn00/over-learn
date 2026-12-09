# Brief du lot J — l'avatar des cartes vient de la base

> **Ce brief a été rédigé par Claude** (session de tête du 2026-12-09), et non par
> Ibrahima. Il est recopié ici **verbatim**, avant tout code, pour qu'on sache
> plus tard ce qui avait été demandé. La proposition d'origine, elle, vient d'I5
> et vit dans `docs/ios/logique-a-deplacer.md`, § « PR J ».

---

Lot J — l'avatar des cartes vient de la base. Recopie ce brief dans `docs/brief-j-avatar-cartes.md` en indiquant en tête qu'il est rédigé par Claude, avant de coder.

**Le défaut.** Dans l'espace parent, les cartes qui présentent chaque enfant sont muettes : elles ne montrent pas son avatar. La cause est écrite dans `docs/ios/parite.md`, section « Écarts assumés, qui restent », point 2 : la fonction `public.children_for_device` ne rend pas l'avatar. Le défaut touche **les deux clients natifs à la fois**, parce qu'ils lisent tous deux cette fonction. Un enfant qui a passé du temps à composer son avatar ne le retrouve pas là où son parent le regarde.

**Ce que tu livres.** La base rend l'avatar avec la carte, et les deux natifs n'ont rien à recalculer.

1. **Lis d'abord, ne devine pas.** Ouvre `public.children_for_device` et les migrations de l'avatar (cherche `set_child_avatar` et la table qui porte les pièces portées). Regarde ensuite comment l'écran d'avatar de l'enfant obtient ces pièces aujourd'hui, côté web (`apps/web`) et côté iOS (`apps/ios/OverlearnKit`). Tu sauras alors quelle forme exacte la carte doit recevoir.
2. **Une migration** qui enrichit `children_for_device` — ou une fonction voisine si tu démontres qu'enrichir celle-ci casserait un appelant. Écris ton choix et sa raison dans l'en-tête de la migration, comme le fait le lot H. Mon critère reste le même : un client ne doit pas faire deux appels pour afficher un écran.
3. **La forme doit être celle que les clients dessinent déjà** : des clés de pièces (`shape_key`) et des clés de couleur, jamais une couleur en dur ni une URL d'image. La géométrie est dessinée par chaque client à partir de ces clés — c'est l'ADR 0051, et le garde-fou `scripts/check-avatar-shapes.mjs` vérifie que les trois clients savent dessiner les mêmes pièces.
4. **Un enfant sans avatar doit rendre un `null` propre, pas une erreur.** C'est le cas le plus fréquent au premier lancement, et une carte doit savoir l'afficher.
5. **Un test pgTAP**, sur le modèle de `supabase/tests/H1_resource_detail.sql` : il tente l'accès interdit et vérifie qu'il échoue — un parent ne doit jamais voir l'avatar de l'enfant d'un autre parent — et il couvre le cas sans avatar.
6. **Le web consomme la nouvelle forme** si son espace parent affiche ces cartes. Vérifie-le ; s'il ne les affiche pas, dis-le et n'y touche pas.

**Ce que J ne fait pas :** il ne touche ni `apps/ios` ni `apps/android`. Les deux natifs afficheront l'avatar dans des lots à eux, une fois que la base le leur donne. Un lot qui change la base et trois clients à la fois est impossible à auditer.

**Une question à instruire, sans la corriger.** La fonction `public.record_avatar_reply` n'est appelée par personne — ni par le web, ni par iOS (point 5 du même relevé de parité). Cherche si c'est une fonction morte ou une fonctionnalité oubliée, et **écris ta conclusion dans la PR**. Ne supprime rien et n'ajoute aucun appel : c'est une décision, pas un correctif.

**Trois leçons de la journée, que je te transmets parce qu'elles ont coûté cher :**

- **Un vert ne prouve rien par lui-même.** Un test de décodage a été vert tout en encodant la forme supposée au lieu de la forme réelle rendue par SQL — l'écran était entièrement cassé en recette. Compare les clés que tu renvoies à ce que le client attend, caractère par caractère.
- **Éprouve l'interdit, pas l'impossible.** Un test du lot H voulait construire un état que la base empêche à l'écriture ; la bonne réponse n'était pas de contourner le déclencheur, mais de trouver le chemin par lequel l'état survient vraiment.
- **Passe la PR en « prête » AVANT de pousser**, puis vérifie que l'exécution de CI porte bien le SHA de la tête (`gh run list --json headSha,databaseId`). Une PR marquée prête et poussée dans la même seconde affiche vert avec une exécution **sautée**.

**Fini quand :** la migration et son test pgTAP sont écrits, la CI est verte sur une exécution dont tu as vérifié le SHA, la PR explique le choix d'emplacement et conclut sur `record_avatar_reply`. Rapport final en français, court, listant chaque point non livré avec sa raison.
