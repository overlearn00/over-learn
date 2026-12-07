# La barrière qui empêche un écran de partir muet

**Phase :** I2 (lot D) · **Écrit le :** 2026-12-07 · **Décision :** Ibrahima,
2026-12-07 — « a Release build must never show an empty title », un contrôle à
la construction qui **échoue**, et aucun texte de remplacement inventé.

## Le défaut qu'elle ferme

`Translator.callAsFunction` rend la **clé** en DEBUG et une **chaîne vide** en
Release. Le choix est juste — un identifiant technique n'a rien à faire sous les
yeux d'un parent — mais la chaîne vide a un défaut : elle ne se voit pas. Trois
écrans de I2 sont partis muets sans que personne ne le remarque, dont celui des
licences, que l'OFL nous impose d'afficher.

Semer les six clés manquantes corrige le passé. La barrière corrige l'avenir :
la septième clé, celle qu'on écrira dans six mois.

## Ce qu'elle fait

`node scripts/check-ios-keys.mjs`, accroché à `pnpm guards`, donc à
`pnpm verify`, donc au travail `quality` de la CI.

- Elle lit les sources Swift de `apps/ios/Overlearn` et
  `apps/ios/OverlearnKit/Sources`, relève tout littéral qui a la **forme** d'une
  clé, et **échoue** si l'un d'eux n'est pas dans le repli français généré.
- Elle lit le repli **généré**, jamais la base : elle tourne hors ligne et dans
  une CI Linux, en moins d'une seconde.
- Elle n'invente aucun texte. Une clé qui manque est une clé à écrire en base.

## Les deux pièges, et comment ils sont traités

**1. Les clés fabriquées à l'exécution.** `OverlearnErrorKeys` construit
`error.<code>` par interpolation : une lecture textuelle ne les verrait pas.
Elles sont déclarées dans `apps/ios/cles-dynamiques.json`, avec ce qui les
fabrique et pourquoi — et la déclaration est **vérifiée elle aussi** :

- un préfixe sans valeurs, ou dont une valeur n'a pas de texte en base, fait
  échouer la barrière ;
- les valeurs de `error.` ne sont pas recopiées à la main : elles sont lues dans
  `ownCodes`, **dans le fichier Swift lui-même**. Un `OL067` ajouté demain sans
  son texte casse la barrière le jour même ;
- une clé fabriquée qui ne tombe sous **aucun** préfixe déclaré échoue aussi.
  Sans cela, il suffirait d'écrire une clé par interpolation pour sortir de la
  surveillance.

**2. Les faux positifs, qui tuent une barrière plus sûrement qu'un trou.** Au
premier essai, elle criait soixante-sept fois : `Tokens.swift` est un fichier
**généré** dont les littéraux (`surface.page`, `avatar.skin.1`) sont des noms de
tokens, pas des clés. La règle ne nomme aucun chemin — elle écarte tout fichier
dont l'en-tête porte `GÉNÉRÉ`, la marque que tous les générateurs du dépôt
écrivent. Les huit autres chaînes qui ressemblent à une clé sans en être une
(entrées du Trousseau, clés `UserDefaults`, nom sysctl) sont déclarées une par
une, **avec leur raison**.

## Preuve qu'elle échoue vraiment

En remplaçant `parent.overview.noActivity` par une clé inexistante dans
`ChildCards.swift` :

```
Barrière « clés iOS » : la construction échoue.
  ✗ apps/ios/Overlearn/Parent/ChildCards.swift : la clé « parent.overview.jamaisEcrite »
    n'existe pas dans le repli français. L'écran partirait muet en Release.
1 problème(s). Aucun texte de remplacement n'est inventé : une clé manquante s'écrit en base.
exit=1
```

Sur l'arbre réel : `175 clés citées et 3 clés fabriquées, toutes couvertes`.

## Pourquoi pas une phase de construction Xcode

C'était l'autre montage possible, et il est plus faible ici :
`ENABLE_USER_SCRIPT_SANDBOXING` vaut `true`, donc une phase de script doit
déclarer ses entrées et ses sorties, et une phase fragile finit désactivée au
premier faux positif. La barrière vit donc dans `pnpm verify` et dans la CI, où
elle tourne pour **toute** modification, y compris celles qui ne compilent pas
l'application — et où personne ne peut la contourner d'un clic.

## Ce que la barrière ne voit pas

Deux formes lui échappent, et il vaut mieux les écrire que les découvrir en
Release.

1. **Une clé passée en variable** : `translator(cle)`, où `cle` est calculée
   ailleurs que sous un préfixe déclaré. Le projet n'en a aucune aujourd'hui.
2. **Une clé assemblée par concaténation** : `translator("parent." + suffixe)`.
   Elle passe entre les deux expressions — `FORME_DE_CLE` veut une chaîne
   complète, et la détection des clés fabriquées veut une interpolation
   (`\(`).

D'où la consigne, qui tient en une ligne : **une clé se cite en entier, ou
s'interpole ; jamais par `+`.** Une clé interpolée reste surveillée, parce que
son préfixe doit être déclaré ; une clé concaténée ne l'est pas du tout.

## Les deux exemplaires du repli

L'application embarque `OverlearnKit/Sources/OverlearnKit/Resources/fallback.fr.json` ;
le web lit celui de `packages/i18n`. La barrière lit **l'exemplaire embarqué**,
celui qui peut laisser un écran muet, et **échoue si les deux diffèrent**.

`pnpm ios:sync` tient déjà cette égalité, mais le travail `quality` de la CI
n'appelle que `pnpm guards` : sans ce contrôle, la garantie reposerait en CI sur
une hypothèse que rien ne vérifie, et un exemplaire iOS périmé passerait au
vert. Une barrière doit mesurer la chose qu'elle protège, pas sa copie.

## L'exclusion des fichiers générés se voit

Le marqueur est la **ligne entière** que les générateurs écrivent
(`// GÉNÉRÉ depuis <source> — ne pas éditer.`, dans les cinq premières lignes),
et non le mot « GÉNÉRÉ » seul : un fichier écrit à la main dont l'en-tête
parlerait du générateur sortirait sinon du champ en silence.

Et la ligne de succès **nomme** les fichiers écartés (« 1 fichier généré ignoré :
Tokens.swift »), comme chaque exception de `cles-dynamiques.json` porte sa
raison. Une exclusion qu'on lit à chaque exécution est une exclusion qu'on peut
contester.

---

# Révision du 8 décembre — la règle est inversée, et l'exclusion ne se déclare plus

Un relecteur neuf a traversé cette barrière avec **cinq écritures**, sortie 0 et
compte littéral inchangé à 176. Aucune n'a même été **vue** :

| L'écriture                  | Pourquoi elle passait                                |
| --------------------------- | ---------------------------------------------------- |
| `"\(famille).titre.x"`      | interpolation EN TÊTE : aucun préfixe à comparer     |
| `"licences" + ".chapeau.x"` | concaténation : ni littéral entier, ni interpolation |
| `"licences\(x).chapeau"`    | interpolation après un segment sans point            |
| `"Licences.chapeau.x"`      | majuscule initiale : la forme exigeait `[a-z]`       |
| `"mes_licences.chapeau.x"`  | `_` dans le premier segment : même raison            |

Et une sixième, la moins chère de toutes : **coller la ligne
`// GÉNÉRÉ depuis … — ne pas éditer.`** en tête d'une vue écrite à la main la
sortait de la surveillance. Le resserrement du marqueur sur la ligne entière
n'y changeait rien : **rien ne vérifiait qu'un générateur l'avait produite.**

## Ce qui a changé, et pourquoi c'était structurel

Chercher des chaînes qui **ressemblent** à une clé, c'est accepter d'avance tout
ce qui n'y ressemble pas. La liste ci-dessus n'est pas une liste de bogues :
c'est la même erreur, écrite cinq fois.

La barrière part donc maintenant des **endroits qui consomment une clé** —
`translator(…)` et les arguments nommés `key:`, `titleKey:`, `introKey:`,
`errorKey:`, `noticeKey:`, `reasonKey:`, `labelKey:`, `statusKey:` — et exige de
chacun que son argument soit vérifiable :

- **un littéral simple** → il doit exister dans le repli embarqué ;
- **une chaîne interpolée** → son préfixe doit être déclaré ;
- **une concaténation (`+`)** → refusée, toujours : aucune des deux
  vérifications ne peut la suivre ;
- **un identifiant** → il doit être déclaré dans `cles-dynamiques.json`, avec ce
  qui le produit et pourquoi c'est vérifiable ailleurs.

**La règle de forme reste**, et c'est important : l'inversion **ajoute**, elle
ne remplace pas. La retirer perdrait les **tables de clés** —
`ErrorKeys.swift` écrit `static let generic = "error.generic"` et une table
`authCodes` entière, qui ne sont des arguments de personne.

**L'exclusion des fichiers générés se fait par chemin**, contre une liste fermée
d'une seule entrée aujourd'hui (`Tokens.swift`), et cette liste est elle-même
vérifiée : un chemin déclaré qui n'existe plus fait échouer la barrière, pour
qu'une exclusion ne survive pas au fichier qu'elle couvrait. **Un garde qui
croit ce que le gardé déclare n'est pas un garde.**

De même, une **indirection déclarée mais employée nulle part** fait échouer :
une déclaration morte est une porte ouverte que personne ne saura refermer.

## Les deux pièges de l'inversion, et comment ils sont traités

Une barrière qui crie à tort finit désactivée, donc deux formes justes ont dû
être reconnues plutôt que réclamées :

1. **Le ternaire de littéraux.** `translator(c ? "a.b" : "a.c")` cite **deux**
   clés, et les deux sont vérifiées. Seules les branches comptent : la condition
   peut comparer une chaîne qui n'est pas une clé (`status == "canceled"`), et
   l'exiger en base serait un cri sur du code juste. Le ternaire s'écrit souvent
   sur deux lignes, donc la lecture d'un argument ne s'arrête plus à la fin de
   ligne — la parenthèse fermante borne, puisqu'on compte la profondeur.
2. **Les passe-plats.** `titleKey` et `introKey` sont des paramètres de
   composants réutilisables : un composant ne connaît jamais sa clé, c'est
   **l'appel** qui la fournit, et c'est cet appel que la barrière vérifie.

## La preuve, rejouée

Les six écritures, posées une par une dans un fichier du périmètre :

```
  ✓ refusé : interpolation en tête
  ✓ refusé : concaténation
  ✓ refusé : interpolation sans point devant
  ✓ refusé : majuscule initiale
  ✓ refusé : souligné dans le premier segment
  ✓ refusé : en-tête GÉNÉRÉ collé à la main
refusés : 6 / 6
arbre réel : vert
```

Sortie sur l'arbre réel : **134 clés distinctes** (176 littéraux de forme,
132 arguments de site d'appel) et 3 clés fabriquées. Le compte est désormais en
clés **distinctes** : les deux passes se recoupent, et additionner leurs
occurrences aurait doublé le chiffre sans que rien de plus n'ait été vérifié.
