# Brief A3a — Android, le mode enfant (première moitié d'A3)

> **Ce brief a été rédigé par Claude (la session qui pilote le projet), pas par
> Ibrahima.** Il est recopié ici mot pour mot, comme l'exige `CLAUDE.md`, pour
> qu'on sache plus tard ce qui avait été demandé — et par qui.
>
> Reçu le 2026-12-09, en même temps que l'audit d'A2 (PR #59, fusionnée en
> `a4ff9d2`). Les deux premières parties du message portent sur A2 ; elles sont
> conservées parce qu'elles contiennent un incident de dépôt et deux dettes.

---

**A2 audité et fusionné** (`a4ff9d2`). Vérifié moi-même : **aucune garde réécrite en Kotlin** — la limite de profils vient de `children_count` et `max_children` rendus par le serveur, le code parental passe par `verify_parent_pin`, le mot de confirmation n'est pas comparé côté client, et `delete_account` fait la cascade. Les polices sont converties depuis les WOFF2 du dépôt par `scripts/polices-android.py`, avec les licences OFL citées fichier par fichier : aucun téléchargement, aucune provenance douteuse. Tu as même attrapé ce que je n'avais pas vu en te donnant la commande — Fraunces a pour défauts `wght 900` et `opsz 9`, donc sans piloter les axes on aurait eu du très gras dessiné pour du 9 points.

**Les quatre défauts que tu as trouvés sur l'appareil valent plus que le reste du lot**, parce qu'aucun ne se voit en relisant du code : l'action qui passe sous le bas de l'écran quand la liste des niveaux s'allonge, la session d'un compte supprimé ailleurs qui laisse l'app dans une impasse sans sortie, le changement de thème qui renvoie le parent au début de sa navigation, et les étiquettes de test d'une boîte de dialogue non exportées parce que la boîte vit dans une autre fenêtre. C'est exactement ce que la recette sur appareil est là pour trouver.

**Un incident de ma part, et tu dois le savoir** : en nettoyant les branches après la fusion de la PR #58, j'ai supprimé la branche de ta PR #59 **avant** de l'avoir fusionnée, ce qui a fermé la PR. Rien n'est perdu — j'ai récupéré ton commit par `refs/pull/59/head`, résolu le conflit de `TACHES.md` avec `main`, repoussé la branche, réouvert la PR et fusionné. Si tu retrouves une branche locale qui diverge de ce qui est sur `main`, c'est de là que ça vient : prends `origin/main` pour référence.

**Deux dettes que tu as notées et que je garde ouvertes** : l'écran « À propos » doit porter les licences OFL des deux polices (c'est une obligation de la licence, pas un détail — à tenir avant A7), et la clé `common.retry` manque dans `ui_strings`, donc l'écran d'impasse n'offre que « Se déconnecter ». Cette clé-là se crée dans l'admin par Aïda ou par une migration de contenu ; ne l'écris pas en dur en attendant, et ne la crée pas toi-même sur Recette.

---

**A3 est découpé en deux, et tu prends la première moitié maintenant.**

La fonction SQL de la série (« PR G ») est en cours côté iOS. Donc :

**A3a — maintenant** : l'accueil enfant avec l'exercice du jour et son état « déjà fait » (`daily_exercise`), le choix de matière avec le mur d'accès enfant (**ni prix, ni bouton d'achat** — c'est la règle des deux boutiques et c'est aussi la bonne chose à faire), le test de positionnement s'il existe pour le niveau, la page d'aide, et la sortie du mode enfant par le code.

**Sur l'aide, aligne-toi sur ce qu'iOS vient d'établir en lisant le web** : les numéros publics sont des liens d'appel directs, **sans porte parentale**, et dans un ordre qui est une décision — l'enfance en danger d'abord. Rien n'est journalisé, aucune tentative stockée. Demander un code à un enfant qui veut appeler le 119 lui opposerait l'adulte dont il cherche peut-être à parler. L'écran doit s'ouvrir **même si le modèle est en erreur ou l'appareil hors ligne** : il ne dépend d'aucun état chargé.

**Sur la sortie du mode enfant** : le bon code ramène à « Qui joue ? », **pas** à l'espace parent — sinon l'enfant qui a vu le code se taper arrive sur les réglages et la suppression du compte. Et le **retour arrière système** ne doit pas permettre de sortir du mode enfant : c'est le point qui n'a pas d'équivalent iOS, ton ADR 0072 le traite, tiens-le et teste-le.

**A3b — après ta PR G fusionnée** : le lecteur d'exercice. Tu n'écris **pas** la dérivation de la série en Kotlin en attendant, même proprement, même testée. Si tu en croises le besoin dans A3a, arrête-toi et dis-le-moi.

**Ce qui marque la fin d'A3a** : le parcours tourne sur l'AVD avec un compte éphémère, tests `:core` et Compose verts, job `android` vert, captures clair et sombre sous `docs/screens/android/a3a/`, et le rapport qui dit ce qui n'a pas été livré.

Sobriété inchangée : `xcrun simctl list devices booted` avant l'émulateur (la session iOS travaille sur du SQL en ce moment, donc la place devrait être libre), `df` avant chaque build, arrêt sous 30 Go — il reste 39 Go et ton lot A1 en a coûté 4. `./gradlew --stop` et émulateur éteint à la fin.

Tu pousses, CI verte, rapport, **tu t'arrêtes**.
