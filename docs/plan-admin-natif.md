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
| A4  | import (modèle, vérification, envoi), export                                                                                | non, la base fait le travail |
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

## Les trois gestes qui exigent une clé secrète

Inviter un membre, créer une famille de test, aligner une formule sur Stripe.
Ibrahima a tranché le 2026-12-26 : **« Oui, par le site »**. Les trois points d'entrée
existent depuis le lot A5-S ; voir
l'[ADR 0093](adr/0093-trois-gestes-de-l-administration-native-passent-par-le-site.md) et
le contrat dans [`admin-natif-briques.md`](admin-natif-briques.md). Un quatrième, en
lecture seule, dit si chaque formule correspond à son prix chez Stripe.

## Suivi de parité

| Lot | Web | iPhone                               | Android             |
| --- | --- | ------------------------------------ | ------------------- |
| A1  | oui | écrit, pas encore vu sur un appareil | vu sur un émulateur |
| A2  | oui | écrit, pas encore vu sur un appareil | vu sur un émulateur |
| A3  | oui | écrit, pas encore vu sur un appareil | vu sur un émulateur |
| A4  | oui | écrit, pas encore vu sur un appareil | vu sur un émulateur |
| A5  | oui | écrit, pas encore vu sur un appareil | vu sur un émulateur |

### A1, ligne par ligne

Ajouté par le lot A1, le 2026-12-26. « Oui » veut dire écrit et compilé, pas vu sur
un appareil : la recette est le lot A6. La CI joue les épreuves d'écran d'iOS ;
celles d'Android, elle ne faisait que les compiler.

Depuis le 2026-12-27, elle les joue aussi, et chaque écran Android de l'administration
a été vu sur un émulateur, avec un faux serveur
([ADR 0094](adr/0094-les-tests-d-interface-android-se-jouent-chez-github.md)). Il reste
à les voir sur un vrai téléphone, avec un vrai compte.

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
encore dans l'application » et deviendront des boutons avec eux. Sur iPhone et sur
Android, ils le sont tous depuis A4.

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
| choisir l'image d'un texte, avec sa vignette depuis A4         | oui            |
| ajouter une image                                              | oui, depuis A4 |
| exporter                                                       | oui, depuis A4 |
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

| Ce que fait le web                                                                   | Android                                      |
| ------------------------------------------------------------------------------------ | -------------------------------------------- |
| listes : colonnes, ordre, plafond de 200, nombre de lignes, vide                     | oui, une carte par ligne                     |
| filtres de statut, de matière et de niveau                                           | oui, appliqués au choix                      |
| depuis une ligne : modifier, historique, changer de statut                           | oui                                          |
| tableau de bord : un nombre ouvre sa liste filtrée, un raccourci ouvre la création   | oui                                          |
| créer un exercice, un texte, une leçon                                               | oui                                          |
| les modifier, mêmes champs, mêmes contrôles, mêmes messages                          | oui                                          |
| type d'exercice, seulement tant qu'il n'a servi à personne                           | oui, et il s'enregistre (voir plus bas)      |
| identifiant d'adresse, seulement en brouillon                                        | oui                                          |
| garder la saisie après un refus                                                      | oui, et d'une langue ou d'un écran à l'autre |
| propositions : un trou au milieu, la bonne réponse suit                              | oui, traductions comprises (voir plus bas)   |
| sections d'une leçon, vingt au plus, à moitié remplies refusées                      | oui                                          |
| édition par langue, avis de langue vide, langue vidée retirée                        | oui                                          |
| date de mise en ligne dans le fuseau du compte                                       | oui, calendrier puis heure                   |
| bonne réponse lue par `staff_exercise_answer`                                        | oui                                          |
| transitions, motif avant de publier, suppression confirmée ou refusée avec sa raison | oui                                          |
| historique et restauration                                                           | oui                                          |
| aperçu, avec le confort de lecture                                                   | oui, par les écrans de l'enfant              |
| choisir une image de la bibliothèque                                                 | oui, avec sa vignette depuis A4              |
| envoyer une image, exporter                                                          | oui, depuis A4                               |

**Où l'application ne fait pas comme le site**, et c'est voulu :

- **Un motif qui n'a pas pu être lu est une erreur**, avec « Réessayer ». Le site
  affiche « Prêt à publier ».

Les autres écarts relevés ici sont corrigés sur le site : la bonne réponse après une
proposition vide, les traductions qui suivent et le type enregistré par la
[PR 134](https://github.com/overlearn00/over-learn/pull/134) ; la valeur absente d'une
liste, les propositions 5 et 6 et les sections à moitié remplies par le lot W1.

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
| image du bandeau : administrateur seulement, images publiées, vide permis                     | oui, avec sa vignette depuis A4                  |
| voir le site public                                                                           | oui, dans le navigateur, si l'adresse est connue |
| formules d'abonnement, depuis la page du site                                                 | oui, depuis A5                                   |

Le site suit les mêmes règles depuis le lot W1 (voir la fin du tableau d'Android). Un écart
reste, voulu : le nombre de questions publiées dit « Non disponible » quand la base n'a pas
répondu.

**Vu sur les captures et laissé tel quel**, parce que le site fait pareil : un contenu déjà
publié affiche encore « Prêt à publier ». L'aide de la recherche parle du « texte français »
alors que les deux cherchent dans la langue choisie.

### A4 sur iPhone, ligne par ligne

Ajouté par le lot A4, le 2026-12-26. « Oui » a le même sens qu'au lot A1 : écrit et
compilé, pas vu sur un appareil.

| Ce que fait le web                                                       | iPhone                                       |
| ------------------------------------------------------------------------ | -------------------------------------------- |
| images : vignette, description, statut, motif, changement de statut      | oui                                          |
| vignettes par adresse signée d'une heure, un seul appel                  | oui, en mémoire seulement                    |
| image illisible : le texte le dit                                        | oui                                          |
| envoyer une image, description obligatoire, en brouillon                 | oui, photothèque ou fichier                  |
| retirer les métadonnées avant l'envoi                                    | oui, sur l'appareil                          |
| refuser une image de plus de deux mégaoctets                             | non : elle est réduite jusqu'à tenir         |
| corriger la description, sans perdre les autres langues                  | oui                                          |
| supprimer : administrateur seulement                                     | oui, après confirmation                      |
| import des textes, exercices et leçons : vérification, rapport, résultat | oui                                          |
| « Mettre à jour » décochée au départ ; la changer efface le rapport      | oui, et le fichier se vérifie à nouveau seul |
| contenus en ligne qui changeraient, annoncés avant le bouton             | oui                                          |
| fichier qui n'est pas en UTF-8 refusé                                    | oui                                          |
| trois modèles à remplir                                                  | oui                                          |
| six exports, trois classeurs et trois CSV                                | oui, à l'emplacement choisi                  |
| exercices à plus de quatre propositions                                  | hors du fichier, et annoncés avant           |

**L'original n'est jamais envoyé.** L'application décode les pixels, les redresse et écrit
un nouveau fichier : JPEG, ou PNG si l'image est vraiment transparente. Elle retire ensuite
du fichier tout bloc qui n'est pas l'image, parce que l'encodeur d'Apple ajoute les siens.

**Un écart avec Android** : quand la réponse d'une fiche se perd et que la vérification
échoue aussi, l'iPhone garde le fichier. Un fichier sans fiche ne gêne personne ; une fiche
sans fichier montrerait une image disparue.

**Supprimer une image est réservé à l'administrateur**, dans les trois écrans et, depuis
le lot W2, dans la base. Un éditeur ne retire qu'un fichier sans fiche, après un dépôt raté.

**À garder pour la comparaison finale (A6), sur le site et dans les deux applications :**
quand la réponse d'un import se perd, appuyer de nouveau peut créer deux fois les mêmes
exercices si leur colonne `code` est vide. Ce sont des brouillons : rien n'atteint un
enfant.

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
| image du bandeau : administrateur seulement, images publiées, vide permis                     | oui, avec sa vignette depuis A4                  |
| voir le site public                                                                           | oui, dans le navigateur, si l'adresse est connue |
| formules d'abonnement, depuis la page du site                                                 | oui, depuis A5                                   |

**Les écarts relevés ici sont corrigés sur le site par le lot W1**, qui suit
maintenant l'application : une modification qui ne change aucune ligne est un refus ;
vider un libellé court ou une description retire le champ entier ; une question garde
ses autres langues et ne se supprime que par `delete_content` ; un badge sans
condition n'en reçoit pas ; la matière d'un compte de bonnes réponses s'affiche.

### A4 sur Android, ligne par ligne

Ajouté par le lot A4, le 2026-12-26. « Oui » a le même sens qu'au lot A1 : écrit et
compilé, pas vu sur un appareil.

**Décidé : pas de point d'entrée serveur.** La base fait le travail, avec la session
du membre de l'équipe : `content_import_columns`, `validate_content_import`,
`import_content`, `staff_exercise_answers`, la table `media` et son seau privé.
L'application découpe un fichier en lignes et montre le rapport. Elle ne juge aucune
règle de contenu.

| Ce que fait le web                                                       | Android                                                 |
| ------------------------------------------------------------------------ | ------------------------------------------------------- |
| images : vignette, description, statut, motif, changement de statut      | oui                                                     |
| vignettes par adresse signée d'une heure, un seul appel                  | oui, en mémoire seulement                               |
| image illisible : le texte le dit                                        | oui                                                     |
| envoyer une image, description obligatoire, en brouillon                 | oui, photothèque ou fichier                             |
| retirer les métadonnées avant l'envoi                                    | oui, sur l'appareil                                     |
| refuser une image de plus de deux mégaoctets                             | non : elle est réduite jusqu'à tenir                    |
| corriger la description, sans perdre les autres langues                  | oui                                                     |
| supprimer : administrateur seulement                                     | oui, après confirmation                                 |
| import des textes, exercices et leçons : vérification, rapport, résultat | oui                                                     |
| « Mettre à jour » décochée au départ ; la changer efface le rapport      | oui, et le fichier se vérifie à nouveau seul            |
| contenus en ligne qui changeraient, annoncés avant le bouton             | oui                                                     |
| fichier qui n'est pas en UTF-8 refusé                                    | oui                                                     |
| trois modèles à remplir                                                  | oui                                                     |
| six exports, trois classeurs et trois CSV                                | oui, à l'emplacement choisi                             |
| exercices à plus de quatre propositions                                  | hors du fichier, et annoncés avant ; pareil sur le site |

**Un exercice à cinq ou six propositions ne va pas dans le fichier**, sur le site
comme ici. Coupé à quatre, il aurait l'air entier, et le réimporter avec « Mettre à
jour » effacerait les autres propositions, même en ligne. L'écran dit combien il y en
a avant de remettre le fichier.

### A5 sur iPhone, ligne par ligne

Ajouté par le lot A5, le 2026-12-26. « Oui » a le même sens qu'au lot A1 : écrit et
compilé, pas vu sur un appareil.

| Ce que fait le web                                                              | iPhone                                                                   |
| ------------------------------------------------------------------------------- | ------------------------------------------------------------------------ |
| familles : recherche par adresse exacte, chaque appel tracé en base             | oui, au bouton ou à la touche « Rechercher » seulement                   |
| familles : consentement, abonnement, compte de test, enfants et niveaux         | oui                                                                      |
| familles : « aucun compte » et « la lecture a échoué »                          | oui, deux messages différents                                            |
| journal : cent dernières lignes, sujet, détail, auteur, date et heure           | oui, une carte par ligne                                                 |
| journal : action inconnue                                                       | « Autre action », jamais la clé                                          |
| réglages : champ, bornes et groupe décrits par la base                          | oui, aucune clé et aucune borne dans l'application                       |
| réglages : `readonly`, `media`, nature inconnue                                 | la valeur seule, jamais envoyée                                          |
| réglages : chacun s'enregistre seul                                             | oui, relu juste avant, et les autres saisies restent                     |
| textes légaux : liste, brouillon, correction, version publiée figée             | oui, la correction sur son propre écran                                  |
| textes légaux : publier                                                         | oui, après confirmation, et jamais avec une saisie non enregistrée       |
| formules : liste, prix, état, démonstration, prix Stripe en cours               | oui                                                                      |
| formules : créer, modifier, mettre en vente, déplacer, supprimer avec son motif | oui                                                                      |
| formules : alignement Stripe après l'enregistrement                             | oui, par le site ; les deux résultats se disent                          |
| formules : état Stripe                                                          | oui, par `/api/admin/formules-etat` ; sans réponse, « non vérifié »      |
| équipe : adresse, rôle, depuis quand, dernier administrateur                    | oui                                                                      |
| équipe : inviter                                                                | oui, par le site ; sans réponse, la liste se relit avant un nouvel essai |
| équipe : retirer un rôle                                                        | oui, après confirmation ; le sien fait quitter l'administration          |
| simulation : outils fermés                                                      | la phrase, rien d'autre                                                  |
| simulation : créer une famille                                                  | oui, par le site, sur son propre écran                                   |
| simulation : décaler, heure réelle, remettre à zéro, contenu de démonstration   | oui                                                                      |
| simulation : ce que voit l'enfant                                               | oui, avec le dessin d'avatar de l'enfant                                 |

**Ce que l'iPhone fait autrement que le site**, comme Android :

- déplacer une formule renumérote les rangs égaux, que le site peut sauter ;
- le rôle d'une invitation n'est pas choisi d'avance.

**Sans l'adresse du site dans la construction**, inviter, créer une famille de test et
aligner une formule disparaissent, et l'écran dit pourquoi. Le jeton ne part qu'à cette
adresse, en HTTPS, et une redirection n'est pas suivie.

**Plus aucune entrée du menu n'est en attente.** Le texte `admin.nav.notYet` a quitté
la base au lot W2.

**Le site s'est aligné au lot W2** (2026-12-27) : confirmation avant de retirer un rôle,
de remettre une famille à zéro, de supprimer la démonstration et de publier un texte
légal ; nombre ou décalage vidé refusé ; texte légal pas enregistré jamais publié ;
lecture ratée des formules dite. Deux règles des écrans sont passées en base : supprimer
une image (administration seule) et l'adresse d'un texte, figée hors du brouillon.
Depuis, supprimer un contenu, une question, une formule ou une image se confirme aussi.

**Laissé tel quel** : l'adresse d'une leçon peut changer après sa publication ; un éditeur
qui appellerait l'API directement pourrait changer le chemin d'une fiche d'image, puis
retirer le fichier devenu orphelin. Aucun écran ne le propose.

### A5 sur Android, ligne par ligne

Ajouté par le lot A5, le 2026-12-26. « Oui » a le même sens qu'au lot A1 : écrit et
compilé, pas vu sur un appareil.

| Ce que fait le web                                                              | Android                                                                  |
| ------------------------------------------------------------------------------- | ------------------------------------------------------------------------ |
| familles : recherche par adresse exacte, chaque appel tracé en base             | oui, au bouton seulement                                                 |
| familles : consentement, abonnement, compte de test, enfants et niveaux         | oui                                                                      |
| familles : « aucun compte » et « la lecture a échoué »                          | oui, deux messages différents                                            |
| journal : cent dernières lignes, sujet, détail, auteur, date et heure           | oui, une carte par ligne                                                 |
| journal : action inconnue                                                       | « Autre action », jamais la clé                                          |
| réglages : champ, bornes et groupe décrits par la base                          | oui, aucune clé et aucune borne dans l'application                       |
| réglages : `readonly`, `media`, nature inconnue                                 | la valeur seule, jamais envoyée                                          |
| réglages : chacun s'enregistre seul                                             | oui, relu juste avant, et les autres saisies restent                     |
| textes légaux : liste, brouillon, correction, version publiée figée             | oui                                                                      |
| textes légaux : publier                                                         | oui, après confirmation, et jamais avec une saisie non enregistrée       |
| formules : liste, prix, état, démonstration, prix Stripe en cours               | oui                                                                      |
| formules : créer, modifier, mettre en vente, déplacer, supprimer avec son motif | oui                                                                      |
| formules : alignement Stripe après l'enregistrement                             | oui, par le site ; les deux résultats se disent                          |
| formules : état Stripe                                                          | oui, par `/api/admin/formules-etat` ; sans réponse, « non vérifié »      |
| équipe : adresse, rôle, depuis quand, dernier administrateur                    | oui                                                                      |
| équipe : inviter                                                                | oui, par le site ; sans réponse, la liste se relit avant un nouvel essai |
| équipe : retirer un rôle                                                        | oui, après confirmation ; le sien fait quitter l'administration          |
| simulation : outils fermés                                                      | la phrase, rien d'autre                                                  |
| simulation : créer une famille                                                  | oui, par le site, sur son propre écran                                   |
| simulation : décaler, heure réelle, remettre à zéro, contenu de démonstration   | oui                                                                      |
| simulation : ce que voit l'enfant                                               | oui, avec le dessin d'avatar de l'enfant                                 |

**Ce qu'Android fait autrement que le site :**

- déplacer une formule renumérote les rangs égaux, que le site peut sauter ;
- le rôle d'une invitation n'est pas choisi d'avance.

**Plus aucune entrée du menu n'est en attente sur Android.**
