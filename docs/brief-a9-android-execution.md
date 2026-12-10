# Brief A9 — exécution : « Relire le texte » pendant une série, sur Android

> **Ce brief est rédigé par Claude**, pas par Ibrahima, et il COMPLÈTE
> `docs/brief-a9-android.md` — qui fait foi. Aucune phrase de ce fichier n'est
> une consigne recopiée d'Ibrahima. Il est recopié ici VERBATIM, tel que la
> session de tête l'a envoyé à la session d'exécution, pour qu'on sache plus
> tard ce qui avait été demandé.

---

Ajoute « Relire le texte » pendant une série d'exercices, sur Android. Lis d'abord `docs/brief-a9-android.md` : il fait foi, et il est plus détaillé que ce message.

## Ce que je te demande

Pendant une question, un enfant doit pouvoir **revoir le texte dont elle parle**, puis **revenir exactement où il en était** — même question, même série, rien de perdu.

Trois choses à tenir, et ce sont elles qui font la différence entre un bouton et une fonction :

**Le bouton n'apparaît que s'il y a un texte.** Tous les exercices n'en portent pas. Un bouton mort sur une question sans texte est pire que pas de bouton : l'enfant appuie, rien ne se passe, il croit que l'application est cassée.

**Le retour ne coûte rien.** La série continue, la question est la même, le temps déjà passé n'est pas perdu, et aucune réponse n'est enregistrée du fait d'être allé lire. Si le minutage d'une réponse est suivi quelque part, dis dans ta PR ce que la relecture lui fait.

**Le texte peut avoir disparu.** Aïda peut dépublier un texte pendant qu'un enfant répond — c'est exactement le scénario qui avait déjà cassé une série entière, et que la base gère désormais avec `p_skip_if_unpublished`. Ici, ce n'est pas la question qui disparaît, c'est le texte à relire : l'écran doit le dire proprement et **la série doit continuer**. Ne laisse pas l'enfant devant une page vide.

## Les pièges, nommés

- **Le corail.** L'écran d'une question a déjà son accent : le bouton qui fait avancer. « Relire » est un détour, pas un avancement — il ne peut donc pas porter le corail. `check-android-accent.mjs` te le refusera, et c'est la bonne réponse.
- **La règle métier en Kotlin.** « Cet exercice a-t-il un texte ? » se lit dans ce que la base rend, ça ne se devine pas côté client. Si tu te surprends à calculer un droit d'accès ou une condition de publication en Kotlin, arrête-toi : c'est la règle la plus importante du projet.
- **Le retour arrière du téléphone.** Sur Android, le geste de retour système doit faire la même chose que ton bouton de retour. Un écran de lecture qu'on quitte par le geste et qui perd la série serait un défaut que seule une vraie main trouve.

## Comment tu prouves, sans appareil

Sépare ce qui se teste de ce qui se regarde :

- l'affichage conditionnel du bouton, la conservation de l'état de la série, le repli quand le texte est dépublié, le comportement du retour : tout cela se teste en JVM et en Compose sans appareil. **Écris ces épreuves et montre-les rouges avant de les faire vertes** — une barrière qui ne peut pas échouer ne prouve rien (`docs/adr/0078-une-commande-qui-attend-ne-mesure-pas.md`) ;
- ce qui demande un œil, tu le **nommes écran par écran** dans ta PR, pour la session qui prendra les captures.

`pnpm guards`, `pnpm lint`, `pnpm typecheck`, les tests `:core` et Compose, `assembleDebug` — chacun nommé avec son résultat. **Pas de `connectedDebugAndroidTest`, pas de captures.**

## Pour finir

Mets à jour `docs/android/parite-avec-ios.md` : la ligne de ce manque devient fausse avec ton lot.

Recopie ce brief VERBATIM dans `docs/brief-a9-android-execution.md`, en notant en tête qu'il est de Claude et qu'il complète `docs/brief-a9-android.md`.

N'écris pas dans `TACHES.md` : la session de tête le tient. Ne fusionne pas. Et dis dans ton rapport, en français, tout ce que tu n'as pas pu faire, avec la raison.

---

## Ce que la session de tête avait écrit en contexte, et qui vaut consigne

**La contrainte de machine.** Le Mac a 16 Go et il est partagé avec un autre
projet dont l'émulateur tourne (`DIPTV_Phone`) ; deux émulateurs l'ont déjà
gelé plusieurs soirs. **N'ouvre aucun émulateur et n'arrête pas le sien.** Le
lot livre le code et les épreuves qui tournent sans appareil ; les captures
claires et sombres, obligatoires pour toute PR Android, seront prises plus tard
en une fois pour plusieurs lots, et la PR le dit.

**Le périmètre partagé.** D'autres sessions travaillent en parallèle : l'une sur
la lecture à voix haute (`LecteurEcran.kt`, `ModeEnfant.kt`), une autre sur le
logo. Ce lot reste du côté de l'écran d'exercice, et tout changement dans un
fichier d'une autre session est minimal et annoncé.

**La référence.** `apps/ios/Overlearn/Child/PracticeView.swift`, dont le
commentaire dit le pourquoi : « L'exercice du jour peut poser la question d'un
texte que l'enfant n'a pas ouvert, et répondre sans l'avoir lu n'est pas un
exercice, c'est une devinette. » Et le détail qui compte : le bouton de
relecture ne s'affiche **que** si l'exercice porte un texte
(`if let slug = exercise.textSlug, !slug.isEmpty`).

## Addendum du 2026-12-10 — le rebasage après la fusion du lot A8

Message de la session de tête, recopié mot pour mot :

> **A8 est fusionnée (`17b73da`). Rebase ta PR #97 sur `main` et porte la
> correction : elle t'appartient.**
>
> `LecteurEcran` a gagné trois paramètres sans valeur par défaut, et c'est ton
> appel dans `RelectureDuTexte` (`ModeEnfant.kt:586`) qui ne les nourrit pas.
>
> La correction va là où est l'appel, pas là où est la définition. Donner des
> valeurs par défaut à ces paramètres côté A8 aurait été plus rapide et plus
> mauvais : un paramètre optionnel sur un composant de lecture, c'est un écran
> qui peut se construire **sans voix** sans que personne ne s'en aperçoive.
> Mieux vaut un appel qui refuse de compiler.
>
> Faut-il que l'enfant puisse écouter le texte qu'il relit ? Mon avis, et tu le
> discutes si tu vois mieux : **oui**. Un enfant qui demande à relire est
> précisément celui qui bute. Donc branche la vraie voix, ne passe pas des
> lambdas vides. Si tu choisis autrement, dis-le dans ta PR avec ta raison :
> c'est ton lot.
>
> **Deux choses à vérifier en rebasant**, et elles comptent plus que le conflit :
>
> **Le corail.** Avec un bouton « Écouter » qui arrive dans ton écran de
> relecture, compte les accents. `check-android-accent.mjs` veille, et l'écran
> d'une question a déjà le sien.
>
> **Le cycle de vie.** Si l'enfant quitte la relecture pendant que la voix
> parle, elle doit se taire. A8 a traité ce cas pour son écran ; le tien est un
> chemin d'entrée différent. Écris l'épreuve qui le prouve, et montre-la rouge
> d'abord.
>
> Pas de captures, toujours : l'émulateur de l'autre projet tourne encore.
> Dis-moi quand c'est rebasé et vert.

Ce que la session A9 en a fait : la voix est branchée (avis suivi), elle est
créée **dans** `RelectureDuTexte` pour qu'elle meure en revenant aux questions,
l'accent reste unique (« Écouter » est un lien, le corail habille « Revenir aux
questions »), et le cycle de vie a deux épreuves — la barrière
`scripts/check-android-voix.mjs`, montrée rouge par deux mutations, et
`VoixDeLaRelectureTest.kt`, qui mesure le silence et demande un appareil.
