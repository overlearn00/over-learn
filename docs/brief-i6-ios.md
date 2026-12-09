# Brief I6 — iOS, la passe qualité

> **Ce brief est rédigé par Claude** (la session de tête de l'orchestration),
> et non par Ibrahima. Il est recopié ici **verbatim**, comme l'exige
> `CLAUDE.md` : sans cela, on ne sait plus ce qui a été demandé.
>
> Reçu le 2026-12-09, après la fusion d'I5 (`c94a772`).

---

I5 est fusionnée : `c94a772`. Voici I6, la passe qualité. Recopie ce brief dans `docs/brief-i6-ios.md` en indiquant en tête qu'il est rédigé par Claude.

I6 n'ajoute pas d'écran. Il répond à une seule question : **cette application est-elle prête à être installée par une famille ?** Tout ce qui suit se prouve, rien ne se déclare.

**1. La parité, écran par écran.** `docs/ios/parite.md` est l'inventaire relevé en I0 dans le code réel du web. Reprends-le fiche par fiche pour les écrans qu'iOS a maintenant, et vérifie les trois contrats qu'il pose : mêmes fonctions SQL, mêmes clés `ui_strings`, aucun cache métier (le web met `force-dynamic` partout côté famille, iOS doit relire la base à chaque affichage, seuls les textes se gardent). Tout écart que tu trouves devient **une ligne écrite dans ce fichier** : soit une décision assumée avec sa raison, soit un défaut que tu corriges. Un écart qui reste non écrit est un oubli, et c'est exactement ce que ce document existe pour empêcher.

Trois manques y sont déjà notés, lignes 371, 454, 577 et 640 — traite-les ou explique pourquoi ils attendent.

**2. L'accessibilité, qui n'est pas une option dans cette application.** Les enfants visés sont en partie dys, et la charte le dit avant de parler de couleurs.

- VoiceOver : chaque écran se parcourt et s'annonce. Un bouton sans libellé lu est un bouton inexistant.
- Dynamic Type : les textes suivent la taille système jusqu'aux grandes tailles. Un écran qui casse à la taille XXL casse pour l'enfant qui en a le plus besoin.
- Contraste AA, cibles tactiles d'au moins 44 points, et les règles dys tenues par la charte — ni justification, ni italique, ni capitales.
- Le clavier externe, pour un enfant qui en utilise un : la navigation doit rester possible.

**3. Les états que personne ne regarde.** Hors ligne, serveur qui refuse, réponse vide, profil supprimé pendant la session. Chaque écran doit dire quelque chose de juste. Rappelle-toi la règle qu'I3 a posée : **en cas de doute, on ferme**, jamais on n'ouvre — un refus réseau ne fait pas sortir un enfant de son profil, et un refus de code parental ne vaut pas acceptation.

**4. Ce que I7 demandera, et que tu peux préparer sans Ibrahima.** Il a un compte App Store Connect, mais **aucun agent ne saisit un identifiant Apple** (ADR 0054) : la connexion du compte, la signature et le dépôt se font à son clavier. Prépare donc tout le reste, et rassemble-le dans `docs/ios/depot-app-store.md` :

- le manifeste de confidentialité (`PrivacyInfo.xcprivacy`) relu contre ce que l'app fait réellement — aucun traceur, aucune publicité, aucun analytics, et les seules données d'enfant collectées sont le prénom et le niveau ;
- le brouillon des réponses de confidentialité du store, et la question de l'âge recommandé ;
- la liste exacte de ce qui manque et qui n'appartient qu'à Ibrahima ou à Aïda : textes légaux validés, compte de démonstration pour la revue Apple, contenu publié aux niveaux que l'app propose. Dis-le comme une liste de décisions à prendre, pas comme un reproche.

**Ce que tu ne fais pas :** aucune migration, aucune écriture sur Recette, aucun branchement chez un tiers — pas de Xcode Cloud, pas d'App Store Connect, même si un ADR le recommande. Un ADR enregistre une décision, il ne la prend pas. Et tu ne touches pas `TACHES.md`.

**La preuve :** la suite de tests locale, et des captures claires et sombres de ce que tu corriges. Pour l'accessibilité, les captures ne suffisent pas — dis ce que tu as parcouru et comment.

**La machine :** la session Android tient l'émulateur en ce moment. Avant de démarrer le simulateur, vérifie qu'il n'y a pas d'émulateur allumé (`pgrep -f qemu-system`), et si oui, écris-moi au lieu de le lancer.

Rapport en français, court, chaque point non livré avec sa raison.
