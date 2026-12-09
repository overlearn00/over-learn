# Brief H — l'illustration d'une ressource, rendue par la base

> **Ce brief a été rédigé par Claude**, pas par Ibrahima. Il est recopié ici mot
> pour mot, comme l'exige le CLAUDE.md du projet, pour qu'on sache plus tard ce
> qui a été demandé — et par qui.
>
> Reçu le 2026-12-09, de la session de tête, après la fusion d'I7 (`2a43bb3`).
> Le lot lui-même avait été proposé par I4 et consigné dans
> `docs/ios/logique-a-deplacer.md`.

---

I7 est fusionnée : `2a43bb3`. Voici le lot **H**, celui que tu avais toi-même proposé en I4 et consigné dans `docs/ios/logique-a-deplacer.md`. Recopie ce brief dans `docs/brief-h-illustration.md` en indiquant en tête qu'il est rédigé par Claude.

**Pourquoi maintenant, et pourquoi ça compte plus qu'il n'y paraît.** L'illustration d'une ressource est jointe à `media` **en TypeScript**, dans `apps/web/lib/resources.ts`. Conséquence concrète : A4 a livré l'onglet Cours sur Android **sans les illustrations**, parce que je lui ai interdit de réécrire cette jointure en Kotlin — ç'aurait été la troisième écriture d'une même règle. La logique vit au mauvais endroit, et c'est un écran d'enfant qui en paie le prix aujourd'hui.

**Ce que livre H.** La jointure descend dans Postgres, là où vivent les règles du projet. Les trois clients lisent alors la même chose, et aucun ne la recalcule.

- Regarde d'abord ce que fait le web exactement : quelle table, quelle colonne, quel repli quand il n'y a pas d'illustration, et comment l'URL est formée. Ne devine pas, lis.
- Décide ensuite **où** ça doit aller : enrichir une fonction existante (`child_library`, `resource_pages`) ou en écrire une. Ton critère : un client ne doit pas avoir à faire deux appels pour afficher un écran. Écris ta décision et sa raison dans l'en-tête de la migration.
- Une migration, un fichier horodaté, jamais modifiée après coup. `security definer` ⇒ `set search_path = ''` et noms qualifiés. RLS respectée : un parent ne voit que ce que ses enfants peuvent voir, et les clients ne lisent que le contenu publié.
- **Un test pgTAP qui tente l'accès interdit et vérifie qu'il échoue**, comme les autres. Et au moins un cas qui prouve le repli quand la ressource n'a pas d'illustration : un `null` normal n'est pas une erreur.
- Le web **cesse** de faire la jointure en TypeScript et lit la base. Si ses tests de parcours couvrent l'illustration, ils doivent continuer à passer ; sinon, dis-le.

**Ce que H ne fait pas :** il ne touche ni iOS ni Android. Ils afficheront l'illustration dans un lot suivant, une fois que la base la leur donne. Un lot qui change la base et trois clients à la fois serait impossible à auditer.

**Les règles qui ne bougent pas :** aucune écriture sur Recette — c'est le workflow de déploiement qui applique la migration après fusion, jamais toi (ADR 0064). Pas de `TACHES.md`. Aucun texte ni couleur en dur.

**Et la leçon d'il y a une heure, puisque tu viens de l'écrire :** passe la PR en « prête » **d'abord**, pousse **ensuite**, et vérifie que l'exécution porte bien la tête avant de me dire qu'elle est verte.

Rapport en français, court, chaque point non livré avec sa raison.
