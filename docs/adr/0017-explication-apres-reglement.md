# ADR 0017 — L'explication arrive quand la question est réglée

**Date :** 2026-11-06 · **Statut :** accepté · **Phase :** 2a

## Contexte

Règle du produit : **chaque exercice s'explique**. Une bonne réponse sans
comprendre pourquoi n'apprend rien, et c'est la promesse affichée sur la page
d'accueil.

Règle du produit également : deux essais par question, réglables.

Les deux se contredisent si l'on montre l'explication après le premier essai
raté : elle donne la bonne réponse, et le second essai ne mesure plus rien.

## Décision

L'explication s'affiche dès que la question est **réglée** : bonne réponse, ou
essais épuisés. Pas avant.

Tant qu'il reste un essai, l'écran annonce l'erreur et le nombre d'essais
restants, sans rien dévoiler.

Aucune question ne se termine sans son explication — y compris quand l'enfant
n'a jamais trouvé. C'est même là qu'elle compte le plus.

## Conséquences

- Avec le réglage `attempts_max_tries_per_item` à 1, l'explication arrive
  immédiatement : le comportement suit le réglage, sans code conditionnel
  supplémentaire.
- Le lecteur d'exercice ne garde aucun état : il redemande à la base où en est
  la série. La question qui vient d'être réglée n'étant plus « en cours », le
  retour sur la réponse s'affiche à partir du paramètre d'adresse, pas d'un
  état gardé — rechargeable, partageable, non modifiable à l'avantage de qui
  lit la page.
- Un test de bout en bout vérifie explicitement que l'explication **n'est pas**
  visible tant qu'un essai reste. C'est la partie de la règle qu'une
  refactorisation casserait sans s'en apercevoir.
