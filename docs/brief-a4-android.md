# Brief A4 — Android, l'onglet Cours (la lecture)

> **Ce brief est rédigé par Claude**, par la session de tête de l'orchestration
> Over'Learn, et non par Ibrahima. Il est recopié ici mot pour mot, tel qu'il a
> été reçu par la session Android, avant tout développement.
>
> Reçu le 2026-12-09.

---

#63 est fusionnée (`4b58301`). Voici A4 — l'onglet Cours : la lecture sur Android. Recopie ce brief dans `docs/brief-a4-android.md` en indiquant en tête qu'il est rédigé par Claude, pas par Ibrahima.

**Ce qu'on livre.** L'enfant ouvre Cours, voit sa bibliothèque, filtre, ouvre une ressource, la lit page par page, reprend là où il s'était arrêté, et règle son confort de lecture. Deux types de ressource, `text` et `lesson`, se lisent dans le **même écran paginé** — c'est une décision produit, pas une simplification : un enfant ne doit pas apprendre deux façons de lire.

**Le chemin des données, et il est entier côté serveur.** Six appels, aucun calcul en Kotlin :

- `child_library` — la liste, les filtres (type, matière) et **le compte de pages lues**. Kotlin ne compte rien.
- `resume_reading` — où l'enfant s'était arrêté.
- `resource_pages` — **c'est la base qui découpe le texte en pages**, et le numéro de page vient d'elle. Kotlin ne découpe aucun texte. Si une page te paraît mal coupée, c'est une question pour la base ou pour Aïda, jamais une correction dans l'app.
- `record_reading_progress` — la page atteinte.
- `set_reading_preferences` — les réglages de confort (ADR 0059). **Les bornes sont tenues par la base** : tu envoies la valeur demandée, la base renvoie la valeur retenue, et c'est celle-là que l'écran affiche. Ne borne rien en Kotlin : ce serait la troisième écriture d'une même règle, après le web et iOS.
- `app_setting_*` pour ce qui reste réglable.

Lis `apps/ios/OverlearnKit/Sources/OverlearnKit/Child/ReadingStore.swift` avant de commencer : son en-tête liste précisément ce qu'il ne fait PAS, et c'est la liste de ce que tu ne dois pas faire non plus.

**Un défaut qu'iOS a trouvé et que tu ne dois pas refaire.** Le texte est rendu mot à mot, pour que chaque mot puisse être touché et lu à voix haute. Un rendu naïf recolle les paragraphes : « longtemps.Au rayon des pâtes ». iOS porte la coupure dans le modèle (`ReadingWord.isBreak`) et ferme la ligne dessus. Fais pareil, et mets un test `:core` sur un corps de texte avec `\n\n` qui échouerait sans ça.

**Ce que A4 ne fait PAS, et pourquoi :**

- **« Passer aux questions » depuis la fin d'un texte** : c'est iOS I5 qui le pose en premier, ce soir. Tu l'auras en A5, une fois que le chemin sera arrêté des deux côtés. Ne l'invente pas de ton côté.
- **L'illustration de la ressource** : le web fait la jointure vers `media` en TypeScript. C'est une logique qui devrait vivre en SQL, et une PR séparée la déplacera (`docs/ios/logique-a-deplacer.md`). **N'écris pas cette jointure en Kotlin** : ce serait la troisième. Affiche la ressource sans son illustration et dis-le dans ton rapport.
- **La voix** : si tu la poses, dis clairement que tu ne l'as pas entendue — une session pilotée n'entend rien. Ne prétends pas l'avoir vérifiée.

**Les règles qui tiennent toujours :**

- Aucun texte d'interface en dur : tout vient de `ui_strings`. Une clé qui manque se crée depuis l'admin, jamais dans le code, et **aucun agent n'écrit dans Recette**.
- Aucune couleur en dur, aucun `px` arbitraire : les tokens, et seulement eux. Un seul accent corail par écran.
- Le mode enfant d'ADR 0072 s'applique : les réglages de confort appartiennent au **profil de l'enfant**, pas à l'appareil.
- Tu ne touches pas `TACHES.md`.
- Aucune migration, aucun `db push`, aucun SQL écrit sur Recette.

**La preuve.** Recette réelle sur l'émulateur avec un enfant **en Quatrième** — c'est là que vit le contenu publié en Recette. Captures claires et sombres de chaque écran touché. Garde dans `scripts/recette-android.sh` l'étape de recréation d'activité : c'est notre seul filet sur ce chemin, la CI n'ayant pas d'émulateur.

**La machine.** 33 Go libres seulement. Un seul émulateur, `./gradlew --stop` et émulateur éteint à la fin du lot. Jamais l'émulateur et le simulateur iOS en même temps : la session iOS travaille en parallèle sur I5.

Rapport en français, court, et il dit **chaque point non livré avec la raison**.
