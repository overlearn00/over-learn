# Les briques de l'administration native

Pour les lots A2 à A5 du [plan](plan-admin-natif.md). Le pourquoi est dans
l'[ADR 0092](adr/0092-l-administration-est-native-dans-les-deux-applications.md).

## Ajouter un écran

1. Écrire l'écran dans `apps/ios/Overlearn/Admin/` et
   `apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/`.
2. Le brancher : un cas dans `AdminView.destination` (iOS) et dans
   `AdministrationEcran` (Android).
3. Ajouter l'entrée à **la seule liste** : `AdminEntry.available` (iOS) et
   `EntreeDAdministration.DISPONIBLES` (Android). Le menu et les raccourcis du
   tableau de bord suivent.
4. Sur iOS, `pnpm ios:project` puis commiter le `.xcodeproj`.
5. Mettre à jour le suivi de parité du plan.

## Ce qui existe

| Besoin                                    | iOS                             | Android                                   |
| ----------------------------------------- | ------------------------------- | ----------------------------------------- |
| parler à la base                          | `StaffGateway`                  | `PasserelleEquipe`                        |
| rôles, statuts, entités                   | `StaffModels.swift`             | `ModelesDEquipe.kt`                       |
| menu et droits d'affichage                | `AdminMenu.swift`               | `MenuDAdministration.kt`                  |
| liste : colonnes, filtres, ordre, plafond | `StaffForm.swift`, `ListFooter` | `RequeteDeListe`, `PiedDeListe`           |
| filtre de statut                          | `StatusFilter`                  | `FiltreDeStatut`                          |
| formulaire et reproches par champ         | `StaffForm.swift`, `StaffField` | `FormulaireDEquipe`, `ChampDEquipe`       |
| édition par langue                        | `EditLanguagePicker`            | `LangueDEdition`, `ChoixDeLangueDEdition` |
| étiquette de statut                       | `StatusTag`                     | `EtiquetteDeStatut`                       |
| boutons de statut et motif de refus       | `TransitionButtons`             | `BoutonsDeStatut`                         |
| confirmer un retrait                      | `confirmDestructive`            | `ConfirmationDeRetrait`                   |
| lien, ou « pas encore »                   | `AdminLink`                     | `LienDEntree`                             |
| message de succès                         | `StaffStore.announce`           | `EquipeViewModel.annoncer`                |
| texte long, avec aide et reproche         |                                 | `ChampDeTexteLong`                        |
| liste déroulante, reliée à un champ       |                                 | `ListeDeroulante`, `ChampDeListe`         |
| date dans le fuseau du compte             |                                 | `ChampDeDate`                             |
| cadre d'une longue liste                  |                                 | `CadreDeListe`                            |
| case à cocher, nombre                     |                                 | `estCoche`, `ChampDeTexteLong(clavier)`   |
| bas d'un formulaire : message, annuler    |                                 | `PiedDeFormulaire`                        |
| une lecture et une écriture à la fois     |                                 | `ModeleDEquipe`                           |
| recherche dans plusieurs colonnes         |                                 | `RechercheDeListe`                        |
| lire plus de mille lignes                 |                                 | `toutesLesLignes`                         |

### Ajouté par le lot A2, sur iOS

| Besoin                                       | iOS                                |
| -------------------------------------------- | ---------------------------------- |
| créer une ligne                              | `StaffGateway.insert`              |
| champ long, aide, étiquette à trou           | `StaffField` (`lines`, `hint`)     |
| liste déroulante de formulaire               | `StaffPicker`                      |
| filtre par matière ou par niveau             | `CodeFilter`                       |
| supprimer, ou le motif du refus              | `DeleteButton`                     |
| date à l'heure du compte                     | `PublishAt`, `PublishAtField`      |
| identifiant d'adresse                        | `ContentSlug`                      |
| un formulaire par langue, refus et relecture | `ContentEditor`                    |
| historique et restauration                   | `ContentHistoryStore`              |
| aperçu dans les vrais écrans de l'enfant     | `ContentPreview`, `PreviewGateway` |
| aller d'une liste à un contenu               | `ContentRoute` dans `AdminView`    |

### Ajouté par le lot A3, sur iOS

| Besoin                                        | iOS                                      |
| --------------------------------------------- | ---------------------------------------- |
| écrire une ligne, qu'elle existe ou non       | `StaffGateway.upsert`                    |
| recherche dans plusieurs colonnes             | `AdminListQuery.Search`                  |
| lire plus de mille lignes                     | `everyRow`                               |
| une lecture et une écriture à la fois         | `StaffScreen`, `ScreenState`             |
| messages, attente et « Réessayer » d'un écran | `ScreenMessages`                         |
| case à cocher, nombre                         | `StaffCheckbox`, `StaffField(keyboard:)` |
| une colonne de tableau sur une carte          | `AdminColumn`                            |
| fermer le clavier avant d'enregistrer         | `closeKeyboard`                          |
| habit de bouton pour un menu, et son chevron  | `secondaryButtonLook`, `MenuMark`        |
| aller à une fiche ou à un texte               | `AdminRoute` dans `AdminView`            |

## Cinq règles à garder

- **La passerelle a peu de gestes** : lire des lignes, appeler une fonction,
  compter, modifier, créer, poser (écrire une ligne, qu'elle existe ou non). Un lot ajoute ses lectures typées dans **son** fichier, en
  extension, sans toucher à l'interface ni à ses doublures.
- **Une écriture relit l'identifiant de sa ligne.** Aucune ligne rendue : la base a
  refusé sans le dire. Fait dans la passerelle des deux applications, donc pour tous les lots.
- **Un refus garde la saisie.** `refuser` ne touche jamais aux valeurs. Le code
  `OLxxx` devient la même phrase que sur le site, par la même table que l'espace
  parent.
- **Un nombre qui n'a pas été répondu n'est pas zéro.** L'écran écrit « non
  disponible ».
- **Le motif d'un refus vient de la base** : `content_publish_check` et
  `content_delete_check`. Ne pas recopier la règle.

## Pas de pagination

Le site ne pagine pas : il plafonne (200 contenus, 100 lignes de journal, 60
libellés) et invite à affiner. Les applications font pareil. Une vraie pagination
serait à décider pour les trois clients ensemble.

Une exception : les textes d'interface, plus de mille par langue. PostgREST coupe
toute réponse à mille lignes sans le dire. L'écran du site public, qui les range par
page, les lit donc par tranches jusqu'à une tranche vide.
