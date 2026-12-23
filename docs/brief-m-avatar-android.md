# Brief — Lot M : l'avatar sur les cartes de l'espace parent, côté Android

> **Ce brief a été rédigé par Claude** (session de tête), et non par Ibrahima.
> Il est recopié ici verbatim, comme l'exige `CLAUDE.md`, avant d'écrire une
> ligne de code. Le brief d'Ibrahima qui en est la source est le feu vert
> général donné aux lots Android et iOS (mémoire `feu-vert-android-jusqua-la-fin`).

---

Lot M — l'avatar sur les cartes de l'espace parent, côté Android. Recopie ce brief dans `docs/brief-m-avatar-android.md` en indiquant en tête qu'il est rédigé par Claude, avant de coder.

**Le défaut.** Les cartes qui présentent un enfant — dans l'espace parent et sur l'écran « Qui joue ? » — montrent un rond au lieu de son avatar. L'enfant a passé du temps à le composer dans l'éditeur, et il ne le retrouve pas là où son parent le regarde.

**Ce qui vient d'arriver.** Le lot J est fusionné (migration `supabase/migrations/20261209190000_children_for_device_avatar.sql`). `public.children_for_device()` et `public.child_for_device(uuid)` rendent maintenant **deux champs de plus par enfant** :

- `avatar` : le choix tel qu'il est stocké, `{catégorie: clé de pièce}`, ou `null` ;
- `avatar_shapes` : la table `clé de pièce -> clé de forme`, **restreinte aux pièces portées par cet enfant et publiées**, ou `null`.

**Lis la migration toi-même, puis compare champ par champ à ce que tu t'apprêtes à décoder.** Ne te fie à aucune description, la mienne comprise : un écran Android a déjà été livré entièrement cassé avec des tests verts, parce que ses tests encodaient la forme supposée au lieu de la forme réellement rendue par SQL. Seule la recette l'a vu.

**Ce que tu livres.**

1. Les cartes montrent l'avatar, dessiné par le code qui existe déjà — `apps/android/core/.../enfant/FormesDAvatar.kt` sait dessiner les pièces, et l'éditeur d'avatar de l'enfant s'en sert. **Tu ne dessines pas une deuxième fois** : tu réemploies.
2. **Un enfant sans avatar garde le rond.** C'est le cas au premier lancement, et `null` n'est pas une erreur. Le repli doit rester soigné.
3. **Aucun second appel.** Tout arrive avec la carte. Si tu te surprends à relire `avatar_items` en Kotlin, arrête-toi : c'est que tu refais le filtre que J a descendu en base — ce serait la troisième écriture de la même règle.
4. **Rien en dur** : la taille de l'avatar sur une carte vient des tokens, la cible tactile reste au-dessus de 44 px.
5. **Accessibilité** : un avatar est une image décorative à côté d'un prénom déjà lu. Il ne doit pas être annoncé deux fois par TalkBack. Décide, applique, et écris ta décision dans la PR.

**Regarde ce que le lot iOS équivalent vient de faire** (`docs/brief-k-avatar-ios.md` et sa PR) : il prouve que l'avatar est réellement dessiné en **comptant les couleurs distinctes** dans le rectangle de chaque carte — 44 pour un avatar composé, 7 pour un rond — et écrit le relevé à côté de la capture. C'est une bien meilleure preuve qu'une image qu'on regarde : un écran vide, une roue de chargement ou un rond gris échouent tous à ce test. **Fais l'équivalent côté Android**, à ta façon.

**Ton périmètre de fichiers.** Tu touches l'espace parent et « Qui joue ? » — `apps/android/.../ui/parent/`, les modèles de profils dans `:core`, et la passerelle pour les deux nouveaux champs. **Un autre lot Android tourne en même temps** (lot L, l'illustration dans l'onglet Cours) : il travaille sur `ui/enfant/` et `LectureModels.kt`. Ne touche pas à ses fichiers. Si vous devez tous deux modifier la passerelle, garde ta modification minimale et attends-toi à te rebaser ; écris directement à l'autre session si vous vous gênez.

**Ce que M ne fait pas :** ni la base (J a livré ce qu'il fallait), ni iOS, ni l'éditeur d'avatar de l'enfant, qui marche déjà.

**La preuve.** Tes tests `:core` sur le décodage des deux nouveaux champs — le cas `null`, le cas où `avatar` existe mais `avatar_shapes` est vide, et le repli d'une pièce inconnue. Tes tests instrumentés Compose. Et des captures claires et sombres montrant **une carte avec avatar et une carte sans**, si possible dans la même image.

**Les pièges de capture de la journée, tous rencontrés pour de vrai :**
- Une capture a montré **une roue de chargement** sur fond vide et a passé recette, commit et revue. Le script `scripts/recette-android.sh` attend désormais la fin du chargement et compare le poids des jumelles clair/sombre — sers-t'en, et **ouvre tes captures une par une** avant de commiter.
- Deux captures d'écrans différents se sont révélées **identiques à l'octet près**. Compare les empreintes.
- Un test d'interface doit **exiger** ce qu'il prétend montrer, sinon un écran vide passe pour une preuve.

**La machine.** Vérifie `pgrep -f qemu-system` avant de démarrer l'émulateur : le lot L en aura besoin aussi, et il n'en faut qu'un seul à la fois — écrivez-vous directement pour vous le passer. `df -h /System/Volumes/Data` : sous 30 Go libres, pas de build lourd, dis-le plutôt que de forcer. Éteins l'émulateur et arrête le démon Gradle (`./gradlew --stop`) quand tu as fini.

**Et la règle de CI** : passe la PR en « prête » **avant** de pousser, puis vérifie que l'exécution porte bien le SHA de la tête (`gh run list --json headSha,databaseId`). Une PR marquée prête et poussée dans la même seconde affiche vert avec une exécution **sautée**.

**Fini quand :** les cartes montrent l'avatar, les tests passent, la CI est verte sur une exécution dont tu as vérifié le SHA, et tes captures sont au dépôt après que tu les as regardées. Rapport en français, court, chaque point non livré avec sa raison.
