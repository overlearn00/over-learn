# ADR 0075 — La série se lit par une fonction, et les clients ne concluent plus

**Date :** 2026-12-09 · **Statut :** accepté · **Phase :** PR G (entre I3 et I4)

> **Complété par l'[ADR 0101](0101-badges-et-series-comptent-des-questions.md).** L'ordre des
> questions d'un entraînement tourne désormais. Le choix des questions, leur ordre et leur
> état vivent dans `session_questions`, que `practice_session_view` lit. Ce que les clients
> reçoivent a la même forme.

## Le problème

`attempt_session_state(p_session_id)` rendait des **faits** : par question, les
essais, la réussite, le saut ; et pour la série, le plafond d'essais réglé par
Aïda. Elle ne rendait aucune **conclusion**. Trois conclusions étaient donc
tirées par chaque client, à l'identique :

1. **quelles questions** la série pose, selon son `kind` : un `placement` ne pose
   que des `positioning` ; une série rattachée à un texte ne pose que les
   `comprehension` de ce texte ; sinon `reformulation` et `comprehension` ;
2. **si une question est réglée** : bonne réponse, **ou** question sautée,
   **ou** essais épuisés (`tries >= max_tries`) ;
3. **laquelle est en cours** : la première non réglée, dans l'ordre de la base.

Le web les avait écrites dans le rendu de `app/enfant/serie/[id]/page.tsx`, iOS
dans `PracticeSeries.swift` — avec, en en-tête de ce fichier, l'aveu que c'était
la deuxième copie et la raison de l'accepter : sans elle, l'écran de série
n'existait pas. Android allait en écrire une troisième.

Trois copies d'une règle ne donnent pas trois fois la même réponse très
longtemps. La personne qui change le plafond d'essais ne relira pas les deux
autres, parce qu'elle ne saura pas qu'elles existent.

## La décision

`public.practice_session_view(p_session_id uuid) returns jsonb` (migration
`20261209120000`) porte les trois conclusions, et les clients les lisent.

Elle rend, en un appel : la ligne de la série, le plafond, la **liste ordonnée**
des questions publiées avec `tries`, `correct`, `skipped` et **`settled`** pour
chacune, le nombre de réglées, et l'**`exercise_id` de la question en cours**
(`null` sur une série close).

Trois choix de forme, et leurs raisons :

- **la question est rendue comme une ligne d'`exercises`** — mêmes noms de
  champs, jointure `texts` comprise. Les deux décodeurs qui existaient
  (`localizeExercise` sur le web, `ExerciseRow` sur iOS) la lisent donc sans
  couche de traduction de plus, et une couche de traduction est un endroit où
  l'on diverge ;
- **le contenu voyage avec l'état**, au lieu d'un second appel à `exercises`.
  Deux appels pouvaient se croiser : une question dépubliée entre les deux
  donnait une liste et un état qui ne parlaient pas de la même série ;
- **`correct_choice_id` n'est jamais rendu.** La bonne réponse ne se demande
  qu'à `settled_exercise_answer`, et seulement sur une question déjà réglée dans
  cette série-là. Une épreuve pgTAP le vérifie sur le `jsonb` entier.

`attempt_session_state` **reste** : elle ne lit aucun contenu, donc elle répond
même catalogue dépublié, et Android s'en sert encore. Mais plus aucun lecteur
d'exercice n'est construit dessus.

## Ce que les clients perdent, et c'est le but

- web : trois appels → **un**. `getPracticeSessionView` décode et traduit ;
- iOS : `practiceTypes(kind:hasText:)`, `isSettled(_:)`, `AttemptSessionState` et
  `AttemptItemState` sont **supprimés**. `PracticeSeries` est un décodeur, et la
  question en cours est **retrouvée** par l'identifiant que la base donne, non
  recalculée ;
- les deux : plus un seul nombre d'essais, plus un seul filtre de type, plus un
  seul ordre de questions écrit dans un client.

## Le temps : `now()` ici, et pourquoi ce n'est pas une entorse

La règle 3 du projet dit « jamais `now()` dans la logique métier » et impose
`app_now(parent_id)`. Elle porte sur le temps de la **famille** : séries, badges,
expiration d'abonnement — ce qu'un compte de test doit pouvoir simuler.

La fenêtre de publication est un autre temps : celui d'**Aïda**. `publish_at` dit
à quelle heure un exercice paraît, et cette heure est **globale**. Un compte de
test décalé d'un jour ne doit pas se faire poser une question non encore
publiée. Trois endroits le disaient déjà : les politiques RLS
([ADR du `publish_at`](../../supabase/migrations/20261106130400_publish_at_visibility.sql)),
le commentaire de `PUBLISH_WINDOW` dans `apps/web/lib/content.ts`, et la
passerelle iOS.

Et il y a une raison plus dure que la cohérence : la fonction est
`security definer`, donc elle **contourne** la RLS. Prendre `app_now` ici
l'aurait rendue **plus permissive que la table** — un compte de test décalé
aurait lu par la fonction ce que la politique lui refuse en direct. L'exception
est déclarée dans `scripts/check-no-hardcoded.mjs` avec sa raison, à côté des
cinq qui existaient pour le même motif. Aucun autre temps n'entre dans cette
fonction.

## Conséquences

- **A3 (Android), partie lecteur, n'a aucune de ces règles à écrire** : un
  décodeur, et c'est tout. C'est la raison pour laquelle ce lot est passé avant
  I4 ;
- un défaut a été corrigé en passant : la relecture après une réponse relisait
  l'état mais **gardait les questions** de la première lecture. Une question
  dépubliée en cours de série restait affichée jusqu'à ce que `record_attempt`
  la saute. La vue rend la liste à jour, et l'écran la suit ;
- **le dénominateur de « Question 3 sur 5 » reste compté par le client** : les
  questions localisées, pas le `total` de la base, parce qu'une question sans
  contenu dans aucune langue est écartée au décodage. Les deux clients font le
  même choix, pour la même raison ;
- 14 épreuves pgTAP (`supabase/tests/C5_practice_session_view.sql`) tentent la
  série d'une autre famille, une série inventée, un brouillon, une question
  dépubliée en cours de série, et le plafond d'`app_settings` **changé** sous les
  pieds du client.
