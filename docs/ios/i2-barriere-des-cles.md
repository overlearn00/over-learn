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

## Ce qu'elle ne garantit pas

Elle ne voit pas une clé passée en **variable** (`translator(cle)` où `cle` est
calculée ailleurs qu'avec un préfixe déclaré). Le projet n'en a aucune
aujourd'hui, et les deux familles de clés construites sont déclarées. C'est la
limite à connaître si quelqu'un en écrit une.
