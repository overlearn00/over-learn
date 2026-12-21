# Brief A7 — le dépôt sur Google Play, et les textes des deux fiches

> **Ce brief a été rédigé par Claude**, pas par Ibrahima. Il est recopié ici mot
> pour mot, comme l'exige le CLAUDE.md du projet, pour qu'on sache plus tard ce
> qui a été demandé — et par qui.
>
> Reçu le 2026-12-22, de la session de tête, après la fusion de P1 (`da9f6a2`).

---

## Contexte donné avec le brief

Over'Learn est une application éducative pour élèves français du CP à la Terminale (français, anglais, mathématiques), destinée aux familles. Monorepo pnpm + Turborepo. Trois clients : `apps/web` (Next.js sur Vercel), `apps/ios` (SwiftUI) et `apps/android` (Compose, projet Gradle à `apps/android`, minSdk 26). Backend unique : Supabase en région EU. Un compte parent possède des profils enfants ; les enfants n'ont pas de compte. Les données d'enfant collectées sont le prénom et le niveau scolaire, rien d'autre. Aucun analytics, aucune publicité, aucun traceur.

Lis `CLAUDE.md` à la racine avant toute chose, puis `docs/ios/depot-app-store.md` en entier : c'est le document jumeau du tien, côté Apple, et il est bon. Prends-en le ton et la structure — des décisions nommées avec ce qui arrive si elles ne sont pas prises, des tableaux de valeurs vérifiées dans le code, et un mode d'emploi numéroté qui se suit sans son auteur.

Contexte : on prépare le dépôt sur les deux magasins. **Le côté Apple est très avancé** — l'icône est posée, les vingt captures de vitrine existent déjà aux tailles exactes exigées (`docs/screens/ios/i7-store/`, 1320 × 2868 et 2064 × 2752, clair et sombre), les étiquettes de confidentialité sont écrites mot pour mot, la classification par âge est argumentée. **Le côté Google n'a rien** : aucun document de dépôt, aucun visuel de vitrine. C'est ton lot, et c'est le lot A7 du plan `docs/plan-android.md`.

Deux faits que j'ai vérifiés et qui bornent ton travail. Premièrement, le compte Google Play d'Ibrahima est un **compte d'organisation**, pas un compte personnel : la règle des douze testeurs pendant quatorze jours qui s'applique aux nouveaux comptes personnels ne le concerne pas — ne l'écris pas sans l'avoir vérifiée toi-même sur la documentation de Google. Deuxièmement, **la base de production n'existe pas encore** : `.github/cibles.json` déclare la cible `production` avec ses trois champs vides, et le dépôt n'a que les environnements GitHub `recette` et `recette-depart`. Aucun binaire ne doit donc partir vers un magasin pour l'instant — ton lot prépare la fiche, il ne déclenche aucun envoi.

## Tâche

Lot A7 : préparer le dépôt sur Google Play, et écrire les textes des deux fiches.

**Avant de coder, recopie ce brief** dans `docs/brief-a7-fiche-play.md` avec en tête la mention qu'il a été rédigé par Claude et non par Ibrahima, et fais-en ton premier commit.

### Ce qu'il faut livrer

**1. `docs/android/depot-play.md`** — le jumeau de `docs/ios/depot-app-store.md`, côté Google. Il doit couvrir, chacun avec ce qu'on voit quand c'est bon :

- Le **formulaire « Sécurité des données »** (Data safety), question par question, avec la réponse et sa justification tirée de la politique de confidentialité **déjà publiée** (`/mentions/confidentialite` sur le site, source dans `legal_documents`). C'est une déclaration sous la responsabilité d'Ibrahima : tu prépares les réponses, tu n'en inventes aucune, et chaque réponse cite ce qui la fonde dans le code ou dans le texte publié. Si une question n'a pas de réponse certaine, écris-la comme une question à trancher, pas comme une réponse.
- La **classification de contenu** (questionnaire IARC) et le **public cible** (Target audience and content). L'application vise des enfants : la politique « Familles » de Google s'applique, et elle a des conséquences concrètes. Dis lesquelles, pour notre cas précis.
- La **signature de l'application** (Play App Signing), et ce qui en découle pour nous.
- Les **valeurs vérifiées dans le code** : identifiant d'application, version, code de version, minSdk, targetSdk, permissions déclarées. Sur le modèle du § 1 du document Apple — un tableau, chaque ligne avec le fichier où la valeur vit. Vérifie-les, ne les recopie pas d'une mémoire.
- Un **mode d'emploi numéroté** pour Ibrahima, dans l'ordre, de la création de la fiche au dépôt du binaire.

**2. Les visuels de vitrine Google**, engendrés depuis la marque et depuis l'application, jamais dessinés à la main :

- l'icône 512 × 512 exigée par la fiche, depuis `packages/brand` (le paquet engendre déjà l'icône de lancement Android et celle d'iOS — ajoute la sortie qui manque, ne redessine rien) ;
- le **graphique de présentation** 1024 × 500, qui est obligatoire ;
- les **captures de téléphone** aux tailles acceptées par Google, prises sur l'application réelle. `.github/workflows/captures-android.yml` sait déjà monter un émulateur sur un runner et prendre des captures — c'est le chemin à emprunter, pas la machine d'Ibrahima. Range-les dans `docs/screens/android/a7-store/`, comme `docs/screens/ios/i7-store/` côté Apple.

**3. `docs/fiches-magasins.md`** — les textes des deux fiches, au même endroit parce que ce sont les mêmes mots :

- Apple : nom (30 caractères), sous-titre (30), description, mots-clés (100), texte de nouveauté.
- Google : titre (30), description courte (80), description complète (4000).

**Trois règles pour ces textes, et la première compte plus que les deux autres.**

**N'annonce que ce que l'application sert.** Aujourd'hui, un seul niveau a du contenu publié. Un texte de fiche qui promet « du CP à la Terminale » pendant que le CP est vide, c'est le motif de rejet 2.1 chez Apple, et c'est un mensonge à des familles chez Google. Écris donc deux variantes de chaque texte : celle qui vaut **tant que les niveaux sont restreints**, et celle qui vaudra quand le contenu couvrira les niveaux annoncés. Dis clairement laquelle employer aujourd'hui.

Ensuite : ce sont des textes de marketing, ils ne vivent **pas** dans `ui_strings` et la règle « rien en dur » ne les concerne pas — mais ils doivent être vrais, vérifiables dans l'application, et sans promesse de résultat scolaire. Et ils sont une **proposition** : Aïda et Ibrahima tranchent. Écris-le en tête du fichier.

### Limites qui ne se négocient pas

- **Tu ne te connectes à aucun compte Google ou Apple, tu ne crées aucune fiche, tu n'envoies aucun binaire.** L'ADR 0054 réserve ces claviers à Ibrahima, et le CLAUDE.md réserve tout branchement chez un tiers à son accord écrit.
- **Tu ne saisis ni ne lis aucun identifiant ni secret**, nulle part, même temporairement.
- **Tu n'écris pas sur la base de Recette** (ADR 0064), et tu ne lances aucun déploiement.
- **Tout passe par une pull request.** Ne touche pas `TACHES.md` (la session de tête le tient).
- Si une règle de Google t'est nécessaire, **va la lire sur la documentation officielle** et cite-la avec sa date de consultation. Ne l'écris pas de mémoire : ces règles changent, et un document de dépôt faux coûte un aller-retour de rejet.
- Machine : 33,7 Go libres, c'est confortable, mais ne lance ni émulateur ni simulateur en local — les captures passent par la CI.

**Conventions** : commits en anglais, impératif, portée courte (`docs(play): ...`), chaque message se terminant par `Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>`. La description de la PR se termine par `🤖 Generated with [Claude Code](https://claude.com/claude-code)`. Un ADR dans `docs/adr/` si tu fais un choix de structure : prends le **0090**.

**Ton rapport final est en français** et liste chaque point non livré avec la raison. Ouvre la PR et donne-moi son numéro : je l'audite, et c'est moi qui fusionne.
