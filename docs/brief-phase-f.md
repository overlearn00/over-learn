# Brief de la phase F — administration complète

Reçu d'Ibrahima le 2026-11-10, recopié VERBATIM avant de coder.

> PR #21 checked live by Claude (landing reads `plans`). Start phase F
> (complete admin) per docs/plan-design-v2.md, including every TACHES.md item
> tagged phase F (ICU validation on ui_string save, admin group labels, FAQ as
> an ordered table, the families-read decision left open for Ibrahima). Phase F
> stops for audit before merge, as planned. Report in French: done / not done
> with the reason.

## Ce que ce brief désigne, en clair

1. La section **F — Complete admin** du plan `docs/plan-design-v2.md` :
   tableau de bord (tuiles, grille de couverture matière × niveau, actions
   rapides, activité récente), tous les écrans de gestion en vraies tables
   (en-têtes, pastilles d'état, filtres, recherche, actions de ligne, états
   vides) et en formulaires, et le **contenu du site public piloté depuis
   l'administration** (textes de l'accueil et d'`/etablissements` groupés par
   page, questions fréquentes traduisibles en table ordonnée, visuel du bandeau
   depuis la médiathèque, tarifs depuis les formules).
   Fin de phase : « Aïda peut changer n'importe quel texte, contenu ou réglage
   sans développeur. »

2. Les quatre points de `TACHES.md` marqués phase F :
   - valider la syntaxe ICU à l'enregistrement d'un `ui_string` (audit PR 19) ;
   - les intitulés des cinq groupes de la colonne d'administration (laissés de
     côté à la phase B, faute de migration) ;
   - la FAQ en table ordonnée (laissée de côté à la phase C) ;
   - **à trancher par Ibrahima** : les lectures de familles par l'équipe
     passent-elles seulement par des fonctions journalisées ? (audit PR 18,
     point 6 — « à ne pas démarrer sans l'accord d'Ibrahima »).

3. La phase F **s'arrête pour l'audit avant la fusion** : elle contient des
   migrations, et c'est la règle du plan design v2.

4. Rapport final en français, qui dit aussi ce qui n'a pas été livré et
   pourquoi.
