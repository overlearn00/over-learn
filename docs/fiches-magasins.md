# Les textes des deux fiches

**Ce fichier est une proposition. Aïda et Ibrahima tranchent.** Rien ici n'est
décidé : ce sont des textes écrits pour être corrigés, raccourcis ou jetés. Ils
sont au même endroit parce que ce sont **les mêmes mots** des deux côtés — une
application qui se décrit autrement sur l'App Store et sur Google Play se
contredit sous les yeux du même parent, qui compare souvent les deux.

**Ces textes ne vivent pas dans `ui_strings`, et la règle « rien en dur » ne les
concerne pas.** Ce n'est pas de l'interface, c'est du marketing : ils ne
s'affichent jamais dans l'application, ils ne se traduisent pas par la base, et
les changer ne demande ni migration ni déploiement — seulement un passage dans
la Play Console et dans App Store Connect. C'est la raison pour laquelle ils
sont dans un fichier de documentation et pas dans une table.

**Trois règles les ont écrits.** La première compte plus que les deux autres.

1. **N'annoncer que ce que l'application sert.** Voir § 1 : c'est le sujet
   entier de ce fichier.
2. **Être vrai et vérifiable dans l'application.** Chaque affirmation du § 4 est
   adossée à quelque chose qui existe. Une fiche se relit en ouvrant l'app.
3. **Aucune promesse de résultat scolaire.** Les CGU publiées le disent déjà —
   « Nous ne garantissons pas un résultat scolaire. L'application est un
   entraînement, pas un enseignement » — et une fiche ne peut pas promettre ce
   que le contrat refuse.

## 1. Deux jeux de textes, et lequel employer aujourd'hui

**Employer le jeu A.** Il est en tête de chaque section, et marqué.

Pourquoi : les douze niveaux sont semés actifs
(`supabase/migrations/20261106145000_reference_data.sql:30-41`) et **seule la
Quatrième a du contenu publié**. Un texte qui promet « du CP à la Terminale »
pendant que le CP est vide est un motif de rejet 2.1 chez Apple, et chez Google
une déclaration inexacte au titre de la politique Familles — mais c'est d'abord
un mensonge à une famille qui paiera pour une application vide.

**Le jeu B n'est pas « la vraie version » qu'on retient par prudence.** Il est
vrai le jour où le contenu couvre les niveaux qu'il annonce, et faux avant. Les
deux jeux sont donc également sérieux : l'un décrit l'application d'aujourd'hui,
l'autre celle que le travail d'Aïda rendra exacte.

**Ce qui fait basculer de A à B** n'est pas une date, c'est une mesure : la
couverture de contenu, que `public.content_coverage()` sait déjà rendre et que
le tableau de bord de l'administration affiche déjà
(`apps/web/app/admin/page.tsx`). Quand elle montre du contenu publié à tous les
niveaux ouverts dans `school_levels.is_active`, le jeu B devient exact.

**Le jeu A nomme un niveau, et ce niveau doit être celui qui est ouvert.** Il est
écrit ci-dessous pour **le collège**, qui est la forme la plus probable au moment
du dépôt. Si, ce jour-là, seule la Quatrième est ouverte, remplacer partout
« au collège » par « en Quatrième » et « les élèves de collège » par « les élèves
de Quatrième ». Les comptes de caractères du § 5 donnent les deux.

## 2. App Store

### Jeu A — tant que les niveaux sont restreints · **à employer aujourd'hui**

**Nom** (30 caractères maximum)

```
Over’learn
```

**Sous-titre** (30)

```
Lire, comprendre, s’entraîner
```

**Mots-clés** (100, séparés par des virgules, sans espace après la virgule)

```
exercice,explication,lecture,collège,français,maths,anglais,dys,révision,leçon,devoirs,parent
```

**Description**

```
Over’learn est une application d’entraînement scolaire, faite pour être ouverte dix minutes et refermée.

Au collège, en français, en anglais et en mathématiques : des séries de questions courtes, et des textes et des leçons à lire.

CHAQUE RÉPONSE EST EXPLIQUÉE
Une question réglée ne donne pas seulement un verdict : elle donne son explication. C’est la règle de toutes les questions de l’application, sans exception.

LIRE SANS SE FATIGUER
La taille du texte, l’espacement des lignes et la police se règlent — dont une police pensée pour les lecteurs dys. Les textes se lisent page à page, et l’appareil peut les lire à voix haute. L’enfant reprend sa lecture là où il l’avait laissée.

UN COMPTE DE PARENT, DES PROFILS D’ENFANTS
Vous créez un compte ; vos enfants ont des profils à l’intérieur. Ils n’ont ni compte, ni adresse électronique, ni mot de passe. Vous suivez leur avancement depuis votre espace, protégé par un code à quatre à six chiffres.

UN AVATAR, DES BADGES, UNE SÉRIE
L’enfant choisit son avatar. Il gagne des badges et tient une série de jours. C’est tout : il n’y a ni classement, ni comparaison avec d’autres enfants, ni message d’un inconnu — l’application ne permet aucun échange avec l’extérieur.

CE QUE NOUS NE FAISONS PAS
Aucune publicité. Aucun traceur. Aucune mesure d’audience. Nous ne collectons, de votre enfant, que son prénom et son niveau scolaire — rien d’autre. Les données sont hébergées dans l’Union européenne, et la suppression du compte efface tout, en une fois, depuis les réglages.

Over’learn est un entraînement, pas un enseignement. Il ne remplace ni l’école, ni un professeur, ni un professionnel de santé.
```

**Texte de nouveauté**

```
Première version d’Over’learn.
```

### Jeu B — quand le contenu couvrira les niveaux annoncés

Seules les lignes ci-dessous changent ; tout le reste de la description du jeu A
est repris tel quel.

**Sous-titre** (30)

```
Du CP à la Terminale
```

**Mots-clés** (100)

```
exercice,explication,lecture,primaire,collège,lycée,français,maths,anglais,dys,révision,leçon
```

**Les deux premiers paragraphes de la description**

```
Over’learn est une application d’entraînement scolaire, faite pour être ouverte dix minutes et refermée.

Du CP à la Terminale, en français, en anglais et en mathématiques : des séries de questions courtes, et des textes et des leçons à lire.
```

## 3. Google Play

### Jeu A — tant que les niveaux sont restreints · **à employer aujourd'hui**

**Titre** (30 caractères maximum)

```
Over’learn
```

**Description courte** (80)

```
Des exercices expliqués et des textes à lire, au collège. Sans publicité.
```

**Description complète** (4000)

```
Over’learn est une application d’entraînement scolaire, faite pour être ouverte dix minutes et refermée.

Au collège, en français, en anglais et en mathématiques : des séries de questions courtes, et des textes et des leçons à lire.

CHAQUE RÉPONSE EST EXPLIQUÉE
Une question réglée ne donne pas seulement un verdict : elle donne son explication. C’est la règle de toutes les questions de l’application, sans exception.

LIRE SANS SE FATIGUER
La taille du texte, l’espacement des lignes et la police se règlent — dont une police pensée pour les lecteurs dys. Les textes se lisent page à page, et l’appareil peut les lire à voix haute. L’enfant reprend sa lecture là où il l’avait laissée.

UN COMPTE DE PARENT, DES PROFILS D’ENFANTS
Vous créez un compte ; vos enfants ont des profils à l’intérieur. Ils n’ont ni compte, ni adresse électronique, ni mot de passe. Vous suivez leur avancement depuis votre espace, protégé par un code à quatre à six chiffres.

UN AVATAR, DES BADGES, UNE SÉRIE
L’enfant choisit son avatar. Il gagne des badges et tient une série de jours. C’est tout : il n’y a ni classement, ni comparaison avec d’autres enfants, ni message d’un inconnu — l’application ne permet aucun échange avec l’extérieur.

CE QUE NOUS NE FAISONS PAS
Aucune publicité. Aucun traceur. Aucune mesure d’audience. Nous ne collectons, de votre enfant, que son prénom et son niveau scolaire — rien d’autre. Les données sont hébergées dans l’Union européenne, et la suppression du compte efface tout, en une fois, depuis les réglages.

Over’learn est un entraînement, pas un enseignement. Il ne remplace ni l’école, ni un professeur, ni un professionnel de santé.
```

### Jeu B — quand le contenu couvrira les niveaux annoncés

**Description courte** (80)

```
Des exercices expliqués et des textes à lire, du CP à la Terminale.
```

**Les deux premiers paragraphes de la description complète**

```
Over’learn est une application d’entraînement scolaire, faite pour être ouverte dix minutes et refermée.

Du CP à la Terminale, en français, en anglais et en mathématiques : des séries de questions courtes, et des textes et des leçons à lire.
```

## 4. Ce que chaque phrase affirme, et où on le vérifie

Une fiche se relit en ouvrant l'application. Voici où regarder.

| Ce que la fiche dit                             | Ce qui le rend vrai                                                                                                                                                         |
| ----------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| français, anglais, mathématiques                | les trois matières semées dans `subjects` (`20261106145000_reference_data.sql`)                                                                                             |
| des séries de questions courtes                 | les trois types d'exercice du projet : `reformulation`, `comprehension`, `positioning`                                                                                      |
| chaque réponse est expliquée                    | règle du produit (« Chacun **avec son explication** », CLAUDE.md), et la recette échoue si une question réglée n'affiche pas son explication (`scripts/recette-android.sh`) |
| des textes et des leçons à lire                 | les deux types de ressource, `text` et `lesson`, dans l'onglet « Cours »                                                                                                    |
| page à page, et la reprise de lecture           | le lecteur paginé et son compteur « Page n sur m » ; la reprise est vérifiée en recette                                                                                     |
| lire à voix haute                               | `TextToSpeech` sur Android, `AVSpeechSynthesizer` sur iOS                                                                                                                   |
| taille, interligne, police réglables ; dys      | les réglages de confort de lecture, et OpenDyslexic parmi les polices embarquées                                                                                            |
| un compte de parent, des profils d'enfants      | règle du produit, et les CGU publiées § 2                                                                                                                                   |
| un code à quatre à six chiffres                 | les CGU publiées § 2, et le verrou parental (ADR 0050)                                                                                                                      |
| avatar, badges, série                           | les écrans livrés par les lots A5 et A6                                                                                                                                     |
| ni classement, ni échange avec l'extérieur      | politique de confidentialité publiée § 7                                                                                                                                    |
| aucune publicité, aucun traceur                 | politique publiée § 2, et aucune dépendance publicitaire (`libs.versions.toml`)                                                                                             |
| prénom et niveau scolaire, rien d'autre         | politique publiée § 1                                                                                                                                                       |
| hébergées dans l'Union européenne               | politique publiée § 4 (Supabase, région Paris)                                                                                                                              |
| la suppression efface tout, depuis les réglages | politique publiée § 5, et la fonction SQL `delete_account`                                                                                                                  |
| ni enseignement, ni professionnel de santé      | CGU publiées § 3, recopiées presque mot pour mot                                                                                                                            |

**Ce que les textes ne disent pas, et c'est voulu :**

- **aucun chiffre** — ni nombre d'exercices, ni nombre de textes. Le catalogue
  bouge chaque semaine, et un chiffre dans une fiche vieillit sans prévenir ;
- **aucune promesse de progrès, de note, ni de réussite** — c'est la règle 3, et
  les CGU publiées disent l'inverse d'une promesse ;
- **aucun mot de classement ou d'accroche** (« le meilleur », « n° 1 »,
  « téléchargez »). Google les refuse explicitement sur les captures
  (page d'aide 9866151) et les juge mal dans les textes ;
- **aucune mention du prix ni de l'abonnement** : il n'existe pas encore (lot
  A8). Le jour où il existera, la fiche devra le dire, et la classification de
  contenu se repassera (`docs/android/depot-play.md` § 4) ;
- **aucun nom d'établissement, de programme officiel ni de marque tierce.**

## 5. Les comptes de caractères, mesurés

Relevés le 2026-12-22. Les limites sont celles des deux magasins ; **le compte
inclut les espaces et les apostrophes typographiques**, qui valent un caractère
chacune.

| Champ                         | Limite | Jeu A    | Jeu B    |
| ----------------------------- | ------ | -------- | -------- |
| Apple · nom                   | 30     | **10**   | 10       |
| Apple · sous-titre            | 30     | **29**   | **20**   |
| Apple · mots-clés             | 100    | **93**   | **93**   |
| Apple · description           | 4000   | **1658** | **1668** |
| Apple · texte de nouveauté    | —      | 30       | —        |
| Google · titre                | 30     | **10**   | 10       |
| Google · description courte   | 80     | **73**   | **67**   |
| Google · description complète | 4000   | **1658** | **1668** |

La description est **la même des deux côtés**, mot pour mot : c'est le principe
posé en tête de ce fichier, et c'est aussi ce qui rend les deux fiches
relisibles ensemble.

**La variante « Quatrième » du jeu A**, si c'est le seul niveau ouvert le jour du
dépôt :

| Champ                       | Limite | Valeur        |
| --------------------------- | ------ | ------------- |
| Apple · sous-titre          | 30     | 29 (inchangé) |
| Google · description courte | 80     | **75**        |

Le texte de cette variante, pour la description courte :

```
Des exercices expliqués et des textes à lire, en Quatrième. Sans publicité.
```

Les descriptions longues sont **très en dessous** des 4000 caractères de Google,
et c'est délibéré : une fiche se lit sur un téléphone, les trois premières
lignes sont les seules qui soient lues sans déplier, et une description qui
remplit sa limite n'est pas lue du tout.

**Le nom, et la seule question qu'il pose.** `Over’learn`, avec un « l »
minuscule et une apostrophe typographique, est l'orthographe du corpus en base
et celle de `app_name` (`apps/android/app/src/main/res/values/strings.xml:15`).
Si les fiches doivent porter `Over’Learn`, **c'est le corpus qu'il faut changer
d'abord** : sinon le nom du magasin et le nom affiché dans l'application se
contrediront sous les yeux du parent qui vient de l'installer.
