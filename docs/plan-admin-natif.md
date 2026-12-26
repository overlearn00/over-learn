# L'administration native, iPhone et Android

**Ce plan est rédigé par Claude, le 2026-12-26.** La demande d'Ibrahima, mot
pour mot :

> Il faut que l'admin puisse gérer tout depuis l'app

> Je veux que le panel admin soit 100% parité entre web et les app ios et and...
> Prend pas de raccourci. Prend le temps et fais moi bien les choses

## Ce qui est décidé

- Écrans **natifs** (SwiftUI et Compose). Pas de site affiché dans l'app.
- **Même périmètre que le web** : chaque écran, chaque action, chaque rôle,
  chaque message de refus. Une action absente d'une app est un manque à finir,
  pas une variante.
- Le second facteur reste **obligatoire** (ADR 0029). Il se saisit et s'inscrit
  dans l'app. Sans lui, la base ne montre rien.
- La clé `service_role` et la clé Stripe ne vont jamais dans une app.
- L'administration est inaccessible à un compte parent, au mode enfant et à la
  démonstration. La base reste la vraie barrière.
- Les textes viennent de `ui_strings` : 575 clés `admin.*` existent déjà.
  On les réutilise ; on n'en ajoute que si l'écran natif en a besoin.

## Les 22 rubriques du menu

| Rubrique            | Rôles             | Lot |
| ------------------- | ----------------- | --- |
| Tableau de bord     | admin, éditeur    | A1  |
| Sécurité            | toute l'équipe    | A1  |
| Exercices           | admin, éditeur    | A2  |
| Textes              | admin, éditeur    | A2  |
| Leçons              | admin, éditeur    | A2  |
| Matières            | admin, éditeur    | A3  |
| Niveaux             | admin, éditeur    | A3  |
| Thèmes              | admin, éditeur    | A3  |
| Badges              | admin, éditeur    | A3  |
| Avatar              | admin, éditeur    | A3  |
| Textes d'interface  | admin, éditeur    | A3  |
| Foire aux questions | admin, éditeur    | A3  |
| Site public         | admin, éditeur    | A3  |
| Médias              | admin, éditeur    | A4  |
| Import, export      | admin, éditeur    | A4  |
| Familles            | admin, assistance | A5  |
| Journal             | admin             | A5  |
| Réglages            | admin             | A5  |
| Formules            | admin             | A5  |
| Mentions légales    | admin             | A5  |
| Équipe              | admin             | A5  |
| Simulation          | admin             | A5  |

(L'export n'est pas une entrée de menu ; il se fait depuis les listes.)

## Les actions à retrouver dans les deux apps

La colonne « Côté serveur » dit ce qui ne peut pas partir du téléphone.

| Lot | Actions du web                                                                                                              | Côté serveur                 |
| --- | --------------------------------------------------------------------------------------------------------------------------- | ---------------------------- |
| A1  | `verifyFactorAction`, `unenrollFactorAction`, inscription du facteur                                                        | non                          |
| A2  | `createExerciseAction`, `updateExerciseAction`                                                                              | non                          |
| A2  | `createTextAction`, `updateTextAction`, `createLessonAction`, `updateLessonAction`                                          | non                          |
| A2  | `changeStatusAction`, `restoreRevisionAction`, `deleteContentAction`, historique, aperçu, traduction, date de mise en ligne | non                          |
| A3  | `updateSubjectAction`, `updateLevelAction`, `createThemeAction`, `updateThemeAction`                                        | non                          |
| A3  | `createBadgeAction`, `updateBadgeAction`, statut des pièces d'avatar, `updateUiStringAction`                                | non                          |
| A3  | `saveFaqItemAction`, `moveFaqItemAction`, `deleteFaqItemAction`, `updateHeroMediaAction`                                    | non                          |
| A4  | `uploadMediaAction` (image réencodée **sur l'appareil** avant l'envoi), `updateMediaAltAction`, `deleteMediaAction`         | non                          |
| A4  | import (modèle, vérification, envoi), export                                                                                | à trancher en A4             |
| A5  | recherche de famille, journal, `updateSettingAction`                                                                        | non                          |
| A5  | `createLegalVersionAction`, `updateLegalVersionAction`, `publishLegalVersionAction`                                         | non                          |
| A5  | `savePlanAction`, `togglePlanAction`, `movePlanAction`, `resyncPlanAction`                                                  | **oui** : alignement Stripe  |
| A5  | `inviteStaffAction`, `revokeStaffRoleAction`                                                                                | **oui** : invitation         |
| A5  | `createTestFamilyAction`, `setTestTimeAction`, `resetTestFamilyAction`, `deleteDemoContentAction`, vue enfant               | **oui** : création du compte |

## Les lots

- **A1 — Socle, les deux apps.** Second facteur, aiguillage par rôle, menu,
  tableau de bord, sécurité, briques communes (liste, filtres, formulaire,
  statut, refus, confirmation).
- **A2 — Contenu.** Exercices, textes, leçons. Une session par app.
- **A3 — Référentiels et site.** Une session par app.
- **A4 — Médias, import, export.** Une session par app.
- **A5 — Suivi et système.** D'abord les points d'entrée serveur, puis une
  session par app.
- **A6 — Recette de parité.** Chaque ligne des deux tableaux est jouée sur les
  deux apps et comparée au web. Puis nouvelles versions TestFlight et Google
  Play.

## Une question ouverte, avant A5

Trois gestes exigent une clé secrète : inviter un membre, créer une famille de
test, aligner une formule sur Stripe. `CLAUDE.md` place ce code dans des Edge
Functions Supabase ; il vit aujourd'hui dans le site, sur Vercel, avec ses clés
déjà posées. À trancher par Ibrahima avant A5 ; rien d'autre n'en dépend.

## Suivi de parité

| Lot | Web | iPhone                               | Android                              |
| --- | --- | ------------------------------------ | ------------------------------------ |
| A1  | oui | écrit, pas encore vu sur un appareil | écrit, pas encore vu sur un appareil |
| A2  | oui | écrit, pas encore vu sur un appareil | à faire                              |
| A3  | oui | à faire                              | à faire                              |
| A4  | oui | à faire                              | à faire                              |
| A5  | oui | à faire                              | à faire                              |

### A1, ligne par ligne

Ajouté par le lot A1, le 2026-12-26. « Oui » veut dire écrit et compilé, pas vu sur
un appareil : la recette est le lot A6. La CI joue les épreuves d'écran d'iOS ;
celles d'Android, elle ne fait que les compiler.

| Ce que fait le web                                       | iPhone | Android |
| -------------------------------------------------------- | ------ | ------- |
| présenter un second facteur, choisir entre deux clés     | oui    | oui     |
| en inscrire un, le secret montré une fois                | oui    | oui     |
| en retirer un, seulement une fois vérifié                | oui    | oui     |
| aiguillage par rôle et par niveau de session             | oui    | oui     |
| administration fermée quand un enfant a la main          | oui    | oui     |
| aller à son espace parent et revenir                     | oui    | oui     |
| menu : 6 groupes, 22 entrées, filtre de rôle             | oui    | oui     |
| tuiles, couverture, nombre par statut, dernières actions | oui    | oui     |
| raccourcis « Commencer »                                 | texte  | texte   |

Les raccourcis mènent à des écrans des lots A2 à A4 : ils s'affichent avec « Pas
encore dans l'application » et deviendront des boutons avec eux.

**Ce que le plan ne disait pas**, trouvé en lisant le web : une assistance ou un
tutorat n'a pas droit au tableau de bord. Dans le lot A1, ces deux rôles arrivent
sur « Sécurité ».

### A2, ligne par ligne

Ajouté par le lot A2, le 2026-12-26. Même sens de « oui » que ci-dessus.

| Ce que fait le web                                             | iPhone         | Android |
| -------------------------------------------------------------- | -------------- | ------- |
| trois listes : mêmes colonnes, ordre, plafond de 200, compte   | oui            | à faire |
| filtres par statut, matière et niveau, niveau fermé annoncé    | oui            | à faire |
| liste vide, plafond atteint                                    | oui            | à faire |
| changer le statut depuis la liste                              | oui            | à faire |
| créer un exercice, un texte, une leçon                         | oui            | à faire |
| type d'un exercice modifiable tant qu'il n'a pas servi         | oui            | à faire |
| identifiant d'un texte modifiable tant qu'il est en brouillon  | oui            | à faire |
| texte rattaché, propositions, bonne réponse, explication       | oui            | à faire |
| leçon : 20 sections au plus, nature de chacune                 | oui            | à faire |
| éditer langue par langue, langue vide signalée                 | oui            | à faire |
| saisie gardée après un refus, mêmes phrases                    | oui            | à faire |
| date de mise en ligne, dans le fuseau du compte                | oui            | à faire |
| motif de non-publication et de non-suppression, lus en base    | oui            | à faire |
| supprimer, avec confirmation                                   | oui            | à faire |
| historique : date, auteur, début du texte, restauration        | oui            | à faire |
| aperçu de ce qui est saisi                                     | vrais écrans   | à faire |
| choisir l'image d'un texte                                     | oui            | à faire |
| ajouter une image (lot A4)                                     | « pas encore » | à faire |
| exporter (lot A4)                                              | « pas encore » | à faire |
| raccourcis « Commencer » vers un exercice, un texte, une leçon | oui            | à faire |

**Ce qui change de forme sur iPhone.** Une carte par contenu au lieu d'une ligne de
tableau, avec l'historique et les statuts derrière un bouton « Actions ». Les filtres
s'appliquent dès qu'on les change. L'aperçu ouvre la série ou le lecteur de l'enfant,
sans rien enregistrer.

**Où l'iPhone s'écarte du web, et pourquoi.**

- **Une proposition vide au milieu.** Le web désignait la bonne réponse par son rang sans
  renuméroter les propositions : la base refusait, ou enregistrait une mauvaise réponse.
  L'iPhone renumérote. La PR 134 corrige le web, avec les deux points suivants sur
  l'anglais vidé et le type.
- **Une traduction suit sa proposition.** Retirer une proposition française retire aussi
  sa traduction. Sur le web, la base refuse dès que les deux langues n'ont plus les
  mêmes propositions.
- **L'anglais d'un exercice peut être vidé.** Le web envoie une langue vide, que le schéma
  refuse. L'iPhone la retire.
- **Le type modifié est enregistré.** Le web affiche le champ sur un exercice qui n'a pas
  servi, mais n'envoie pas la valeur.
- **L'historique d'une leçon montre son résumé.** Le web n'affiche que le titre.

**Une règle qui n'existe que dans Next.js**, à descendre en base si elle compte :
l'identifiant d'un texte figé après le brouillon. L'iPhone cache le champ comme le web,
mais la base accepterait le changement.

**La saisie reste en mémoire** le temps de la visite, par contenu et par langue : revenir à
la liste ne la perd pas. Le web, lui, la perd sans prévenir.

**Défaut commun aux deux**, laissé tel quel : une section à moitié remplie n'est pas
enregistrée et rien ne le dit.
