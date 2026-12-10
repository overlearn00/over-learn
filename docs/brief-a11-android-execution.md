# Brief A11 d'exécution — Android : donner un nom à chaque écran vide

> **Ce brief est rédigé par Claude**, pas par Ibrahima. Il a été envoyé par la
> session de tête à la session qui a exécuté le lot, et il **complète**
> `docs/brief-a11-android.md` — lequel fait foi en cas de désaccord. Aucune
> phrase de ce fichier n'est une consigne recopiée d'Ibrahima.
>
> Recopié VERBATIM ci-dessous, comme l'exige la règle du projet : un brief
> réécrit après coup ne dit plus ce qui avait été demandé.

---

Donne un nom à chaque écran vide d'Android. Lis d'abord `docs/brief-a11-android.md` : il fait foi.

## Ce que je te demande

Un écran sans contenu ne doit jamais être une page blanche. Aujourd'hui, sur Android, plusieurs écrans n'ont rien à dire quand ils n'ont rien à montrer — et un enfant ou un parent devant un vide muet conclut que l'application est cassée.

Commence par **établir la liste**, en lisant le code plutôt qu'en la supposant : quels écrans Android peuvent se retrouver sans contenu, et que montrent-ils alors ? Compare au web et à iOS, qui ont déjà leurs états vides. `docs/android/parite-avec-ios.md` § 3 nomme le manque, mais c'est le code qui dit l'étendue exacte.

Puis, pour chacun : **une phrase qui dit pourquoi c'est vide, et ce qui va se passer.** Pas « Aucun résultat ». Un enfant qui ouvre « Cours » avant qu'Aïda ait publié quoi que ce soit pour son niveau doit comprendre que ce n'est pas lui qui a mal fait.

## Les trois pièges de ce lot

**Un état vide n'est pas une erreur, et ne doit pas en avoir l'air.** Rien n'a échoué : il n'y a simplement rien encore. Si ton écran vide ressemble à l'écran d'erreur, tu as transformé une attente en panne. Les deux cas existent et se distinguent — regarde comment le web les sépare.

**Le vide « pour toujours » et le vide « pas encore » ne se disent pas pareil.** Une série terminée pour aujourd'hui, un niveau sans contenu publié, une liste de récompenses encore à gagner : trois vides, trois phrases. Une phrase unique réutilisée partout est le défaut que ce lot doit corriger, pas reproduire.

**Le corail.** Un état vide propose souvent une sortie (« revenir à l'accueil »). Demande-toi si c'est un geste qui fait avancer. A10 a tranché pour son écran qu'il n'y en avait pas, et l'a **déclaré** dans `SANS_ACCENT` plutôt que de laisser l'absence passer pour un oubli — fais de même, dans un sens ou dans l'autre, et écris ta raison.

## Les textes

Chaque phrase est une clé `ui_strings`, avec son français obligatoire. **Tu ne les inventes pas en anglais** : si l'anglais manque, la barrière `check-i18n-en.mjs` le dit en `[anglais en attente]`, et c'est une traduction qui appartient à Aïda. Dis dans ta PR quelles clés attendent sa main.

Et si une clé équivalente existe déjà côté web ou iOS, **réemploie-la** au lieu d'en créer une jumelle : deux clés pour la même phrase finissent par diverger.

## Comment tu prouves, sans appareil

- chaque état vide atteint par une **épreuve** qui le provoque (liste vide, niveau sans contenu publié, série déjà finie), montrée rouge avant d'être verte. Une barrière qui ne peut pas échouer ne prouve rien (`docs/adr/0078-une-commande-qui-attend-ne-mesure-pas.md`) ;
- la distinction vide / erreur vérifiée par une épreuve, pas par un commentaire ;
- ce qui demande un œil — le rendu clair et sombre, la lisibilité au plus gros réglage — tu le **nommes écran par écran** dans ta PR, pour le lot qui prend les captures.

`pnpm guards`, `pnpm lint`, `pnpm typecheck`, les tests `:core` et Compose, `assembleDebug` — chacun nommé avec son résultat. **Pas de `connectedDebugAndroidTest`, pas de captures.**

## Pour finir

Mets à jour `docs/android/parite-avec-ios.md` : avec ton lot, le quatrième et dernier manque de la § 3 est comblé, et la phrase d'état en tête de section devient fausse.

Recopie ce brief VERBATIM dans `docs/brief-a11-android-execution.md`, en notant en tête qu'il est de Claude et qu'il complète `docs/brief-a11-android.md`.

N'écris pas dans `TACHES.md` : la session de tête le tient. Ne fusionne pas. Et dis dans ton rapport, en français, tout ce que tu n'as pas pu faire, avec la raison.
