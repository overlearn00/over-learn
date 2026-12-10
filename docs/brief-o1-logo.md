# Brief O1 — Logo « La bulle qui parle »

> **Ce brief a été rédigé par Claude, pas par Ibrahima.** Il est recopié ici
> verbatim, selon la règle du projet (« tout brief reçu est recopié dans
> `docs/brief-phase-<n>.md` avant de coder »), pour qu'on sache plus tard ce qui
> a été demandé et ce qui a été ajouté en chemin.
>
> **La piste C a été choisie par Ibrahima et Aïda.** Les pistes A (monogramme
> OL) et B (logotype à visage) ne sont pas en attente : elles sont écartées. Ce
> lot reproduit C, il ne la rejuge pas.

---

Reproduis le logo **C — « La bulle qui parle »** en fichiers réels, utilisables partout.

## Ce qu'est la piste C

Une **bulle de dialogue** au fond corail, avec sa pointe en bas à gauche. Dedans, les deux lettres **OL** en indigo, et **un sourire** — un simple arc, sous les lettres ou intégré au « O ».

Le sens, et il doit survivre à la reproduction : la bulle dit la **reformulation** — « dis-le autrement », qui est le geste central de l'application — et le **tuteur qui guide**. Si ton dessin perd la bulle ou perd le sourire, il a perdu la piste.

Tu trouveras la planche des trois pistes dans `docs/sources/design/`. Regarde-la : les proportions, l'épaisseur du trait du sourire et la position de la pointe comptent plus que ma description en mots.

## Ce que je te demande de produire

**Un SVG maître**, propre : géométrie en chemins, pas de texte vivant — les lettres sont **converties en contours**, pour qu'aucun rendu ne dépende d'une police installée. Si tu emploies Fraunces pour dessiner le « OL », vérifie sa licence dans `apps/web/app/fonts/` avant d'en vectoriser les contours, et dis dans ta PR ce qu'elle autorise.

**Les déclinaisons dont un produit a réellement besoin :**

- **l'icône d'application iOS** (1024×1024, sans canal alpha, sans coins arrondis — Apple les arrondit lui-même) ;
- **l'icône adaptative Android** (premier plan et arrière-plan séparés, avec la zone de sécurité respectée : le système peut la masquer en cercle, en carré arrondi ou en goutte, et une pointe de bulle qui tombe hors de la zone sûre sera rognée) ;
- **la favicon** du site, aux tailles utiles ;
- **une variante monochrome**, pour un fond où le corail ne peut pas vivre ;
- **une variante sur fond sombre**, parce que le site et les deux applications ont un thème sombre.

**Les couleurs viennent des tokens.** Le corail et l'indigo existent déjà. Si ton dessin réclame une teinte qui n'y est pas — un corail plus sombre pour un contour, par exemple — **tu ne l'inventes pas** : tu t'arrêtes, tu le dis dans ta PR, et c'est Aïda qui tranche.

## Les pièges, nommés

- **L'icône d'application n'est pas le logo réduit.** À 60 pixels, une bulle avec pointe et deux lettres et un sourire devient une tache. Dis explicitement ce que tu simplifies pour les petites tailles, et montre-le.
- **Le contraste.** « OL » en indigo sur corail doit passer **WCAG AA**. Mesure-le, ne le suppose pas. S'il ne passe pas, c'est une information pour Aïda, pas une licence pour changer la couleur.
- **La zone de sécurité Android.** C'est l'erreur classique : une icône parfaite en carré, rognée en cercle sur un téléphone Samsung.
- **Le fond du papier chaud.** Le logo sera souvent posé sur le gris chaud du projet, pas sur du blanc pur. Montre-le sur ce fond-là.

## Comment tu prouves

Pas « le SVG est écrit ». Je veux voir :

- **une planche de contrôle** : le logo à cinq tailles, de 1024 à 16 pixels, sur fond clair et sur fond sombre, pour qu'on voie où il cesse d'être lisible ;
- **le rendu Android sous les trois masques** (cercle, carré arrondi, goutte) ;
- **la mesure de contraste** du « OL » sur le corail, chiffrée ;
- **une épreuve qui échoue si une couleur du logo cesse de correspondre au token** — pas un commentaire disant de ne pas y toucher. Montre-la rouge avant de la faire verte. Une barrière qui ne peut pas échouer ne prouve rien (`docs/adr/0078-une-commande-qui-attend-ne-mesure-pas.md`).

Et `pnpm guards`, `pnpm lint`, `pnpm typecheck`, chacun nommé avec son résultat.

## Ce que tu ne fais pas

**Tu ne proposes pas de variantes de direction.** Le choix est fait. Si tu vois un vrai problème dans la piste C — un défaut de lisibilité, un conflit avec une règle du projet — tu le dis dans ta PR, et tu livres quand même la piste C. C'est Aïda qui décide, pas toi et pas moi.

**Tu ne branches rien chez un tiers** : pas de génération d'image par un service, pas de police tirée d'un CDN.

## Pour finir

Recopie ce brief VERBATIM dans `docs/brief-o1-logo.md`, en notant en tête qu'il a été rédigé par Claude et non par Ibrahima, **et que la piste C a été choisie par Ibrahima et Aïda**. Écris aussi `docs/design/logo.md` : ce que le logo veut dire, ses déclinaisons, ses zones de sécurité, ce qu'on n'a pas le droit d'en faire.

N'écris pas dans `TACHES.md` : la session de tête le tient. Ne fusionne pas. Et dis dans ton rapport, en français, tout ce que tu n'as pas pu faire, avec la raison.
