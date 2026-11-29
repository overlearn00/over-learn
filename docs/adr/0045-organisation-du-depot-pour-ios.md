# ADR 0045 — `apps/ios` et un paquet `OverlearnKit` dans le monorepo pnpm

**Date :** 2026-11-29 · **Statut :** accepté · **Phase :** I0

## Contexte

Le dépôt est un monorepo pnpm + Turborepo : `apps/web` et cinq paquets partagés
(`i18n`, `design-tokens`, `db`, `content-schema`, `config`). L'application iOS
est du Swift natif, compilée par Xcode, et ne connaît ni pnpm ni Node.

Trois organisations étaient possible :

1. **Un dépôt séparé.** Le plus simple pour Xcode. Mais `tokens.json` et
   `ui_strings` sont les sources uniques du style et des textes
   ([ADR 0003](0003-design-tokens-trois-couches.md),
   [ADR 0004](0004-textes-en-base.md)) : deux dépôts voudraient dire les
   recopier, ou publier un paquet. Une couleur changée demanderait alors deux
   PR dans deux dépôts, et le jour où les deux divergent, personne ne le voit —
   c'est précisément ce que la barrière de dérive de la CI empêche aujourd'hui.
2. **Tout dans `apps/web`.** Non : les deux n'ont rien en commun hormis les
   générateurs.
3. **`apps/ios` dans ce dépôt, avec un paquet Swift local.**

## Décision

**`apps/ios`, dans ce dépôt**, organisé en deux morceaux :

```
apps/ios/
  OverlearnKit/              paquet Swift local (Package.swift)
    Sources/OverlearnKit/
      API/                   client Supabase, appels de RPC, modèles
      I18n/                  ICU, typographie française, formats, traducteur
      Tokens/                Tokens.swift généré + accès typés
      Resources/             fallback.fr.json (généré), polices
    Tests/OverlearnKitTests/  Swift Testing
  Overlearn/                 la cible d'application (SwiftUI, écrans)
  Overlearn.xcodeproj
  OverlearnUITests/          XCUITest
```

**Pourquoi un paquet et pas un seul projet.** Trois raisons, dans cet ordre :

1. **Les tests de l'ICU et de la typographie doivent tourner sans simulateur.**
   Un paquet Swift se teste par `swift test` en quelques secondes ; une cible
   d'application demande un simulateur, donc un coureur macOS
   ([ADR 0054](0054-ci-ios-job-filtre-puis-xcode-cloud.md)). Le port de
   `message.ts` et de `typography.ts` est la partie la plus testable du
   portage : elle ne doit pas être la plus lente à vérifier.
2. **La frontière devient une règle lisible.** `OverlearnKit` ne connaît pas
   SwiftUI pour ses parties API et i18n ; la cible d'application ne parle jamais
   directement à PostgREST. Une règle métier qui s'écrirait dans une vue se
   verrait tout de suite.
3. **Android réutilisera la découpe**, avec `OverlearnKit` → un module Kotlin de
   même frontière. Ce n'est pas du code partagé — c'est une forme partagée, ce
   qui est tout ce qu'on peut raisonnablement viser entre deux plateformes
   natives.

### Ce que Turborepo sait, et ce qu'il ne sait pas

**Il ne compile rien d'iOS.** `turbo.json` ne gagne aucune tâche `build` pour
`apps/ios`, et `apps/ios` n'est **pas** un espace de travail pnpm (pas de
`package.json`, donc absent de `pnpm-workspace.yaml`). Raison : Turborepo
orchestre des tâches Node sur Linux ; `xcodebuild` n'existe que sur macOS, et
une tâche qui échoue partout sauf sur la machine d'Ibrahima n'est pas une tâche,
c'est un piège.

**Ce qu'il sait quand même, par les générateurs** :

- `pnpm tokens:build` écrit `packages/design-tokens/generated/Tokens.swift`,
  qu'`OverlearnKit` **lit par un chemin relatif dans `Package.swift`** ;
- `pnpm i18n:pull` écrira une copie de `fallback.fr.json` dans
  `OverlearnKit/Sources/OverlearnKit/Resources/` (voir
  `docs/ios/etat-des-generateurs.md`, §2).

Donc : `pnpm verify` continue de garantir que les sorties Swift **générées** sont
à jour, sans jamais compiler l'application. La compilation iOS est un job à
part, déclenché sur les chemins iOS seulement.

**Conséquence assumée** : un développeur sous Linux ne peut pas compiler
l'application. Il peut tout de même lancer `pnpm verify`, et la CI vérifie les
deux moitiés séparément.

## Conséquences

- `.gitignore` gagne les sorties Xcode (`*.xcuserdata`, `DerivedData/`,
  `*.xcworkspace/xcuserdata/`). À faire en I1.
- L'identifiant de paquet et la signature n'appartiennent pas à cette ADR : ils
  viennent avec le compte Apple payant, donc avec la phase I7.
- `Tokens.swift` reste **généré dans `packages/design-tokens`** et lu de là. Le
  copier dans `apps/ios` créerait un second fichier à garder à jour ; un paquet
  Swift sait très bien lire un fichier source d'un dossier frère.
- Les secrets d'environnement (URL du projet Supabase, clé anon) ne vivent **pas**
  dans le code Swift mais dans un `xcconfig` non versionné, comme le dit le plan
  pour I1. Un `.xcconfig.example` sera versionné, à l'image de
  `apps/web/.env.example`.
