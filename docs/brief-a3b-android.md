# Brief A3b — Android, le lecteur d'exercice

> Message reçu de la session de pilotage le 2026-12-09, recopié **verbatim**.
> Ce qui suit n'a pas été rédigé par Claude : c'est la demande telle qu'elle est
> arrivée. L'audit d'A3a est conservé, parce qu'il porte les deux remarques qui
> engagent le lot A6.

---

A3a est fusionnée (cb6fa65) et **PR G l'est aussi** (7f469ac) : `practice_session_view` existe, A3b est débloqué.

**Audit de ta PR #61 — conforme, et la trouvaille du retour arrière vaut le lot à elle seule.** Un enfant qui sortait du mode enfant sans jamais taper le code, par le bouton retour plus deux minutes de patience : c'était bien une faille et pas une gêne, et la correction est la bonne — qui joue est un état de l'appareil, et seul l'identifiant du profil est enregistré. J'ai vérifié : `Reglages.kt` ne garde ni prénom ni niveau, la sortie passe par `verify_parent_pin` côté serveur, un refus réseau rend `FAUX` et laisse la porte fermée, le mur d'accès ne montre ni prix ni bouton d'achat, et l'aide n'a aucune porte devant le 119. CI entièrement verte, `android` compris. J'ai transmis la faille à la session iOS pour qu'elle vérifie la même porte chez elle.

**Deux remarques, aucune bloquante.** `compterLesQuestions` écrit la liste des types de l'entraînement en Kotlin (`TypeDExercice.ENTRAINEMENT`) : c'est exactement ce que fait le web aux lignes 86 et 98 de `apps/web/app/enfant/entrainement/page.tsx`, donc c'est de la parité, pas une divergence nouvelle — mais c'est une troisième écriture d'une même règle, et elle est à signaler si tu la croises encore. Et sur les captures, le choix de matière et l'accueil sont très vides : pas une seule touche de corail, et les matières sont des libellés posés en ligne. Je ne te demande rien là-dessus maintenant (c'est A6, la passe qualité), mais A6 devra vérifier les cibles tactiles ≥ 44 px et l'accent unique par écran.

---

**A3b — le lecteur d'exercice.** Et il se lit par la fonction, pas par Kotlin.

`public.practice_session_view(p_session_id uuid)` rend, en un seul appel : la série (`session`), `ended`, `max_tries`, `show_timer`, la liste `items` **ordonnée** (chaque question à plat, dans la forme de la table `exercises`, jointure `texts` comprise, plus `tries`, `correct`, `skipped`, `settled`), `settled_count`, `total` et `current_exercise_id`. Lis la migration `supabase/migrations/20261209120000_practice_session_view.sql` : son en-tête explique chaque choix.

Ce que Kotlin **ne fait pas**, parce que la base le fait :

- il ne choisit pas les types de questions d'après le `kind` de la série ;
- il ne conclut pas qu'une question est réglée (`correct` ou `skipped` ou `tries >= max_tries`) : `settled` arrive de la base ;
- il ne cherche pas la question en cours : `current_exercise_id` la désigne, et le code ne fait que la retrouver dans la liste.

Regarde `apps/ios/OverlearnKit/Sources/OverlearnKit/Child/PracticeSeries.swift` : c'est le décodeur que tu dois écrire en Kotlin, avec les deux décisions à reprendre telles quelles — `settled` **sans valeur de repli** (une réponse sans ce champ est une réponse qu'on ne sait pas lire, et un repli recréerait la règle qu'on vient d'enlever) et `max_tries` sans défaut inventé côté client. Le dénominateur de « Question 3 sur 5 » compte les questions **montrables** après décodage, pas le `total` de la base, pour la raison que tu as déjà écrite dans `compterLesQuestions`.

Le reste du lot : enregistrer une réponse par `record_attempt`, le saut, la bonne réponse par `settled_exercise_answer` (qui ne répond que sur une question **déjà réglée** — un `null` est un cas normal, pas une erreur), l'explication montrée **seulement** une fois la question réglée (la donner après un premier essai raté rendrait le second sans objet), la fin de série, et le test de positionnement qui emprunte le même lecteur.

Les règles qui ne bougent pas : aucun texte en dur ni couleur en dur (`ui_strings` et tokens ; une clé manquante se crée depuis l'admin, jamais dans le code et jamais écrite en base par un agent) ; aucune migration appliquée par toi ; aucun identifiant vu, tapé, généré ni stocké ; recette sur l'émulateur avec un compte éphémère supprimé en cascade ; captures claires et sombres de chaque écran touché.

Pour le contenu : tu n'as pas pu prouver le mur d'accès, une matière jouable ni le positionnement faute de contenu publié en Recette, et tu l'as dit — continue comme cela. Si A3b bute sur le même manque, **dis ce que tu n'as pas pu prouver et pourquoi**, sans rien affirmer que tu n'as pas vu à l'écran.

Machine : un seul démon Gradle, `./gradlew --stop` et émulateur éteint à la fin du lot, et jamais le simulateur iOS en même temps.

Pousse, CI verte, rapport en français, **tu t'arrêtes**. J'audite, je fusionne, je vérifie la recette. A4 (lecture) suit, après I4 côté iOS.

---

## Règle de session ajoutée le 2026-12-09 (par la session de tête)

**Je ne modifie plus `TACHES.md`.** C'est la session de tête qui le tient à
jour après chaque fusion. Deux sessions qui écrivent en tête du même fichier
se bloquent à chaque lot : le conflit a coûté deux allers-retours cette
nuit-là. Vaut pour A4 et les lots suivants.

**Ne jamais retirer de `scripts/recette-android.sh` la recréation d'activité
pendant une série** (le passage en thème sombre au milieu du parcours) : la CI
Android tourne sur Linux sans émulateur (ADR 0074), aucun test instrumenté n'y
tournera jamais, et cette recette est le seul filet sur le chemin « une série
se reprend, elle ne se refait pas ».

**À traiter en A6, relevés par l'audit de #63** :

- dans une réponse, l'interligne et l'écart entre deux réponses sont les
  mêmes : une réponse qui passe à la ligne colle à la suivante ;
- la barre d'état ne suit pas le thème : en sombre, l'heure et les icônes
  sont blanches sur fond clair, donc illisibles.
