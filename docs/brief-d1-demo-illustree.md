# Brief D1 — une ressource de lecture illustrée de démonstration

> **Qui a écrit ce brief.** Il a été **rédigé par Claude** (session de tête),
> sur la décision d'Ibrahima du **2026-12-10**, et transmis tel quel à la
> session qui a réalisé le lot. Il est recopié ici **verbatim**, comme l'exige
> `CLAUDE.md` : sans cela, on ne sait plus ce qui a été demandé.
>
> **La donnée produite est PROVISOIRE.** Elle existe pour qu'un écran puisse
> être vu avant qu'Aïda ait du contenu illustré, et elle est **destinée à être
> remplacée**. La façon de la retirer est écrite dans la migration
> `supabase/migrations/20261211030000_demo_illustrated_resources.sql` et dans
> `docs/retrait/retrait-demo-illustree.sql`.

---

## Contexte transmis à la session

Over'Learn est une application éducative pour élèves français (CP à Terminale), en français, anglais et mathématiques. V1 web d'abord (Next.js sur Vercel), puis iOS natif (SwiftUI), puis Android natif (Compose). Backend unique : Supabase (Postgres + Auth + Storage + Edge Functions), région EU, projet « Recette ». Un compte parent possède un ou plusieurs profils enfants ; les enfants n'ont pas de compte.

Le contenu est géré par Aïda, qui n'est pas développeuse, depuis l'administration. Types de ressource de lecture : `text` (texte thématique) et `lesson` (leçon en sections) ; les deux se lisent dans le même écran paginé, dans l'onglet « Cours ».

POURQUOI CE LOT EXISTE. La PR #82 (lot L) fait apparaître l'illustration d'une ressource dans l'écran de lecture Android. Elle est prête, verte, et **bloquée** : il lui faut des captures, et une capture ne peut rien montrer parce que **la base de Recette n'a aucune ressource illustrée**. Une capture prise aujourd'hui montrerait l'absence de l'illustration, pas l'illustration. Le lot de captures (`scripts/recette-android.sh`) l'a constaté lui-même en lisant la base.

Ibrahima a tranché le 2026-12-10 : **on crée une donnée de démonstration maintenant, et on la remplacera plus tard** par du contenu réel d'Aïda. Donc : provisoire assumé, mais propre — pas un bricolage qu'on retrouvera dans six mois sans savoir d'où il vient.

Un seul texte est publié dans la Recette aujourd'hui, au niveau Quatrième. C'est le niveau à viser.

Règles non négociables du projet :

- **Seul le workflow de déploiement écrit dans la base de Recette**, après fusion dans `main` (ADR 0064). **Aucun `db push`, aucun éditeur SQL, aucune écriture MCP ou REST sur le projet distant, depuis aucune session.** Ta donnée arrive donc par une **migration ou un seed versionné**, fusionné par pull request, appliqué par le workflow. C'est la règle la plus importante de ce brief.
- **Une migration = un fichier horodaté dans `supabase/migrations/`, jamais modifié après coup.** L'ordre des horodatages compte : une migration dont l'horodatage précède une migration déjà appliquée ne sera jamais jouée.
- **Données de démonstration fictives**, jamais de données réelles d'enfant. Données enfant collectées par l'application : prénom et niveau scolaire, rien d'autre.
- **Aucun texte d'interface dans le code** : tout vient de `ui_strings`. Les champs traduisibles en base sont **JSONB par langue** (`{"fr": "...", "en": "..."}`), `fr` obligatoire.
- **Aucune couleur ni taille en dur** : `packages/design-tokens/tokens.json`, charte v2 d'Aïda (indigo, corail, lilas, or, papier chaud). **Ne pas inventer de couleur.**
- **RLS activée sur chaque table, deny par défaut.** Les clients ne lisent que le contenu `published`. Toute fonction `SECURITY DEFINER` : `set search_path = ''` + noms qualifiés.
- **Jamais `now()` dans la logique métier** : `app_now(parent_id)`.
- Aucun analytics, aucune publicité, aucun traceur.
- **Tout passe par une pull request.** Aucune poussée directe sur `main`.
- Tests de sécurité en **pgTAP** : ils tentent l'accès interdit et vérifient l'échec.
- Commits en anglais, impératif, portée courte, terminés par `Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>`. Corps de PR terminés par `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.
- Rapport final en français, listant chaque point du brief non livré avec sa raison.

CONTRAINTE DE MACHINE. Mac de 16 Go partagé avec un autre projet dont un simulateur tourne. **N'ouvre aucun émulateur ni simulateur.** Avant toute tâche lourde, vérifie `df -h /System/Volumes/Data` : sous 30 Go libres, arrête-toi et dis-le. Un autre lot Android (A11) compile en parallèle : ne lance pas de build Android.

CONTRAINTE DE DROITS, et elle est absolue : **n'télécharge aucune image** d'Internet, d'une banque d'images, d'un modèle génératif tiers ou d'un dépôt. Une illustration dont la licence n'est pas écrite noir sur blanc dans le dépôt n'entre pas dans une application destinée à des enfants.

## Tâche

Crée une ressource de lecture illustrée de démonstration, pour que la PR #82 puisse enfin être vue.

### Ce que je te demande

Au moins une ressource de lecture **publiée, au niveau Quatrième, portant une illustration** — assez pour que l'écran de lecture Android, le web et iOS montrent tous les trois quelque chose. Deux ou trois valent mieux qu'une seule : une ressource unique ne dit pas si la mise en page tient avec des illustrations de proportions différentes.

**Elle arrive par une migration ou un seed versionné, fusionné par PR.** Jamais par l'éditeur SQL, jamais par `db push`, jamais par une écriture MCP ou REST sur Recette. C'est la règle qui a coûté le plus cher à ce projet ; relis l'ADR 0064 avant d'écrire une ligne.

### L'illustration elle-même

Tu ne télécharges rien. Deux chemins acceptables, et tu choisis en expliquant pourquoi :

- une illustration **construite depuis les tokens** — formes géométriques simples, couleurs de la charte v2, à la manière de ce que `packages/brand/` fait déjà pour le logo ;
- un **SVG écrit à la main**, sobre, qui évoque le sujet du texte sans prétendre être une œuvre.

Dans les deux cas : sobre, lisible en petit, et **sans texte dans l'image** (un texte dans une illustration ne se traduit pas et ne se lit pas à voix haute).

Où vit le fichier ? Regarde comment une ressource porte son illustration aujourd'hui — un chemin dans Storage, une URL, une colonne ? **Lis le schéma plutôt que de supposer**, et suis le chemin que le produit emploie déjà. Si l'illustration doit vivre dans un bucket Storage, dis-moi comment elle y arrive sans qu'une session écrive sur Recette : c'est peut-être le point qui bloque, et il vaut mieux le nommer que le contourner.

### Le texte

Fictif, de ton cru, adapté à un élève de Quatrième, en français, avec son anglais si tu peux l'écrire honnêtement. Court. Et marque-le clairement comme démonstration — dans son titre ou un champ prévu pour ça — parce que **quelqu'un le retrouvera dans six mois et doit comprendre en une seconde que ce n'est pas du contenu d'Aïda**.

Si des exercices sont nécessaires pour que la ressource soit atteignable dans l'application, crée-les aussi, avec leur explication : le projet veut que chaque exercice ait la sienne.

### Ce que je veux vérifier moi-même

- **que rien n'écrit sur Recette** depuis ta session : ni `db push`, ni éditeur, ni REST, ni MCP ;
- **que ta migration s'applique sur une base neuve**, dans l'ordre, sans casser le seed existant ;
- **que la RLS tient** : un client anonyme ne voit que du `published`, et un parent ne voit pas les données d'un autre. Si ton lot touche à une politique, une épreuve pgTAP qui **tente** l'accès interdit et vérifie l'échec.

### Les pièges

**L'horodatage de ta migration.** D'autres lots peuvent en créer une cette nuit. Si la tienne porte un horodatage antérieur à une migration déjà appliquée, elle ne sera jamais jouée — et ça ne se verra pas, puisque rien n'échouera.

**Une ressource publiée est visible par tous les clients.** Vérifie qu'une donnée de démonstration ne peut pas être prise pour du contenu réel par un parent qui ouvrirait l'application de recette.

**« Provisoire » n'autorise pas « sale ».** Elle sera remplacée, donc écris dès maintenant **comment la retirer** : une note dans la PR, et si c'est possible une migration de retrait prête à l'emploi.

### Pour finir

Recopie ce brief VERBATIM dans `docs/brief-d1-demo-illustree.md`, en notant en tête qu'il a été rédigé par Claude, sur la décision d'Ibrahima du 2026-12-10, et que la donnée est **provisoire et destinée à être remplacée**.

N'écris pas dans `TACHES.md` : la session de tête le tient. Ne fusionne pas, et ne touche pas à la PR #82 — c'est moi qui l'enchaîne. Dis dans ton rapport, en français, tout ce que tu n'as pas pu faire, avec la raison.
