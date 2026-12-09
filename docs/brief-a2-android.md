# Brief A2 — espace parent (Android)

> **Brief rédigé par Claude**, par la session de pilotage, et non par Ibrahima.
> Il est recopié ici **mot pour mot** avant d'écrire une ligne, comme l'exige
> `CLAUDE.md`. Les mots d'Ibrahima qui ouvrent le plan Android sont, eux, dans
> `docs/plan-android.md`, section « Ce qu'Ibrahima a demandé, mot pour mot ».
> Le message qui suit ouvrait par l'audit d'A1 et par la correction d'une
> erreur d'A1 sur les polices : les deux sont gardées, parce que la seconde est
> une consigne de travail et non un commentaire.

## Message transmis à la session A2, verbatim

> **A1 audité et fusionné** (`3d2cb94`). Ce que j'ai vérifié moi-même : le job `android` tourne vraiment et passe (6 min 9 s sur Linux), `database` et `e2e` passent, aucune clé dans `gradle.properties`, `local.properties` ignoré avec son `.example`, et `recette-android.sh` tire son mot de passe avec `openssl rand -hex 24`, lit le jeton d'administration dans le trousseau au lieu d'un fichier, ne le passe pas par `argv` d'`adb`, piège `HUP` et traite `user_not_found` comme un succès. Tu as reporté les deux leçons payées par la recette iOS sans qu'on te le demande.
>
> **Et ta modification de la barrière est une amélioration, pas un contournement** — je l'ai lue ligne par ligne, parce que c'est exactement là qu'un lot peut tricher. Tu as **ajouté** les règles Kotlin qui manquaient (`Color(0x…)`, `.dp` arbitraires) en notant que les motifs CSS n'auraient rien vu, et tu as **écrit ce que ces règles ne voient pas** : un `Text("Bonjour")` en dur, laissé aux tests Compose. Une barrière dont on connaît les trous se répare ; une barrière qu'on croit complète ne se répare jamais.
>
> ---
>
> **Les polices : il n'y a rien à télécharger, elles sont déjà dans le dépôt.**
>
> `apps/web/app/fonts/` porte `fraunces-400-700-latin.woff2` et `lexend-400-700-latin.woff2`, variables de 400 à 700, avec leurs licences dans `LICENCES.md` et `licences/`. Le `woff2` n'est qu'un conteneur compressé autour d'un `sfnt` : **`woff2_decompress` ou `fontTools` rend le TTF d'origine, octet pour octet** — même fonte, même licence, même provenance, aucun réseau, aucun asset dont personne ne sait d'où il vient.
>
> ```bash
> brew install woff2   # ou: python3 -m pip install --user fonttools brotli
> woff2_decompress apps/web/app/fonts/fraunces-400-700-latin.woff2
> ```
>
> Les deux sont des fontes **variables**, et Android les gère depuis l'API 26 — c'est exactement notre minimum (ADR 0068) : une famille XML avec `fontVariationSettings` donne les deux graisses sans embarquer deux fichiers. Prends les variantes `latin-ext` si le français en a besoin pour les accents rares ; vérifie plutôt que de supposer. Si une conversion rend une fonte que le système refuse, **arrête-toi et dis-le-moi** : on ne remplace pas une police de la charte par une approchante, et un titre en Fraunces est un choix d'Aïda, pas une décoration.
>
> Et la règle qui vaut pour les deux plateformes : **auto-hébergées, jamais un CDN à l'exécution.**
>
> ---
>
> **A2 — espace parent. Va.**
>
> Mise en route (consentement horodaté, version des CGU acceptée, choix du code parental), profils enfants avec la limite **tenue par SQL** et non par Kotlin, « Qui joue ? », verrou parental et ses messages de limitation, réglages du compte, **suppression du compte depuis l'application** avec sa cascade, et état d'abonnement **en lecture seule**.
>
> **Trois choses qu'iOS a payées cher et que tu n'as pas à repayer :**
>
> 1. **Les gardes du serveur passent avant la boîte de confirmation**, pas après. iOS affichait un dialogue « êtes-vous sûr ? », l'utilisateur confirmait, et le serveur refusait ensuite — l'enchaînement donnait l'impression que rien ne se passait. C'est le correctif D2, dans `ParentStore.swift` (`refuseDeletionBeforeConfirming`).
> 2. **Un refus s'affiche à côté du champ qui l'a causé**, jamais seulement dans une boîte. C'est D5, et c'est ce qui a rendu visible un refus `OL004` (« reconnectez-vous ») qui était tombé dans le vide pendant toute une recette.
> 3. **La suppression du compte est exigée par Google**, comme par Apple, et la page web équivalente doit exister. Elle est déjà là.
>
> Le mot de confirmation vient de `ui_strings` (`settings.delete.keyword`) et il est **sensible à la casse** en base ; la fonction `delete_account` vérifie dans l'ordre la fraîcheur de connexion (300 s, code `OL004`), l'existence du parent, le mot de confirmation, puis le code parental. Ne réécris aucune de ces vérifications en Kotlin : affiche ce que le serveur renvoie.
>
> **Ce qui marque la fin :** le parcours complet tourne sur l'AVD avec un compte **éphémère** créé et supprimé dans la même exécution, la limite de profils vient de SQL, la suppression du compte marche et sa cascade est vérifiée, les tests `:core` et Compose passent, le job `android` est vert, et les captures clair et sombre des écrans touchés sont dans la PR sous `docs/screens/android/a2/`.
>
> Sobriété, inchangée : `xcrun simctl list devices booted` avant l'émulateur — la session iOS fait sa recette du lot C en ce moment, donc il y a de fortes chances qu'un simulateur soit allumé ; fais la partie sans émulateur et dis-le-moi plutôt que de lancer les deux. `df` avant chaque build, arrêt sous 30 Go. `./gradlew --stop` et émulateur éteint à la fin.
>
> **Rappel : A3 reste bloqué** jusqu'à ce que la fonction SQL de la série existe (« PR G »). Elle est en cours côté iOS, après son lot C.
>
> Tu pousses, CI verte, rapport, **tu t'arrêtes**.
