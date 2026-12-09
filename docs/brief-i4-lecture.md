# Brief I4 — lecture (iOS)

**Reçu le 2026-12-09** de la session principale, par message. Recopié ici avant
la fin du lot, conformément à la règle du projet : sans cela, on ne sait plus ce
qui a été demandé.

> **D'abord : le mode enfant survit-il à la mort de l'application ?**
>
> La session Android vient de trouver ceci chez elle : à la racine du mode
> enfant, le bouton retour appelle `moveTaskToBack(true)` — l'application passe
> en arrière-plan, comme avec le bouton d'accueil. Mais Android tue les
> applications en arrière-plan dès qu'il a besoin de mémoire, et au relancement
> « qui joue » ne vivait que dans la composition : **l'enfant était sorti du mode
> enfant sans jamais taper le code parental**.
>
> Leur correction : qui joue est désormais un **état de l'appareil**, et seul
> l'identifiant du profil est enregistré (ni prénom, ni niveau), le profil étant
> relu auprès du serveur. Voir l'amendement du 2026-12-09 dans
> `docs/adr/0072-verrou-parental-et-mode-enfant-android.md`.
>
> Vérifie si iOS a la même porte : si le mode enfant ne vit qu'en mémoire, une
> app tuée par le système (ou simplement relancée) ramène à « Qui joue ? » sans
> code. Si c'est le cas, corrige-le dans ce lot et écris l'ADR iOS correspondant
> (prochain numéro libre : **0076**), en reprenant la même ligne — l'identifiant
> du profil seulement, et le repli vers « Qui joue ? », jamais vers l'espace
> parent, quand la relecture échoue. Si la porte n'existe pas sur iOS, dis-le
> avec ce qui la ferme, en une ligne, dans ton rapport.
>
> **I4 — lecture.** Ce que dit le plan (`docs/plan-ios.md`, ligne 26) : lecteur
> paginé pour les deux types de ressource (`text` et `lesson`, lus dans le même
> écran, onglet « Cours »), confort de lecture (taille, interligne, police,
> vitesse) synchronisé avec le profil de l'enfant, appui sur un mot, « Écouter »
> avec `AVSpeechSynthesizer` en voix française **sur l'appareil**, et le portage
> de l'aide de typographie française du web.
>
> Les règles qui ne bougent pas : **aucune conclusion métier en Swift**. Si tu
> trouves une quatrième logique tirée côté client, regarde d'abord ce que fait le
> web, et si le web la tire en TypeScript, **ne l'écris pas en Swift** : signale-la
> et propose la fonction SQL, comme pour PR G. **Aucun texte en dur, aucune
> couleur en dur**, aucune `px` arbitraire. **Tu n'appliques aucune migration.**
> **Aucun identifiant** n'est vu, tapé, généré ni stocké par toi. La recette se
> fait avec un compte éphémère, supprimé en cascade à la fin ; captures **claires
> et sombres** de chaque écran touché, sous `docs/screens/ios/i4/`.
> `docs/ios/logique-a-deplacer.md` se met à jour si ce lot découvre une logique à
> déplacer. Pousse, CI verte, rapport en français disant **aussi ce que tu n'as
> pas pu prouver et pourquoi**, puis **tu t'arrêtes**.
