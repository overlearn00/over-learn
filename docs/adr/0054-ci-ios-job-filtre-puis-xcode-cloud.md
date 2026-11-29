# ADR 0054 — Un job macOS filtré par chemins, puis Xcode Cloud

**Date :** 2026-11-29 · **Statut :** accepté · **Phase :** I0

## Contexte

La CI actuelle (`.github/workflows/ci.yml`) tourne sur `ubuntu-latest` en trois
jobs : `quality` (générateurs, dérive, barrières, format, lint, types, build),
`database` (migrations + pgTAP sur une base jetable) et `e2e` (Playwright). Un
job préalable, `changes`, répond à une seule question — « y a-t-il du code dans
ce changement ? » — et fait **sauter `e2e`** quand la PR ne touche que de la
documentation. Le commentaire du fichier dit pourquoi : « le quota d'Actions d'un
dépôt privé n'est pas infini ».

Le dépôt est **privé**. Sur GitHub Actions, une minute de coureur macOS est
facturée bien plus cher qu'une minute Linux — l'ordre de grandeur est **dix
fois**. Et `xcodebuild` n'existe que sur macOS : il n'y a pas d'échappatoire.

Par ailleurs, Xcode Cloud (inclus dans l'abonnement Apple Developer, avec un
quota d'heures) ferait ce travail nativement — mais **le compte Apple payant
n'existe pas encore**, et le plan iOS place son achat en phase I7.

## Décision

**Deux temps, et le second attend un compte, pas une décision.**

### Temps 1 (dès I1) — un quatrième job, `ios`, sur `macos-latest`, filtré par chemins

Le job suit la forme déjà en place pour `e2e` : le job `changes` gagne une
seconde sortie, et le job `ios` ne démarre que si elle vaut `true`.

**Ce qui le déclenche** — un changement touchant :

- `apps/ios/**` ;
- `packages/design-tokens/**` (il produit `Tokens.swift`) ;
- `packages/i18n/**` (le repli français, les vecteurs de test) ;
- `packages/avatar/**` quand il existera
  ([ADR 0051](0051-format-des-pieces-d-avatar-pour-le-natif.md)) ;
- `.github/workflows/ci.yml` lui-même.

**Ce qui ne le déclenche pas** : une PR qui ne touche que `apps/web`, que
`supabase/`, que `docs/`. C'est l'essentiel des PR, et c'est tout le gain. Le
filtre se lit dans le **même** script shell que le filtre actuel : une seule
façon de décider, un seul endroit à relire.

**Ce que le job fait, en deux étapes et dans cet ordre** :

1. **`swift test` sur `OverlearnKit`** — sans simulateur. ICU, typographie,
   formats, traducteur, états d'appareil. Quelques dizaines de secondes, et
   c'est là que se trouvent les tests qui attrapent vraiment quelque chose
   ([ADR 0053](0053-tests-ios-et-vecteurs-de-pluriels-partages.md)).
2. **`xcodebuild build-for-testing` + `test-without-building`** sur **un seul**
   simulateur (un iPhone récent), en `Debug`, sans signature
   (`CODE_SIGNING_ALLOWED=NO` — il n'y a pas de certificat avant I7).

   **Un seul simulateur**, et non la matrice iPhone + iPad : la matrice double la
   facture pour attraper, en pratique, des défauts de mise en page que les
   **captures de PR** montrent déjà (règle du plan iOS), et que la recette de I6
   traverse sur trois appareils. Si un défaut spécifique à l'iPad passe deux
   fois à travers, on ajoutera l'iPad à la matrice — avec la mesure sous les
   yeux.

**Ce qu'il ne fait pas** :

- pas d'**archive** ni de téléversement : il n'y a rien où téléverser sans compte
  payant ;
- pas de **capture automatique** : les captures viennent du simulateur local
  d'Ibrahima, et c'est déjà la règle du plan (« Claude audite sur le code et les
  captures ; il ne peut pas lancer le simulateur ») ;
- pas de **cache de dépendances Swift** dans la première version. À ajouter si
  la résolution de `supabase-swift` se révèle coûteuse en minutes — avec la
  mesure, pas par principe.

**Permissions** : `contents: read`, comme les trois autres jobs. Un jeton en
écriture dans un job qui compile du code tiers est précisément ce que le
commentaire de `ci.yml` refuse.

**Le job est bloquant.** Il n'est pas « informatif » : un paquet qui ne compile
pas n'est pas un avertissement. Mais comme il ne se déclenche que sur les chemins
iOS, il ne bloque jamais une PR web.

### Temps 2 (après I7) — Xcode Cloud prend la compilation de l'application

Le jour où le compte Apple Developer payant existe :

- **Xcode Cloud** construit, teste sur plusieurs simulateurs et **distribue sur
  TestFlight** — ce que GitHub Actions ne peut pas faire sans gérer nous-mêmes
  certificats et profils, c'est-à-dire des secrets qu'on n'a pas envie de poser
  dans un dépôt ;
- **le job `ios` de GitHub Actions ne disparaît pas** : il garde l'étape 1,
  `swift test` sur `OverlearnKit`. Elle est rapide, elle ne demande pas de
  simulateur, et c'est elle qui fait échouer une PR qui casse un pluriel. La
  faire voyager chez Apple serait attendre une file d'attente pour trente
  secondes de calcul.
- l'étape 2 (`xcodebuild` sur simulateur) part chez Xcode Cloud, qui la fait
  mieux et sur son quota d'heures.

**Pourquoi ne pas attendre Xcode Cloud et laisser iOS sans CI jusqu'à I7.**
Parce que I1 à I6 écrivent tout le code, et qu'une PR non compilée est une PR non
relisible. Six phases sans barrière, c'est six phases de dette.

## Conséquences

- `ci.yml` gagne un job et le filtre une sortie. Le fichier de workflow **n'est
  pas écrit dans cette PR** : I0 ne touche pas la configuration de la CI (règle
  du brief). Il arrive en **I1**, avec le projet Xcode qu'il compile — un
  workflow qui ne compile rien ne se vérifie pas.
- `deploy.yml` n'est **pas** touché : il appelle `ci.yml` par `workflow_call`
  pour migrer la base et déployer le web. Un échec iOS ne doit pas empêcher un
  déploiement web, et il ne le fera pas, parce que le job ne se déclenche pas sur
  un changement web. **À vérifier explicitement en I1** : le `needs` de la chaîne
  de déploiement ne doit pas inclure `ios`.
- La facturation est à **regarder après deux semaines** de I1 (page
  « Billing » du dépôt). Si le job iOS coûte plus que les trois autres réunis,
  les leviers sont, dans l'ordre : ne garder que `swift test` sur chaque PR et
  réserver `xcodebuild` aux PR marquées, ou avancer Xcode Cloud.
- Android ajoutera un job `android` sur **Linux** (Gradle y tourne), donc sans ce
  dilemme. Ce qui veut dire qu'iOS restera la plateforme la plus chère à
  vérifier, et c'est à savoir en lisant une facture.
