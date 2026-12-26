# Guide de l'administration — pour Aïda

Ce guide est écrit pour quelqu'un qui ne programme pas. Il décrit **ce que vous
pouvez faire sans développeur** : écrire du contenu, corriger un texte de
l'interface, importer un tableur, publier, et vérifier à quoi cela ressemble
sur un téléphone.

Les captures d'écran de référence sont dans `docs/screens/design-v2/` (les
fichiers `*-admin-*.png`), aux quatre tailles d'écran.

---

## 1. Entrer dans l'administration

### Se connecter

1. Ouvrez l'application et allez sur **/connexion**.
2. Entrez votre adresse électronique et votre mot de passe.
3. L'administration est à l'adresse **/admin**.

Sur iPhone et sur Android, connectez-vous dans l'application avec le même compte :
l'administration s'ouvre après le code à six chiffres. Tout n'y est pas encore. Ce
qui manque est écrit « Pas encore dans l'application » et se fait sur le site.

Avant de prêter votre téléphone à un enfant, passez par **Espace parent** et
choisissez son profil : tant qu'il a la main, l'administration est fermée.

### Le code à six chiffres (second facteur)

Un compte d'équipe donne accès au contenu que lisent des enfants, aux réglages
du produit et aux adresses des familles. **Un mot de passe seul ne suffit
pas.** Tant qu'aucun second facteur n'est inscrit, l'administration reste
fermée.

Il vous faut une **application d'authentification** sur votre téléphone ou
votre ordinateur (Google Authenticator, 2FAS, Aegis, ou le gestionnaire de mots
de passe que vous utilisez déjà).

1. Allez dans **Sécurité**.
2. Cliquez sur **Inscrire un second facteur**.
3. Une clé d'une trentaine de caractères s'affiche. Dans votre application,
   choisissez **« saisir une clé »** plutôt que « scanner un code », et
   recopiez-la.
4. Entrez le code à six chiffres que l'application affiche, puis
   **Confirmer l'inscription**.

> **Cette clé ne s'affichera plus.** Si vous quittez l'écran avant d'avoir
> confirmé, il faut recommencer — ce qui n'a rien de grave.

**Inscrivez une seconde clé, sur un autre appareil.** C'est le seul moyen de
récupération : avec une clé unique, un téléphone perdu vous ferme
l'administration, et si vous êtes la dernière administratrice, elle se ferme
pour tout le monde. Deux clés au maximum : chacune est une porte d'entrée de
plus.

Si les deux sont perdues, la procédure est dans
`docs/recuperation-second-facteur.md` — elle demande un développeur.

---

## 2. Écrire un contenu

### Les quatre choses que vous écrivez

| Dans le menu  | Ce que c'est                                                           |
| ------------- | ---------------------------------------------------------------------- |
| **Textes**    | Un texte thématique à lire, rattaché à un thème d'intérêt              |
| **Leçons**    | Une notion expliquée, en sections. Une section = une page pour l'élève |
| **Exercices** | Une question à choix, **avec son explication** (jamais sans)           |
| **Thèmes**    | Les thèmes d'intérêt qui servent à classer les textes                  |

### Écrire une leçon

1. **Leçons** → **Nouvelle leçon**.
2. **Identifiant d'adresse** : en minuscules, chiffres et tirets, sans espace
   ni accent (`lire-un-pourcentage`). Il apparaît dans l'adresse de la page :
   **le changer casse les liens déjà partagés.**
3. **Matière** et **Niveau**.
4. **Titre** : ce que l'élève voit en haut de l'écran.
5. **Résumé** : ce que la leçon apprend, en une phrase. C'est ce que l'élève lit
   dans la bibliothèque **avant** d'ouvrir — sans lui, il choisit sur un titre
   seul.
6. **Sections** : une section fait **une page** à l'écran. Découpez là où
   l'idée change, pas au nombre de lignes. La « nature » (Notion, Exemple,
   Astuce) est facultative et s'affiche en mot au-dessus de la section.
7. **Enregistrer**.

Le formulaire affiche toujours **deux emplacements de section vides de plus**
que ce qui est rempli. Pour ajouter une section : remplissez l'emplacement
suivant, enregistrez, et deux nouveaux apparaissent. Vingt sections au
maximum — au-delà, ce n'est plus une leçon, c'est un chapitre, et il se découpe
en plusieurs leçons.

### L'aperçu sur un téléphone

Sous le formulaire, l'**aperçu** montre votre texte à la largeur d'un téléphone,
et se met à jour pendant que vous écrivez.

Les quatre boutons au-dessus (Petit, Moyen, Grand, Très grand) appliquent les
**réglages de confort de lecture** que l'élève peut choisir. Regardez votre
section en **Très grand** : c'est là que se voit le vrai risque. Un paragraphe
lisible au réglage par défaut peut devenir un mur au plus grand — et ce sont
justement les élèves dys qui l'utilisent.

### Une langue à la fois

Le formulaire affiche **le français ou l'anglais**, jamais les deux côte à
côte. Les liens « Français » / « English » en haut du formulaire changent de
langue.

**Le français est obligatoire** : c'est la langue de repli. Vider le français
rendrait la leçon illisible pour tout le monde, y compris pour un enfant qui
lit en anglais — l'écran refuse donc de l'enregistrer.

---

## 3. Importer un tableur

Saisir deux cents exercices un par un n'est pas un travail. Préparez-les dans
un tableur, et déposez le fichier.

### La marche à suivre

1. **Import** → section **Modèles à remplir** → téléchargez le modèle qui
   convient (**Textes**, **Exercices** ou **Leçons**).
2. Le modèle contient les colonnes attendues **et une ligne d'exemple** :
   supprimez-la avant d'importer.
3. Remplissez, puis **Enregistrer sous → CSV** depuis votre tableur.
4. Revenez sur **Import**, déposez le fichier dans la section correspondante.

### Lire le rapport

Le fichier est **vérifié dès qu'il est choisi. Rien n'est écrit** avant que
vous confirmiez.

Le rapport dit, par exemple :

> 12 lignes lues : 10 prêtes, 2 à corriger.
> Ligne 4 — le niveau « cm5 » n'existe pas ou n'est pas actif
> Ligne 9 — l'explication française est vide

Les numéros de ligne sont **ceux de votre tableur** (la ligne 1 est l'en-tête).
Corrigez dans le tableur, enregistrez à nouveau en CSV, et redéposez : le
rapport se refait.

Quand tout est vert, cliquez sur **Importer N lignes en brouillon**.

### Le cas des leçons : une ligne par section

Un tableur ne sait pas mettre une liste dans une cellule. Une leçon s'importe
donc à raison d'**une ligne par section** : les lignes qui portent le **même
identifiant** forment la même leçon, dans l'ordre du fichier. Le modèle
téléchargeable contient deux lignes d'exemple pour le montrer.

Répétez l'identifiant, la matière, le niveau, le titre et le résumé sur chaque
ligne : ce sont les valeurs de la **première** ligne qui sont retenues.

### Tout entre en brouillon

**Importer n'est pas publier.** Deux cents lignes mises en ligne d'un coup sans
relecture seraient le contraire de ce qu'on cherche. La relecture reste à
faire, élément par élément.

---

## 4. Publier

Un contenu passe par des **statuts** : brouillon → (relecture) → publié →
archivé.

- **Publier** rend le contenu visible aux familles.
- **Dépublier** le remet en brouillon : à faire tout de suite si vous voyez une
  erreur en production.
- **Archiver** le retire du produit. C'est plus lourd que le corriger, et c'est
  réservé à l'administration.

### Quand le bouton « Publier » refuse

L'écran affiche **la raison**, pas un code. Par exemple :

> Publication impossible : le thème n'est pas publié.
> Publication impossible : résumé français vide : la bibliothèque n'aurait que
> le titre à montrer.

Cette raison est calculée par la **même règle** que celle qui bloque
l'écriture : l'écran ne peut donc pas annoncer « prêt à publier » sur un
élément que la base refusera.

Les cas les plus fréquents :

| Ce qui est écrit                             | Ce qu'il faut faire                               |
| -------------------------------------------- | ------------------------------------------------- |
| « le thème n'est pas publié »                | Publier le thème d'abord (menu **Thèmes**)        |
| « le texte rattaché n'est pas publié »       | Publier le texte avant son exercice               |
| « explication française vide »               | Écrire l'explication — elle n'est pas optionnelle |
| « l'image d'illustration n'est pas publiée » | Publier l'image (menu **Images**)                 |

### Revenir en arrière

Chaque élément a un **Historique**. Vous pouvez restaurer une version
précédente : le contenu revient, **le statut non** — revenir au texte de la
semaine dernière ne doit pas republier en silence un élément retiré depuis. Et
rien n'est perdu : la restauration laisse elle-même une version derrière elle,
donc elle s'annule.

---

## 5. Corriger un texte de l'interface

Tous les mots de l'application — boutons, titres, messages — vivent dans
**Textes d'interface**. Aucun n'est écrit dans le code.

1. **Textes d'interface**, cherchez la clé (par exemple `practice.correct`).
2. Modifiez la valeur française, enregistrez.

La correction est **immédiate** : ni migration, ni déploiement. L'historique
garde la version précédente.

### Les accolades, et le singulier/pluriel

Les accolades sont des valeurs que l'application remplace : `{prenom}` devient
un prénom. **Gardez-les telles quelles**, sans espace ni accent à l'intérieur.

Pour un accord, le nombre s'écrit DANS le texte :

```
{count, plural, one {# question} other {# questions}}
```

`#` devient le nombre, `one` est la forme du singulier, `other` celle du reste.
La branche `other` est **obligatoire**. Depuis la phase F, un texte dont les
accolades ou le pluriel sont incomplets est **refusé à l'enregistrement**, avec
la raison : sans ce refus, l'élève verrait les accolades à l'écran.

Le **nom** entre accolades est refusé lui aussi s'il ne se trouve pas dans la
version **française** de la même clé. C'est ce qui attrape une faute de frappe :
`{prenon}` au lieu de `{prenom}` s'afficherait tel quel à l'écran de l'enfant.
Vous pouvez employer **moins** de trous qu'en français (une phrase sans prénom
reste une phrase juste), jamais un nom que le français ne connaît pas. Une clé
française toute neuve, elle, décide de ses noms : elle passe.

### Le ton

- **À l'élève** : tutoiement, phrases courtes, encourageant.
  « Bien vu ! Tu as retrouvé la bonne reformulation. »
- **Face à l'erreur** : jamais « Faux ».
  « Pas tout à fait… Regarde l'explication, tu y es presque. »
- **Aux parents** : vouvoiement, clair et factuel.
  « Votre enfant a terminé 4 exercices cette semaine. »

---

## 6. Les réglages

**Réglages** liste ce qui se change sans développeur : durée de l'essai
gratuit, nombre d'enfants par compte, longueur d'une page de lecture, heures
calmes des notifications, durée annoncée par question…

Chaque réglage **décrit lui-même** ce qu'il accepte (un entier entre 300 et
3 000, une liste de rôles, oui/non). L'écran dessine le champ qui convient, et
une valeur hors bornes est refusée avec sa raison.

Un réglage qui n'existe pas encore demande une migration — c'est-à-dire un
développeur — parce que ses bornes doivent être écrites quelque part.

---

## 7. Le site public

Tout ce qu'un visiteur lit se change depuis **Contenu du site**, sans
développeur. L'écran rassemble les textes **par page** : bandeau d'accueil,
page d'accueil, page établissements, tarifs, barre et pied de page,
démonstration, connexion. Chaque ligne montre le texte tel qu'il s'affiche, et
« Modifier » ouvre sa correction.

Trois choses y figurent qui ne sont pas des textes :

- **le visuel du bandeau.** Par défaut, le bandeau montre l'accueil RÉEL de
  l'élève dans un cadre de téléphone : il suit donc le produit tout seul. Vous
  pouvez poser à la place une image de la médiathèque — elle doit être
  **publiée**, sinon un visiteur ne la verrait pas. Pour revenir en arrière,
  rechoisissez « Aucune image ». (Réservé à un administrateur : c'est un
  réglage.)
- **les questions fréquentes** : leur propre écran, voir ci-dessous ;
- **les tarifs** : ils viennent des **Formules**, jamais d'une phrase. Un prix
  recopié dans un texte finirait par mentir.

### Les questions fréquentes

**Questions fréquentes** est une table ordonnée : la question, les langues
remplies, le statut, le rang.

- « Ajouter une question » ouvre un formulaire : question et réponse en
  français (obligatoire), et en anglais si vous l'avez. Une langue vide retombe
  sur le français.
- « Monter » et « Descendre » changent l'ordre d'affichage sur le site.
- Une question n'apparaît sur le site qu'une fois **publiée**, comme un
  exercice.
- Pour retirer une question du site **en la gardant**, remettez-la en
  brouillon. « Supprimer » ne se récupère pas.

S'il n'y a aucune question publiée, la section disparaît de la page d'accueil :
mieux vaut pas de section qu'un titre seul.

---

## 8. Le tableau de bord

En arrivant, quatre nombres : publié, en relecture, brouillons, et **cases
vides**.

La **grille de couverture** est la seule qui dise quoi écrire cette semaine :
une rangée par matière, une colonne par niveau, et dans chaque case ce qui est
publié. Une case qui dit « Rien de publié » est un élève de ce niveau qui ouvre
l'application et ne trouve rien.

Si un nombre dit « Non disponible », ce n'est pas zéro : la base n'a pas répondu
à la question. Prévenez Ibrahima — un zéro affiché à la place serait un
mensonge.

---

## 9. Ce qu'il ne faut pas faire

- **Ne changez pas l'identifiant d'adresse** d'un contenu déjà publié : les
  liens partagés cassent.
- **N'archivez pas** pour corriger une faute : dépubliez, corrigez, republiez.
- **Ne publiez pas un import sans le relire.** Le rapport dit que le fichier est
  valide, pas qu'il est bon.
- **Ne retirez pas votre second facteur** sans en avoir inscrit un autre.
