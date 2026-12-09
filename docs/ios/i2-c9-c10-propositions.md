# I2 — C9 et C10 : des propositions, pas des décisions

> Consigne d'Ibrahima, reprise telle quelle : « C9, C10 : propose, do not
> decide. » Rien n'a été changé dans le code ni dans les textes pour ces deux
> points. Ce document existe pour qu'Aïda tranche C9 et pour que C10 se décide
> sur une mesure et non sur une impression.

## C9 — « saisissez SUPPRIMER » demande d'écrire un mot en capitales

### Le constat

Clé `settings.delete.keyword`, valeur `SUPPRIMER`, affichée dans
`settings.delete.step2Word` (« Pour confirmer, saisissez {word} »), et
**comparée à la casse près** par la base (OL068) — c'est voulu : une recette de
novembre 2026 a supprimé un compte en tapant « supprimer » en minuscules pour
éprouver le refus.

La charte v2 range les capitales dans son « à éviter », pour une raison
lisible : un mot tout en capitales perd sa silhouette, et un lecteur dys le
déchiffre lettre à lettre. Ici, on ne demande pas seulement de le LIRE, on
demande de le TAPER.

### Le trou de la barrière, et il compte autant que le défaut

La barrière CI `lisibilite-dys` (`scripts/check-no-hardcoded.mjs`, règle
`lisibilite-dys`) lit les extensions `.ts`, `.tsx` et `.css`, et cherche
`text-align: justify`, `font-style: italic` et `text-transform: uppercase`.

Elle attrape donc **une mise en forme qui met en capitales**, et jamais **un
texte déjà écrit en capitales**. Or tous les textes du produit vivent dans
`ui_strings`, c'est-à-dire dans des migrations SQL et dans
`packages/i18n/fallback.fr.json` — deux endroits que cette règle ne lit pas.

Autrement dit : la règle dys tient sur le CODE et ne tient pas sur le CORPUS,
qui est pourtant l'endroit où les textes sont écrits et où Aïda travaille. Une
barrière qui ne regarde pas la source est une barrière qui rassure sans
protéger. Mesure du corpus, pour situer l'ampleur : sur les **1 099** textes du
repli français, `settings.delete.keyword` est le seul mot entièrement en
capitales exigé en SAISIE.

Deux façons de la fermer, à décider à part :

- étendre la règle à `fallback.fr.json` et aux migrations `ui_strings`, avec une
  liste d'exceptions (les sigles — `CGU`, `RGPD`, `CP`, `CM1` — sont légitimes
  et nombreux) ;
- ou la poser **à l'écriture, dans l'administration** : c'est là qu'Aïda écrit,
  et un avertissement au moment de la frappe vaut mieux qu'un build rouge trois
  jours plus tard. La syntaxe ICU y est déjà vérifiée à l'écriture (OL061 à
  OL063), donc le point d'accroche existe.

### Trois options pour Aïda

Ce qui doit être préservé : le geste reste un **acte** (recopier quelque chose),
et pas un second appui. C'est ce qui sépare une confirmation d'un réflexe.

|       | Le mot à recopier                   | Ce que ça coûte en sûreté du geste                                                                                                                                                                                                                                                                                                                        | Ce que ça coûte ailleurs                                                                                                                                                                                                                      |
| ----- | ----------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **A** | `supprimer` (minuscules)            | Rien ou presque : le mot est aussi difficile à taper par accident. Un risque mince et réel : un clavier d'iPhone met la majuscule tout seul, et l'écran doit alors refuser « Supprimer » — ce qui se voit comme un bug. Le champ a déjà `.textInputAutocapitalization(.never)`, donc le cas est couvert sur iOS ; il faudra le couvrir aussi sur Android. | Une ligne de `ui_strings` par langue. L'anglais devient `delete`.                                                                                                                                                                             |
| **B** | Le prénom du parent, ou son adresse | Plus sûr que A : impossible à taper distraitement, et le parent voit de quel compte il s'agit.                                                                                                                                                                                                                                                            | **Coûte une migration** : le mot n'est plus une constante de `ui_strings` mais une donnée du compte, donc `delete_account` doit comparer à `parents.display_name`. Hors de ce lot (aucune migration), et c'est une vraie décision de produit. |
| **C** | Garder `SUPPRIMER`                  | La sûreté actuelle, exactement.                                                                                                                                                                                                                                                                                                                           | Garde la règle dys en défaut sur le seul geste irréversible du produit. À n'assumer que si c'est un choix écrit.                                                                                                                              |

**Ce que je propose, et ce n'est pas une décision** : **A**. Elle obtient la
règle dys sans toucher à la garde, elle se corrige depuis l'administration
sans migration ni déploiement, et elle laisse B ouverte pour plus tard si le
geste doit être durci.

Dans les trois cas, le mot reste **une ligne de `ui_strings` par langue** et la
base continue de le lire dans la langue du COMPTE (ADR 0055) : ne pas l'écrire
dans la phrase, garder le trou `{word}`.

## C10 — l'apostrophe de « C'est définitif. »

### Ce que la mesure dit, et elle ne confirme pas le constat

Le constat : la carte écrit l'apostrophe courbe (U+2019), l'alerte l'apostrophe
droite (U+0027), pour la même phrase (captures `09` et `10`).

Mesures faites avant de proposer quoi que ce soit :

1. **La phrase n'existe qu'une fois dans le corpus.** Sur les 1 099 textes du
   repli français, un seul contient « C'est définitif. » :
   `settings.delete.warning` → « Tout est effacé : le compte, les profils de vos
   enfants et leur progression. C'est définitif. » Elle y porte l'apostrophe
   **droite**.

2. **Les deux endroits lisent la MÊME clé.** La carte
   (`SettingsViews.swift:217`) et le message de l'alerte
   (`SettingsViews.swift:333`) appellent tous deux
   `translator("settings.delete.warning")`. Aucun des deux ne construit son
   texte.

3. **Le corpus ne porte que deux apostrophes courbes**, et aucune n'est
   celle-là : `app.name` (« Over'learn », voulue — la charte en fait
   l'apostrophe corail du logotype) et `help.note`. Les 268 autres textes à
   apostrophe emploient la droite.

Une même clé, lue au même instant, par le même traducteur, ne peut pas rendre
deux chaînes différentes. **La divergence n'est donc pas dans `ui_strings`.**

### L'explication la plus probable, et ce qui la trancherait

Ce qui diffère entre les deux captures n'est pas le texte, c'est le **moteur de
rendu et la police**. La carte est du SwiftUI habillé par la charte, donc
**Lexend**, dont le glyphe de l'apostrophe droite (U+0027) est dessiné incliné,
en goutte. L'alerte est une boîte **du système**, rendue en **SF Pro**, dont
l'apostrophe droite est un tiret vertical. Même point de code, deux dessins —
dont l'un ressemble beaucoup à une apostrophe typographique à la taille d'une
capture de téléphone.

**Ce qui le tranche en une minute, et que je n'ai pas pu faire** : ouvrir les
captures `09` et `10` et agrandir les deux apostrophes côte à côte. Elles sont
dans le dossier de travail de la session pilote, pas dans le dépôt — je ne les
ai pas eues. Si les deux formes diffèrent mais que les deux mots-clés sont la
même, c'est la police, et il n'y a **rien à corriger** ; le dire dans la revue
vaut mieux qu'une correction qui n'aurait aucun effet.

### S'il s'avère qu'il y a bien deux apostrophes dans le corpus

Alors la convention est déjà écrite et le remède est court :

- **La convention du corpus est l'apostrophe DROITE** (`'`, U+0027) : 268
  textes contre 2. Ce n'est pas un goût, c'est un état de fait mesurable, et
  c'est aussi ce qui fait qu'un sélecteur typographique ne trouve rien quand on
  cherche `’` dans la base.
- **La seule exception légitime est `app.name`**, parce que la charte dessine
  cette apostrophe-là en corail.
- La correction passe par **l'administration** (Aïda remplace le caractère dans
  la ligne concernée), **pas par une migration** : c'est exactement le genre de
  texte que la règle n° 1 du projet veut corriger sans déploiement.

### Ce qui manque pour clore

La clé à nommer dépend de la mesure ci-dessus. Si les captures montrent deux
caractères réellement différents, dire **lequel des deux écrans** porte le
courbe suffit à nommer la ligne : seules `settings.delete.warning` (les deux
écrans) et `children.delete.body` (la carte et l'alerte de la suppression de
profil) sont en cause, et toutes deux portent aujourd'hui l'apostrophe droite
dans le repli — qui est **généré depuis la Recette** (`pnpm i18n:pull`), donc
qui reflète la base.
