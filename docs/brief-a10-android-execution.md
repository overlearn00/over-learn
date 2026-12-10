# Brief A10 — exécution : l'écran de réglages de l'enfant sur Android

> **Ce brief est rédigé par Claude**, pas par Ibrahima. C'est le message reçu
> par la session d'exécution du lot A10, recopié **verbatim** ci-dessous. Il
> **complète** `docs/brief-a10-android.md` — qui fait foi — en disant ce que la
> session de tête a demandé en plus, après les fusions d'A8 (la voix) et d'A9
> (« Relire le texte »). Aucune phrase de ce fichier n'est une consigne recopiée
> d'Ibrahima.

---

Donne à l'enfant son écran de réglages sur Android. Lis d'abord `docs/brief-a10-android.md` : il fait foi, et il est plus détaillé que ce message.

## Ce que je te demande

L'équivalent Android de `/enfant/reglages` et de `ChildSettingsView.swift` : **le thème et le confort de lecture, réglables par l'enfant lui-même**, et un aperçu qui montre l'effet immédiatement.

Trois choses à tenir :

**Les réglages s'écrivent en base, pas en local.** `set_reading_preferences` existe (ADR 0059) et c'est elle qui borne et valide. Un enfant qui règle sur le téléphone de la famille doit retrouver son confort sur le web — c'est tout l'intérêt d'un backend partagé. Si tu te surprends à borner une valeur en Kotlin, arrête-toi : la base le fait déjà, et le faire deux fois, c'est se préparer à ce que les deux divergent.

**L'aperçu doit mentir le moins possible.** Un échantillon de texte qui ne bouge pas vraiment quand on change l'interligne est pire qu'une absence d'aperçu : l'enfant croit avoir réglé quelque chose. `child.settings.sample` existe côté iOS pour ça.

**La vitesse de lecture a désormais un sens.** La voix du téléphone a été branchée cette nuit (`VoixDuTelephone.kt`). Le réglage `speech.rate` était listé comme écart voulu dans `docs/android/parite-avec-ios.md` § 2 avec la mention « Android n'a pas de voix » : **cette mention est maintenant fausse**, et ton lot doit mettre le document à jour. Vérifie ce que la voix lit comme réglage et propose-le ici.

## Le piège principal de ce lot

**Cet écran est celui de l'accessibilité. S'il est lui-même inaccessible, il se contredit.**

Concrètement : des cibles d'au moins 44 dp, des libellés que `TalkBack` sait annoncer, un état sélectionné qui ne repose pas uniquement sur la couleur — un enfant daltonien doit voir lequel est actif. Et l'écran doit rester utilisable **au plus gros réglage qu'il propose lui-même** : c'est l'erreur classique, un écran de taille de texte qui déborde dès qu'on choisit la plus grande taille.

Un deuxième piège, plus discret : **le corail**. Cet écran n'a pas de « bouton qui fait avancer » évident. Demande-toi quel est son geste principal — s'il n'y en a pas, il n'y a pas d'accent corail, et ce n'est pas un oubli.

## Comment tu prouves, sans appareil

- l'écriture en base, le repli quand elle échoue, l'aperçu qui suit réellement le réglage, la conservation après aller-retour : **des épreuves, montrées rouges avant d'être vertes**. Une barrière qui ne peut pas échouer ne prouve rien (`docs/adr/0078-une-commande-qui-attend-ne-mesure-pas.md`) ;
- ce qui demande un œil — la lisibilité au plus gros réglage, l'annonce `TalkBack`, le rendu clair et sombre — tu le **nommes écran par écran** dans ta PR, pour la session qui prendra les captures.

`pnpm guards`, `pnpm lint`, `pnpm typecheck`, les tests `:core` et Compose, `assembleDebug` — chacun nommé avec son résultat. **Pas de `connectedDebugAndroidTest`, pas de captures.**

## Pour finir

Mets à jour `docs/android/parite-avec-ios.md` : deux lignes deviennent fausses avec ton lot — ce manque, et la mention « Android n'a pas de voix » pour `speech.rate`.

Recopie ce brief VERBATIM dans `docs/brief-a10-android-execution.md`, en notant en tête qu'il est de Claude et qu'il complète `docs/brief-a10-android.md`.

N'écris pas dans `TACHES.md` : la session de tête le tient. Ne fusionne pas. Et dis dans ton rapport, en français, tout ce que tu n'as pas pu faire, avec la raison.

---

## Ce que la session de tête a ajouté sur la machine

> Le Mac a 16 Go, partagé avec un autre projet dont l'émulateur tourne
> (`DIPTV_TV`) ; deux émulateurs l'ont déjà gelé plusieurs soirs. **N'ouvre
> aucun émulateur et n'arrête pas le sien.** Tu livres le code et les épreuves
> qui tournent sans appareil ; les captures claires et sombres, obligatoires
> pour toute PR Android, seront prises plus tard en une fois pour plusieurs
> lots. Dis-le dans ta PR.
