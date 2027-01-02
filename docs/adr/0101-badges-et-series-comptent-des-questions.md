# ADR 0101 — Les badges comptent des questions, et l'entraînement tourne

**Date :** 2027-01-02 · **Statut :** accepté · **Phase :** audit, lot 2

Modifie l'ADR 0019 (ce qu'une règle de badge compte) et l'ADR 0075 (l'ordre des questions).

## Contexte

Les badges comptaient des **essais** : une question refaite dix fois donnait « Dix sur dix »,
« Sans filet » et « Français solide ». Les chiffres du parent comptaient déjà des
**questions**. Deux vérités pour le même enfant.

L'ordre d'une série était fixe. L'exercice du jour reposait donc les mêmes questions, et un
enfant qui s'arrêtait à la cinquième ne voyait jamais la sixième.

## Décision

### Une seule définition d'une question réussie

`child_question_results` rend une ligne par question : réussie, du premier coup, sans aide.
`child_metrics` et `badge_rule_is_met` la lisent toutes les deux.

- **réussie** : juste au moins une fois, dans n'importe quelle série ;
- **sans aide** : juste et sans indice dans la **première** série où elle a été posée. Après
  deux échecs la réponse est montrée : la refaire le lendemain n'est plus la trouver ;
- **maîtrise** : part des questions répondues qui sont réussies.

Aucun badge gagné n'est retiré : `award_badges` ne fait qu'ajouter.

### L'entraînement tourne

En entraînement libre, les questions jamais répondues passent d'abord, puis les plus
anciennement répondues, puis l'ordre éditorial. Une question sautée n'est pas répondue.

Seul compte ce qui **précède** le début de la série. L'ordre ne bouge donc ni pendant qu'on
répond, ni quand on reprend, ni à cause d'un autre appareil.

Les questions d'un texte gardent leur ordre, qui suit le récit. Le positionnement aussi : il
pose la même suite à tout le monde.

### Une série, lue à un seul endroit

`session_questions` dit quelles questions, dans quel ordre, et lesquelles sont réglées.
`practice_session_view` y ajoute le contenu. `daily_exercise` s'en sert pour dire « fait » :
toutes les questions réglées suffisent, sans toucher « Terminer ». La série, elle, reste
ouverte, et l'écran de la dernière réponse ne change pas.

## Coût

La règle tourne à chaque réponse. Elle compte d'abord les lignes, et ne lance le calcul par
question que si l'enfant a assez d'essais. Mesuré en local sur un enfant de 10 000 réponses :
environ 45 ms pour tous les badges qui restent à gagner.

## Conséquences

- Un badge de dix demande dix questions **différentes** : il en faut dix de publiées au
  niveau de l'enfant.
- Un enfant proche d'un badge sous l'ancienne règle peut en paraître plus loin.
- Une question publiée pendant une série peut s'y ajouter. L'ordre relatif des autres ne
  change pas.
- Les applications installées affichent l'ordre reçu : rien à mettre à jour.

## Preuves

`supabase/tests/Z2_badges_count_questions.sql`, `C6_question_order.sql`,
`Z3_series_activity_and_answers.sql`.
