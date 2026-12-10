# Brief — pointage des 82 entrées ouvertes de `TACHES.md`

> **Ce brief a été rédigé par Claude, et non par Ibrahima.** Il a été écrit par
> la session de tête le 2026-12-10, après avoir constaté que deux des trois
> entrées ouvertes qu'elle vérifiait étaient déjà corrigées sans avoir été
> cochées. Il est recopié ici VERBATIM, avant la moindre modification de
> `TACHES.md`, pour qu'on sache plus tard ce qui avait été demandé.

---

Reprends les 82 entrées ouvertes de `TACHES.md` une par une, contre le code réel, et coche celles qui sont faites.

## Pourquoi ce lot existe

J'ai vérifié trois entrées ouvertes présentées comme bloquantes. Deux étaient déjà corrigées sans avoir été cochées :

- **« Fuite de brouillons en mode enfant pour l'équipe »** — l'entrée dit que `listExercises` ne filtre pas sur `status`. Faux aujourd'hui : `apps/web/lib/content.ts:253` porte `.eq('status', PUBLISHED)`. **À cocher.**
- **« Un exercice refusé par la base arrête la série d'un enfant »** — l'entrée demande de sauter la question. Fait, et mieux que demandé : la règle est passée en base avec `p_skip_if_unpublished` (migration `20261129110000_skip_unpublished_and_level_from_child.sql`), donc elle ne vit plus dans le client. **À cocher.**
- **« Une seule source pour la limite d'enfants »** — je n'ai pas pu trancher : le repli SQL vaut 6 (`app_setting_int('max_children_per_account', 6)`), mais la valeur réellement posée dans `app_settings` ne se lit qu'en base. **À classer « invérifiable ici ».**

Ces trois-là te servent d'étalon : voilà le niveau de preuve attendu.

## La méthode, et elle n'est pas négociable

Pour chaque entrée ouverte, rends **un seul** de ces trois verdicts, avec sa preuve :

1. **FAIT** — preuve obligatoire : un `fichier:ligne`, une migration nommée, un test qui le couvre. Sans preuve citable, ce n'est pas « fait ».
2. **OUVERT** — dis en une ligne ce qui manque encore, vérifié dans le code et non recopié de l'entrée. Une entrée peut être partiellement faite : dis alors ce qui reste.
3. **INVÉRIFIABLE ICI** — l'entrée demande de lire la base de Recette, un tableau de bord tiers (Vercel, Stripe, Brevo, Supabase), ou une action d'Ibrahima. **Ne coche jamais une de celles-là**, et regroupe-les : elles forment sa liste à lui.

**Dans le doute, laisse OUVERT.** Une entrée cochée à tort est bien pire qu'une entrée ouverte à tort : la première fait oublier un défaut, la seconde fait seulement perdre une relecture.

## Ce que tu modifies, et comment

Dans `TACHES.md` uniquement :

- passe `- [ ]` en `- [x]` pour les entrées FAIT, en ajoutant **à la fin de l'entrée** une ligne courte : `— vérifié le 2026-12-10 : <preuve>`, où la preuve est le `fichier:ligne` ou la migration. Ne réécris pas le texte de l'entrée : on doit pouvoir lire ce qui avait été demandé ;
- laisse les entrées OUVERT intactes, **sauf** si ce qui reste a changé : ajoute alors une ligne `— au 2026-12-10, il reste : …` ;
- marque les INVÉRIFIABLE ICI d'une ligne `— demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt`.

Tu ne modifies **aucun autre fichier**. Si tu trouves un défaut réel en chemin, tu ne le corriges pas : tu l'écris dans ta PR, et il deviendra un lot. Ce lot pointe, il ne répare pas.

## Les pièges, nommés

- **Une entrée peut avoir été résolue autrement que demandé.** L'exemple du saut d'exercice le montre : l'entrée demandait du TypeScript, la base l'a repris. C'est « fait », et mieux. Juge le problème, pas la solution proposée.
- **Une entrée peut avoir été résolue à moitié.** Dis-le, ne coche pas.
- **Plusieurs entrées peuvent décrire le même défaut** à des dates différentes. Signale les doublons dans ta PR plutôt que de les cocher séparément.
- **Certaines entrées sont des décisions** (Aïda, Ibrahima), pas du code. Elles ne se cochent que si la décision a été prise et écrite quelque part — un ADR, une entrée de `TACHES.md`. Sinon, elles sont INVÉRIFIABLE ICI.
- **Ne lis jamais la base de Recette**, par aucun moyen : ni MCP, ni `psql`, ni clé. Les migrations dans `supabase/migrations/` et les tests pgTAP dans `supabase/tests/` sont ta source pour tout ce qui concerne la base.
- **Ne lance ni compilation, ni émulateur, ni simulateur, ni `supabase start`.** Lire le code suffit, et la machine est partagée.

## Ce que ta PR doit contenir

Un corps qui donne **les trois comptes** — combien de FAIT, d'OUVERT, d'INVÉRIFIABLE — puis :

- la liste des entrées cochées, avec leur preuve en une ligne chacune ;
- **les défauts réels que tu as trouvés en chemin** et qui ne figuraient nulle part : ce sont eux qui justifient le lot autant que les cases cochées ;
- les doublons repérés ;
- ce que tu n'as pas pu trancher, et pourquoi.

## Pour finir

Recopie ce brief VERBATIM dans `docs/brief-pointage-taches.md`, en notant en tête qu'il a été rédigé par Claude et non par Ibrahima.

Une PR, titre en anglais, portée courte. Ne fusionne pas : la session de tête audite et fusionne. Et dis dans ton rapport final, en français, tout ce que tu n'as pas pu faire, avec la raison.
