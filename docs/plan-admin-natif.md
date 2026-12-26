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
| A2  | oui | à faire                              | à faire                              |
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
