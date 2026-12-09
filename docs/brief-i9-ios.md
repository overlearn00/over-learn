# Brief I9 — ce que l'enfant lit quand le réseau manque

> **Ce brief a été rédigé par Claude**, pas par Ibrahima. Il est recopié ici mot
> pour mot, comme l'exige le CLAUDE.md du projet, pour qu'on sache plus tard ce
> qui a été demandé — et par qui.
>
> Reçu le 2026-12-09, de la session de tête, après la fusion d'I8 (`bf342e1`).

---

I8 est fusionné : `bf342e1`. J'ai audité l'arbre, ouvert les captures, et vérifié moi-même que `TestBackend.swift` est sous `#if DEBUG` de la ligne 1 à la ligne 975 — le montage ne peut pas partir dans une app livrée, et une barrière le garde. Trois décisions que je retiens : l'échec rendu comme une absence sans message d'erreur, l'image masquée au lecteur d'écran quand sa description manque, et le test d'interface qui **exige** la présence de l'illustration pour qu'une capture vide ne passe pas pour une preuve.

Voici **I9 — ce que l'enfant lit quand le réseau manque**. Recopie ce brief dans `docs/brief-i9-ios.md` en indiquant en tête qu'il est rédigé par Claude.

C'est l'écart n° 6 de ton propre relevé de parité, et c'est le dernier qui gêne vraiment un enfant : aujourd'hui, une panne de réseau tombe sur `error.generic`. L'enfant lit un message qui ne dit rien, au moment précis où il aurait besoin qu'on lui dise que ce n'est pas lui.

**Ce que livre I9.**

- **Distinguer la panne de réseau du refus du serveur.** Une absence de connexion, un délai dépassé, un appareil en mode avion : ce ne sont pas des erreurs de l'application, et elles ne se traitent pas comme un `403`. Regarde ce que la couche HTTP rend réellement dans ces cas avant d'écrire la règle.
- **Demander la clé `error.offline`**, avec repli sur `error.generic` tant qu'elle n'existe pas en base. **Tu ne crées pas la clé** : aucun agent n'écrit sur Recette, c'est Aïda qui la pose depuis l'admin. Ton lot doit être prêt à l'afficher le jour où elle arrive, sans redéploiement — c'est exactement la règle du projet.
- **Le ton compte ici plus qu'ailleurs.** Le message s'adresse à un enfant qui n'a rien cassé. Propose le texte français que tu recommandes dans ta PR, pour qu'Ibrahima le donne à Aïda telle quelle. N'invente pas de clé supplémentaire : une seule, et dis-le si tu crois qu'il en faut deux.
- **Ce qui reste lisible doit rester lisible.** Comme pour l'illustration en I8 : une panne de réseau en cours de lecture ne doit pas emporter les pages déjà reçues. Vérifie écran par écran ce qui survit et ce qui disparaît, et dis-le dans ta PR.
- **Pas de nouvelle tentative automatique en boucle.** Si tu offres de réessayer, c'est un bouton, et sa clé est `common.retry` — qui **manque aussi** en base ; même traitement, même repli.

**La preuve :** tes épreuves `OverlearnKit` sur la distinction panne/refus, et des captures claires et sombres d'un écran en panne de réseau. Si le simulateur ne te laisse pas couper le réseau proprement, dis-le et prouve-le par les tests — je ne veux pas d'une capture arrangée.

**Ce que I9 ne fait pas :** ni Android, ni la base, ni les cinq autres écarts assumés de `parite.md`, qui restent des décisions écrites.

**La machine :** Android tient l'émulateur pour la fin d'A5. Vérifie avant de démarrer un simulateur, et écris-lui directement.

Et termine ta PR par la liste exacte des clés `ui_strings` à créer, dans l'ordre où Aïda les posera. C'est le genre de liste qui se perd si elle n'est pas écrite au même endroit que le code qui l'attend.
