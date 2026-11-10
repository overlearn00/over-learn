# ADR 0042 — Le site public, le tarif annoncé, et une démonstration sans compte

Date : 2026-11-10 · Statut : accepté

## Contexte

La page d'accueil tenait en un bandeau, trois cartes et deux boutons. Elle
disait ce qu'était le produit, pas ce qu'il faisait — et elle demandait de
créer un compte pour le découvrir, alors que l'inscription publique est fermée.

Trois décisions à prendre, et elles se tiennent.

## Décision 1 — la démonstration passe avant l'inscription

Tant que `public_signup_open` vaut faux, l'appel à l'action du site est
**« Essayer la démo »**, pas « Créer un compte ». `/demo` s'ouvre sans
authentification et montre trois choses : l'accueil d'un élève, un exercice
avec son explication, une lecture.

**Trois règles, tenues dans un seul fichier** (`app/demo/page.tsx`) :

1. **aucune authentification** — la page s'ouvre à `anon` et ne lit que des
   référentiels (les matières) et des textes d'interface ;
2. **aucune écriture** — pas de tentative enregistrée, pas de cookie, pas de
   compte. La question jouable vit entièrement dans le navigateur ;
3. **aucun contenu de la bibliothèque** — le texte et l'exercice sont des
   figurants écrits dans `ui_strings`.

Le troisième point mérite son explication, parce qu'il va contre l'intuition.
Lire le contenu de démonstration (`is_demo`) depuis la base aurait semblé plus
« vrai ». Mais ce contenu est supprimable d'un clic depuis `/admin/simulation` :
la vitrine du produit se serait vidée le jour où Aïda nettoie la base de
recette. Une page publique ne doit dépendre d'aucune donnée qu'un écran
d'administration peut effacer.

Conséquence assumée : la démonstration montre toujours le même exercice. C'est
une vitrine, pas un essai gratuit.

### Pourquoi la question jouable connaît sa réponse, et pas les vrais exercices

Le `correct_choice_id` des exercices n'est **pas** lisible par un client : le
privilège `select` ne lui est pas donné sur cette colonne. C'est ce qui permet
de servir un exercice sans servir sa solution.

La question de la page d'accueil, elle, porte sa réponse dans le code du
navigateur — parce que ce n'est pas un exercice de la bibliothèque mais un
texte de démonstration, et parce qu'il n'y a rien à protéger : on ne note
personne, on montre que **l'explication arrive dans les deux cas**.

## Décision 2 — deux prix, et ce n'est pas une incohérence

Le site public annonce un tarif, lu dans `app_settings`
(`public_price_month_cents`, `public_price_currency`). L'écran d'abonnement du
parent, lui, continue de n'afficher **aucun montant**.

Ce n'est pas un oubli, c'est la même règle vue des deux côtés :

- le **prix annoncé** est une promesse commerciale. Aïda l'ajuste depuis
  l'administration, sans migration et sans développeur ;
- le **prix prélevé** est ce qui part du compte bancaire d'un parent. Il vit
  chez Stripe, et l'afficher de mémoire garantirait qu'il en diverge un jour.

Tant que Stripe n'est pas branché, la page le dit (`site.pricing.soon`) plutôt
que d'afficher un bouton qui ne mène nulle part.

## Décision 3 — `public_signup_open` décide de ce que le site RACONTE

Ce réglage masque le bouton « Créer un compte » et fait répondre
`/inscription` par une explication. **Il ne ferme rien.** Cacher un bouton
n'empêche personne d'appeler l'API d'authentification.

La vraie fermeture est l'interrupteur « Allow new users to sign up » du tableau
de bord Supabase. Les deux se posent ensemble, et `docs/environnements.md` le
dit. Le réglage vaut **faux** dans sa migration — un projet neuf s'ouvre fermé —
et `supabase/seed.sql` le passe à vrai **en local uniquement**, sans quoi la
moitié des parcours de bout en bout ne pourrait plus commencer.

La page d'inscription reste accessible et explique, au lieu de répondre 404 :
une adresse qui ne répond plus se lit comme une panne, pas comme une décision.

## Ce que cette décision ne fait pas

- **Aucune adresse de contact** sur la page `/etablissements`. Il n'en existe
  pas encore, et en inventer une publierait une adresse morte sur la page que
  liront des chefs d'établissement. La section dit que le contact n'est pas
  ouvert et renvoie à la démonstration.
- **La FAQ vit dans `ui_strings`**, six questions numérotées, et non dans une
  table ordonnée. Aïda peut déjà les corriger depuis `/admin/textes-interface`
  le jour où cette livraison est fusionnée ; la table viendra avec la phase F,
  qui ouvre l'administration du contenu du site public.
- **Toute la rédaction est provisoire.** Chaque ligne porte « à valider par
  Aïda » dans sa colonne `context`, donc la mention est affichée à côté du
  champ dans l'écran d'administration — et pas enterrée dans un commentaire de
  migration que personne ne relit.
