# ADR 0027 — Un texte légal publié est figé

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** 3b

## Contexte

Depuis la phase 1, un consentement parental enregistre **la version acceptée**
des conditions d'utilisation et de la politique de confidentialité
(`consents.terms_version`, `consents.privacy_version`), pas le texte lui-même.
C'était le bon choix : stocker le texte entier à chaque consentement
dupliquerait des milliers de fois le même paragraphe.

Mais rien n'empêchait de réécrire le corps d'une version déjà publiée. Et dans
ce cas la trace de consentement ne prouve plus rien : le parent a accepté un
texte qui n'existe plus, et nous n'avons aucun moyen de dire ce qu'il a lu.

C'est la seule immutabilité juridiquement nécessaire du produit. Tout le reste
— exercices, textes, libellés — se corrige, et c'est voulu.

## Décision

### Publié ⇒ figé, par trigger

`legal_documents_immutable_once_published()` refuse (OL037) toute modification
de `doc_type`, `version`, `title` ou `body` dès que `published_at` est
renseigné. Et refuse aussi de **dépublier** : des consentements désignent cette
version.

Corriger un texte publié veut donc dire : **créer une nouvelle version, et la
publier**. Les anciennes restent, parce que d'anciens consentements les
désignent.

### Publier est un geste nommé

`publish_legal_document(id)`, réservée à `admin` (OL032), plutôt qu'une écriture
de colonne. Trois raisons :

- l'action est irréversible, donc elle mérite un nom et un avertissement à côté
  du bouton — pas une note de bas de page ;
- publier deux fois lève OL034 au lieu de passer en silence ;
- la date vient de l'horloge **réelle** et non d'`app_now`. Une publication de
  CGU est globale et opposable ; si elle suivait l'horloge applicative, un
  compte de test décalé lirait un texte non encore publié et consentirait à une
  version inexistante. Même raisonnement que l'ADR 0005.

### Deux étapes : écrire, puis publier

Une version naît non publiée et se corrige librement. C'est la relecture — la
seule raison d'avoir deux étapes, et elle suffit.

## Conséquences

- L'écran n'affiche pas de formulaire sur une version publiée. Montrer un champ
  que la base refusera serait un piège ; il affiche le texte et dit qu'il est
  figé.
- Changer les CGU demande deux gestes et un nouvel identifiant de version. Les
  parents devront consentir à la nouvelle version : c'est le comportement de la
  phase 1 (`consent_is_current`), et il devient enfin cohérent avec
  l'immutabilité.
- Une faute de frappe dans des CGU publiées reste visible jusqu'à la version
  suivante. C'est assumé : la trace de ce qui a été accepté vaut plus qu'une
  virgule.
