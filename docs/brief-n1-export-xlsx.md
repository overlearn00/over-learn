# Brief — N1, l'export devient un vrai classeur

> **Ce brief a été rédigé par Claude, pas par Ibrahima.** Il a été écrit par la
> session de tête le 2026-12-10 et envoyé tel quel à la session de lot. Il est
> recopié ici VERBATIM, comme l'exige `CLAUDE.md`, pour qu'on sache plus tard
> ce qui a été demandé — et par qui.

---

L'export de l'administration ne produit qu'un CSV. Fais-en un vrai fichier `.xlsx`.

## L'état mesuré

`apps/web/app/admin/export/[kind]/route.ts` importe `buildCsv` et `csvHeaders` depuis `@/lib/csv` (ligne 3), et sert un nom de fichier en `.csv` (ligne 137). La colonne « correct » est bien remplie : `staff_exercise_answers()` est appelée une fois pour tout le fichier (ligne 111) et le rang est écrit ligne 130. Donc le manque n'est plus la donnée — c'est le format.

## Pourquoi ça compte, et ce n'est pas un caprice

Un CSV ouvert par double-clic dans Excel en français casse de trois façons connues : le séparateur attendu n'est pas la virgule, l'UTF-8 sans BOM transforme les accents en mojibake, et une colonne qui ressemble à un nombre est convertie sans prévenir. Aïda n'est pas développeuse : chacune de ces trois choses lui coûte une demi-heure et un message. Un `.xlsx` porte ses types et son encodage dans le fichier ; il n'y a rien à deviner à l'ouverture.

## Ce que je te demande

**Un `.xlsx` réel**, pas un CSV renommé, ni un HTML déguisé : Excel et Numbers doivent l'ouvrir sans avertissement.

**Les deux formats restent disponibles.** La route est déjà paramétrée par `[kind]` : ne casse aucun appel existant. Si tu ajoutes le choix du format, qu'il soit explicite et que l'ancien chemin continue de rendre exactement ce qu'il rendait.

**Les en-têtes de colonnes viennent de `ui_strings`**, par la même cascade que le reste de l'interface. C'est le piège principal de ce lot : un en-tête écrit en dur passerait les relectures humaines et serait refusé par `pnpm guards`. Si une clé manque, ajoute-la par migration — mais lis d'abord la section suivante.

**Les types portés par les cellules.** Une date est une date, un nombre est un nombre, un identifiant long reste du texte et ne devient pas une notation scientifique. Les dates et les nombres se formatent avec `Intl` et la locale, jamais à la main.

**Aucun recalcul.** Un export met en forme ce que la base a décidé. Si tu es tenté de calculer quoi que ce soit en TypeScript, c'est le signe que la requête devrait le rendre : dis-le dans ta PR plutôt que de le coder côté web.

## Attention : une autre session touche `ui_strings` en ce moment

Un lot parallèle ajoute une migration sur `ui_strings` pour six clés anglaises manquantes. Si tu dois créer des clés, **prends un horodatage de fichier de migration postérieur au sien** et dis dans ta PR quelles clés tu ajoutes, pour que je puisse voir les deux migrations ensemble. Ne modifie jamais un fichier de migration existant.

## Comment tu prouves que c'est fait

Pas « les tests passent ». Je veux voir le fichier se comporter :

- **génère un `.xlsx` d'épreuve** et prouve qu'il est bien un classeur valide, pas un CSV déguisé — ouvre-le par un lecteur indépendant de la bibliothèque qui l'a écrit, et montre le type réel de quelques cellules (une date, un nombre, un identifiant long) ;
- **montre un cas qui cassait en CSV et ne casse plus** : un texte accentué, et une valeur qui se faisait convertir ;
- **falsifie ton propre travail** : écris un test qui échouerait si un en-tête repassait en dur, et montre-le échouer avant de le faire passer. Une barrière qui ne peut pas échouer ne prouve rien — c'est la règle du projet, enregistrée dans `docs/adr/0078-une-commande-qui-attend-ne-mesure-pas.md` ;
- `pnpm guards`, `pnpm lint`, `pnpm typecheck` et les tests verts, chacun nommé dans ta PR avec son résultat.

Si tu ajoutes une dépendance, justifie-la en une ligne : poids, et pourquoi tu ne l'as pas écrite à la main.

## Pour finir

Recopie ce brief VERBATIM dans `docs/brief-n1-export-xlsx.md`, en notant en tête qu'il a été rédigé par Claude et non par Ibrahima. Si une décision d'architecture se prend en chemin, écris-la dans `docs/adr/` — le prochain numéro libre est **0082**, et deux autres sessions tournent, donc annonce dans ta PR le numéro que tu prends.

N'écris pas dans `TACHES.md` : la session de tête le tient. Ne fusionne pas : elle audite et fusionne. Et dis dans ton rapport, en français, tout ce que tu n'as pas pu faire, avec la raison.
