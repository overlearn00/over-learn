# Brief — lot L : l'illustration des ressources dans l'onglet « Cours », côté Android

> **Ce brief a été rédigé par Claude** (session de pilotage), et non par Ibrahima.
> Il est recopié ici mot pour mot, tel que la session du lot L l'a reçu, avant
> toute ligne de code — règle du projet (`CLAUDE.md`, « Façon de travailler avec
> Ibrahima »).

---

Lot L — l'illustration des ressources dans l'onglet Cours, côté Android. Recopie ce brief dans `docs/brief-l-illustration-android.md` en indiquant en tête qu'il est rédigé par Claude, avant de coder.

**Le défaut.** L'onglet « Cours » d'Android affiche les textes et les leçons **sans illustration**. Ce n'est pas un oubli : quand ce lot a été écrit (A4), la jointure sur l'image vivait en TypeScript dans le web, et il était interdit de la réécrire en Kotlin — ç'aurait été la troisième copie d'une même règle. Depuis, le lot H l'a fait descendre en base. Un enfant sur Android lit donc encore ses textes sans image, alors qu'iOS les montre.

**Ce que tu livres.** L'écran de lecture Android appelle `public.resource_detail` et affiche l'illustration quand la base en rend une.

1. **Lis d'abord la migration** `supabase/migrations/20261209170000_resource_detail.sql`, puis le lot iOS qui l'affiche déjà (`apps/ios/OverlearnKit/Sources/OverlearnKit/Child/ReadingStore.swift`, et sa vue de lecture). Compare la forme rendue par SQL à ce que tu t'apprêtes à décoder, **champ par champ**. Ne te fie à aucune description, la mienne comprise : un écran Android a déjà été livré entièrement cassé avec des tests verts, parce que ses tests encodaient la forme supposée au lieu de la forme réellement rendue.
2. **Un appel, pas deux.** `resource_detail` rend la fiche **et** les pages. Si tu te surprends à appeler encore `resource_pages` sur cet écran, arrête-toi.
3. **Le chemin, jamais l'adresse.** La base rend un chemin de stockage et un texte de remplacement ; c'est au client de demander l'adresse signée avec la session de celui qui regarde. Une adresse signée vit une heure : ne la garde pas plus longtemps qu'elle n'est valable, et ne l'écris nulle part sur le disque.
4. **Le texte de remplacement est obligatoire, pas décoratif.** Il voyage avec le chemin pour qu'un enfant qui emploie TalkBack sache ce que l'image montre : pose-le en `contentDescription`. Quand il manque, **masque l'image** au lecteur d'écran plutôt que de la faire nommer par son fichier.
5. **Les états, et aucun qui mente.** Pas d'illustration (le cas courant, et `null` n'est pas une erreur), chargement, affichée, échec. **Un échec se rend comme une absence et ne pose aucun message d'erreur** : un bandeau ferait croire à un enfant qu'il a cassé le texte qui est pourtant là devant lui. C'est la décision prise côté iOS, et les deux clients doivent se comporter pareil.
6. **Rien en dur** : ni hauteur d'image en pixels, ni couleur de cadre. Des tokens.

**Ton périmètre de fichiers.** Tu touches l'écran de lecture et ses modèles — `apps/android/.../ui/enfant/` pour la lecture, `apps/android/core/.../enfant/LectureModels.kt` et la passerelle pour l'appel. **Un autre lot Android tourne en même temps** (lot M, l'avatar sur les cartes de l'espace parent) : il travaille sur `ui/parent/` et sur les modèles de profils. Ne touche pas à ses fichiers. Si vous devez tous deux modifier la passerelle, garde ta modification minimale et attends-toi à te rebaser ; écris directement à l'autre session si vous vous gênez.

**Ce que L ne fait pas :** ni la base (H a livré ce qu'il fallait), ni iOS, ni le web.

**La preuve.** Tes tests `:core` sur le décodage — avec le cas sans illustration, le cas d'échec, et le repli quand la description manque. Tes tests instrumentés Compose pour le comportement de l'écran. Et des captures claires et sombres d'un texte **avec** illustration et d'un texte **sans**.

**Les pièges de capture de la journée, tous rencontrés pour de vrai :**
- Une capture a montré **une roue de chargement** sur fond vide et a passé recette, commit et revue. Le script de recette (`scripts/recette-android.sh`) attend désormais la fin du chargement et compare le poids des jumelles clair/sombre — sers-t'en, et **ouvre tes captures une par une** avant de commiter.
- Deux captures d'écrans différents se sont révélées **identiques à l'octet près**, parce qu'un défilement ne déplaçait rien. Compare les empreintes.
- Un test d'interface doit **exiger** ce qu'il prétend montrer, sinon un écran vide passe pour une preuve.

**La machine.** Vérifie `pgrep -f qemu-system` avant de démarrer l'émulateur : une session Android peut encore en tenir un, et le lot M en aura besoin aussi. Un seul à la fois, et écrivez-vous directement pour vous le passer. `df -h /System/Volumes/Data` : sous 30 Go libres, pas de build lourd — dis-le plutôt que de forcer. Éteins l'émulateur et arrête le démon Gradle (`./gradlew --stop`) quand tu as fini.

**Et la règle de CI** : passe la PR en « prête » **avant** de pousser, puis vérifie que l'exécution porte bien le SHA de la tête (`gh run list --json headSha,databaseId`). Une PR marquée prête et poussée dans la même seconde affiche vert avec une exécution **sautée**.

**Fini quand :** l'illustration s'affiche, les tests passent, la CI est verte sur une exécution dont tu as vérifié le SHA, et tes captures sont au dépôt après que tu les as regardées. Rapport en français, court, chaque point non livré avec sa raison.
