# La parité visuelle des deux écrans portés

**Phase :** I2 · **Écrit le :** 2026-12-07 · **Décision :** Ibrahima, 2026-12-07
(« VISUAL PARITY NOW, not in I6 »)

Les écrans iOS de I2 étaient des piles de boutons bordés. Le web montre, lui,
une carte par enfant. Ce document dit ce qui a été porté, ce qui ne l'a pas été,
et ce que ça coûte en appels.

## Ce que la carte montre, et d'où ça vient

| Ce qui s'affiche           | Source                       | Calculé où |
| -------------------------- | ---------------------------- | ---------- |
| Prénom, niveau             | `children_for_device()`      | en base    |
| Dernière série             | `attempt_sessions` (RLS)     | en base    |
| Série en cours             | `child_streak(p_child_id)`   | en base    |
| Badges gagnés sur publiés  | `student_badges` et `badges` | en base    |
| Un anneau par matière      | `child_metrics(p_child_id)`  | en base    |
| Les matières et leur ordre | `subjects` (`sort_order`)    | en base    |

Aucun de ces nombres n'est calculé en Swift. `child_metrics` est la **même**
fonction que l'écran de l'élève : le parent et l'enfant lisent le même nombre,
et c'est voulu.

## QUATRE APPELS PAR ENFANT, et pourquoi on les paie

La vue de synthèse qui réunirait ces lectures est le lot **S3**
(`docs/ios/logique-a-deplacer.md`, PR F). Elle **n'est pas fusionnée**, et le
brief de I2 interdit d'écrire du SQL. Les cartes font donc, par passage :

- **2 lectures partagées** par toutes les cartes : les matières, et le nombre
  de badges publiés ;
- **4 lectures par enfant** : métriques, série, dernière activité, badges
  gagnés.

Soit **14 requêtes pour une famille de trois enfants**, là où le web en fait
cinq par enfant. Le test « QUATRE APPELS PAR ENFANT, et les matières une seule
fois » tient ces chiffres : s'ils changent, il casse.

C'est le chiffre à regarder le jour où l'on décide de rouvrir S3. Sur un réseau
mobile lent, ce sont quatorze allers-retours là où une vue en ferait un — le web
en fait quinze pour la même famille, ce qui n'excuse ni l'un ni l'autre.

## L'affichage progressif, et ce qu'il évite

La carte paraît **avec le prénom et le niveau**, qui viennent de la lecture des
profils déjà faite. Les quatre nombres arrivent ensuite, **chacun quand sa
réponse revient** : les quatre lectures d'un enfant partent ensemble, et les
enfants sont servis en parallèle.

Deux conséquences, et ce sont elles qui comptent :

1. **`nil` n'est pas zéro.** Tant qu'une réponse manque, la ligne n'est pas
   remplie d'un zéro. Afficher « pas encore de série » pendant que la réponse
   voyage serait un mensonge sur un enfant qui travaille.
2. **Une statistique perdue ne fait pas disparaître la carte**, et n'affiche
   aucun refus. Un parent n'a que faire d'un message d'erreur sur un compteur ;
   la carte vaut pour son prénom et son niveau. Le refus qui compte — session
   expirée, profil d'une autre famille — est déjà porté par la lecture des
   profils. Le test « une statistique perdue ne fait pas disparaître la carte »
   le vérifie en faisant échouer deux des quatre lectures : la série, elle,
   arrive et s'affiche.

## Le rond à la place de l'avatar

L'[ADR 0051](../adr/0051-format-des-pieces-d-avatar-pour-le-natif.md) décide que la géométrie
de l'avatar est **redessinée en natif** à partir d'une description partagée
(`packages/avatar/shapes.json`), et place ce travail en **I5** : il n'existe
aucun SVG à convertir, les formes vivent dans du JSX.

En attendant, la carte porte un **rond tokenisé assumé** (décision d'Ibrahima du
2026-12-07) : pas d'image inventée, pas d'emoji, pas d'initiale qui ferait croire
à un portrait. Les deux couleurs employées sont celles de l'avatar lui-même
(`avatar.bg`, `avatar.outline`) — rien de neuf n'est décidé ici. Un avatar à
moitié ressemblant serait pire : l'enfant reconnaîtrait un dessin qui n'est pas
le sien.

## Les icônes, et ce qu'elles ont coûté

L'[ADR 0051](../adr/0051-format-des-pieces-d-avatar-pour-le-natif.md) veut les
icônes en **PDF vectoriel**, en image de gabarit, prises dans le même jeu que le
web (lucide, licence ISC). Aucune n'était embarquée : l'application n'avait même
pas de catalogue d'assets.

`pnpm ios:icones` les fabrique, **hors ligne et sans nouvelle dépendance** : le
script lit la géométrie dans le paquet `lucide-react` installé — donc la même
que le web, elle ne peut pas diverger — et l'imprime en PDF avec le Chromium
que Playwright a déjà posé sur la machine. Quatre icônes aujourd'hui :
`children`, `billing`, `settings`, `signOut`, les noms du registre web
(`apps/web/components/icon.tsx`), parce qu'« une icône par idée » vaut sur les
deux plateformes.

Trois précautions, et la première est celle qui compte :

1. **Le script refuse un faux vectoriel.** Un navigateur qui rastériserait
   rendrait un PDF d'apparence correcte et flou sur un grand écran. Le script
   vérifie l'absence d'objet image, compte les opérateurs de tracé du flux
   décompressé et affiche la taille de chaque fichier : 1,3 à 3,8 ko, 17 à 114
   tracés. Le piège à connaître : tout PDF déclare
   `/ProcSet [/PDF /Text /ImageB /ImageC /ImageI]`, un vestige qui contient le
   mot « Image » et ne prouve rien.
2. **La licence ISC voyage avec les fichiers**, à côté des quatre licences de
   polices, et l'écran des licences en montre désormais **cinq**. Même
   obligation que l'OFL, même écran.
3. **L'icône ne porte jamais le sens** : elle est décorative pour VoiceOver, le
   libellé vient de `ui_strings`. Règle du composant web, reprise telle quelle.

Deux conséquences à connaître :

- l'existence d'un catalogue d'assets fait chercher à Xcode un jeu nommé
  `AppIcon`. Il n'y en a pas — l'icône de l'application est un dessin d'Aïda,
  pas un pictogramme d'interface, et elle arrive avec la soumission (I7). Le
  `project.yml` le **dit** (`ASSETCATALOG_COMPILER_APPICON_NAME` vide) plutôt
  que de laisser la construction casser ;
- le texte de `licences.intro` ne parle que des polices. Il faudra qu'il nomme
  aussi les icônes. C'est une reformulation d'Aïda dans l'admin, pas une
  migration — et c'est exactement ce que `ui_strings` achète.

## Ce qui n'a PAS été porté, et pourquoi

1. **Les badges en images.** Leur illustration appartient à I5, avec l'avatar.
   La carte montre donc un **compte tokenisé** — « 3 badges gagnés sur 12 », clé
   `badges.count`, pluriel compris —, jamais une image inventée ni un emoji.
   Même règle d'honnêteté que le rond d'avatar.
2. **Le lien « Voir la progression ».** Le web l'affiche sous chaque carte et il
   mène à `/espace-parent/enfants/[id]/progres`. Cet écran n'existe pas dans
   l'application (phase I3) : un lien qui ne mène nulle part est pire qu'un lien
   absent.
3. **La bulle de l'avatar et son message.** `avatar_message_today` est une
   lecture de plus par enfant, pour un élément qui appartient à l'écran de
   l'enfant, pas à la carte du parent.

## Deux choix de mise en page, et leur raison

- **Le diamètre de l'anneau est la cible tactile de la charte (44 pt)** et son
  trait l'épaisseur de la piste (`track.height`). Deux tokens existants : aucun
  nombre n'est inventé, et trois anneaux tiennent côte à côte sur un iPhone SE.
- **La date de la dernière série est au format moyen** (« 5 déc. 2026 »), comme
  `dateStyle: 'medium'` sur le web. Le mois écrit en entier passe à deux lignes
  dans une carte d'iPhone SE.

## L'accent corail, toujours unique

- **Espace parent** : le corail reste sur « passer en mode enfant ». Les cartes
  sont neutres — ce sont des informations, pas des gestes.
- **« Qui joue ? »** : aucune carte n'est corail. Ce qui fait avancer est le
  choix d'un prénom, et il y en a plusieurs : les peindre toutes en corail
  ferait trois accents, donc aucun. Le web emploie son bouton primaire pour
  chaque profil ; c'est le web qui s'écarte de la règle ici, et le constat est
  noté pour qu'Aïda tranche.

## Les planches de parité

`pnpm ios:parite` prend les deux écrans sur **iPhone SE (3ᵉ génération)** et
**iPhone 17 Pro Max**, en clair et en sombre, et les monte **à côté de la
capture web correspondante** (`docs/screens/design-v2/`). Les deux simulateurs
sont créés puis supprimés par le script : ce sont des appareils jetables.

Résultat dans `docs/screens/ios/i2-parite/` : huit captures et huit planches.

**Une planche sur deux compare vraiment deux fois le même écran.** Pour
« Qui joue ? », oui : `08-qui-joue-375.png` montre l'écran du web, et la
comparaison se lit. Pour l'espace parent, **non** : la seule capture web
disponible (`20-espace-parent-375.png`) montre la **porte du code parental**,
parce que la série de captures du web s'est arrêtée devant elle. Le tableau de
bord du parent n'a jamais été photographié sur le web.

En faire une capture demanderait d'ouvrir une session parent et de taper un
code sur le site : **aucun agent ne tape de mot de passe**, donc je ne l'ai pas
fait. La planche de l'espace parent vaut comme preuve de l'écran iOS (clair,
sombre, petit et grand format), pas comme comparaison. La comparaison des
éléments s'est faite en lisant le code du web
(`apps/web/app/espace-parent/page.tsx`, `components/progress-ring.tsx`), et
c'est ce que décrit la première partie de ce document.

Pour que la planche devienne une vraie comparaison, il suffit d'une capture du
tableau de bord parent sur le web, à prendre par quelqu'un qui a le code. Elle
se dépose sous le nom attendu et `pnpm ios:parite` remonte les planches sans
rien changer d'autre.

## L'anneau à 0 % se lit « terminé », et ce défaut vient du web

Sur les planches, l'anneau d'**Anglais à 0 %** paraît comme un **cercle indigo
plein**, alors que le libellé dessous dit « Pas encore commencé ». Deux lectures
contraires sur la même carte.

Le code iOS est juste : à `ratio == 0` **aucun arc n'est tracé**, pas même un
point — c'est le bout arrondi d'un trait de longueur nulle qui ferait une
pastille. Ce qu'on voit est la **piste**, pas le remplissage. Et la piste de la
troisième matière est `subjectCTrackBg`, c'est-à-dire `surface-inverse` :
l'indigo foncé.

Cette paire n'est pas un choix du portage. Le web emploie **exactement la même**
(`apps/web/app/globals.css:3192`, `.ol-progress[data-subject-tone='c']`), et
pour une raison écrite et valable : l'[ADR 0044](../adr/0044-choix-du-theme-et-trois-teintes-de-la-charte.md)
mesure l'or en remplissage sur la piste crème à **1,05:1** — refusé —, et sur une
piste indigo à **9,94:1** — accepté. La piste foncée achète le contraste de la
barre d'or. Elle le paie par une piste qui, en forme d'anneau, ressemble à un
disque rempli.

**Rien n'est corrigé ici, et c'est délibéré.** Changer la couleur de la piste
côté iOS serait inventer une couleur — interdit par les règles du projet — et
surtout **masquer un défaut du web** au lieu de le montrer : les deux
plateformes se mettraient à diverger sur un dessin qu'Aïda n'a pas tranché. Le
constat est remonté pour elle.

D'où la limite à retenir en lisant les planches : **elles prouvent la fidélité
du port, pas la justesse du dessin.** Un défaut fidèlement porté reste un défaut
porté fidèlement.
