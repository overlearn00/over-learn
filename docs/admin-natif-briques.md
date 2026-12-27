# Les briques de l'administration native

Pour les lots A2 à A5 du [plan](plan-admin-natif.md). Le pourquoi est dans
l'[ADR 0092](adr/0092-l-administration-est-native-dans-les-deux-applications.md).

## Ajouter un écran

1. Écrire l'écran dans `apps/ios/Overlearn/Admin/` et
   `apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/`.
2. Le brancher : un cas dans `AdminView.destination` (iOS) et dans
   `AdministrationEcran` (Android).
3. Sur iOS, ajouter l'entrée à **la seule liste** : `AdminEntry.available`. Le menu
   et les raccourcis du tableau de bord suivent. Android n'a plus de liste : depuis
   A5, toutes les entrées sont là.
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
| lien vers une autre entrée                | `AdminLink`                     | `LienDEntree`                             |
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
| appeler le site                           |                                 | `PasserelleDuSite`                        |
| geste à confirmer, avec son sujet         |                                 | `GesteAConfirmer`                         |
| champ secret, écran sans capture          |                                 | `ChampSecret`, `EcranSansCapture`         |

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

### Ajouté par le lot A4, sur iOS

| Besoin                                          | iOS                                    |
| ----------------------------------------------- | -------------------------------------- |
| supprimer une ligne                             | `StaffGateway.remove`                  |
| fichiers du seau `media`                        | `MediaStorage`, `SupabaseMediaStorage` |
| vignettes d'une liste, un seul appel            | `Thumbnails`, `Thumbnail`              |
| choisir une image à vue                         | `MediaPicker`                          |
| nettoyer et réduire une image                   | `ImageCleaner`, `OutgoingImage`        |
| lire un fichier choisi sans dépasser une limite | `BoundedFile`                          |
| lire et écrire un CSV, écrire un classeur       | `CSVFile`, `Workbook`                  |
| vérifier puis importer, exporter                | `ImportState`, `BulkStore`             |
| message avec un nombre                          | `StatusMessage(vars:)`                 |

## Cinq règles à garder

- **La passerelle a peu de gestes** : lire des lignes, appeler une fonction,
  compter, modifier, créer, poser (écrire une ligne, qu'elle existe ou non). Un lot ajoute ses lectures typées dans **son** fichier, en
  extension, sans toucher à l'interface ni à ses doublures.
- **Une écriture relit l'identifiant de sa ligne.** Aucune ligne rendue : la base a
  refusé sans le dire. Fait dans la passerelle des deux applications, donc pour tous les
  lots, et sur le site par `writeErrorKey`.
- **Un refus garde la saisie.** `refuser` ne touche jamais aux valeurs. Le code
  `OLxxx` devient la même phrase que sur le site, par la même table que l'espace
  parent.
- **Un nombre qui n'a pas été répondu n'est pas zéro.** L'écran écrit « non
  disponible ».
- **Le motif d'un refus vient de la base** : `content_publish_check` et
  `content_delete_check`. Ne pas recopier la règle.

## Leçons et propositions : le même comportement partout

Fixé par le lot W1, le 2026-12-26, sur le site et sur Android, et repris tel quel sur
iOS par le lot A3.

**Une section de leçon à moitié remplie est refusée.** Une section qui a un titre
sans contenu, ou un contenu sans titre (des espaces ne comptent pas), arrête
l'enregistrement, **dans toutes les langues**. Le contrôle vient après la date et,
à la création, après l'identifiant d'adresse, mais avant « le français est
obligatoire ». Le reproche est `common.required`, posé sur **le champ vide** de
chaque section concernée, et toute la saisie reste. Le site ajoute en haut du
formulaire le nom du premier champ manquant : « Contenu de la section 2 · Champ
obligatoire ». Une section entièrement vide reste ignorée, même si une nature y est
choisie, et un trou au milieu se referme comme avant.

**Un exercice montre toutes ses propositions.** En français, le nombre de champs
est celui des propositions enregistrées, quatre au moins, six au plus (le plafond de
la base), avec les identifiants `a` à `f`. Un nouvel exercice en montre quatre :
l'écran n'offre pas d'en créer une cinquième, il garde celles qui existent. La liste
« bonne réponse » propose les mêmes positions. Dans une **traduction**, on montre
exactement les propositions du français, même s'il y en a moins de quatre, et chaque
libellé se retrouve par son identifiant, pas par sa place : une proposition ajoutée
dans une traduction serait écartée sans un mot.

## Les trois gestes qui passent par le site

Pour le lot A5. Le pourquoi est dans
l'[ADR 0093](adr/0093-trois-gestes-de-l-administration-native-passent-par-le-site.md).
Un quatrième point d'entrée **lit** l'état des formules chez Stripe ; il est décrit à la
fin de cette section. Tout le reste de A5 va droit à la base et n'a pas de point
d'entrée.

**L'adresse du site est déjà dans les applications** : `OverlearnConfig.siteURL` sur
iOS (`OVERLEARN_SITE_URL`, dans `Overlearn.xcconfig`), `Environnement.urlDuSite` sur
Android (`BuildConfig.WEB_URL`). Vide, les trois boutons ne se montrent pas.

Chaque appel est un `POST`, avec ces en-têtes :

```
Authorization: Bearer <jeton d'accès de la session, en aal2>
Content-Type: application/json
```

Rafraîchir le jeton **avant** l'appel s'il va expirer. Ne suivre aucune redirection :
le jeton partirait avec elle. Le corps fait 4 096 octets au plus.

| Chemin                      | Corps                                                                                       | Réussite (200)                                               |
| --------------------------- | ------------------------------------------------------------------------------------------- | ------------------------------------------------------------ |
| `/api/admin/invitation`     | `email`, `role` (`admin`, `editor`, `support`, `tutor`)                                     | `admin.team.invited`, ou `admin.team.granted` (compte connu) |
| `/api/admin/famille-test`   | `display_name`, `email`, `password`, `pin`, `children` : `[{ "first_name", "level_code" }]` | `admin.simulation.created`                                   |
| `/api/admin/formule-stripe` | `code` de la formule                                                                        | `admin.plans.stripe.synced`, `admin.plans.stripe.unchanged`  |

- `display_name` et `first_name` : 80 caractères au plus. `password` : 72 octets au
  plus, dix caractères au moins. `pin` : un **texte** de quatre à six chiffres.
  `children` : de un à trois, chacun complet ; une ligne vide ne s'envoie pas.
- Un champ de trop est ignoré. Un montant envoyé avec la formule n'est donc pas lu.

La réponse est `{"ok": "<clé>"}` ou `{"error": "<clé>"}`. La clé se cherche dans
`ui_strings`, comme pour un refus de la base.

| Statut | Ce que cela veut dire                        | Clés possibles                                                                                                                            |
| ------ | -------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------- |
| 400    | ce qui est envoyé ne convient pas            | `error.generic`, `auth.error.invalidEmail`, `admin.simulation.noChild`, `error.OL052`, `error.OL055`                                      |
| 401    | jeton absent, expiré ou révoqué              | `error.OL004`                                                                                                                             |
| 403    | pas administrateur, ou pas de second facteur | `error.OL032`, `error.OL033`, `error.forbidden`                                                                                           |
| 409    | refusé dans l'état actuel                    | `admin.simulation.emailTaken`, `error.OL054`, `error.OL056`, `error.lastAdmin`, `admin.plans.stripe.skipped`, et tout autre `error.OLxxx` |
| 502    | un service extérieur n'a pas répondu         | `error.generic`, `auth.error.generic`, `auth.error.rateLimit`, `admin.plans.stripe.failed`                                                |

- Une réponse sans clé lisible, ou pas de réponse : `error.generic`. L'invitation est
  peut-être partie : relire la liste avant de proposer de recommencer.
- **Sur un 401**, rafraîchir la session une fois et recommencer. Ne pas déconnecter sur
  un 502.
- **`skipped` est une réussite sur le site et un refus ici.** Le site le dit d'une
  formule qu'il vient d'enregistrer ; l'application n'a demandé que l'alignement. Après
  un enregistrement fait droit en base, montrer la phrase sans la peindre en échec.
- Bloquer le bouton pendant l'appel. Deux appels identiques laissent quand même le même
  résultat : un rôle, un prix. Pour une famille, le second répond `emailTaken`.
- Ne jamais écrire dans un journal, ni garder après l'appel : le mot de passe, le code
  parental, le jeton, l'adresse.

### Lire l'état des formules chez Stripe

`POST /api/admin/formules-etat`, corps `{}`, mêmes en-têtes. Il ne change rien. Il rend
des **données** et non une phrase :

```json
{
  "stripe": true,
  "plans": { "famille-mois": "synced", "famille-an": "unsynced", "decouverte": null }
}
```

- `stripe` : Stripe est-il configuré sur le site ? À `false`, montrer
  `admin.plans.stripe.off` et cacher « resynchroniser ».
- `plans` : une entrée par formule, par son **code**.
  - `synced` : le prix actif chez Stripe est celui de la formule. Pastille
    `admin.plans.state.synced`.
  - `unsynced` : son paiement est refusé, ou Stripe n'a pas répondu pour elle. Pastille
    `admin.plans.state.unsynced`, et « resynchroniser » si `stripe` est vrai.
  - `null` : rien à comparer (ni montant ni clé, ou Stripe absent). **Aucune pastille.**
- Une formule absente de la réponse, ou une valeur inconnue : l'état n'est pas connu, et
  l'écran le dit. Ne jamais supposer `synced`.
- Un refus garde la forme `{"error": "<clé>"}` : `error.OL004` (401), `error.OL032`
  (403), `error.generic` (400, 502). La liste des formules, lue droit en base, reste
  affichée.
- Demander l'état à l'ouverture et après un enregistrement ou un alignement, pas en
  boucle : chaque appel interroge Stripe une fois par formule.

## Suivi et système : ce que le lot A5 tient

- **Un secret n'entre pas dans un formulaire.** Un formulaire se garde et se relit. Le
  mot de passe et le code parental restent dans la composition de l'écran, traversent
  le modèle, et s'effacent dès que la demande part.
- **Une adresse cherchée part avec l'écran.** Changer d'entrée ou quitter
  l'administration efface l'adresse et le dossier. Une rotation, non : elle
  obligerait à refaire une recherche tracée.
- **Pas de réponse n'est pas un refus.** L'état Stripe est « non vérifié », jamais
  « synchronisé ». Après une invitation sans réponse, le bouton reste fermé tant que
  la liste n'est pas relue.
- **La version légale publiée est celle qui est à l'écran** : elle est relue juste
  avant, et un texte changé entre-temps annule la publication.

## Import et export : ce que le lot A4 reprend

- **Un export lit chaque table jusqu'au bout**, par pages, avec un ordre qui finit
  par une clé unique, jusqu'à une page vide. Une page en erreur, ou des bonnes
  réponses illisibles, font échouer l'export : jamais de fichier partiel.
- **Un CSV se décode strictement en UTF-8** (la marque en tête est permise). Au
  premier octet impossible, le fichier est refusé avant d'être lu, avec
  `admin.import.badEncoding`. On ne devine pas l'encodage d'origine.
- **Un exercice à plus de quatre propositions reste hors de l'export**, jamais coupé,
  et son nombre s'affiche avant que le fichier soit remis (`splitByChoices` sur le
  site, `Export.lignes` sur Android).
- **Ce qui s'importe est la demande qui a été vérifiée**, gardée telle quelle : mêmes
  lignes, même option. Rien n'est relu entre le rapport et le bouton.

## Images : quatre pièges

- **Une seule adresse impossible rend toute la liste illisible.** Le stockage répond
  `null` pour un fichier disparu, et la bibliothèque Kotlin attend un texte. La
  passerelle coupe la liste en deux jusqu'à isoler le fichier.
- **Le nom d'une photo peut porter une date ou un prénom** : de la photothèque, elle
  s'appelle toujours `image`. Aucun chemin n'entre dans le journal.
- **L'orientation part avec les métadonnées** : elle s'applique aux pixels avant
  l'écriture, sinon l'image s'affiche couchée.
- **Une réponse perdue n'est pas un refus.** Avant de retirer le fichier d'une fiche
  refusée, on regarde si la fiche existe : sinon elle montrerait une image disparue.

## Pas de pagination

Le site ne pagine pas : il plafonne (200 contenus, 100 lignes de journal, 60
libellés) et invite à affiner. Les applications font pareil. Une vraie pagination
serait à décider pour les trois clients ensemble.

Une exception : les textes d'interface, plus de mille par langue. PostgREST coupe
toute réponse à mille lignes sans le dire. L'écran du site public, qui les range par
page, les lit donc par tranches jusqu'à une tranche vide.
