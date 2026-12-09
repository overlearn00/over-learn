# Brief I3 — entraînement de l'enfant (iOS)

## Ce qu'Ibrahima a demandé, mot pour mot

> Second I2 Recette run reviewed by Claude: 11/11 gestures pass, three ephemeral accounts all deleted, account deletion from the app works. Push the branch, mark #41 ready, green CI, merge as overlearn00, Recette run green (fumee included).
> Then one small PR before I3: D2 (check the server guards BEFORE showing the iOS confirmation dialog), D5 (refusal message next to the field that caused it), D6 (404 user_not_found during cleanup = already deleted, not a failure), D7 (the recette script clears the simulator Keychain before launching). Merge after green CI.
> Then start I3 (child practice) per docs/plan-ios.md, brief saved first, using the ephemeral-account recette from the start. Report in French, short.

Les deux premières phrases sont faites : #41 et #47 sont fusionnées. Ce brief ne porte
que sur la troisième.

## Le périmètre, tel que `docs/plan-ios.md` le fixe

> I3 Child practice: home (exercise of the day, done state), series for the 3 types
> (record_attempt, skip on OL012, settled answer, explanation, end screen), positioning
> test, help page with tappable phone numbers, exit child mode → PIN.

Soit, écran par écran :

1. **Accueil enfant** — l'exercice du jour, et l'état « déjà fait » quand il l'est.
2. **Série d'exercices**, pour les trois types (`reformulation`, `comprehension`,
   `positioning`) : enregistrement de la tentative par `record_attempt`, passage au
   suivant quand la base répond `OL012`, réponse figée une fois validée, explication,
   écran de fin.
3. **Test de positionnement**.
4. **Page d'aide**, avec des numéros de téléphone qu'on peut appeler d'un appui.
5. **Sortie du mode enfant** par le code parental.

## Les règles qui ne se négocient pas

- **La logique métier reste en base.** `record_attempt`, le choix de l'exercice du jour,
  l'ordre de la série, les codes d'erreur : rien ne se recalcule en Swift. L'application
  appelle et affiche. Un besoin qui n'existe pas encore en SQL **arrête le lot** et
  remonte à Ibrahima : une migration est un lot à part, audité.
- **Aucun texte en dur, aucune couleur en dur.** Tout passe par `ui_strings` et les
  tokens, comme I1 et I2. Les barrières `pnpm guards` et `pnpm ios:sync` le vérifient.
- **Parité avec le web**, écran par écran : voir `docs/ios/parite.md`. Un écart assumé se
  note dans le rapport.
- **Recette à compte éphémère dès le début** : `scripts/recette-ios.sh`. Aucun identifiant
  n'est demandé à Ibrahima, aucun n'est stocké.
- **Chaque PR iOS** porte dans sa description des captures du simulateur, clair et sombre,
  des écrans touchés.
- Tout passe par une pull request. Fusion après CI verte, par `overlearn00`.

## Ce qui marque la fin

- Les cinq écrans ci-dessus existent, se parcourent sur le simulateur avec un compte
  éphémère, et rendent les mêmes résultats que le web pour un même profil.
- `swift test` vert, `xcodebuild` vert, `pnpm guards` et `pnpm ios:sync` verts.
- Un relevé de recette daté sous `docs/`, geste par geste : attendu, observé, capture.
- Le rapport final en français liste **chaque point non livré, avec la raison**.
