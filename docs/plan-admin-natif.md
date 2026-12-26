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
| A2  | oui | écrit, pas encore vu sur un appareil | écrit, pas encore vu sur un appareil |
| A3  | oui | écrit, pas encore vu sur un appareil | écrit, pas encore vu sur un appareil |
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

### A2 sur iPhone, ligne par ligne

Ajouté par le lot A2, le 2026-12-26. Même sens de « oui » que ci-dessus.

| Ce que fait le web                                             | iPhone         |
| -------------------------------------------------------------- | -------------- |
| trois listes : mêmes colonnes, ordre, plafond de 200, compte   | oui            |
| filtres par statut, matière et niveau, niveau fermé annoncé    | oui            |
| liste vide, plafond atteint                                    | oui            |
| changer le statut depuis la liste                              | oui            |
| créer un exercice, un texte, une leçon                         | oui            |
| type d'un exercice modifiable tant qu'il n'a pas servi         | oui            |
| identifiant d'un texte modifiable tant qu'il est en brouillon  | oui            |
| texte rattaché, propositions, bonne réponse, explication       | oui            |
| leçon : 20 sections au plus, nature de chacune                 | oui            |
| éditer langue par langue, langue vide signalée                 | oui            |
| saisie gardée après un refus, mêmes phrases                    | oui            |
| date de mise en ligne, dans le fuseau du compte                | oui            |
| motif de non-publication et de non-suppression, lus en base    | oui            |
| supprimer, avec confirmation                                   | oui            |
| historique : date, auteur, début du texte, restauration        | oui            |
| aperçu de ce qui est saisi                                     | vrais écrans   |
| choisir l'image d'un texte                                     | oui            |
| ajouter une image (lot A4)                                     | « pas encore » |
| exporter (lot A4)                                              | « pas encore » |
| tableau de bord : un nombre ouvre sa liste filtrée             | oui            |
| raccourcis « Commencer » vers un exercice, un texte, une leçon | oui            |

**Ce qui change de forme sur iPhone.** Une carte par contenu au lieu d'une ligne de
tableau, avec l'historique et les statuts derrière un bouton « Actions ». Les filtres
s'appliquent dès qu'on les change. L'aperçu ouvre la série ou le lecteur de l'enfant,
sans rien enregistrer.

**Où l'iPhone s'écarte du web, et pourquoi.**

- **Une traduction suit sa proposition.** Retirer une proposition française retire aussi
  sa traduction. Sur le web, la base refuse dès que les deux langues n'ont plus les
  mêmes propositions.
- **Une valeur absente d'une liste reste choisie**, comme sur Android.
- **L'historique d'une leçon montre son résumé.** Le web n'affiche que le titre.

Trois défauts du web trouvés en portant ce lot y sont corrigés par la PR 134 : la bonne
réponse décalée par une proposition vide, l'anglais impossible à vider, le type jamais
enregistré.

**Une règle qui n'existe que dans Next.js**, à descendre en base si elle compte :
l'identifiant d'un texte figé après le brouillon. L'iPhone cache le champ comme le web,
mais la base accepterait le changement.

**La saisie reste en mémoire** le temps de la visite, par contenu et par langue : revenir à
la liste ne la perd pas. Le web, lui, la perd sans prévenir.

**Trois règles ajoutées avec le lot A3** : une écriture qui ne change aucune ligne est un
refus, une section à moitié remplie est refusée sur le champ vide, un exercice à cinq ou
six propositions les montre et les garde toutes.

### A2 sur Android, ligne par ligne

Ajouté par le lot A2, le 2026-12-26. « Oui » a le même sens qu'au lot A1 : écrit et
compilé, pas vu sur un appareil.

| Ce que fait le web                                                                   | Android                                       |
| ------------------------------------------------------------------------------------ | --------------------------------------------- |
| listes : colonnes, ordre, plafond de 200, nombre de lignes, vide                     | oui, une carte par ligne                      |
| filtres de statut, de matière et de niveau                                           | oui, appliqués au choix                       |
| depuis une ligne : modifier, historique, changer de statut                           | oui                                           |
| tableau de bord : un nombre ouvre sa liste filtrée, un raccourci ouvre la création   | oui                                           |
| créer un exercice, un texte, une leçon                                               | oui                                           |
| les modifier, mêmes champs, mêmes contrôles, mêmes messages                          | oui                                           |
| type d'exercice, seulement tant qu'il n'a servi à personne                           | oui, et il s'enregistre (voir plus bas)       |
| identifiant d'adresse, seulement en brouillon                                        | oui                                           |
| garder la saisie après un refus                                                      | oui, et d'une langue ou d'un écran à l'autre  |
| propositions : un trou au milieu, la bonne réponse suit                              | oui, traductions comprises (voir plus bas)    |
| sections d'une leçon, vingt au plus, incomplètes retirées                            | oui                                           |
| édition par langue, avis de langue vide, langue vidée retirée                        | oui                                           |
| date de mise en ligne dans le fuseau du compte                                       | oui, calendrier puis heure                    |
| bonne réponse lue par `staff_exercise_answer`                                        | oui                                           |
| transitions, motif avant de publier, suppression confirmée ou refusée avec sa raison | oui                                           |
| historique et restauration                                                           | oui                                           |
| aperçu, avec le confort de lecture                                                   | oui, par les écrans de l'enfant               |
| choisir une image de la bibliothèque                                                 | oui, par sa description, sans vignette        |
| envoyer une image, exporter                                                          | « Pas encore dans l'application », jusqu'à A4 |

**Où l'application ne fait pas comme le site**, et c'est voulu :

- **Une proposition vide au milieu ne déplace pas la bonne réponse.** Le site
  recalcule la bonne réponse comme si les propositions s'étaient tassées, mais
  enregistre leurs anciens identifiants. Propositions 1, 3 et 4 remplies, la 4
  cochée : il enregistre la 3 comme bonne réponse. L'application tasse les deux.
- **Une proposition retirée en français l'est aussi dans les traductions**, qui
  gardent chacune leur phrase. Sur le site, la base refuse alors
  l'enregistrement.
- **Le type choisi s'enregistre.** Sur le site, la liste s'affiche à la modification
  mais `updateExerciseAction` n'écrit pas sa valeur.
- **Une valeur absente d'une liste reste choisie** (matière fermée depuis, texte
  au-delà des deux cents). Le site affiche la première et l'enregistre.
- **Un motif qui n'a pas pu être lu est une erreur**, avec « Réessayer ». Le site
  affiche « Prêt à publier ».

Ajouter en français une proposition à un exercice déjà traduit reste refusé par la
base, sur les deux : elle exige les mêmes propositions dans toutes les langues.

### A3 sur iPhone, ligne par ligne

Ajouté par le lot A3, le 2026-12-26. « Oui » a le même sens qu'au lot A1 : écrit et
compilé, pas vu sur un appareil.

| Ce que fait le web                                                                            | iPhone                                           |
| --------------------------------------------------------------------------------------------- | ------------------------------------------------ |
| matières : liste, libellé, libellé court, ordre, proposée ou non ; ni création ni suppression | oui                                              |
| niveaux : cycle, contenu publié, enfants inscrits, état ; ouvrir ou fermer seulement          | oui                                              |
| niveau fermé avec du contenu : avis ; enfants rappelés à côté de la case                      | oui                                              |
| compte non répondu : « Non disponible », jamais zéro                                          | oui                                              |
| thèmes : liste, création, modification, statut, motif avant de publier                        | oui                                              |
| badges : liste avec la condition en une phrase, création, modification, statut, motif         | oui                                              |
| condition d'un badge : trois genres, et les seuls champs du genre envoyés                     | oui, et les seuls affichés                       |
| avatar : liste, badge qui débloque, statut seulement                                          | oui                                              |
| textes d'interface : recherche, langue, soixante au plus, traductions manquantes              | oui                                              |
| corriger un texte : français en référence, vingt versions précédentes                         | oui, sans perdre la saisie                       |
| questions : liste, langues remplies, création, modification, ordre, statut, suppression       | oui, statut et suppression depuis la liste       |
| site : textes par page, langue, questions publiées, lien vers les questions                   | oui, une page dépliée à la fois                  |
| image du bandeau : administrateur seulement, images publiées, vide permis                     | oui, par sa description, sans vignette           |
| voir le site public                                                                           | oui, dans le navigateur, si l'adresse est connue |
| formules d'abonnement, depuis la page du site                                                 | « Pas encore dans l'application », jusqu'à A5    |

Les écarts voulus avec le site sont ceux d'Android, écrits plus bas : zéro ligne changée,
champ vidé retiré en entier, autres langues d'une question gardées, suppression toujours par
`delete_content`, badge sans condition laissé tel quel, matière d'un compte affichée. Un de
plus : le nombre de questions publiées dit « Non disponible » quand la base n'a pas répondu.

**Vu sur les captures et laissé tel quel**, parce que le site fait pareil : un contenu déjà
publié affiche encore « Prêt à publier ». L'aide de la recherche parle du « texte français »
alors que les deux cherchent dans la langue choisie.

### A3 sur Android, ligne par ligne

Ajouté par le lot A3, le 2026-12-26. « Oui » a le même sens qu'au lot A1 : écrit et
compilé, pas vu sur un appareil.

| Ce que fait le web                                                                            | Android                                          |
| --------------------------------------------------------------------------------------------- | ------------------------------------------------ |
| matières : liste, libellé, libellé court, ordre, proposée ou non ; ni création ni suppression | oui                                              |
| niveaux : cycle, contenu publié, enfants inscrits, état ; ouvrir ou fermer seulement          | oui                                              |
| niveau fermé avec du contenu : avis ; enfants rappelés à côté de la case                      | oui                                              |
| compte non répondu : « Non disponible », jamais zéro                                          | oui                                              |
| thèmes : liste, création, modification, statut, motif avant de publier                        | oui                                              |
| badges : liste avec la condition en une phrase, création, modification, statut, motif         | oui                                              |
| condition d'un badge : trois genres, et les seuls champs du genre envoyés                     | oui, et les seuls affichés                       |
| avatar : liste, badge qui débloque, statut seulement                                          | oui                                              |
| textes d'interface : recherche, langue, soixante au plus, traductions manquantes              | oui                                              |
| corriger un texte : français en référence, vingt versions précédentes                         | oui, sans perdre la saisie                       |
| questions : liste, langues remplies, création, modification, ordre, statut, suppression       | oui                                              |
| site : textes par page, langue, questions publiées, lien vers les questions                   | oui, une page dépliée à la fois                  |
| image du bandeau : administrateur seulement, images publiées, vide permis                     | oui, par sa description, sans vignette           |
| voir le site public                                                                           | oui, dans le navigateur, si l'adresse est connue |
| formules d'abonnement, depuis la page du site                                                 | « Pas encore dans l'application », jusqu'à A5    |

**Où l'application ne fait pas comme le site**, et c'est voulu :

- **Une modification qui ne change aucune ligne est un refus.** La base ne renvoie
  pas d'erreur quand ses droits écartent la ligne : le site annonce alors
  « Enregistré ». L'application relit l'identifiant de ce qu'elle vient d'écrire.
  Cela vaut aussi pour les écrans du lot A2.
- **Vider un libellé court ou une description retire le champ entier.** Le site
  n'enlève que le français. Quand une autre langue est remplie, la base refuse
  l'enregistrement, et le message ne dit pas pourquoi.
- **Une question garde ses autres langues.** Le site réécrit la question avec le
  français et l'anglais seuls.
- **Une question se supprime toujours par `delete_content`**, après sa vérification.
  Depuis la fiche, le site la supprime directement, même publiée.
- **Modifier un badge sans condition ne lui en donne pas.** Le site présélectionne
  « une bonne réponse » et l'enregistre avec le reste.
- **La matière d'un compte de bonnes réponses s'affiche.** La phrase du site ne la
  dit pas.
