# Brief — I2, lot 2 : les sept corrections

> **Ce brief n'est pas d'Ibrahima.** Il a été rédigé par la **session pilote**
> à partir de la revue d'Ibrahima, qui est recopiée verbatim dans
> `docs/brief-i2-revue-ibrahima-et-corrections.md` — c'est elle qui est la
> source. Ce document-ci est recopié mot pour mot parce qu'il ORDONNE les
> corrections, et parce qu'il contient une demande que la session pilote
> **ajoute et assume** (l'instrumentation de l'authentification), absente de la
> revue d'Ibrahima.
>
> Reçu le 2026-12-08 par message inter-sessions. Rien n'a été reformulé.

```
Ibrahima a audité la recette I2. Son verdict : bon travail sur le parcours réel et le correctif du trousseau. Puis trois corrections de méthode et sept corrections de code. Sa revue est recopiée verbatim dans `docs/brief-i2-revue-ibrahima-et-corrections.md` (commit `e9aa795`, déjà sur ta branche — fais un `git pull` avant de commencer). Lis-la, c'est la source, pas ce message.

**Trois règles qui changent ta façon de faire, à effet immédiat.**

1. **Plus aucune écriture dans la Recette, par personne, depuis aucune session.** Seul le workflow de déploiement applique les migrations, après fusion dans `main`. Ni `db push`, ni éditeur SQL, ni écriture MCP ou REST. C'est l'**ADR 0062**, et c'est écrit dans `CLAUDE.md`. Tu avais demandé cette autorisation le 07/12 et je l'avais refusée : tu avais raison de demander, et c'est moi qui ai ensuite fait appliquer la migration par Ibrahima depuis ton worktree. L'erreur est la mienne, la règle est pour nous deux. La lecture reste permise (`migration list --remote`, REST avec la clé publiable).
2. **Aucun identifiant dans un fichier, même temporaire, même hors du dépôt.** Pas de mot de passe, pas de code, pas de jeton. Un mot de passe est choisi et tapé par Ibrahima, et tu ne le connais jamais.
3. **Un commit de documentation par lot, pas un par pensée.** Ce lot doit tenir en deux commits : un pour le code, un pour la documentation. Pas cinq.

**Aucune migration dans ce lot.** Si un texte manque à l'écran, tu le signales dans ton rapport et tu t'arrêtes là. `20261208000000_ui_strings_i2_parent_app_replayable.sql` reste tel quel, en attente de fusion.

---

**Les sept corrections, dans cet ordre.**

**1 — C0 : « Me reconnecter maintenant » ferme la session sans que l'écran bouge.**
`ParentStore.swift:577`, `signOutForFreshLogin()` appelle `auth.signOut()` directement et contourne `AccountSession`. Or c'est `AccountSession.signOut()` (`AccountSession.swift:64`) qui pose `state = .signedOut`, et c'est cet état que l'app observe. Résultat mesuré : app déconnectée côté serveur, connectée côté écran. Le `try?` avale en plus l'échec.
Ce que la correction doit obtenir : le bouton ramène **visiblement** à l'écran de connexion, et un échec de déconnexion s'affiche au lieu de disparaître. Les deux sites d'appel sont `SettingsViews.swift:290` et `PinGateView.swift:189`.

**2 — C3 : un parent sans enfant est prisonnier.**
`ParentRoute.init` (`ParentRoute.swift:38-50`) route `children_count == 0` vers `firstChild`, sans distinguer « n'a jamais eu d'enfant » de « vient de supprimer le dernier ». Un parent qui efface les données de son enfant ne peut plus atteindre les Réglages, la déconnexion ni la suppression de son compte : il doit recréer un enfant fictif pour en sortir.
Deux raisons de corriger, et la seconde est bloquante pour la mise en ligne : c'est une **rupture de parité** (sur le web, `/bienvenue/enfant` est rendu dans `Shell` avec `signedIn`, et `top-bar.tsx:59` pointe vers `/espace-parent` — le web laisse sortir), et c'est l'exigence **App Store 5.1.1(v)** : un compte créé dans l'app doit pouvoir être supprimé dans l'app, sans condition.
Ce que la correction doit obtenir : depuis l'écran « Ajouter un premier enfant », un parent atteint les Réglages, la déconnexion et la suppression de compte. La règle de routage vit côté app (c'est de la navigation, pas du métier) — ne la déplace pas en base.

**3 — C1 + C2 : `TokenField`, le clavier et le trousseau.**
`Components.swift:71-115`. `.keyboardType(keyboard)`, `.textInputAutocapitalization(.never)` et `.autocorrectionDisabled()` ne sont posés que sur la branche `TextField`. Les quatre champs de code parental sont `isSecure: true`, donc le `keyboard: .numberPad` écrit au site d'appel (`SettingsViews.swift:269` entre autres) est **silencieusement jeté**. Et `textContentType` n'apparaît nulle part dans l'app iOS : iOS traite donc le champ de code comme un mot de passe ordinaire, propose de l'enregistrer, et le remplissage automatique le rendrait ensuite à l'enfant d'un seul geste. Le verrou parental n'existerait plus.
Ce que la correction doit obtenir : clavier numérique sur les quatre champs de code, **aucune proposition d'enregistrement**, **aucun remplissage automatique**.
Et je veux la **preuve par l'observation, pas par le raisonnement** : une capture du champ de code avec le clavier numérique et sans la bannière « Enregistrer le mot de passe ? », et une capture du clavier sans touche de remplissage automatique. Choisis la valeur de `textContentType` qui obtient ça et **dis dans ton rapport pourquoi celle-là et pas une autre** — en particulier, si tu écartes `.oneTimeCode`, dis ce qu'il ferait venir à la place. Si aucune valeur n'y suffit et qu'il faut changer de composant, propose-le au lieu de forcer.

**4 — C6 + C7 : un refus doit se voir là où le parent regarde.**
`StatusMessage` est posée en haut de `SettingsView` (`SettingsViews.swift:42`) et de `ChildrenView` (`ChildrenViews.swift:30`), tandis que les boutons qui déclenchent le refus sont tout en bas. Mesuré : la base refuse avec `OL004` (« Reconnexion requise… »), le message existe, et il est deux écrans plus haut. Le parent ne voit rien. Correction d'une lecture que j'avais d'abord faite et qui est fausse : le message **n'est pas avalé**, il est hors du champ de vision. Ce n'est donc pas un message qu'il manque.
Et C7 : une suppression d'enfant a échoué en silence — mêmes gestes, même code, aucun message, aucune mise à jour de la liste, seul le deuxième essai a marché. Le mécanisme n'est pas prouvé ; C6 est l'explication la plus probable, pas une certitude.
Ce que la correction doit obtenir : (a) un refus serveur s'affiche à l'endroit du geste qui l'a provoqué — bannière locale à la carte, ou défilement vers l'erreur, à toi de choisir et de justifier ; (b) **aucune action ne peut se terminer sans issue visible** : chaque mutation finit sur un succès visible ou une erreur visible, jamais sur rien.

**5 — C5 : la bannière verte ne s'efface jamais.**
`ParentStore.swift` : `noticeKey` est assigné aux lignes 304, 359, 383, 400, 431, 488, 505 et **jamais remis à `nil`**, là où `errorKey` est nettoyé à chaque appel de `run` (ligne 607). « Profil enregistré. » est resté affiché à travers quatre écrans et douze minutes, visible sur la capture `11`.
Ce que la correction doit obtenir : la bannière disparaît au changement d'écran et au début de l'action suivante. Traite `noticeKey` comme `errorKey`, au même endroit, pour qu'un futur `noticeKey` hérite du nettoyage sans qu'on y pense.

**6 — C8 : « Prénom » ne met pas la majuscule.**
`Components.swift:91` pose `.textInputAutocapitalization(.never)` sur **tous** les `TextField`, sans surcharge possible. J'ai dû taper la capitale moi-même pour « QA Lina ».
Ce que la correction doit obtenir : le prénom met la majuscule (`.words`), et le choix se fait au site d'appel. L'adresse e-mail et les codes gardent `.never`.

**7 — C9 et C10 : proposer, ne pas trancher.** Ibrahima est explicite là-dessus. Tu ne changes **rien** sur ces deux points.
- **C9** : « Pour confirmer, saisissez SUPPRIMER » demande d'écrire un mot en capitales, contre les règles dys de la charte. Le texte vit dans `ui_strings`, donc la barrière CI `lisibilite-dys` ne le voit pas — dis-le, c'est un trou de la barrière autant qu'un défaut de texte. Écris deux ou trois options pour Aïda, avec ce que chacune coûte en sécurité du geste.
- **C10** : la carte écrit l'apostrophe courbe (U+2019), l'alerte l'apostrophe droite (U+0027), pour la même phrase « C'est définitif. » (captures `09` et `10`). Le corpus `ui_strings` emploie l'apostrophe droite : la convention existe déjà, c'est une clé qui s'en écarte. Nomme la clé et dis par quoi la remplacer — la correction passera par l'administration, pas par une migration.

---

**Une chose en plus, que j'ajoute et que j'assume** (elle ne vient pas de la revue d'Ibrahima, et je le dirai dans mon rapport).

Avant la seconde recette, **instrumente la couche d'authentification** : `DiagnosticLog` ne couvre aujourd'hui que `ParentGateway` et `ParentStore`, c'est-à-dire tout ce qui vient **après** la connexion. Étends-le à `AccountSession.signIn()`, à `AuthGateway` et au cycle de vie de la session (écriture, lecture, effacement du jeton) — en DEBUG seulement, sans aucune donnée personnelle, comme l'existant.
Pourquoi : la suppression de compte a échoué **trois fois pour trois causes différentes**, et la troisième reste sans explication. Trace mesurée dans le trousseau : session écrite à 05:18:50, drapeaux posés à 05:19:39, **quatre `SecItemDelete` sans `SecItemAdd` à 05:21:43**, et à 05:22:11 le refus « aucun jeton d'accès (session absente) ». Relancer l'app ouvrait sur « Se connecter » : la session avait bel et bien disparu. Zéro `-34018` sur toute la séquence, donc ce n'est pas une rechute du défaut de trousseau que tu as corrigé. Je n'ai pas nommé de cause et je ne veux pas qu'on en nomme une : `DiagnosticLog` ne voit pas cette couche, et toute cause avancée serait une hypothèse déguisée en mesure. La quatrième tentative ne doit pas être à l'aveugle.

---

**Ce que tu ne fais pas.**
La **seconde recette contre la Recette se fait avec Ibrahima**, qui tape le mot de passe. Tu ne la lances pas, tu ne crées pas de compte, tu ne touches pas au compte `ios.recette@test.overlearn.fr` (Ibrahima en change le mot de passe). Tu prépares le terrain : build qui passe, corrections en place, et la liste des gestes à faire. Elle devra inclure la **vérification de la cascade de `delete_account`** sur un compte jetable — dis dans ton rapport quelle requête de lecture la prouve, pour qu'Ibrahima n'ait qu'à la lancer.

**Ce qui marque la fin.**
`swift test` dans `OverlearnKit`, le build de l'app, les tests UI, `pnpm guards` et `pnpm format:check` — tous verts, sorties collées dans ton rapport, pas résumées. Les captures des points 1, 2, 3 et 4 prises dans le simulateur sur la **vraie Recette** si l'écran s'atteint sans connexion, sur le faux client sinon, et dis lequel pour chaque capture. Deux commits, pas plus. Ta branche, la PR #41 reste en brouillon. Tu ne pousses rien sur `main`.

Et comme d'habitude : ton rapport dit aussi **ce que tu n'as pas livré, et pourquoi**. Si un de ces sept points se révèle plus profond qu'il n'y paraît, tu t'arrêtes et tu me le dis — tu ne l'emballes pas dans une correction qui le cache.
```

## Deux chiffres du brief que la mesure corrige

Ils ne changent pas les corrections, mais ils changent leur taille — et un
rapport qui recopie un chiffre faux le propage.

1. **« Les quatre champs de code parental sont `isSecure: true` »** — il y en a
   **dix**, pas quatre. Relevé exhaustif dans
   `docs/adr/0063-le-code-parental-ne-va-pas-au-trousseau.md`. Dix champs
   recevaient donc un clavier de lettres et proposaient d'enregistrer le code
   parental dans le trousseau.

2. **C10 n'est pas reproductible dans le corpus.** La phrase « C'est
   définitif. » n'existe **qu'une fois** sur les 1 099 textes du repli
   (`settings.delete.warning`), avec l'apostrophe **droite**, et la carte comme
   l'alerte lisent **cette même clé**. Il n'y a donc pas « une clé qui s'écarte
   de la convention » à nommer. Mesure et explication la plus probable (deux
   polices, un seul caractère) dans `docs/ios/i2-c9-c10-propositions.md`.
