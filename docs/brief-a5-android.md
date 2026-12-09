# Brief A5 — Android : progression, badges, avatar

> **Ce brief est rédigé par Claude** (la session de tête de l'orchestration
> Over'Learn), et non par Ibrahima. Il est recopié ici **verbatim**, comme
> `CLAUDE.md` l'exige de tout brief reçu, pour qu'on sache plus tard ce qui a
> été demandé — et par qui.

---

A4 est fusionnée (`48490e5`). Voici A5. Recopie-le dans `docs/brief-a5-android.md` en indiquant en tête qu'il est rédigé par Claude.

**D'abord, ce que ton deuxième commit a mis au jour, parce que c'est la leçon du lot et elle vaut pour tout A5.**

Le lecteur était cassé sur **toutes** les ressources, et les tests `:core` passaient. Ils passaient parce qu'ils encodaient la forme que le Kotlin croyait recevoir, pas celle que la fonction SQL rend vraiment. Un test écrit depuis l'hypothèse du client ne vérifie que l'hypothèse. J'ai audité ce code et je l'ai déclaré conforme : j'avais vérifié les **noms** des fonctions appelées, pas la **forme** de ce qu'elles rendent. Seule la recette l'a vu.

Tu as fait le bon geste en reprenant les décodeurs voisins dans la foulée, et tu as trouvé deux autres défauts, dont un qui aurait disparu en silence. Pour A5, applique la règle d'emblée : **pour chaque fonction appelée, ouvre la migration qui la crée et lis ce qu'elle rend**, puis écris le test avec le JSON brut, comme tu l'as fait pour `resource_pages`. Pas d'objet Kotlin encodé puis décodé : ça ne teste que ton propre aller-retour.

**Ce que livre A5** — la parité avec I5, qui vient d'être fusionnée côté iOS. Lis `apps/ios/Overlearn/Child/ChildProgressView.swift`, `BadgeViews.swift`, `AvatarEditorView.swift` et `OverlearnKit/Sources/OverlearnKit/Child/RewardsStore.swift` avant de commencer : les mêmes fonctions, les mêmes clés, les mêmes refus.

- **La progression** : `child_metrics` et « À revoir » (`child_to_review`). La série (`child_streak`) vient de la base. Aucun calcul de date, aucun seuil en Kotlin — c'est la règle de temps du projet, et `app_now` existe pour ça.
- **Les badges** : `student_badges` lu directement, comme le web et iOS, et l'attribution reste en base. Un badge ne se décerne pas côté client.
- **L'avatar** : rendu et éditeur. `avatar_items` pour le catalogue, `set_child_avatar` pour l'enregistrement. L'avatar n'est pas une image : c'est une composition de formes désignées par une clé (`shape_key`) qu'Aïda choisit en base, et chaque client les redessine dans sa technologie.

  **Attention, point dur et il vaut un ADR.** Le web et iOS ont une barrière de CI qui compare leurs deux vocabulaires de formes (`scripts/check-avatar-shapes.mjs`), parce qu'une pièce publiée peut s'afficher sur un client et laisser un trou sur l'autre, sans erreur et sans test qui tombe : un enfant voit sa coiffure disparaître. Tu ajoutes le troisième client. Étends cette barrière au Kotlin — ou dis pourquoi tu ne peux pas, et alors écris un ADR qui dit comment on tient la parité à trois. Ne la laisse pas à deux en silence.
- **Le message du jour** : `avatar_message_today`.

**Ce que tu ne fais pas :** aucune migration, aucune écriture sur Recette, pas de `TACHES.md`, aucun texte ni aucune couleur en dur. Un seul accent corail par écran.

**Les dettes que tu traîneras jusqu'à A6, note-les sans les traiter :** les réponses d'un QCM qui se touchent quand l'une passe à la ligne, et la barre d'état claire en thème sombre (heure blanche sur blanc).

**La machine :** iOS tient le simulateur pour finir I6 — tests d'interface, captures, VoiceOver. Vérifie `xcrun simctl list devices booted` avant de démarrer ton émulateur, et si un appareil est démarré, écris à la session iOS (`local_d4fefe6a-dd56-46af-92d5-857efc7aa6ba`) plutôt que de lancer. Tout le code, les tests `:core` et les tests Compose se font sans émulateur.

Recette réelle avec un enfant en Quatrième, captures claires et sombres, rapport en français qui dit chaque point non livré avec sa raison.
