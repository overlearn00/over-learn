# ADR 0084 — `fr.overlearn.app`, et pourquoi le suffixe change de place

- **Statut** : accepté
- **Date** : 2026-12-10
- **Décideur** : Ibrahima

## Le contexte

Sur Google Play, l'`applicationId` est l'identité de l'application. Il se fixe
au premier téléversement et **ne se change plus jamais** : pas en modifiant le
fichier, pas en contactant le support. Une application publiée sous un mauvais
nom se republie sous un autre nom, et perd ses installations, ses avis et son
classement. C'est une des très rares décisions irréversibles de ce projet.

Le fichier de compilation portait jusqu'ici `fr.overlearn.app.dev`, avec un
commentaire qui disait exactement pourquoi : le nom définitif se décide avec
Ibrahima, et le suffixe `.dev` est là pour qu'un téléversement accidentel ne
gèle pas le bon nom. La protection a tenu : plusieurs lots Android ont été
livrés sans que le nom soit brûlé.

Le 2026-12-10, Ibrahima a tranché : **`fr.overlearn.app`**.

Ce nom s'accorde avec ce que l'ADR 0060 avait déjà posé côté iOS, où
`fr.overlearn.app` laissait la place à d'autres `fr.overlearn.<autre>` sans
renommer celle-ci. Les deux plateformes portent donc le même nom.

## La décision

`applicationId = "fr.overlearn.app"` dans `defaultConfig`.

**Le suffixe `.dev` n'est pas supprimé : il descend dans le type `debug`.**

```kotlin
buildTypes {
    debug {
        applicationIdSuffix = ".dev"
    }
    release { … }
}
```

## Pourquoi déplacer le suffixe plutôt que l'enlever

Trois raisons, et la troisième est celle qui compte le plus aujourd'hui.

**La protection reste entière.** Un téléversement part d'une compilation
`release`. Avant, `release` portait `.dev` — c'est-à-dire que le geste dangereux
était protégé, mais que le bon nom n'existait nulle part. Maintenant, `release`
porte le bon nom et `debug` porte le nom de développement : ce qui part sur Play
est juste par construction, pas par vigilance.

**Les outils ne bougent pas.** `scripts/recette-android.sh` pilote une
compilation `debug` et vise `fr.overlearn.app.dev` en dur (ligne 58). Avec le
suffixe sur `debug`, ce script continue de fonctionner sans être touché — et un
script de recette qu'on ne modifie pas est un script dont on n'a pas à
re-prouver le comportement.

**Deux installations peuvent cohabiter.** Un téléphone peut porter en même temps
la version de développement et celle du magasin, parce que leurs identifiants
diffèrent. C'est précisément ce dont Aïda a besoin : comparer ce qu'elle teste
et ce que voient les familles, sur le même appareil, sans désinstaller l'une
pour voir l'autre.

## Ce que cette décision ne débloque pas

Elle lève **un** des obstacles au dépôt Android. Les autres tiennent :

- **l'application parle encore à la base de Recette** (`OVERLEARN_SUPABASE_URL`).
  Une application distribuée qui écrit dans la base de test y met de vraies
  familles. Tant qu'il n'y a pas de projet de production, aucune distribution,
  même à une seule testeuse ;
- **quatre fonctions manquent** (lots A8 à A11 : la voix, « relire le texte »,
  les réglages de l'enfant, les écrans vides) ;
- **deux lots attendent leurs captures** (PR #81 et #82) ;
- **la clé de signature** se crée et se garde par Ibrahima. Perdue, elle ne se
  remplace pas : une application signée par une autre clé est une autre
  application pour Play. Aucun agent ne la crée, ne la lit, ni ne la stocke.

## Les conséquences

- `versionCode` reste à 1 : il n'a de sens qu'au premier téléversement réel.
- Le premier téléversement sous ce nom **fige l'identité**. Il se fait au
  clavier d'Ibrahima, pas depuis une session.
