# Phase 3 — administration

> **Ce fichier n'est pas un brief reçu d'Ibrahima : il a été rédigé par Claude.**
> Les briefs reçus sont recopiés verbatim (`docs/brief-phase-3d.md`,
> `docs/brief-phase-4.md`). La confusion entre les deux a fait croire que des
> points avaient été demandés puis oubliés, alors qu'ils n'avaient jamais été
> écrits ici.

Aïda gère le contenu. Elle n'est pas développeuse, et elle ne doit jamais
attendre une migration ni un déploiement pour corriger un texte ou publier un
exercice. C'est la phase où cette règle du `CLAUDE.md` cesse d'être une
intention.

Trois PR empilées, comme la phase 2 : `phase-3a` → `main`, `phase-3b` →
`phase-3a`, `phase-3c` → `phase-3b`.

## Principe

Tout ce qui est tranché ci-dessous est un **défaut**, modifiable sans migration
— par un réglage `app_settings` ou par une ligne de référentiel. Une décision
d'Aïda ne doit pas coûter un déploiement.

| Décision                                | Défaut                             | Où le changer                                        |
| --------------------------------------- | ---------------------------------- | ---------------------------------------------------- |
| Qui publie du contenu                   | `editor` et `admin`                | `content_publish_roles`                              |
| Qui archive                             | `admin` seul                       | `content_archive_roles`                              |
| Relecture obligatoire avant publication | non (`draft` → `published` permis) | `content_review_required`                            |
| Nombre de révisions gardées             | 50 par élément                     | `content_revisions_keep`                             |
| Qui modifie les textes d'interface      | `editor` et `admin`                | `ui_strings_edit_roles`                              |
| Qui règle `app_settings`                | `admin` seul                       | non réglable : c'est la table des réglages elle-même |
| Journal d'audit conservé                | 365 jours                          | `admin_audit_keep_days`                              |

## 3a — contenu

**Ce qui existe déjà** et n'est pas à refaire : les tables `texts`,
`exercises`, `themes`, `badges`, le statut `content_status`
(`draft`/`review`/`published`/`archived`), la validation du contenu d'exercice
par schéma JSON versionné, `content_revisions` et son trigger, et les
politiques RLS qui réservent l'écriture à `admin` et `editor`.

**Ce qui manque** : rien n'empêche aujourd'hui un passage de statut absurde, et
rien n'empêche de publier un exercice incomplet. Un éditeur peut aussi écraser
un contenu sans moyen de revenir en arrière, alors que l'historique existe.

À livrer :

- **Garde de transition** sur `texts`, `exercises`, `themes`, `badges` :
  `draft` → `review` → `published` → `archived`, retour à `draft` depuis
  `review` ou `archived`. Un saut interdit lève `OL030`.
- **Contrôle de publication** : un exercice ne se publie pas sans explication
  en français, un texte sans corps, un thème sans libellé. `OL031`.
- **Rôles de publication réglables** : `content_publish_roles` et
  `content_archive_roles`, lus par la garde. `OL032` quand le rôle ne suffit
  pas.
- **Restauration d'une révision** : `restore_content_revision(entity_type,
entity_id, revision)`, qui réécrit la ligne depuis l'instantané et laisse
  une nouvelle révision derrière elle. Jamais une suppression.
- **Purge des révisions** au-delà de `content_revisions_keep`, par la tâche
  d'entretien nocturne déjà en place.
- **Administration web** sous `/admin`, réservée à l'équipe : liste filtrable
  des exercices et des textes (statut, matière, niveau), formulaire d'édition,
  historique avec restauration, gestion des thèmes.

## 3b — interface et pilotage

- **Textes d'interface** : `ui_strings` éditable depuis l'admin, avec
  historique (`ui_string_revisions`) et une vue des traductions manquantes.
  C'est elle qui corrige « Valider ma réponse », pas nous.
- **Réglages** : `app_settings` présenté en formulaire. Les bornes sont déjà
  vérifiées par trigger ; il manque la **description de l'éditeur**
  (`app_settings.editor` : nature, bornes, choix) pour que le formulaire se
  dessine tout seul et qu'un nouveau réglage apparaisse sans toucher au web.
- **Badges et objets d'avatar** : libellés, icônes, règles de badge choisies
  dans une liste fermée (pas de JSON à taper).
- **Documents légaux** : nouvelle version, relecture, publication.

## 3c — comptes et journal

- **Équipe** : lister les membres avec leur rôle, donner et retirer un rôle
  **par adresse électronique** d'un compte qui existe déjà. On ne crée pas de
  compte à la place de quelqu'un. La garde du dernier administrateur est déjà
  en place.
- **Journal d'audit** : `admin_audit_log`, écrit par les fonctions sensibles
  (publication, archivage, changement de réglage, rôle donné ou retiré,
  publication d'un texte légal). Lecture `admin`. Conservation réglable.
- **Support** : recherche d'un compte famille par adresse, affichage de son
  état (consentement, abonnement, nombre d'enfants). Données enfant visibles :
  **prénom et niveau, rien d'autre** — c'est tout ce que la base contient.

## Ce qui reste à Aïda

Deux décisions ne s'inventent pas ici :

- la **vraie liste des thèmes** (la liste semée en 2a est provisoire) ;
- la **règle qui traduit un score de positionnement en niveau suggéré**.

L'administration de la phase 3 rend la première modifiable en trois clics. La
seconde attend une décision pédagogique, pas un écran.
