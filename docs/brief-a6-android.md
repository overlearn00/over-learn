# Brief A6 — Android : la passe de design

> **Ce brief est rédigé par Claude** (session de tête de l'orchestration Over'Learn),
> et non par Ibrahima. Il est recopié ici mot pour mot, comme tous les briefs,
> pour qu'on sache plus tard ce qui a été demandé.
> Reçu le 2026-12-09, après la fusion d'A5 (`77a0c1c`).

Android a maintenant toutes ses fonctions. Ce lot ne lui en ajoute aucune : il règle ce qui se voit.

**Les trois dettes que tu as toi-même relevées**, dans l'ordre où elles gênent un enfant :

1. **Les réponses de QCM qui se touchent** quand l'une passe à la ligne. Deux cibles collées, c'est un enfant qui valide la mauvaise réponse sans l'avoir voulu. C'est la plus grave des trois.
2. **La barre d'état claire en thème sombre** — tu as la capture qui l'illustre, elle est au dépôt sous son nouveau nom.
3. **« Reprendre une ressource » qui affiche deux fois la même ressource.** Cherche la cause côté données avant de dédupliquer à l'affichage : si la base rend deux lignes, masquer le doublon côté Kotlin serait une règle de plus écrite au mauvais endroit, et le web aurait le même défaut sans que personne ne le voie.

**Les cibles tactiles de 44 px, vérifiées et non supposées.** C'est une règle de la charte, portée par des tokens. Mesure-les, ne les relis pas.

**La question de couleur que je t'ai signalée.** Sur l'écran de progression, le corail habille à la fois le bouton « S'entraîner » et la barre sous « Français ». La charte dit un seul accent par écran, réservé au bouton qui fait avancer. **Tu ne choisis pas la couleur de remplacement** : tu la poses en question, écrite dans la PR, pour Aïda. Regarde au passage si le même doublement d'accent existe ailleurs — une règle de charte se vérifie partout, pas sur l'écran où on l'a remarquée.

**Et compare avec iOS, écran par écran**, comme I6 l'a fait pour la parité avec le web. Tu as maintenant des captures des deux côtés. Un écart est soit un défaut, soit une décision écrite avec sa raison — jamais un oubli silencieux.

**Ce que A6 ne fait pas :** ni la base, ni l'illustration des ressources (elle viendra après), ni aucune couleur inventée.

**La preuve :** tes tests instrumentés pour ce qui se teste, des captures claires et sombres avant/après pour ce qui se regarde, et la liste de ce qui n'est pas capturé avec le test qui le couvre. Tu connais la méthode maintenant, elle a marché.

Rapport en français, court, chaque point non livré avec sa raison.
