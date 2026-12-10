# Brief O3 — poser le logo sur le site

> **Ce brief a été rédigé par Claude**, sur la demande d'Ibrahima du 2026-12-10 :
> « j'aimerais qu'on applique le logo sur le site ». Ce n'est donc pas un texte
> d'Ibrahima recopié mot pour mot : c'est la mise en brief de cette demande, et
> il est recopié ici VERBATIM tel qu'il a été envoyé à la session du lot, pour
> qu'on sache plus tard ce qui avait été demandé.

---

## Contexte

Over'Learn est une application éducative pour élèves français (CP à Terminale), en français, anglais et mathématiques. V1 web d'abord (Next.js sur Vercel), puis iOS natif (SwiftUI), puis Android natif (Compose). Backend unique : Supabase (Postgres + Auth + Storage + Edge Functions), région EU, projet « Recette ». Un compte parent possède un ou plusieurs profils enfants ; les enfants n'ont pas de compte. Le contenu est géré par Aïda, qui n'est pas développeuse, depuis l'administration.

CE LOT EXISTE PARCE QUE LE LOGO A ÉTÉ CHOISI, ET QUE LE SITE NE LE PORTE QU'À MOITIÉ.

Dans la nuit du 2026-12-10, le lot O1 (PR #98, `06ef34f`) a produit le logo retenu par Ibrahima : **« la bulle qui parle »** — une bulle de parole corail, les lettres « OL » en indigo profond, sur un carreau de papier chaud. Il vit dans `packages/brand/` :

- `packages/brand/generated/logo.svg`, `logo-sombre.svg`, `logo-mono.svg`, `icone.svg`, `icone-sombre.svg` ;
- trois tokens de composant dans `packages/design-tokens/tokens.json` : `logo.bubble` (= `semantic.color.brand.accent`, le corail), `logo.on-bubble` (= `semantic.color.brand.on-accent`, l'indigo profond) et `logo.tile` (= `semantic.color.surface.page`) ;
- une barrière `scripts/check-logo-tokens.mjs` qui fait échouer la CI si une couleur du logo cesse de venir de ces trois tokens.

Ce lot a aussi mesuré une chose qui te concerne directement : **l'indigo (`brand.primary`) sur le corail donne 4,03 : 1, sous le seuil AA de 4,5.** C'est pour cela que les lettres emploient `brand.on-accent` (indigo profond) et non `brand.primary`. Ne refais pas ce calcul à l'envers.

Côté web, le lot a posé les **favicons** (`apps/web/public/favicon.svg`, `favicon.ico`, `icon-192.png`, `icon-512.png`, `apple-touch-icon.png`) et `apps/web/lib/metadata.ts`. Elles sont **déjà en ligne**.

Mais la page elle-même ne montre **que le logotype** : `apps/web/components/logo.tsx` dessine « Over'learn » en Fraunces avec l'apostrophe en corail, et son en-tête affirme *« La charte v2 ne retient aucun symbole »*. Cette phrase était vraie avant le choix d'Ibrahima ; elle est fausse depuis. Le composant est employé par `site-shell.tsx`, `site-nav.tsx`, `top-bar.tsx`, `auth-panel.tsx` et `app/page.tsx` — lis-les avant de décider quoi que ce soit.

LE SITE EST EN PRODUCTION. `.github/workflows/deploy.yml` lance `vercel deploy --prod` à chaque fusion dans `main`, vers `https://over-learn.vercel.app`. **Ce que tu fusionnes part en ligne**, sans étape manuelle. Écris en conséquence.

Règles non négociables du projet :

- **Aucun texte d'interface dans le code.** Tout vient de `ui_strings` ; le repli `packages/i18n/fallback.fr.json` est **généré** (`pnpm i18n:pull`), jamais édité à la main, et la CI échoue sur sa dérive. **Le nom du produit lui-même n'est pas écrit en dur** : `logo.tsx` le reçoit en propriété, lu depuis la clé `app.name`, parce que le nom reste à valider (INPI, domaine, stores). Ne casse pas cette propriété.
- **Aucune couleur, taille, espacement en dur.** Source unique : `packages/design-tokens/tokens.json`, charte v2 d'Aïda (indigo, corail, lilas, or, papier chaud). **Ne pas inventer de couleur** : une couleur qui manque se décide avec Aïda. La palette Tailwind par défaut est **remplacée**, pas étendue. Aucun `#rrggbb`, `rgb()`, ni `px` arbitraire dans le code applicatif. Fond de page gris chaud, **jamais blanc pur**.
- **Trois couches de tokens** : primitives → sémantiques → composants. Un composant ne référence **jamais** une primitive directement.
- **Un seul accent par écran** : le corail habille le bouton qui fait avancer, et lui seul.
- **Typographie** : Fraunces pour les titres et les moments clés **uniquement**, Lexend pour tout le reste. Les deux sont auto-hébergées dans `apps/web/app/fonts/`, **jamais appelées sur un CDN**.
- **Propriétés logiques CSS uniquement** (`margin-inline-start`, `padding-inline`, `inset-inline`), jamais `left` / `right` : l'arabe viendra.
- **Règles dys** : ni texte justifié, ni italique, ni capitales dans le code applicatif ; texte courant ≥ 16 px, interligne 1,6 à 1,9, cibles ≥ 44 px, portés par des tokens. Contraste **WCAG AA**.
- **La logique métier vit dans Postgres ou dans des Edge Functions, jamais dans Next.js** : le web, iOS et Android partagent le même backend.
- Aucun analytics, aucune publicité, aucun traceur. Données enfant : prénom et niveau scolaire, rien d'autre.
- **Tout passe par une pull request.** Aucune poussée directe sur `main`. **Seul le workflow de déploiement écrit dans la base de Recette.** **Ne touche pas à `.github/`** : modifier la CI demande l'accord d'Ibrahima.
- **Aucun agent ne lit ni ne stocke un identifiant**, dans aucun fichier.
- Commits en anglais, impératif, portée courte, terminés par `Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>`. Corps de PR terminés par `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.
- Rapport final en français, listant chaque point du brief non livré avec sa raison.

CONTRAINTE DE MACHINE. Mac de 16 Go partagé avec un autre projet (DIPTV) dont un émulateur tourne ; deux appareils à la fois ont déjà gelé cette machine. **N'ouvre aucun émulateur ni simulateur, n'arrête pas celui de l'autre projet.** Avant toute tâche lourde, vérifie `df -h /System/Volumes/Data` : sous 30 Go libres, arrête-toi et dis-le. Un autre lot (D1, PR #104) travaille sur le contenu et les migrations : ne touche ni à `supabase/`, ni à `packages/db/`.

CONTRAINTE DE DROITS : **ne télécharge aucune image ni police.** Tout ce dont tu as besoin existe déjà dans le dépôt.

## Tâche

Pose le logo d'Over'Learn sur le site. Pas seulement en onglet du navigateur — **dans la page**.

Les favicons sont déjà en ligne. Ce qui manque, c'est le symbole : aujourd'hui `apps/web/components/logo.tsx` ne dessine que le mot « Over'learn » avec son apostrophe corail, et la bulle choisie par Ibrahima n'apparaît nulle part dans l'interface.

Commence par **lire** : `logo.tsx`, puis ses cinq appelants (`site-shell.tsx`, `site-nav.tsx`, `top-bar.tsx`, `auth-panel.tsx`, `app/page.tsx`), et les SVG de `packages/brand/generated/`. Décide ensuite, en l'écrivant : **où le symbole apparaît, où il n'apparaît pas, et pourquoi**. Une bulle répétée sur chaque écran n'est pas une identité, c'est du bruit.

### Le conflit que ce lot doit trancher, et c'est le cœur du travail

**La bulle est corail. Le projet dit : un seul accent par écran, et le corail habille le bouton qui fait avancer, et lui seul.**

Une bulle corail dans l'en-tête d'une page qui porte un bouton corail, c'est deux accents — et le second est celui qui compte, celui qu'un enfant doit trouver sans réfléchir. La règle existe pour qu'un seul élément attire l'œil.

Tu as trois issues possibles, et je ne tranche pas pour toi :

1. **le symbole en monochrome** dans l'interface (`logo-mono.svg` existe), le corail réservé au bouton ;
2. **le symbole en couleur uniquement là où il n'y a pas de geste à faire** — la page d'accueil publique, un écran de bienvenue — et monochrome partout ailleurs ;
3. **une exception écrite** : le logo n'est pas un accent mais une signature, et la règle ne le vise pas.

Choisis, argumente dans ta PR, et **rends ton choix vérifiable** : si tu retiens l'exception, écris-la dans la barrière ou à côté d'elle, comme le lot A10 a déclaré son écran `SANS_ACCENT` au lieu de laisser une absence passer pour un oubli. Une décision de charte qui ne vit que dans un commentaire sera défaite par le lot suivant.

### Les trois pièges

**Ne redessine pas le logo.** Il est généré dans `packages/brand/generated/` depuis `packages/brand/scripts/build.mjs`, et une barrière vérifie que ses couleurs viennent des trois tokens `logo.*`. Un SVG recopié à la main dans `apps/web/` deviendrait une seconde vérité qui dérive en silence. Consomme le paquet ; si le web ne sait pas encore lire ces fichiers, c'est le vrai travail de ce lot, et dis comment tu t'y prends.

**Le nom reste une donnée, pas une chaîne.** `logo.tsx` reçoit `name` en propriété depuis `ui_strings` (`app.name`) parce que le nom n'est pas validé (INPI, domaine, stores). En ajoutant un symbole, ne profite pas de l'occasion pour écrire « Over'learn » en dur quelque part — pas même dans un `alt` ou un `aria-label`.

**Un symbole a besoin d'un nom accessible, et pas de deux.** Si la bulle et le mot sont lus séparément par un lecteur d'écran, l'utilisateur entend le nom du produit deux fois. Décide ce qui est décoratif et ce qui porte le nom, et prouve-le.

### Ce que tu mets à jour parce que c'est devenu faux

L'en-tête de `logo.tsx` affirme : *« La charte v2 ne retient aucun symbole : un logotype simple… »*. C'était vrai avant le 2026-12-10 ; Ibrahima a choisi la bulle. Corrige cette phrase — un commentaire faux coûte plus cher qu'un commentaire absent, parce qu'on le croit.

Et `docs/design/logo.md` doit dire où le logo s'emploie sur le web, puisque c'est désormais une question tranchée.

### Comment tu prouves

- **le contraste, mesuré avec l'outil du projet** (`pnpm tokens:check` ou ce que le dépôt fournit), pour chaque paire que ton rendu crée. Pas estimé à l'œil ;
- **une épreuve** qui vérifie que le symbole n'introduit pas un second accent là où un bouton corail existe déjà, montrée rouge avant d'être verte. Une barrière qui ne peut pas échouer ne prouve rien (`docs/adr/0078-une-commande-qui-attend-ne-mesure-pas.md`) ;
- `pnpm guards`, `pnpm lint`, `pnpm typecheck`, les tests du web — chacun nommé avec son résultat ;
- **des captures clair et sombre** des écrans que tu touches. Le web se capture sans appareil : tu as le droit de lancer le serveur de développement, et c'est même attendu. Arrête-le avant de rendre.

Regarde aussi, et dis-le même si ce n'est pas joli : le logo **en petit** dans une barre de navigation, et au **plus gros réglage de taille de texte** que le site propose.

### Pour finir

Une décision d'architecture ou de charte → un fichier dans `docs/adr/`. Le dernier numéro pris est **0084** ; prends le suivant libre si ton choix sur le corail en mérite un, et il en mérite probablement un.

Recopie ce brief VERBATIM dans `docs/brief-o3-logo-sur-le-site.md`, en notant en tête qu'il a été rédigé par Claude, sur la demande d'Ibrahima du 2026-12-10 (« j'aimerais qu'on applique le logo sur le site »).

N'écris pas dans `TACHES.md` : la session de tête le tient. Ne fusionne pas — **ce qui est fusionné part en production**, et c'est moi qui audite avant. Dis dans ton rapport, en français, tout ce que tu n'as pas pu faire, avec la raison.
