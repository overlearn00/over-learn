# ADR 0061 — Un montage de test DEBUG pour les parcours iOS, et pourquoi il ne décide rien

**Date :** 2026-12-03 · **Statut :** accepté · **Phase :** I2

## Contexte

L'[ADR 0053](0053-tests-ios-et-vecteurs-de-pluriels-partages.md) a posé deux
niveaux de vérification : Swift Testing pour `OverlearnKit`, XCUITest pour les
parcours. I1 a écrit quatre XCUITests, tous sur l'écran de connexion — le seul
écran qu'on atteint sans base.

I2 ajoute des écrans qu'on n'atteint **qu'après** une réponse de la base :
`account_state()` aiguille vers le consentement, le code ou le choix de profil ;
`verify_parent_pin` ouvre ou referme la porte du code. Deux de ces écrans
coûtent cher à rater, et c'est précisément pour eux que l'ADR 0053 demandait des
parcours :

- **la porte du code parental.** `verify_parent_pin` ne lève pas d'exception sur
  un code faux : elle renvoie un **statut**, parce qu'une exception annulerait
  la transaction, donc le compteur d'échecs qu'elle vient d'écrire. Un appel
  **réussi** peut donc vouloir dire « refusé ». Un défaut ici ouvre l'espace
  parent à un enfant, et il ne se verrait pas en relisant le code écran par
  écran : les deux chemins se ressemblent.
- **la confirmation de suppression du compte.** Le mot à recopier est comparé à
  la casse près par la base (OL068). La recette du 11 novembre 2026 a supprimé
  un compte en tapant « supprimer » en minuscules pour éprouver le refus.

Il fallait donc décider comment un XCUITest atteint ces écrans.

## Options

1. **Parler au projet Supabase de développement.** Rejetée. Un test qui échoue
   parce qu'un réseau est coupé, parce qu'un collègue a vidé une table ou parce
   qu'un compte de test a été supprimé **apprend à ignorer les échecs**. C'est
   le pire résultat possible pour une suite : elle reste verte dans l'esprit de
   tout le monde, et plus personne ne la lit.
2. **Un serveur local qui imite PostgREST.** Rejetée : il faut le lancer, le
   garder en vie pendant le test, et il devient un deuxième endroit où les
   statuts de la base sont écrits — donc un deuxième endroit à garder juste.
3. **Un montage de test dans l'application, compilé en DEBUG seulement, activé
   par un argument de lancement.** Retenue.

## Décision

`apps/ios/Overlearn/TestBackend.swift`, **entièrement entre `#if DEBUG`**,
fournit des passerelles (`AuthGateway`, `ParentGateway`) qui rejouent les
réponses de la base. `Composition` les emploie quand, et seulement quand,
`UserDefaults` porte le drapeau `OLFakeBackend` — que les XCUITests passent en
argument de lancement (`-OLFakeBackend 1`).

C'est le même raisonnement que le remplacement d'environnement de I1
([ADR 0059 n'y touche pas ; voir le commentaire de `OverlearnConfig`](../../apps/ios/OverlearnKit/Sources/OverlearnKit/Config/OverlearnConfig.swift)) :
un passage de câblage ouvert en DEBUG, **absent du binaire de Release**. Un
`#if DEBUG` n'est pas une politesse ici : sans lui, un argument de lancement
suffirait à faire démarrer l'application de l'App Store sur une fausse base,
avec un code parental connu.

### Un second drapeau, pour un compte qui n'a rien fait

`-OLFakeOnboarding 1` fait répondre au montage ce que `account_state()`
répondrait d'un compte neuf : pas de consentement, pas de code, aucun profil.
Sans lui, les trois écrans de mise en route seraient **inatteignables** une fois
le consentement donné — ce qui est le bon comportement du produit, et un
problème pour la revue : personne ne pourrait plus les regarder. Les drapeaux
retombent dès que le geste est fait, dans l'ordre que la base impose.

Il sert aux captures d'écran (`scripts/ios-captures.sh`), et il vit sous le même
`#if DEBUG`.

### Ce que le montage a le droit de faire, et ce qu'il n'a pas le droit de faire

**Il rejoue des réponses, statuts compris.** `FakeParentGateway` renvoie
`"wrong"`, puis `"locked"` au cinquième essai, parce que c'est ce que la
fonction SQL renvoie. Le compte des essais est dans le montage **comme il est
dans la base** : c'est une réponse enregistrée, pas une règle.

**Il ne décide d'aucune règle.** Il ne calcule pas la limite d'enfants, ne
compare pas le mot de confirmation, ne juge pas un droit d'accès. Si un test
passait parce que le montage a été plus permissif que la base, le test ne
vaudrait rien. La règle « le client ne décide pas » est vérifiée ailleurs, par
les tests de `ParentStore` (Swift Testing), qui donnent au magasin des réponses
hostiles et vérifient qu'il refuse.

**Il ne remplace pas les tests contre la vraie base.** Ceux-là sont en pgTAP,
côté SQL, et c'est là qu'ils doivent être : ils tentent l'accès interdit et
vérifient l'échec. Le montage vérifie que **l'application réagit juste** à ce
que la base répond, ce qui est une autre question.

## Conséquences

- Les parcours de I2 tournent sans réseau, en CI comme sur une machine, et
  échouent pour une seule raison : l'application s'est mal comportée.
- Une réponse de la base qui change (un nouveau statut, un nouveau code
  d'erreur) demande de toucher le montage. C'est le coût, et il est volontaire :
  il force à se demander ce que l'application fait de ce statut.
- Les captures d'écran de revue (`docs/screens/ios/`) sont prises avec le même
  montage : elles montrent des données fictives, jamais une famille réelle.
- `UserDefaults` est déjà déclaré au manifeste de confidentialité (CA92.1) ;
  cet usage n'y ajoute rien, et n'existe pas en Release.
