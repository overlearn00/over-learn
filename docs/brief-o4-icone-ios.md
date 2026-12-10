# Brief O4 — brancher l'icône d'application iOS

> **Ce brief a été rédigé par Claude, pas par Ibrahima.** La règle du projet
> veut que tout brief reçu soit recopié verbatim ; celui-ci vient de la session
> de tête, qui l'a écrit pour la session de lot. Sans cette mention, on ne
> saurait plus, dans six mois, ce qui a été demandé par qui.
>
> Reçu le 2026-12-10. Recopié mot pour mot ci-dessous, mise en forme comprise.

---

## Contexte transmis avec le brief

Over'Learn est une application éducative pour élèves français du CP à la Terminale. Monorepo pnpm + Turborepo, TypeScript strict. Trois clients : `apps/web` (Next.js), `apps/ios` (SwiftUI, projet Xcode engendré par `xcodegen` depuis `apps/ios/project.yml` via `pnpm ios:project`), `apps/android` (Compose). Backend unique : Supabase en région EU.

Lis `CLAUDE.md` à la racine avant de coder. Les règles qui comptent ici : la charte graphique v2 d'Aïda est la source unique des couleurs et des formes de marque, et on n'invente jamais une couleur ni un dessin — une forme qui manque se décide avec Aïda, elle ne s'improvise pas dans le code. Tout passe par une pull request. Les commits sont en anglais, à l'impératif.

Contexte de ce lot : on prépare le dépôt sur l'App Store. Le fichier `docs/ios/depot-app-store.md` recense ce qui manque, et sa table § 1 porte la ligne « Icône d'application : **absente** — `ASSETCATALOG_COMPILER_APPICON_NAME: ''`, dessin d'Aïda attendu ». Cette ligne est périmée : le lot logo (O1) a engendré l'icône le 2026-12-10, elle dort dans `packages/brand/generated/ios/AppIcon-1024.png` et rien ne la pose. C'est exactement le défaut que le lot O2 a corrigé côté Android (PR #101) : l'actif engendré, et rien qui le branche. Le dessin d'Aïda n'est donc pas attendu — il est déjà là.

Une contrainte d'environnement à connaître d'emblée : **le harnais de cette machine refuse `xcodebuild`**, et aucun workflow de la CI ne compile iOS (ni `xcodebuild`, ni runner `macos-` dans les trois fichiers de `.github/workflows/`). Tu ne pourras donc pas construire l'application pour vérifier ton travail. J'ai cherché et essayé une autre voie avant de te lancer : `xcrun actool` fonctionne ici, et il suffit.

## Tâche

Lot O4 : brancher l'icône d'application iOS, qui existe déjà et que rien ne pose.

**Avant de coder, recopie ce brief** dans `docs/brief-o4-icone-ios.md`, avec en tête la mention qu'il a été rédigé par Claude et non par Ibrahima (règle du projet : un brief écrit par Claude le dit, sans quoi on ne sait plus ce qui a été demandé). Fais-en le premier commit de ta branche.

**Ce que j'ai vérifié pour toi :**

- L'actif est `packages/brand/generated/ios/AppIcon-1024.png` : **1024 × 1024, 8-bit RGB, non entrelacé, sans canal alpha**. C'est précisément ce qu'Apple exige d'une icône d'App Store — ne la reconvertis pas, ne la redimensionne pas, et surtout ne lui ajoute pas de transparence.
- `apps/ios/Overlearn/Assets.xcassets` ne contient qu'un dossier `Icones/` ; il n'y a **aucun** `AppIcon.appiconset`.
- `apps/ios/project.yml:99` porte `ASSETCATALOG_COMPILER_APPICON_NAME: ''`.
- Le projet Xcode est engendré : `pnpm ios:project` lance `xcodegen generate` (xcodegen 2.46.0 est installé). `apps/ios/Overlearn.xcodeproj/project.pbxproj` est versionné, donc il doit être régénéré et commité en même temps que `project.yml`, jamais modifié à la main.

**À livrer :**

1. Un `AppIcon.appiconset` dans le catalogue, au format moderne d'Xcode (une seule entrée 1024 en idiome `universal` ; ne recrée pas la vieille grille de vingt tailles, elle n'a plus lieu d'être depuis Xcode 14).
2. `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon` dans `project.yml`, et le `project.pbxproj` régénéré par `pnpm ios:project`.
3. La ligne « Icône d'application : absente » de la table § 1 de `docs/ios/depot-app-store.md` corrigée — elle ment aujourd'hui, et c'est le genre de ligne qui fait renoncer à ce qu'on a déjà.

**Comment tu le prouves, puisque tu ne peux pas compiler l'application.** `xcrun actool` compile le catalogue seul, et il sait écrire un `Info.plist` partiel qui nomme l'icône qu'il a reconnue. Quelque chose comme :

```
xcrun actool apps/ios/Overlearn/Assets.xcassets --compile <sortie> \
  --platform iphoneos --minimum-deployment-target 17.0 \
  --app-icon AppIcon --output-partial-info-plist <plist> \
  --output-format human-readable-text
```

La preuve attendue est le contenu de ce plist partiel : il doit porter `CFBundleIcons` et nommer `AppIcon`. **Montre-le dans ton rapport.** Et fais l'essai inverse une fois — le même appel sur le catalogue d'avant ton changement, qui ne doit pas produire cette clé. Une preuve qu'on n'a pas vue manquer ne prouve rien. Écris les fichiers de sortie dans `~/ClaudeScratch/over-learn/2026-12-10/`, jamais dans le dépôt.

**Limites qui ne se négocient pas :**

- **Ne lance pas `xcodebuild`** (le harnais le refuse), **ni simulateur, ni émulateur**, et n'arrête aucun appareil déjà démarré : un autre projet travaille sur cette machine.
- **N'invente ni couleur ni dessin.** Si l'actif te semble devoir changer, dis-le dans ton rapport et n'y touche pas : cela se décide avec Aïda.
- **Ne touche pas `TACHES.md`** : la session de tête le tient. Et ne touche à rien sous `apps/web` : un autre lot y travaille en ce moment.
- **La machine est basse** : 23,8 Go libres, sous le plancher de 30 Go du projet. Pas de constructions répétées, pas de Docker. Sous 18 Go libres, arrête-toi et dis-le.
- Un ADR dans `docs/adr/` seulement si tu fais un choix de structure — prends le numéro **0088**, le 0087 est réservé à un autre lot en cours.

**Conventions :** commits en anglais, impératif, portée courte (`fix(ios): ...`), et chaque message se termine par `Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>`. La description de la PR se termine par `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.

**Ton rapport final est en français**, et liste chaque point non livré avec la raison. Ouvre la PR et donne-moi son numéro : je l'audite, et c'est moi qui fusionne.
