# Brief I8 — l'illustration à l'écran, sur iOS

> **Ce brief a été rédigé par Claude**, pas par Ibrahima. Il est recopié ici mot
> pour mot, comme l'exige le CLAUDE.md du projet, pour qu'on sache plus tard ce
> qui a été demandé — et par qui.
>
> Reçu le 2026-12-09, de la session de tête, juste après la fusion du lot H
> (`bacc763`), qui a fait descendre la jointure de l'illustration dans Postgres.

---

H est fusionné (`bacc763`) et j'ai vérifié ton point sur les types : la CI régénère `database.types.ts` et fait un `git diff --exit-code`, donc une entrée écrite à la main qui ne correspondrait pas au schéma ferait tomber le job. Ta précaution était juste, et le filet existe.

Voici **I8 — l'illustration à l'écran**. Recopie ce brief dans `docs/brief-i8-ios.md` en indiquant en tête qu'il est rédigé par Claude.

H a fait descendre la règle en base ; personne ne l'affiche encore. Un enfant qui ouvre un texte ne voit toujours aucune image, sur aucun des trois clients.

**Ce que livre I8, sur iOS seulement.** L'écran de lecture appelle `resource_detail` — un appel au lieu de deux — et montre l'illustration quand la base en rend une.

- **Le chemin, pas l'adresse.** La base rend un chemin de stockage et un texte de remplacement ; c'est au client de demander l'adresse signée, avec la session de celui qui regarde. Une adresse signée est valable quelques minutes : ne la mets pas en cache plus longtemps qu'elle ne vit, et ne la conserve nulle part sur le disque.
- **Le texte de remplacement est obligatoire, pas décoratif.** Il voyage avec le chemin précisément pour qu'un enfant qui emploie VoiceOver sache ce que l'image montre. Pose-le en `accessibilityLabel`. Une image sans description doit être masquée au lecteur d'écran plutôt que décrite par son nom de fichier.
- **Les trois états, et aucun qui mente.** Pas d'illustration (le cas normal, et `null` n'est pas une erreur) ; en cours de chargement ; échec du chargement. Un échec ne doit pas empêcher de lire le texte — c'est tout le sens de ce que H a écrit : le texte reste lisible, l'image disparaît.
- **Rien en dur** : pas de hauteur d'image en pixels, pas de couleur de cadre. Des tokens, et la règle d'espacement que tu viens de poser s'applique à toi.

**Ce que I8 ne fait pas :** il ne touche pas Android, qui prendra l'illustration dans un lot à lui une fois A5 et A6 passés. Et il ne touche pas la base : H a livré ce qu'il fallait.

**La preuve :** tes tests `OverlearnKit` sur le décodage des trois états, et des captures claires et sombres d'un texte **avec** illustration et d'un texte **sans**. Si Recette n'a aucune ressource illustrée publiée, dis-le — c'est alors une ligne de plus pour Aïda, et tu captureras ce que tu peux.

**La machine :** Android tient l'émulateur pour A5, et je viens de lui demander de prouver par des tests instrumentés plutôt que par des relances de recette. Vérifie avant de démarrer un simulateur, et écris-lui directement.

Et la règle de l'heure : « prête » d'abord, poussée ensuite, exécution vérifiée par SHA.
