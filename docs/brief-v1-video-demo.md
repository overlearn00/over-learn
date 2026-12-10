# Brief V1 — une vidéo de démonstration de l'application iOS

Reçu le 2026-12-10 par la session de lot, **transmis par la session de tête** et
non tapé directement par Ibrahima. Recopié ici **verbatim** avant d'écrire une
ligne, comme l'exige `CLAUDE.md` : sans cela, on ne sait plus ce qui a été
demandé.

## Contexte donné avec le brief

> Over'Learn est une app éducative pour élèves français (CP → Terminale), en
> français, anglais et mathématiques. Monorepo pnpm + Turborepo. Trois clients :
> `apps/web` (Next.js, en production sur Vercel), `apps/ios` (SwiftUI, projet
> `apps/ios/Overlearn.xcodeproj`, paquet local `apps/ios/OverlearnKit`) et
> `apps/android` (Compose). Backend unique : Supabase région EU, projet nommé
> « Recette ».
>
> Aïda est l'associée d'Ibrahima. **Elle n'est pas développeuse** : c'est elle
> qui gérera tout le contenu depuis l'admin. Elle a dessiné la charte graphique
> v2 que l'app applique — indigo, corail, lilas, or, papier chaud, Fraunces pour
> les titres et Lexend pour le reste. Elle n'a jamais vu l'application tourner.
>
> Les règles de `CLAUDE.md` tiennent ici aussi, et deux comptent
> particulièrement :
>
> - **Aucun agent ne stocke ni ne lit un identifiant.** Le compte de
>   démonstration est éphémère : créé puis effacé dans la même exécution, connu
>   de personne.
> - **Un seul accent par écran** : le corail habille le bouton qui fait avancer,
>   et lui seul. Si tu vois deux coraux sur un écran pendant la marche, c'est un
>   défaut à signaler, pas à filmer discrètement.
>
> Un instrument existe déjà : `scripts/recette-ios.sh`. Il crée un compte parent
> éphémère dans la Recette, compile l'app, l'installe sur un simulateur, s'y
> connecte **en tapant dans l'application**, prend des captures, puis efface le
> compte — y compris en cas d'échec ou d'interruption. Lis-le : il sait déjà tout
> ce qu'il faut pour amener l'app dans un état montrable.
>
> Une limite de contenu, importante et à ne pas masquer : **seul le niveau
> Quatrième a du contenu publié**. Les autres niveaux existent mais sont vides.
>
> Ibrahima est développeur autodidacte : explique le pourquoi de tes choix. Le
> rapport final se rédige en français et liste **chaque point non livré, avec sa
> raison**.

## Le brief

> Tu produis une vidéo d'environ **deux minutes, muette**, de l'application iOS,
> pour qu'Aïda voie enfin tourner ce qu'elle a dessiné.
>
> ## Ce que la vidéo doit montrer
>
> Un parcours continu, d'un bout à l'autre, qui donne une idée juste de l'app :
>
> - l'arrivée et la création du compte parent, le consentement ;
> - l'ajout d'un enfant — **prénom et niveau, rien d'autre**, c'est une promesse
>   du produit et elle se voit à l'écran ;
> - l'écran « qui joue ? » et l'entrée dans l'espace de l'enfant ;
> - **une lecture dans l'onglet Cours** : le texte paginé, l'illustration si elle
>   est là ;
> - **un exercice, et surtout son explication** — c'est le cœur du produit :
>   « une réponse juste sans comprendre pourquoi ne sert à rien ». Montre une
>   réponse, puis l'explication qui suit ;
> - les réglages de l'enfant : **taille du texte, et le thème sombre** — la
>   lisibilité dys est une décision de charte, pas un détail ;
> - l'espace parent : les profils, et ce que le parent voit du travail de son
>   enfant.
>
> Tu n'es pas tenu à cet ordre si un autre raconte mieux. Tu es tenu à la durée :
> **entre 1 min 45 et 2 min 15**.
>
> ## La difficulté réelle de ce lot, et elle n'est pas technique
>
> `recette-ios.sh` est fait pour **aller vite** : il tape, il attend le strict
> nécessaire, il capture. Une vidéo pour un humain demande l'inverse. **Un écran
> que personne n'a le temps de lire n'a pas été montré.**
>
> Donc :
>
> - laisse respirer chaque écran — compte en secondes de lecture, pas en
>   millisecondes de réponse ;
> - fais les gestes **lentement** : un défilement de lecture doit ressembler à
>   quelqu'un qui lit, pas à un script qui déroule ;
> - marque un temps après chaque transition, pour que l'œil rattrape.
>
> C'est ce qui sépare une démonstration d'une trace d'exécution.
>
> ## Comment filmer
>
> `xcrun simctl io booted recordVideo` sur **un seul simulateur**. Pas de son :
> la consigne d'Ibrahima est explicite, et `simctl` n'en enregistre pas de toute
> façon.
>
> Trois simulateurs existent déjà, tous éteints. **Réutilise un iPhone existant
> plutôt que d'en créer un** — un appareil neuf coûte plusieurs gigaoctets, et le
> disque est au plus juste (voir plus bas).
>
> Le résultat : un `.mp4`.
>
> ## Où va le fichier, et où il ne va pas
>
> **Pas dans le dépôt.** Une vidéo de plusieurs dizaines de mégaoctets dans
> l'historique git y reste pour toujours, et ce dépôt est public. Dépose-la dans
> `~/ClaudeScratch/over-learn/2026-12-10/` et donne-moi son chemin absolu
> complet : je la transmettrai à Ibrahima, qui la montrera à Aïda.
>
> Si tu écris un script de marche filmée — et c'est probablement la bonne façon
> de rendre le résultat reproductible — **celui-là va dans le dépôt**, dans
> `scripts/`, avec son commentaire d'en-tête à la manière des autres : il
> explique ses choix, pas ses lignes.
>
> ## La vérité sur le contenu, et tu ne la caches pas
>
> **Seule la Quatrième a du contenu publié.** Filme donc un enfant en Quatrième :
> c'est le seul niveau qui montrera quelque chose. Ne fabrique pas de contenu
> pour faire joli — ni exercice inventé, ni ressource créée pour l'occasion. Aïda
> a besoin de voir l'app telle qu'elle est, pas une maquette.
>
> Si un écran reste vide faute de contenu, deux possibilités : soit l'**état vide
> est beau et nommé** — et alors montre-le, c'est un écran dont le projet est
> fier — soit il est brut, et tu l'évites et tu me le dis.
>
> ## Les limites de la machine, et elles sont serrées ce soir
>
> ```
> disque : 30 Go libres     mémoire : 31 % libre
> ```
>
> **30 Go est exactement le plancher du projet.** Donc :
>
> - vérifie `df -h /System/Volumes/Data` **avant** de compiler, et **arrête-toi
>   si tu passes sous 25 Go** — dis-le-moi plutôt que de continuer ;
> - **un seul appareil à la fois**, et aucun si un émulateur Android apparaît :
>   un autre projet partage ce Mac et a déjà gelé la machine. Vérifie entre les
>   étapes, pas seulement au départ ;
> - **éteins le simulateur quand tu as fini.**
>
> ## Ce que j'attends dans ton rapport
>
> Le chemin absolu complet du fichier, sa durée réelle, son poids, et la liste de
> ce que la vidéo montre dans l'ordre.
>
> Dis-moi aussi ce que tu as vu passer et qui cloche — un écran qui s'affiche
> mal, un texte coupé, deux coraux sur le même écran, une attente trop longue. Tu
> traverses toute l'application en conditions réelles : c'est une occasion de
> recette que personne d'autre n'a eue. **Ne corrige rien**, note et rapporte.
>
> Si quelque chose t'empêche d'avancer et que seul Ibrahima peut trancher,
> arrête-toi et demande.

## Ce que ce lot a livré

| Pièce                                       | État                                                                 |
| ------------------------------------------- | -------------------------------------------------------------------- |
| `scripts/demo-video-ios.sh`                 | écrit, joué six fois, corrigé à chaque échec                         |
| `apps/ios/OverlearnUITests/DemoVideo.swift` | écrit, la marche passe de bout en bout                               |
| `apps/ios/project.yml`                      | `GENERATE_INFOPLIST_FILE` sur la cible de test (voir plus bas)        |
| la vidéo `.mp4`                             | **produite**, hors du dépôt                                           |

**Fichier :** `/Users/ibrahimasorydiallo/ClaudeScratch/over-learn/2026-12-10/overlearn-ios-demo.mp4`
— 241,6 s (4 min 01 s), 3,8 Mo, 592 × 1280, sans son.

### Ce que la vidéo montre, dans l'ordre

1. l'écran de connexion, adresse et mot de passe tapés sous les yeux ;
2. le consentement : les deux cases, la version des CGU, l'accord horodaté ;
3. le choix du code parental, à quatre chiffres ;
4. « Ajouter un premier enfant » — **prénom et niveau, rien de plus**, la
   promesse produit telle qu'elle est écrite à l'écran ;
5. l'écran « qui joue ? » et l'entrée dans l'espace de Lina, Quatrième ;
6. l'accueil de l'enfant, puis l'onglet **Cours** et une ressource ouverte ;
7. la lecture paginée : le texte, le passage à la page suivante, le retour ;
8. les **réglages de l'enfant** : la taille du texte montée de deux crans, la
   phrase d'exemple qui grossit sous le réglage, puis le **thème sombre** ;
9. une **série d'exercices** : la consigne, une réponse, le verdict, et surtout
   le **« Pourquoi »** — l'explication tenue à l'écran le temps de la lire ;
10. la sortie du mode enfant par le code parental, et l'**espace parent** :
    le profil de Lina, sa série, son badge, ses résultats par matière.

### La durée demandée n'est pas tenable avec tous ces écrans

Le brief fixe 1 min 45 à 2 min 15. Le film fait **4 min 01**. Ce n'est pas un
réglage mal choisi, et ce n'est pas rattrapable par le rythme :

- les respirations volontaires (46 pauses) pèsent **78 s** au rythme 0,8 ;
- le reste, **163 s**, est le temps mécanique de l'application : le lancement,
  la frappe, les appels réseau, les animations, les défilements.

Même en ramenant toutes les respirations à zéro — un film que personne ne
pourrait lire, donc l'inverse de ce que le brief demande — il resterait **2 min
43**. Tenir 2 min 15 suppose de **retirer des écrans**, et lesquels est une
décision d'Ibrahima, pas la mienne. Deux pistes, chiffrées :

- retirer la seconde question de la série et deux pages de lecture : ≈ 45 s de
  moins, soit **3 min 15** ;
- retirer en plus toute la lecture (onglet Cours) **ou** tout l'espace parent :
  on approche des 2 min 15, en perdant un des cinq moments du produit.

**Décision d'Ibrahima, le 2026-12-10 : on garde les 4 min 01.** Aucun écran
n'est retiré. Le plafond de 2 min 15 du brief ne s'applique donc plus à cette
prise — il reste la bonne cible si un jour le film doit tenir dans un message ou
une page de vente, et les deux coupes chiffrées ci-dessus sont là pour ce
jour-là.

### Ce que j'ai vu clocher en traversant l'application

Noté, **non corrigé**, comme demandé.

1. **La boîte « Enregistrer le mot de passe ? » d'iOS se pose sur le
   consentement** (visible vers 0:22 du film). Elle vient du remplissage
   automatique, qui est voulu, mais elle masque l'écran et avale le premier
   geste qu'on y fait. Sur le téléphone d'un parent, elle arrivera aussi.
2. **`ComfortPanel` recouvre les identifiants de ses propres boutons.** La
   carte porte `.accessibilityIdentifier("confort-de-lecture")`, et l'arbre
   d'accessibilité rend ce nom pour **tous** les boutons qu'elle contient :
   relevé à l'exécution, `confort-de-lecture=Réduire le texte`,
   `confort-de-lecture=Agrandir le texte`, etc. `bouton-taille-plus` n'existe
   pour personne. `ThemePickerView` porte déjà la correction de ce défaut dans
   son propre commentaire (« posé ici, il DESCENDAIT sur les trois boutons
   qu'elle contient et remplaçait le leur ») ; `ComfortPanel` ne l'a pas eue, et
   `AccessibiliteUITests` le contourne en parcourant les libellés.
3. **La cible `OverlearnUITests` ne compile pas signée** : « Cannot code sign
   because the target does not have an Info.plist file ». Aucun script ne le
   voyait, parce que tous passent `CODE_SIGNING_ALLOWED=NO` — ce qui va pour le
   faux client, jamais pour une marche qui se connecte vraiment (sans signature,
   le Trousseau rend `-34018`). Corrigé ici, parce que sans cela il n'y a pas de
   film du tout : `GENERATE_INFOPLIST_FILE: true` dans `project.yml`.
4. **`apps/ios/Config/Local.xcconfig` n'existait nulle part sur la machine.**
   Il est ignoré par git et disparaît avec le worktree qui l'a vu naître : toute
   session iOS neuve retombe sur « OVERLEARN_SUPABASE_HOST est vide ». Recréé
   ici, avec la clé publiable laissée **vide** à dessein — personne ne tape une
   clé, le script l'injecte au lancement.
5. **L'adresse du compte de démonstration est lisible à l'écran** pendant tout
   le film (`ios-recette+demo-…@example.com`). Rien de sensible — le compte est
   effacé en fin d'exécution — mais Aïda la verra.
6. **Au premier affichage du consentement, « Lire le texte complet : » reste
   sans lien** ; le libellé arrive un instant plus tard. Vu une fois, sur une
   prise où les textes venaient d'être chargés.

Rien de ce qui précède n'a été corrigé dans l'application : seuls le script, la
marche et le réglage de compilation de la cible de test ont bougé.

### Un point du brief qui ne peut pas être tenu tel quel

« L'arrivée **et la création du compte parent** » : l'application iOS n'a pas
d'écran d'inscription. `SignInView` ne porte que la connexion — la création d'un
compte se fait sur le web (`apps/web`). La marche filmée montre donc l'écran de
connexion, rempli et validé, puis le **consentement** et la **création du code
parental**, qui sont les deux écrans de mise en route que l'application possède
réellement. Le compte lui-même est créé par l'API d'administration, comme dans
`scripts/recette-ios.sh`, et effacé en fin d'exécution.

### Ce que la nuit a appris à l'instrument

Six exécutions, six défauts, tous consignés dans les commentaires du script :
le simulateur froid que `simctl boot` accepte sans rien faire, le démarrage
oublié quand l'appareil est nommé en argument, la boîte système qui avale un
geste, l'identifiant pris sur le mauvais écran, la queue du film coupée après la
fermeture de l'application — et le plus sournois : **une marche de 258 s rendue
en 136 s**, parce que `simctl` perd des images sous charge et que le
ré-encodage les repose à cadence régulière. Le film paraissait parfait et tenait
même la durée visée ; il était accéléré deux fois. Le script mesure désormais
cet écart et le dit.
