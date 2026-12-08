# ADR 0060 — Un test de fumée après le déploiement

**Date :** 2026-12-02 · **Statut :** accepté · **Phase :** transverse (CI)

> **Une conséquence de cet ADR est dépassée :** les trois secrets
> `FUMEE_PARENT_*` n'existent plus. Le compte de fumée est créé et effacé
> par le job lui-même, à chaque exécution — voir
> [ADR 0065](0065-le-compte-de-fumee-est-ephemere.md). Tout le reste de cet
> ADR tient : le job reste une alarme après le déploiement, un manque y est
> une erreur et non un saut, et il ne grandit pas.

## Contexte

Le 2026-12-02, quatre fusions ont migré la base de recette sans jamais mettre
l'application en ligne. La cause est corrigée ailleurs (ADR 0056, section
« Correctif du 2026-12-02 » : un `success()` implicite qui regardait tout
l'amont). Cet ADR traite l'autre moitié du problème — **pourquoi personne ne
l'a vu pendant quatre fusions**.

Tout était vert. `Recette` affichait `migrate=success`, et un job sauté n'est
pas un job en échec. Les 143 parcours Playwright étaient verts aussi, et ils ne
pouvaient pas ne pas l'être : **ils jouent le web et la base du même commit**,
sur une base jetable créée pour l'occasion. Ils prouvent que le code est
cohérent avec lui-même.

Or le défaut n'était pas une incohérence du code. C'était un **décalage entre
deux versions** : base des lots 1 à 3, application de la PR 38. Aucun test
portant sur un seul arbre ne peut voir ça, par construction.

Les deux parcours cassés en ligne :

1. **supprimer un enfant ou un compte.** Le lot 1 a remplacé les suppressions
   directes par des fonctions SQL qui exigent le code parental. L'application
   en ligne appelait encore ce qui n'existait plus ;
2. **enregistrer une préférence de lecture.** Le lot 3 a révoqué l'écriture
   directe sur `children.reading_preferences` au profit de
   `set_reading_preferences`. L'application en ligne écrivait encore en direct.

Le second est le plus instructif. L'écran de confort de lecture enregistre à
chaque changement, sans bouton, et **sans attendre la réponse** (`void
onSave(next)`). Un refus de la base ne produit donc aucun message : l'enfant
déplace le réglage, le voit s'appliquer dans l'aperçu, et le perd au
rechargement. Une panne parfaitement silencieuse, des deux côtés — ni la CI ni
l'utilisateur ne la signalent.

## Décision

Un job `fumee` dans `deploy.yml`, **après `deploy`**, qui joue ces deux gestes
contre le site réellement en ligne, avec les identifiants de la famille de test
jetable.

Ce qu'il est, et ce qu'il n'est pas :

- il vérifie **la frontière** entre l'application en ligne et la base en ligne.
  Rien d'autre. Ce n'est pas une seconde suite de recette, et il ne grandira
  pas : chaque parcours ajouté ici est un parcours qui tourne sur un site
  partagé, à chaque fusion ;
- il tourne **après** le déploiement, car vérifier l'ancienne version ne dit
  rien de la nouvelle ;
- **un échec ne défait rien.** La base est migrée, l'application est en ligne.
  C'est une alarme, pas une barrière. Le job dit « la base et l'application ne
  se parlent plus » — la réparation est une décision humaine.

### Les quatre garde-fous, et pourquoi chacun

Ce test écrit sur un vrai site. Chaque garde-fou répond à une manière précise
de se tromper.

1. **Liste blanche d'adresses, dans le fichier.** `FUMEE_BASE_URL` doit figurer
   dans une liste de domaines exacts de `playwright.fumee.config.ts`. Pas un
   motif : « tout ce qui contient over-learn » attraperait le domaine de
   production le jour où il existera. Ajouter une adresse demande de modifier
   le fichier, donc une relecture — pas de changer une variable.
2. **Aucune clé secrète.** Le test ne voit que ce qu'un parent voit, par
   l'interface. Il n'importe pas `adminClient` des helpers locaux. La clé
   `service_role` ne quitte jamais le serveur, et un test de fumée n'est pas
   une raison d'en sortir. Conséquence assumée : la preuve de la suppression
   est « le profil a disparu de la liste » et non « la ligne a disparu de la
   table ». C'est la preuve que le parent a, et elle suffit pour une alarme.
3. **Il crée l'enfant qu'il supprime.** Jamais une donnée qu'il n'a pas écrite
   lui-même : la famille de recette sert aussi à autre chose, et Aïda peut
   travailler en même temps. Le prénom porte `[QA]` et l'horodatage, suivant la
   règle de `docs/brief-recette-manuelle.md`.
4. **Un secret manquant est une erreur, pas un saut.** Tant que les trois
   secrets ne sont pas posés, le job échoue en nommant ceux qui manquent. C'est
   la leçon directe du défaut : ce qui se dérobe en silence finit par ne plus
   jamais tourner, et rien n'est rouge pour le dire.
5. **Le ménage d'avant.** Le test commence par supprimer les profils dont le
   prénom commence par `[QA] fumee`, puis seulement crée le sien. Une exécution
   qui s'arrête au milieu — coupure réseau, runner tué, `deploy` relancé —
   laisse son profil derrière elle, et le compte a une limite de **deux**
   profils : au deuxième reste, le bouton « Ajouter un enfant » disparaît et
   plus aucune exécution ne peut repartir. Sans ce ménage, un seul incident
   suffisait à casser l'alarme en permanence, pour une raison étrangère à ce
   qu'elle surveille.

   Le ménage passe par **la même fonction que le geste testé**, et c'est voulu :
   un ménage qui emprunterait un autre chemin ne prouverait rien sur celui-là.
   Et il ne supprime que le préfixe de ce test — un `[QA]` d'une autre
   provenance ne nous appartient pas.

## Conséquences

- Trois secrets de plus, à poser par Ibrahima (`docs/environnements.md`) :
  `FUMEE_PARENT_EMAIL`, `FUMEE_PARENT_PASSWORD`, `FUMEE_PARENT_PIN`. **Jusque
  là, chaque fusion finit sur un `fumee` rouge** — voulu, et sans effet sur la
  mise en ligne.
- Le compte de fumée doit garder une place libre dans sa limite de profils,
  sinon le bouton d'ajout n'existe pas. Le job le dit explicitement plutôt que
  d'échouer sur « élément introuvable », et il précise qu'aucun reste
  `[QA] fumee` ne l'explique — donc que la place manque pour une autre raison.
- `enterChildMode` des helpers locaux n'est **pas** réutilisable ici : il
  construit `new RegExp(name)`, et dans une expression régulière `[QA]` est une
  classe de caractères qui vaut « Q ou A ». `new RegExp(prenom).test(prenom)`
  rend `false` sur nos prénoms. Le test de fumée a donc sa propre entrée en mode
  enfant, qui cherche le nom comme une CHAÎNE. À retenir pour tout parcours qui
  nommerait ses données avec des crochets.
- Quelques minutes d'Actions par fusion (installation, navigateur, un
  parcours). À comparer au coût réel de l'incident : quatre fusions et une
  soirée à chercher pourquoi le site ne suivait pas la base.
- La recette manuelle de ces deux gestes n'a plus à être refaite à la main
  après chaque lot.

## Ce qu'on ne fait pas, et pourquoi

- **Étendre `fumee` aux autres parcours.** Chaque ajout écrit davantage sur un
  site partagé et rallonge chaque fusion, pour une couverture que les 143
  parcours locaux assurent déjà mieux. Ce job ne couvre que les gestes qui
  traversent une frontière déplacée par une migration.
- **Le faire tourner avant `deploy`, en préversion.** Une préversion n'est pas
  ce qui sera en ligne, et le défaut qu'on cherche naît précisément du passage
  en ligne.
- **Bloquer la mise en ligne sur son résultat.** Il tourne après ; il ne peut
  rien empêcher. Le rendre bloquant demanderait de déployer en préversion,
  vérifier, puis promouvoir — une chaîne plus longue, pour un dépôt où une
  fusion par soir est déjà un rythme soutenu. À revoir si les familles
  arrivent.
