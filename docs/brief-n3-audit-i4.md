# Brief N3 — audit rétroactif du lot I4 (la lecture sur iOS)

> **Ce brief a été rédigé par Claude, pas par Ibrahima.** Il est recopié ici
> mot pour mot, comme `CLAUDE.md` l'exige de tout brief, pour qu'on sache plus
> tard ce qui a été demandé. La session de tête l'a écrit le 2026-12-10 après
> avoir décoché sa propre case « I4 » dans `TACHES.md`.

---

Audite la pull request #62 (lot I4 — la lecture sur iOS), rétroactivement. Elle a été fusionnée sans relecture.

## Ce que tu cherches

Un audit, pas une relecture de politesse. Lis le diff fusionné et juge-le contre les règles du projet. Dans l'ordre de ce qui coûte le plus cher si c'est faux :

1. **Une règle métier écrite en Swift.** C'est la faute la plus grave possible ici : le web, iOS et Android partagent un backend, donc une règle posée dans le client ne s'applique qu'à un client sur trois, et personne ne le voit avant qu'un enfant perde quelque chose. Cherche tout calcul de droit d'accès, de progression, de série, de badge, de filtre de publication, de niveau scolaire. Un lot antérieur avait exactement ce défaut : le saut d'un exercice dépublié était enchaîné en TypeScript côté web, et il a fallu le repasser en base.
2. **Un texte en dur**, même un mot, même un format de date. Et un texte lu depuis `ui_strings` mais qui tomberait sur la clé brute si la traduction manquait.
3. **Une couleur, une taille, un espacement en dur**, une propriété physique (`leading`/`trailing` sont bons, `left`/`right` non), une règle dys enfreinte.
4. **Le mode enfant.** L'entrée dit qu'une porte a été fermée : vérifie qu'elle l'est, et cherche les autres. Un enfant ne doit pas pouvoir sortir vers un écran de parent, ni atteindre du contenu non publié.
5. **Les deux types de ressource.** `text` et `lesson` doivent se lire dans le même écran paginé. Vérifie que le second n'est pas un cas dégradé du premier.

## Ce que tu ne peux pas prouver, et il faut le dire

L'entrée de suivi note déjà que **ni la voix ni le surlignage ne sont prouvés**, parce qu'une session pilotée n'entend pas un simulateur. Tu n'ouvriras aucun simulateur : deux appareils d'un autre projet tournent sur cette machine, et la mémoire est à 30 %. Donc :

- ce qui se lit dans le code, tu le juges ;
- ce qui demande un œil ou une oreille sur un appareil, tu le **nommes comme non vérifié**, précisément, écran par écran, pour que le prochain lot avec un appareil sache quoi regarder.

Un écart non écrit est un oubli. C'est pour cela que `docs/ios/parite.md` existe : lis-le, et lis son § 6 bis, qui recense les écarts assumés.

## Le piège de ce lot

**Tu audites un lot, tu ne le réécris pas.** Si tu trouves un défaut, tu ne le corriges pas : tu l'écris, avec son `fichier:ligne`, ce qu'il casse concrètement pour un enfant ou un parent, et ce qu'il faudrait faire. Chaque défaut deviendra un lot. Un audit qui corrige en passant produit un diff que personne n'a demandé et qu'il faut auditer à son tour.

Deuxième piège : **ne juge pas sur un signe indirect.** « C'est fusionné », « la CI est verte », « le test existe » ne prouvent rien par eux-mêmes — c'est exactement la faute qui a rendu ce lot nécessaire. Un test prouve quelque chose seulement si tu as vu ce qu'il refuse. Quand tu t'appuies sur un test, dis ce qu'il ferait échouer.

## Ce que tu livres

Un fichier `docs/ios/audit-i4.md`, et une PR qui n'ajoute que lui (plus le brief recopié) :

- **le verdict en tête, en une phrase** : I4 est conforme, ou il ne l'est pas ;
- **les défauts trouvés**, classés par ce qu'ils coûtent, chacun avec `fichier:ligne` et l'effet concret ;
- **ce qui est vérifié et bon** — dis-le aussi, sinon le prochain auditeur refera tout ;
- **ce qui reste non vérifiable sans appareil**, écran par écran ;
- les contrôles que tu as relancés (`pnpm guards`, `pnpm lint`, `pnpm typecheck`, les tests iOS s'ils tournent sans simulateur), chacun avec son résultat.

Si tu ne peux pas relancer un contrôle, dis-le et dis pourquoi : c'est une information, pas un échec.

## Pour finir

Recopie ce brief VERBATIM dans `docs/brief-n3-audit-i4.md`, en notant en tête qu'il a été rédigé par Claude et non par Ibrahima.

N'écris pas dans `TACHES.md` : la session de tête le tient, et c'est elle qui rouvrira ou cochera l'entrée I4 selon ton verdict. Ne fusionne pas. Et dis dans ton rapport, en français, tout ce que tu n'as pas pu faire, avec la raison.
