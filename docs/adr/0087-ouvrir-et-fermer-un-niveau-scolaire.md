# ADR 0087 — Ouvrir et fermer un niveau scolaire

- **Date** : 2026-12-10
- **Statut** : accepté
- **Lot** : N5 (« n'annoncer que les niveaux servis »), brief dans
  [`docs/brief-n5-niveaux-annonces.md`](../brief-n5-niveaux-annonces.md)
- **En rapport avec** : [ADR 0064](0064-seul-le-deploiement-ecrit-dans-la-recette.md)
  pour qui écrit dans la base de Recette, et
  `docs/ios/depot-app-store.md` § 0.3 pour le garde-fou que cet écran rend
  actionnable (motif de rejet 2.1 d'Apple : une application vide)

## Le problème

Les douze niveaux (CP → Terminale) sont semés `is_active = true` et seule la
Quatrième a du contenu publié. Le dessin de la base était déjà juste : ouvrir
ou fermer un niveau est une écriture dans `school_levels.is_active`, sans
migration ni déploiement, et la RLS (`school_levels_read_active`) ne montre aux
familles que les niveaux actifs. La politique d'écriture existait aussi
(`school_levels_write_staff`, `for all`, pour `admin` et `editor`).

Il manquait l'**écran**. Et trois choses que l'écran seul n'aurait pas réglées.

## Décision 1 — La couverture prend un paramètre, on ne la recompte pas

`content_coverage()` croisait `subjects` et `school_levels` en ne gardant que
les **actifs**. Juste pour le tableau de bord ; aveuglant pour l'écran des
niveaux : un niveau fermé n'a pas de case, donc rien ne dit s'il a du contenu,
donc personne ne peut décider de le **rouvrir**.

Trois voies possibles :

1. un second comptage, côté écran des niveaux. **Refusé** : deux comptages
   dérivent toujours, et l'écart se découvre en réunion ;
2. retirer le filtre `l.is_active` de la fonction. **Refusé** : le tableau de
   bord gagnerait des colonnes que personne n'a demandées, et le compte de
   « cases vides » changerait de sens du jour au lendemain ;
3. un **paramètre** `p_include_closed boolean default false`. **Retenu.**

`content_coverage()` sans argument compte exactement ce qu'elle comptait : le
tableau de bord ne change pas, et un seul corps SQL compte pour tout le
produit. Le prix à payer est un `drop` suivi d'un `create` — on n'ajoute pas un
argument sans remplacer la fonction, et deux surcharges rendraient
`content_coverage()` ambiguë alors que PostgREST l'appelle sans argument. Les
privilèges sont donc reposés dans la même migration (une fonction neuve est
exécutable par `PUBLIC`, ce que `supabase/tests/50_privileges.sql` refuse).

Le drapeau n'est **pas une porte** : la fonction reste `security invoker`, donc
c'est la RLS qui décide de ce qui est compté. Un parent qui passerait
`p_include_closed => true` ne verrait pas un niveau fermé qui n'est pas celui
de son enfant — c'est vérifié en pgTAP.

## Décision 2 — Le nombre d'enfants par niveau vit en base, en `security definer`

Avant de fermer la Seconde, l'écran doit dire combien d'enfants y sont
inscrits. Ce compte vit en base (`children_count_by_level()`) et non dans
Next.js : iOS et Android auront le même écran d'équipe, et une règle écrite
côté web ne serait appliquée que sur un client sur trois.

`SECURITY DEFINER`, et c'est le choix qui demandait une justification.
`children_select_staff` n'ouvre la lecture des profils qu'à `admin` et
`support` : un `editor` — qui a pourtant le droit de fermer un niveau — n'en
lit **aucun**. En `security invoker`, la fonction lui aurait rendu **zéro
partout**, et il aurait fermé un niveau en croyant qu'il ne portait personne.
C'est le défaut « un refus affiché en zéro » déjà payé une fois sur la grille
de couverture (revue de la phase D).

Trois bornes posées avec elle :

- elle rend un **nombre par niveau**. Aucun prénom, aucun identifiant, aucun
  chemin de retour vers un enfant ;
- elle **refuse** explicitement (42501) qui n'est pas de l'équipe, au lieu de
  rendre une grille vide : l'écran peut alors dire « je ne sais pas » plutôt
  que « zéro » ;
- `set search_path = ''` et noms qualifiés, comme toute fonction privilégiée du
  projet.

## Décision 3 — Un parent lit le niveau de son propre enfant, même fermé

C'est le défaut le plus grave du lot, et il vit **hors** de l'écran livré.

`child_for_device` et `children_for_device` joignent `school_levels` pour
rendre `level_label`, en `security invoker`. Fermer la Seconde pendant qu'un
enfant y est inscrit rendait donc ce label `null` pour son parent : la fiche,
le tableau de bord familial et l'accueil de l'enfant retombaient sur le code
brut (« 2nde »). Et la fiche construisait son menu de niveaux avec
`getActiveLevels` : le champ désignait alors un **autre** niveau que celui que
la base contient, et « Enregistrer » — après une simple correction de prénom —
déplaçait l'enfant sans que personne ne l'ait demandé.

Deux corrections, et elles ne sont pas au même endroit :

- **en base**, une politique de lecture additive,
  `school_levels_read_own_child` : un parent lit le niveau que porte l'un de
  ses enfants, fermé ou non. Bornée au strict nécessaire, elle ne révèle rien
  qu'il ne sache déjà — c'est lui qui a inscrit son enfant à ce niveau — et le
  sous-select sur `children` reste soumis à la RLS de `children`. Elle vit en
  base **parce que les trois clients lisent la même fonction** : un repli écrit
  côté web aurait laissé iOS et Android afficher le code ;
- **côté écran**, `getLevelsForChild` garde le niveau de l'enfant dans la
  liste, à sa place dans l'ordre scolaire et sélectionné, et l'écran explique
  la situation au parent (`children.level.closed.hint`). Le niveau fermé d'un
  AUTRE de ses enfants, lui, n'entre pas dans le menu de celui-ci.

Ce brief disait « n'écris pas de politique », et il avait raison sur les droits
d'**écriture** : ils existaient déjà. Cette politique-ci est une politique de
**lecture**, et le besoin n'apparaît qu'une fois qu'on peut fermer un niveau
pour de vrai. Elle est nommée ici pour que l'écart soit visible en relecture.

## Décision 4 — L'administration voit les niveaux fermés, marqués

Onze écrans d'administration filtrent par niveau avec la liste des niveaux
actifs. Si fermer la Cinquième la retirait de ces filtres, le contenu qu'Aïda y
écrit deviendrait introuvable dans l'outil même qui sert à l'écrire — alors que
le but de la fermeture est précisément de **préparer** l'ouverture.

`getStaffLevels` ne pose donc pas le filtre `is_active`, et marque les niveaux
fermés par un texte de `ui_strings` (`admin.level.closedOption` → « Seconde
(fermé) »). Ce n'est pas une entorse : `school_levels_write_staff` est `for
all`, donc `admin` et `editor` ont déjà le droit de lire les niveaux fermés — et
eux seuls. Un compte `support` ou `tutor` n'y verra que les niveaux actifs, et
c'est la RLS qui le décide, pas le code.

Les deux écrans qui **créent** un profil d'enfant (`/bienvenue/enfant` et
`/espace-parent/enfants/nouveau`) gardent `getActiveLevels` : on n'inscrit
personne à un niveau qu'on n'annonce pas.

## Ce que ce lot ne décide pas

Quels niveaux rester ouverts. C'est une décision d'Ibrahima et d'Aïda, prise
depuis l'administration une fois l'écran en ligne. Ce lot ne ferme aucun
niveau : les douze restent proposés.
