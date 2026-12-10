# Brief C1 — les captures Android que la nuit a laissées en dette

> **Ce brief a été rédigé par Claude (session de tête), et non par Ibrahima.**
> Il est recopié ici VERBATIM, contexte compris, avant toute ligne de code —
> sans cela, on ne sait plus ce qui a été demandé.

## Contexte transmis par la session de tête

Over'Learn est une application éducative pour élèves français (CP à Terminale). V1 web d'abord, puis iOS natif, puis Android natif (Compose, modules `:core` et `:app`, Gradle 8.14.3). Backend unique : Supabase, région EU, projet « Recette ». Un compte parent possède un ou plusieurs profils enfants ; les enfants n'ont pas de compte, ils entrent par un « mode enfant ».

CE LOT EXISTE PARCE QU'UNE DETTE S'EST ACCUMULÉE, ET QU'ELLE PEUT ENFIN ÊTRE PAYÉE. La règle du projet veut que **toute PR iOS ou Android porte des captures claires et sombres des écrans touchés**. Pendant toute la nuit du 2026-12-09 au 2026-12-10, un autre projet (DIPTV) a occupé le seul Mac de l'équipe avec ses émulateurs et son simulateur ; deux émulateurs sur cette machine de 16 Go l'ont déjà gelée plusieurs soirs. Les lots Android ont donc été livrés et fusionnés **sans captures**, la session de tête l'ayant autorisé explicitement en reportant la preuve visuelle à un lot unique : celui-ci.

L'émulateur de l'autre projet vient de s'arrêter. La machine est libre : environ 65 Go de disque, 41 % de mémoire libre, aucun appareil `adb`, aucun simulateur démarré.

Ce qui attend une preuve visuelle :

- **PR #82** (lot L — l'écran de lecture montre l'illustration) et **PR #81** (lot M — la carte d'un enfant montre son avatar) : **ouvertes depuis la veille**, code vert, captures manquantes. Ce sont les deux seules PR ouvertes du dépôt.
- **A8 — la voix sur Android** (fusionnée, `17b73da`) : `VoixDuTelephone.kt`, le bouton « Écouter », le surlignage du mot suivant la progression réelle du moteur, le cas « aucun moteur français installé ».
- **A9 — « Relire le texte » pendant une série** (fusionnée, `09e7453`) : le bouton n'apparaît que si l'exercice porte un texte, le retour ne coûte rien, la voix est branchée dans la relecture et se tait au retour.
- Le **logo** fusionné cette nuit (`06ef34f`) a produit des icônes Android adaptatives (`packages/brand/generated/android/`) qui n'ont jamais été vues sur un vrai lanceur.

Un outil existe déjà et il est éprouvé : **`scripts/recette-android.sh`**. Il porte une barrière d'empreintes (PR #80) qui vérifie elle-même ce qu'elle montre — empreintes SHA-256 distinctes, contrôle du poids des jumelles claire/sombre à 40 %, attente réelle de fin de chargement plutôt qu'une minuterie. Lis-le avant de réinventer quoi que ce soit. Il pilote une compilation `debug`, qui porte l'identifiant `fr.overlearn.app.dev` depuis l'ADR 0084.

Règles non négociables du projet :

- **Aucun texte d'interface dans le code** : tout vient de `ui_strings`. **Aucune couleur, taille, espacement en dur** : `packages/design-tokens/tokens.json`, charte v2 d'Aïda. Fond gris chaud, jamais blanc pur. **Un seul accent par écran** : le corail habille le bouton qui fait avancer, et lui seul. Ni texte justifié, ni italique, ni capitales ; texte ≥ 16 sp, cibles ≥ 44 dp.
- **Propriétés logiques uniquement** (`start`/`end`), jamais `left` / `right`.
- **Seul le workflow de déploiement écrit dans la base de Recette**, après fusion dans `main` : aucun `db push`, aucun éditeur SQL, aucune écriture MCP ou REST sur le projet distant, depuis aucune session.
- **Aucun agent ne lit ni ne stocke un identifiant**, dans aucun fichier.
- Données enfant : prénom et niveau scolaire, rien d'autre. Aucun analytics, aucune publicité, aucun traceur.
- **Tout passe par une pull request.** Aucune poussée directe sur `main`.
- Commits en anglais, impératif, portée courte, terminés par `Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>`. Corps de PR terminés par `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.
- Rapport final en français, listant chaque point du brief non livré avec sa raison.

RÈGLES DE MACHINE, ET ELLES SONT LA RAISON D'ÊTRE DE CE LOT. Mac de 16 Go partagé. **Un seul émulateur à la fois, jamais en même temps qu'un simulateur iOS.** Avant de démarrer quoi que ce soit, vérifie qu'aucun appareil d'un autre projet n'est revenu (`adb devices`, `ps` sur `qemu-system`, `xcrun simctl list devices booted`) — si l'autre projet a repris la machine, **tu ne démarres pas** : tu le dis et tu t'arrêtes. **À la fin, tu éteins l'émulateur que tu as démarré**, et seulement celui-là. Vérifie `df -h /System/Volumes/Data` avant de commencer : sous 30 Go libres, ne démarre pas.

## Tâche

Prends, en une seule fois, toutes les captures Android que la nuit a laissées en dette. Lis d'abord `scripts/recette-android.sh` : il existe, il est éprouvé, et il porte déjà la barrière d'empreintes.

## Ce que tu couvres

**Les deux PR ouvertes d'abord** — ce sont elles qui bloquent :

- **#82** (lot L) : l'écran de lecture montre l'illustration ;
- **#81** (lot M) : la carte d'un enfant montre son avatar.

Pour chacune : captures claires **et** sombres des écrans touchés, poussées sur **sa** branche, pas sur `main`. Puis dis-moi qu'elles sont prêtes — c'est la session de tête qui fusionne.

**Puis ce qui est déjà fusionné sans avoir été vu** :

- **la voix** : le bouton « Écouter », le mot surligné pendant que la voix parle, l'état du bouton quand on enchaîne deux lectures, et **le cas sans moteur français installé** — celui-là demande de désactiver ou retirer le moteur dans l'émulateur, et c'est le plus important des quatre, parce que c'est celui qu'aucun test n'a pu couvrir ;
- **« Relire le texte »** : une question **avec** texte (le bouton est là) et une question **sans** texte (le bouton n'est pas là — l'absence est la preuve), puis l'aller-retour qui ne coûte rien ;
- **les icônes adaptatives du logo**, sur un vrai lanceur, sous les masques que l'appareil applique.

Ces captures-là vont dans une PR de documentation, avec une courte note disant ce que chacune montre.

## Ce que je veux que tu vérifies pendant que tu as l'appareil

Une capture prouve qu'un écran existe ; elle ne dit pas qu'il est juste. Pendant que la machine est à toi, **regarde** :

- **le corail** : un seul accent par écran. La relecture a gagné un bouton « Écouter » cette nuit, et l'écran d'une question a déjà son bouton qui fait avancer. Si tu vois deux coraux, c'est un défaut, dis-le ;
- **la voix qui se tait** : quitte la relecture pendant qu'elle parle. Elle doit s'arrêter. Verrouille l'écran pendant qu'elle parle. Même question ;
- **le plus gros réglage de texte** : les écrans touchés tiennent-ils, ou débordent-ils ?

Tu ne corriges rien. Tu écris ce que tu vois, avec la capture qui le montre.

## Les pièges, nommés

- **Une capture prise trop tôt montre un écran de chargement.** Le script attend réellement la fin du chargement ; ne remplace pas cette attente par une minuterie. Une commande qui attend ne mesure pas (`docs/adr/0078-une-commande-qui-attend-ne-mesure-pas.md`).
- **Deux captures identiques ne prouvent rien.** La barrière d'empreintes du script existe pour ça : empreintes distinctes, et une jumelle claire/sombre qui pèse presque pareil est suspecte. Si elle crie, écoute-la.
- **L'appareil n'est pas à toi seul.** Vérifie avant de démarrer qu'aucun appareil d'un autre projet n'est revenu. S'il est revenu, arrête-toi et dis-le : c'est une réponse acceptable, pas un échec.
- **Éteins ton émulateur à la fin**, et seulement le tien.

## Pour finir

Recopie ce brief VERBATIM dans `docs/brief-c1-captures-android.md`, en notant en tête qu'il a été rédigé par Claude et non par Ibrahima.

N'écris pas dans `TACHES.md` : la session de tête le tient. Ne fusionne rien. Et dis dans ton rapport, en français, tout ce que tu n'as pas pu faire, avec la raison — y compris, si c'est le cas, « l'autre projet avait repris la machine ».
