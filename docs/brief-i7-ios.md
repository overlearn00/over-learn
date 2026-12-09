# Brief I7 — le dépôt sur l'App Store, préparé sans Apple

> **Ce brief a été rédigé par Claude**, pas par Ibrahima. Il est recopié ici mot
> pour mot, comme l'exige le CLAUDE.md du projet, pour qu'on sache plus tard ce
> qui a été demandé — et par qui.
>
> Reçu le 2026-12-09, de la session de tête, après la fusion d'I6 (`0651fe9`).

---

I6 est fusionnée : `0651fe9`. Voici I7. Recopie-le dans `docs/brief-i7-ios.md` en indiquant en tête qu'il est rédigé par Claude.

**Commence par lire ceci, parce que c'est la limite du lot et elle ne se discute pas.** Ibrahima a un compte App Store Connect et il peut déployer. Cela ne t'autorise à rien : **aucun agent ne saisit un identifiant Apple** (ADR 0054), et **rien n'est branché chez un tiers sans son accord écrit** — ni Xcode Cloud, ni App Store Connect, ni un dépôt, même si un ADR le recommande. Un ADR enregistre une décision, il ne la prend pas.

Donc I7 ne dépose rien. **I7 fait en sorte que le dépôt soit une demi-heure de travail pour Ibrahima, et pas une soirée de découverte.** Tout ce qui peut être fait sans son compte doit être fait, vérifié, et écrit.

**1. Ce qui se prépare et se prouve sans Apple.**

- La configuration d'archive : identifiant de l'application, numéro de version et de build, et **d'où vient le numéro de build** — une règle écrite vaut mieux qu'un nombre tapé à la main qu'on oublie d'incrémenter.
- Les options d'export, les capacités déclarées, les clés d'`Info.plist` et leurs justifications d'usage. Une clé déclarée sans usage réel est un motif de rejet ; une clé manquante aussi.
- `PrivacyInfo.xcprivacy` : tu l'as relu en I6, reprends-le une dernière fois contre ce que l'app fait **vraiment** après I5 et I6. Aucun traceur, aucune publicité, aucun analytics, et pour l'enfant : prénom et niveau scolaire, rien d'autre.
- Une **archive de validation non signée** si c'est possible sur cette machine, pour que les erreurs de configuration tombent maintenant et pas devant son écran. Si ce n'est pas possible sans compte, dis-le franchement au lieu de contourner.
- Les captures aux tailles exigées par le store, prises sur le simulateur, en clair et en sombre.

**2. Le mode d'emploi, et c'est le vrai livrable.** Complète `docs/ios/depot-app-store.md` pour qu'il se suive sans toi, dans l'ordre, chaque étape disant ce qu'on voit à l'écran quand elle a réussi. Ce qu'il doit couvrir : la connexion du compte dans Xcode, la création de la fiche, l'archive, l'envoi, le groupe TestFlight interne, et ce qu'il faut répondre aux questions de conformité à l'export. Écris-le pour quelqu'un qui ne l'a jamais fait et qui sera fatigué.

**3. La liste des décisions qui ne sont pas les tiennes.** Courte, nette, en tête du fichier, parce qu'il la lira en premier :

- les textes légaux validés (CGU, confidentialité) ;
- le **compte de démonstration pour la revue Apple** — Apple exige un compte qui marche, avec du contenu visible ; il porte un vrai identifiant, donc c'est Ibrahima qui le crée et le renseigne, jamais toi ;
- du contenu publié **aux niveaux que l'application propose** : aujourd'hui seule la Quatrième en a, et un relecteur Apple qui crée un enfant en CP verrait une app vide — c'est un motif de rejet classique et c'est, à mon avis, le risque numéro un de ce dépôt ;
- l'âge recommandé et la catégorie ;
- un projet Supabase de **production** : tout vit encore sur Recette.

Dis chacune comme une décision à prendre, avec sa conséquence si elle n'est pas prise. Pas de reproche, pas de liste de souhaits.

**Ce que tu ne fais pas :** aucune migration, aucune écriture sur Recette, pas de `TACHES.md`, aucun compte créé nulle part, aucun identifiant saisi, aucun secret écrit dans un fichier.

**La machine :** Android tient l'émulateur pour la recette A5. Vérifie avant de démarrer le simulateur et écris-lui si besoin.

Rapport en français, court, chaque point non livré avec sa raison — et pour ce lot-là, la liste de ce qui reste à Ibrahima **est** une partie du livrable, pas un aveu.
