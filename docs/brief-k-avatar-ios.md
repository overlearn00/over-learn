# Brief du lot K — l'avatar sur les cartes, côté iOS

> **Ce brief est rédigé par Claude**, et non par Ibrahima. Il a été envoyé à la
> session de lot par la session de tête, puis recopié ici mot pour mot avant
> d'écrire la moindre ligne de code — c'est la règle de `CLAUDE.md` (« tout
> brief reçu est recopié verbatim dans `docs/` »), et la raison en est simple :
> sans cela, on ne sait plus ce qui a été demandé. Reçu le 2026-12-09.

---

## Brief, verbatim

Lot K — l'avatar sur les cartes, côté iOS. Recopie ce brief dans
`docs/brief-k-avatar-ios.md` en indiquant en tête qu'il est rédigé par Claude,
avant de coder.

**Ce qui vient d'arriver.** Le lot J est fusionné (commit `553978a`, migration
`supabase/migrations/20261209190000_children_for_device_avatar.sql`). Les
fonctions `public.children_for_device()` et `public.child_for_device(uuid)`
rendent maintenant **deux champs de plus par enfant** :

- `avatar` : le choix tel qu'il est stocké, `{catégorie: clé de pièce}`, ou
  `null` ;
- `avatar_shapes` : la table `clé de pièce -> clé de forme`, **restreinte aux
  pièces portées par cet enfant et publiées**, ou `null`.

C'est, d'après l'en-tête de cette migration, exactement le couple que
`AvatarPortrait(choice:shapes:)` prend déjà en paramètre. **Vérifie-le toi-même
avant de coder** : lis la migration, puis lis la signature réelle dans
`apps/ios/OverlearnKit`. Ne te fie pas à cette phrase — un lot a déjà été livré
cassé sur ce dépôt parce que ses tests encodaient la forme supposée au lieu de
la forme réellement rendue par SQL, et seule la recette l'a vu.

**Ce que tu livres.** Les cartes qui présentent un enfant montrent son avatar au
lieu d'un rond tokenisé. D'après `docs/ios/parite.md` (§ « Écarts assumés »,
point 2), c'est `ChildAvatarPlaceholder` qu'il s'agit de remplacer, dans
l'espace parent **et** sur l'écran « Qui joue ? ». Vérifie s'il y a d'autres
endroits : une seule et même carte peut être employée à plusieurs écrans.

- **Un enfant sans avatar garde le rond.** C'est le cas au premier lancement, et
  `null` n'est pas une erreur. Le repli doit rester soigné, pas être un trou.
- **Aucun second appel.** Toute l'information arrive avec la carte. Si tu te
  surprends à relire `avatar_items`, arrête-toi : c'est que tu refais ce que J a
  descendu en base.
- **Rien en dur.** La taille de l'avatar sur une carte vient des tokens, et la
  cible tactile reste au-dessus de 44 pt.
- **Accessibilité.** Un avatar est une image décorative à côté d'un prénom déjà
  lu : il ne doit pas être annoncé deux fois par VoiceOver. Décide, applique, et
  écris ta décision dans la PR.

**Ce que K ne fait pas :** ni Android (il prendra l'avatar dans un lot à lui),
ni la base, ni l'éditeur d'avatar de l'enfant, qui marche déjà.

**La preuve.** Tes épreuves `OverlearnKit` sur le décodage des deux nouveaux
champs — avec le cas `null`, le cas où `avatar` existe mais `avatar_shapes` est
vide, et le repli d'une pièce inconnue. Et des captures **claires et sombres**
des écrans touchés, avec au moins une carte portant un avatar et une carte sans.

**La machine, avant tout démarrage de simulateur.** Une session Android fait
tourner un émulateur pour son propre lot. Jamais les deux à la fois : 16 Go de
RAM, et cette machine a déjà gelé. Vérifie (`pgrep -f qemu-system`), écris
directement à la session Android pour savoir quand elle rend la machine, et
commence par le code et les tests unitaires en attendant. Vérifie aussi
`df -h /System/Volumes/Data` : sous 30 Go libres, ne lance pas de build lourd et
dis-le.

**Trois leçons de la journée, qui ont coûté cher :**

- **Un vert ne prouve rien par lui-même.** Outre le décodeur cité plus haut :
  une capture d'écran a été livrée et revue alors qu'elle montrait une roue de
  chargement sur fond vide. Ouvre tes captures, une par une, et compare le poids
  des jumelles claire et sombre — un écart important trahit une capture prise
  trop tôt.
- **Un test d'interface doit exiger ce qu'il prétend montrer.** Fais échouer la
  marche de capture si l'avatar attendu n'est pas là, sinon un écran vide passera
  pour une preuve.
- **Passe la PR en « prête » AVANT de pousser**, puis vérifie que l'exécution de
  CI porte bien le SHA de la tête (`gh run list --json headSha,databaseId`). Une
  PR marquée prête et poussée dans la même seconde affiche vert avec une
  exécution **sautée**.

**Fini quand :** les cartes montrent l'avatar, les tests passent, la CI est verte
sur une exécution dont tu as vérifié le SHA, les captures sont au dépôt et tu les
as regardées. Mets `docs/ios/parite.md` à jour : le point 2 des écarts assumés
n'en est plus un. Rapport final en français, court, listant chaque point non
livré avec sa raison.

---

## Ce que la vérification demandée a trouvé

Le brief demande de ne pas croire sa propre phrase sur la signature. Vérifié,
avant toute ligne de code :

| Affirmation du brief                                   | Ce que le dépôt dit                                                                                                                  | Verdict                     |
| ------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------ | --------------------------- |
| `avatar` = `{catégorie: clé de pièce}` ou `null`       | `'avatar', nullif(c.avatar, '{}'::jsonb)` dans les deux fonctions                                                                     | exact                       |
| `avatar_shapes` = `clé de pièce -> clé de forme`, `null` si rien | `jsonb_object_agg(ai.key, ai.shape_key)` filtré sur `status = 'published'` et sur les pièces portées ; `null` vient de l'agrégat | exact                       |
| `AvatarPortrait(choice:shapes:)` prend déjà ce couple  | `AvatarPortrait(choice: AvatarChoice, shapes: [String: String], size: AvatarSize = .large)`, `apps/ios/Overlearn/Child/AvatarArt.swift:109` | exact, à un paramètre par défaut près (`size`) |
| `ChildAvatarPlaceholder` est ce qu'il faut remplacer   | défini `ChildCards.swift:28`, employé deux fois : `:162` (espace parent, `avatarSmall`) et `:288` (« Qui joue ? », `avatarLarge`)     | exact, et nulle part ailleurs |

Deux choses que le brief ne dit pas, et qui comptent :

1. **`AvatarChoice` se décode sans travail.** C'est un `Codable` à cinq champs
   optionnels nommés `skin`, `hair`, `outfit`, `accessory`, `background`
   (`RewardModels.swift:163`) — exactement les cinq catégories de la contrainte
   `avatar_items_category_known`. L'objet rendu par SQL se décode donc
   directement, sans `CodingKeys` à écrire.
2. **La décision d'accessibilité est déjà prise dans le code, et dans le bon
   sens.** `AvatarPortrait` porte `.accessibilityHidden(true)`
   (`AvatarArt.swift:149`), avec son commentaire : « une image qui se décrirait
   “avatar de Lina, cheveux longs, casquette” ferait lire trois choix de style
   avant chaque écran ». `ChildAvatarPlaceholder` porte le même marquage
   (`ChildCards.swift:45`). Le remplacement conserve donc la propriété demandée
   sans rien ajouter — et c'est vérifié par un test, pas par ce paragraphe.

## Ce que le lot ne touche pas, et pourquoi

- **`apps/web/app/qui-joue/page.tsx` n'a pas d'avatar** : c'est une liste de
  boutons `Submit` (54 lignes, aucune occurrence d'`avatar`). Mettre l'avatar sur
  « Qui joue ? » côté iOS, comme le brief le demande, fait donc passer iOS
  **devant** le web sur cet écran. Ce n'est pas une parité, c'est un choix — il
  est consigné comme tel dans `docs/ios/parite.md`, et le web pourra suivre.
- **L'écran « Les enfants »** (`ChildrenViews.swift`, gestion des profils) montre
  une carte par enfant **sans aucun rond** : il n'y a pas de
  `ChildAvatarPlaceholder` à remplacer, et le web n'y dessine pas d'avatar non
  plus. Y ajouter un portrait serait une décision de design nouvelle, donc hors
  lot.
- **Le mode enfant** (`ChildHomeView`, `AvatarEditorView`) lit déjà son avatar
  par `RewardsStore`, qui appelle `avatar_items` pour l'éditeur. C'est le chemin
  de l'enfant qui compose son avatar, pas celui d'une carte : K n'y touche pas,
  et le brief l'exclut explicitement.
