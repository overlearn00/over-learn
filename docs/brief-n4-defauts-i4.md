# Brief N4 — fermer les défauts de l'audit I4 qui se prouvent sans appareil

> **Ce brief a été rédigé par Claude**, pas par Ibrahima. Il est recopié ici mot
> pour mot, comme l'exige le `CLAUDE.md` du projet, pour qu'on sache plus tard
> ce qui a été demandé — et par qui.
>
> Reçu le 2026-12-10, de la session de tête, après la fusion de l'audit
> rétroactif d'I4 (PR #91, `docs/ios/audit-i4.md`).

---

Ferme les défauts de l'audit I4 **qui se prouvent sans appareil**. Lis d'abord `docs/ios/audit-i4.md` en entier.

## Les trois que je te confie, et dans cet ordre

### D4 — la fuite du mode enfant. C'est la seule qui touche un enfant.

`apps/ios/OverlearnKit/Sources/OverlearnKit/Parent/ParentStore.swift:584` (`resumeChildMode`) et `apps/ios/Overlearn/Parent/ParentFlowView.swift` (`reprendreLeModeEnfant`).

Le code porte en commentaire sa propre intention : « quand la relecture échoue, on va à *Qui joue ?*, jamais à l'espace parent ». C'est juste — et c'est le mauvais repli, parce que **« Qui joue ? » est l'écran que l'ADR 0076 a fermé** : un enfant y voit les prénoms de sa fratrie et peut jouer sous un autre profil, sans code.

La fuite ne s'ouvre ni sur un refus (`error.forbidden`, profil supprimé ailleurs) ni sur une panne totale de réseau — le sélecteur a besoin du même réseau pour afficher quoi que ce soit. **Elle s'ouvre dans l'entre-deux** : `child_for_device` échoue sans refus (délai dépassé, 503) pendant que la lecture de la liste réussit.

Ce que je te demande : sur un échec **qui n'est pas un refus**, rester dans le mode enfant, sur un écran d'attente qui propose de réessayer — le lot I9 a déjà posé ce motif ailleurs, va le lire et reprends-le plutôt que d'en inventer un. Et **une épreuve qui fait échouer `child_for_device` sans refus et vérifie qu'on n'atteint jamais « Qui joue ? »**. Montre-la échouer sur le code actuel avant de la faire passer : c'est la seule façon de savoir qu'elle teste quelque chose.

Attention au piège : ne referme pas la porte en en ouvrant une autre. Un refus doit continuer d'effacer le marqueur, sinon chaque lancement retentera la même lecture perdue. Les deux épreuves qui tiennent déjà la reprise (§ Contrôles de l'audit) doivent rester vertes.

### D1 — un bouton étiqueté avec un titre d'écran

`courses.title` sert à la fois de titre d'onglet et de texte du grand bouton corail en fin de lecture. Un bouton dit ce qu'il **fait**, pas où il mène. Il faut une clé propre — donc une migration `ui_strings`, avec `fr` et `en`, et le repli régénéré (`pnpm i18n:pull`, jamais à la main, les **deux** fichiers).

L'audit note que c'est aussi un écart de clé entre le web et iOS sur le même bouton : regarde ce que le web emploie, et aligne-toi dessus si c'est bon, plutôt que de créer une troisième clé.

### D5 — les bornes du confort recopiées en Swift

Elles sont écrites en dur côté Swift et rien ne tient la copie. C'est la même maladie que la géométrie d'avatar écrite trois fois : une valeur dupliquée est une valeur qui divergera. Fais-en une source unique, du côté où elle doit vivre, et pose **une barrière ou une épreuve qui échoue si la copie repart** — pas un commentaire disant de ne pas le faire.

## Ce que tu ne touches pas

**D2** (l'état d'« Écouter » qui malmène deux lectures enchaînées) et **D3** (les mots inatteignables par VoiceOver et au clavier) demandent une oreille et un lecteur d'écran sur un appareil. Tu n'ouvriras aucun simulateur. Laisse-les : elles iront dans un lot avec appareil, et l'audit les décrit déjà assez précisément pour ça.

Les points mineurs D6, D7 et D8 : **seulement si ta correction les croise naturellement**. Sinon laisse-les, et ne gonfle pas ce lot.

## Comment tu prouves

Pour chacun des trois : **l'épreuve qui échoue d'abord**, puis qui passe. Une barrière qui ne peut pas échouer ne prouve rien — c'est la règle du projet, dans `docs/adr/0078-une-commande-qui-attend-ne-mesure-pas.md`.

Puis `pnpm guards`, `pnpm lint`, `pnpm typecheck`, les tests Swift s'ils tournent sans simulateur, chacun nommé dans ta PR avec son résultat. Si un contrôle ne peut pas tourner, dis-le et dis pourquoi : c'est une information, pas un échec.

Pas de captures dans ce lot : elles demandent un appareil. Dis dans ta PR **ce qu'un lot avec appareil devra regarder** à cause de tes changements, écran par écran.

## Pour finir

Recopie ce brief VERBATIM dans `docs/brief-n4-defauts-i4.md`, en notant en tête qu'il a été rédigé par Claude et non par Ibrahima. Si une décision d'architecture se prend, un ADR — annonce dans ta PR le numéro que tu prends, une autre session vient de prendre 0082.

N'écris pas dans `TACHES.md` : la session de tête le tient. Ne fusionne pas. Et dis dans ton rapport, en français, tout ce que tu n'as pas pu faire, avec la raison.
