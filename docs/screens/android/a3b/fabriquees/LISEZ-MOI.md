# Captures fabriquées — lecteur d'exercice (A3b)

Ces images viennent de l'émulateur, composées par le vrai code
(`SerieEcran`, thème et textes réels), mais avec **une question écrite à la
main** : voir `apps/android/app/src/androidTest/kotlin/fr/overlearn/app/CapturesDeSerie.kt`.

## Pourquoi elles existent

En Recette, les seules questions publiées sont au niveau **4e**, et
l'application ne propose que **CP, CE1, CE2 et CM1** (`school_levels.is_active`).
Aucun enfant ne peut donc ouvrir une série, et la recette automatisée
(`scripts/recette-android.sh`) traverse le mode enfant sans jamais entrer dans
le lecteur. Elle le dit à la fin de chaque exécution plutôt que de passer sous
silence ce qu'elle n'a pas vu.

## Ce qu'elles ne prouvent pas

Elles ne prouvent **pas** que le parcours fonctionne contre la base :
ni `record_attempt`, ni `settled_exercise_answer`, ni `end_attempt_session`
ne sont appelés ici. Elles montrent la mise en page, les couleurs, la
hiérarchie et les textes d'`ui_strings`, rien de plus.

Le jour où du contenu sera publié à un niveau proposé par l'application, la
recette traversera le lecteur pour de vrai, déposera ses propres captures dans
`docs/screens/android/a3b/`, et ce dossier pourra disparaître.
