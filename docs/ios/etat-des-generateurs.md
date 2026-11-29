# État réel des générateurs, avant la phase I1

> Phase **I0** du plan `docs/plan-ios.md`. Chiffres et noms de fichiers relevés
> le 29/11/2026 en lisant le dépôt, pas en se fiant aux commentaires. Aucun
> générateur n'est modifié ici : I0 ne livre que de la documentation.

La phase I1 (« fondations : projet Xcode, tokens, polices, i18n ») suppose que
trois chaînes existent déjà. Elles existent — partiellement. Ce document dit
**exactement** ce qui est là, et ce qui manque pour une vraie application.

---

## 1. `packages/design-tokens/generated/Tokens.swift`

### Ce qui existe

Le fichier est généré par `packages/design-tokens/scripts/build.mjs`
(`pnpm tokens:build`) et vérifié par la CI, qui échoue si la sortie générée
diverge de `tokens.json` (`ci.yml`, étape « Tokens - dérive »).

Son contenu, à ce jour :

```swift
public enum OverLearnTheme {
    public enum Light { /* 80 couleurs */ }
    public enum Dark  { /* 80 couleurs */ }
}
```

**160 déclarations en tout : la couche `semantic.color`, dans ses deux modes.**
Les clés sont converties en `camelCase` (`surface.page` → `surfacePage`,
`avatar.skin.1` → `avatarSkin1`) et les valeurs en
`Color(.sRGB, red:…, green:…, blue:…, opacity:…)`, alpha compris — un
`rgba(35, 32, 73, 0.12)` arrive donc avec son opacité, ce qui est correct.

C'est utilisable tel quel et ce n'est pas rien : les quatre couleurs de la
charte, les huit teints d'avatar, les quatre nuances de cheveux, les cinq
palettes de tenue et les deux modes sont là, et le contrôle de contraste de la
CI porte sur les mêmes valeurs.

### Ce qui manque pour une application

| Couche / groupe       | Dans `tokens.json`      | Dans `Tokens.swift`     | Conséquence si on s'en passe                                                                                                 |
| --------------------- | ----------------------- | ----------------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| `semantic.color`      | 80 clés × 2 modes       | **oui**                 | —                                                                                                                            |
| `semantic.typography` | 23 clés                 | **non**                 | Chaque taille et chaque graisse de texte serait écrite en dur dans une vue. C'est exactement l'interdit n° 2 de `CLAUDE.md`. |
| `semantic.space`      | 20 clés                 | **non**                 | Idem pour les marges et les écarts.                                                                                          |
| `semantic.shape`      | 8 clés (rayons, filets) | **non**                 | Idem pour les coins arrondis.                                                                                                |
| `semantic.size`       | 22 clés                 | **non**                 | Dont `size.touch-target` — la cible tactile de 44 pt de la charte dys.                                                       |
| `semantic.shadow`     | 4 clés                  | **non**                 | Les ombres de carte.                                                                                                         |
| `semantic.motion`     | 2 clés (durées)         | **non**                 | Les durées d'animation.                                                                                                      |
| `semantic.breakpoint` | 4 clés                  | **non**                 | Sans objet sur iOS : les classes de taille et le Dynamic Type remplacent les points de rupture CSS.                          |
| **`component`**       | **114 clés**            | **non**                 | Un composant qui n'a pas sa clé de composant référencera une couleur semantic directement — interdit par l'ADR 0003.         |
| `primitives`          | 13 groupes              | **non**, et c'est voulu | Un composant ne doit **jamais** référencer une primitive (ADR 0003). Les exporter serait ouvrir la porte à la triche.        |

Deux conversions sont à décider dans la PR de I1, et aucune n'est évidente :

1. **Les `rem` et les `clamp()`.** `space`, `fontSize`, `radius` et `size` sont
   écrits en `rem` (`1rem`, `0.25rem`), et quatre tailles de titre sont des
   `clamp(min, préférée, max)` fluides. Sur iOS, `1rem` vaut 16 pt **à la taille
   de texte par défaut**, et le `clamp` n'a pas d'équivalent : c'est le Dynamic
   Type qui fait ce travail, mieux. La conversion raisonnable est donc :
   `rem → pt` à 16, et pour les quatre tailles fluides, **la borne basse** plus
   un `Font.TextStyle` qui la laisse grandir. À écrire dans le générateur, pas
   dans une vue.
2. **Les familles de police.** `semantic.typography.font.*` nomme des variables
   CSS (`var(--ol-font-*)`), posées par `next/font`. Sur iOS, ce sont des noms
   PostScript de polices embarquées. Le générateur doit donc sortir un nom
   logique (`OverLearnFont.heading`), et non recopier une variable CSS qui n'a
   aucun sens hors du navigateur.

### Ce que I1 doit livrer, et qui n'est pas ici

- les sept groupes `semantic` non couleur **et** les 114 tokens de composant ;
- le choix clair + sombre **sans drapeau manuel** : sur iOS, `OverLearnTheme`
  doit répondre à `ColorScheme`, et le réglage « Automatique / Clair / Sombre »
  (ADR 0044) doit pouvoir le forcer. Aujourd'hui, les deux `enum` sont deux
  tableaux séparés que rien ne relie ;
- un **équivalent du contrôle de contraste** ? Non : `a11yPairs` (50 paires) est
  vérifié par `check-contrast.mjs` sur `tokens.json`, donc **une fois pour les
  trois plateformes**. Le refaire en Swift serait recalculer la même chose sur
  les mêmes valeurs.

---

## 2. `scripts/i18n-pull.mjs` et le repli français

### Ce qui existe

`pnpm i18n:pull` lit la table `ui_strings` (`lang = 'fr'`) par tranches de 500
lignes, **vérifie le total annoncé par `Content-Range`** et échoue plutôt que
d'écrire un fichier incomplet — correction de la phase F, après qu'un export
silencieusement tronqué à mille lignes a perdu soixante-quatorze clés. Il écrit
**un seul fichier** :

```
packages/i18n/fallback.fr.json      // { "clé": "texte", … }, trié par clé
```

La CI rejoue `pnpm i18n:pull` contre la base locale et refuse la PR si le
fichier diverge (`ci.yml`, étape « Repli français - dérive »). C'est donc une
photo contrôlée, jamais éditée à la main.

### Ce qu'il faut y ajouter pour iOS

Rien de conceptuel : le fichier existant est **déjà le bon contenu**. Trois
points pratiques seulement, à trancher dans la PR de I1 :

1. **Où le fichier atterrit.** Un paquet Swift ne lit pas
   `packages/i18n/fallback.fr.json` : il lui faut une ressource dans son propre
   bundle. Deux voies :
   - le script écrit une **seconde copie** à l'emplacement des ressources du
     paquet (par exemple `apps/ios/OverlearnKit/Sources/.../fallback.fr.json`),
     et la CI vérifie la dérive des **deux** fichiers ;
   - ou le paquet déclare la ressource par un chemin relatif remontant au
     dépôt. À éviter : un paquet Swift qui lit hors de son dossier casse dès
     qu'on l'extrait, et Xcode Cloud n'aime pas ces chemins.

   **Recommandation : la copie, avec la même garde de dérive.** Un fichier
   généré de plus ne coûte rien ; un paquet qui dépend de l'arborescence du
   dépôt coûte un jour de débogage.

2. **Le format.** Garder le JSON plat, et **surtout pas** `.strings` ni
   `.xcstrings` d'Apple. Trois raisons : les textes portent de l'ICU que nous
   résolvons nous-mêmes (voir §3), les clés sont pointées (`child.home.greeting`)
   et le catalogue d'Apple voudrait les traiter comme des identifiants de
   table, et un format Apple n'aiderait pas Android. Le JSON plat se lit par
   `JSONDecoder` en trois lignes.

3. **La langue.** Le script ne sort que le français (`lang=eq.fr`), ce qui est
   juste : le repli **est** le français (`DEFAULT_LOCALE`). L'anglais est servi
   par la base, comme sur le web. Rien à changer.

Ce qui **ne** change pas, et qu'il faut dire parce que la tentation sera
grande : l'app ne doit pas embarquer tout `ui_strings` pour éviter l'appel
réseau. Le repli est là pour le **premier lancement et le hors-ligne** ; le
corpus vivant reste en base, parce qu'Aïda corrige un texte sans
déploiement — et une app ne se redéploie pas, elle se re-soumet.

---

## 3. Ce qui doit être porté en Swift, fichier par fichier

Quatre fichiers de `packages/i18n/src/`. Le reste du paquet (`load.ts`,
`locale.ts`, `index.ts`) est de la plomberie Supabase, à réécrire naturellement
avec `supabase-swift`.

### `message.ts` (191 lignes) — **le vrai travail**

Un sous-ensemble d'ICU, écrit à la main et volontairement petit :

- `{nom}` remplacé par sa valeur ;
- `{nom, plural, =0 {…} one {…} other {…}}` : `=N` d'abord, puis la catégorie de
  la langue, puis `other` ; `#` dans la branche choisie devient le nombre ;
- des `{nom}` **à l'intérieur** d'une branche (récursion) ;
- une variable absente laisse le **bloc entier** intact — un trou visible plutôt
  qu'un nombre inventé ;
- `Object.hasOwn` et non `in` : `{constructor}` ou `{toString}` ne doivent
  jamais se résoudre ;
- un `number` passe par `Intl.NumberFormat` (« 1 000 » en français, avec une
  espace fine insécable), une `string` reste telle quelle (une version n'est pas
  une quantité) ; `#` est **toujours** traité comme une quantité, même reçu en
  chaîne.

**Équivalents Swift** : `Intl.PluralRules` → il n'y a pas d'API publique directe,
mais `Foundation` sait choisir une catégorie plurielle via le format `.stringsdict`
ou, plus simplement et plus fidèlement, en réimplémentant les règles CLDR des
deux langues servies (français, anglais) — deux lignes chacune, et le fichier de
vecteurs partagés (§4) prouve qu'elles sont bonnes. `Intl.NumberFormat` →
`NumberFormatter` / `FormatStyle` avec la locale, qui produit bien la fine
insécable en français.

**Ce qui n'est pas pris en charge, et doit rester non pris en charge** :
`select`, `selectordinal`, l'échappement par apostrophe. Le port Swift doit
s'arrêter au même endroit, sinon les deux implémentations ne refusent pas les
mêmes textes — et la base valide déjà l'ICU des textes saisis
(`ui_strings_validate_icu`, `icu_message_error`, `icu_placeholder_names`), sur
ce même sous-ensemble.

### `typography.ts` (115 lignes) — la typographie française

Espace fine insécable (U+202F) avant `: ; ! ? »` et `%`, après `«`. Les
subtilités qui font la différence entre un port correct et un port approximatif,
toutes présentes dans le fichier :

- les adresses (`https://`, `mailto:`, `tel:`, `www.`, courriels) sont
  **protégées** et recopiées telles quelles — une fine dans une URL la casse ;
- `12:30` : deux points entre chiffres ne prennent pas de fine ;
- `%` ne prend une fine que s'il **suit un nombre** (`%s` d'un gabarit est
  épargné) ;
- `!?` groupés prennent **une** fine, pas deux ;
- la fonction est **idempotente** : l'appliquer deux fois ne double pas l'espace ;
- elle ne s'applique **qu'au français** (`applyTypography`).

**Équivalent Swift** : `NSRegularExpression` ou `Regex` (Swift 5.7+), avec la
même découpe « protéger les adresses, traiter le reste ». Attention au piège :
les classes de caractères du fichier contiennent l'espace fine elle-même, donc
le port doit employer des échappements explicites (`\u{202F}`) et non des
littéraux recopiés — un copier-coller d'espaces invisibles entre deux éditeurs
est la meilleure façon de perdre une heure.

### `format.ts` (72 lignes) — dates, nombres, prix, listes

- `formatDate` / `formatDateTime` → `Date.FormatStyle` ;
- `formatNumber` → `NumberFormatter` ;
- `formatPriceFromCents` → `Decimal` + `FormatStyle.currency`, **avec la règle
  `hideWholeCents`** : « 15 € » si le montant tombe juste, « 15,50 € » sinon.
  Les montants circulent en **centimes** : un prix n'est jamais un flottant ;
- `formatRelativeDays` → `RelativeDateTimeFormatter` ;
- `formatList` → `ListFormatStyle`, en **`disjunction`** par défaut (« ou »), ce
  qui est le choix du fichier et il est expliqué : une liste de suffixes
  autorisés offre des choix.

### `strings.ts` (75 lignes) — l'ordre des replis

`createTranslator` applique, dans cet ordre : langue demandée → français de la
base → repli embarqué → **chaîne vide** (jamais la clé brute à l'écran), et
enregistre la clé manquante dans `missing`. Puis, **au dernier moment** :
interpolation ICU, **puis** typographie. Cet ordre n'est pas négociable — la
fine doit tomber après qu'un prénom ou un nombre a été inséré.

Le port Swift doit garder `missing` : c'est ce qui permettra à un écran de preuve
(ou à un test XCUITest) de dire « cet écran demande des clés qui n'existent
pas », au lieu d'afficher du vide sans que personne ne le voie.

---

## 4. Le fichier de vecteurs partagés

Le plan iOS l'exige : « share ONE JSON file of test vectors run by both the TS
and Swift suites ». Décidé dans
[ADR 0053](../adr/0053-tests-ios-et-vecteurs-de-pluriels-partages.md) :

- **emplacement** : `packages/i18n/test-vectors/icu.json` — dans le paquet qui
  porte l'implémentation de référence, et non dans un dossier `shared/` nouveau
  dont personne ne saurait à qui il appartient ;
- **consommateur TypeScript** : `apps/web/e2e/00-pluriels.spec.ts`, qui contient
  aujourd'hui dix cas écrits en dur (français 0/1/2, anglais 0/1/2, valeur en
  chaîne, `=N`, variables imbriquées, variable absente, `Intl.NumberFormat`,
  `{constructor}`). Ces cas **deviennent** le contenu du fichier, et le test
  boucle dessus ;
- **second consommateur TypeScript** : `apps/web/e2e/00-typographie.spec.ts`
  pour les vecteurs de `frenchTypography`, qui méritent le même traitement ;
- **consommateur Swift** : la suite Swift Testing de `OverlearnKit`.

Le fichier contient, pour chaque cas : le gabarit, les variables, la locale et
la chaîne attendue. Les caractères invisibles (U+202F) y sont écrits en
échappement JSON (` `), pour qu'un éditeur ne les mange pas.

---

## 5. Récapitulatif pour I1

| Chantier                            | État                               | À faire en I1                                                                                                   |
| ----------------------------------- | ---------------------------------- | --------------------------------------------------------------------------------------------------------------- |
| Couleurs semantic, clair et sombre  | **fait** (160 déclarations)        | relier les deux modes à `ColorScheme` + au réglage de thème                                                     |
| Semantic non couleur (7 groupes)    | **absent**                         | générer ; décider `rem → pt` et le sort des `clamp()`                                                           |
| Couche composant (114 tokens)       | **absente**                        | générer ; sans elle, l'ADR 0003 est enfreint dès le premier bouton                                              |
| Primitives                          | absentes **volontairement**        | ne pas générer                                                                                                  |
| Contraste AA                        | **fait**, une fois pour tous       | ne rien refaire en Swift                                                                                        |
| Repli français                      | **fait** (`fallback.fr.json`)      | écrire une copie dans les ressources du paquet + garde de dérive en CI                                          |
| ICU (pluriels, variables)           | **à porter** (`message.ts`)        | port Swift + vecteurs partagés                                                                                  |
| Typographie française               | **à porter** (`typography.ts`)     | port Swift + vecteurs partagés                                                                                  |
| Dates, nombres, prix, listes        | **à porter** (`format.ts`)         | équivalents `Foundation`                                                                                        |
| Ordre des replis et clés manquantes | **à porter** (`strings.ts`)        | garder `missing`                                                                                                |
| Polices                             | **fichiers présents et licenciés** | embarquer les fichiers amont non modifiés ([ADR 0052](../adr/0052-licences-des-polices-pour-l-embarquement.md)) |
