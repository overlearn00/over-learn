# Les lectures de familles par l'équipe — tranché : option A

> **Option A appliquée** par l'[ADR 0097](adr/0097-l-equipe-lit-une-famille-par-une-fonction-journalisee.md).
> Le reste de cette note décrit l'état d'avant.

Préparé en phase F. **Rien n'a été changé dans la base** : la décision n'est pas
prise, et elle touche la RLS de trois tables qui portent des données de mineurs.
Elle vient de l'audit de la PR 18, point 6.

## L'état exact, aujourd'hui

`/admin/familles` cherche une famille par son adresse EXACTE et affiche
l'état du compte : consentement à jour, abonnement, prénoms et niveaux des
enfants. Il ne montre jamais le travail de l'enfant, et ce n'est pas l'écran qui
le décide : la fonction `find_family(email)` ne le rend pas. Elle est
`security definer`, elle vérifie le rôle de l'appelant, et elle **inscrit chaque
consultation au journal** (`family_viewed`, avec l'identifiant du compte
consulté).

À côté de ce chemin audité, `parents`, `children` et `consents` portent aussi
des **politiques RLS de lecture directe** pour les rôles `admin` et `support`.
Conséquence : un membre d'équipe peut lire ces tables par l'API REST, avec sa
propre session, **sans laisser de trace**. Le journal ne verrait rien.

Ce n'est pas théorique : ces politiques sont ce qui a rendu possibles les trois
fuites corrigées par la PR 18 — « Qui joue ? » listait les enfants de TOUTE la
base pour un compte à la fois famille et membre d'équipe, et deux autres portes
faisaient de même.

## Option A — toute lecture d'équipe passe par des fonctions journalisées

Retirer les trois politiques de lecture, et faire passer `/admin/familles` (et
tout futur écran d'assistance) par des fonctions `security definer` qui
journalisent.

- **Pour** : une consultation de dossier devient impossible sans trace. C'est la
  promesse qu'on peut tenir devant un parent et devant la CNIL : « nous pouvons
  dire qui a regardé le dossier de votre enfant, et quand ». Le périmètre de ce
  qu'un membre d'équipe peut lire devient une liste de fonctions, lisible dans
  le dépôt, au lieu d'une politique qui ouvre une table entière.
- **Contre** : chaque besoin futur demande une fonction, donc une migration. Un
  écran d'assistance qui voudrait une nouvelle colonne attend un déploiement.
- **Travail** : retirer trois politiques, vérifier les écrans qui lisent ces
  tables côté équipe (aujourd'hui `/admin/familles`, les outils de simulation et
  le tableau de bord), ajouter les fonctions manquantes, et des tests pgTAP qui
  tentent la lecture directe et vérifient le refus.
- **Risque** : une lecture oubliée casse un écran d'équipe. Ce sont des écrans
  internes, et la CI les joue (scénarios Playwright) — donc un oubli se voit
  avant la mise en ligne, pas après.

## Option B — garder les politiques, et écrire pourquoi

Les laisser, en documentant que `/admin/familles` en a besoin, et s'en remettre
à la revue de code pour qu'aucun écran ne contourne `find_family`.

- **Pour** : aucun travail, aucune régression possible aujourd'hui.
- **Contre** : la garantie de traçabilité est **fausse**. Le journal dit « qui a
  consulté quel dossier » alors qu'on peut consulter sans y figurer. Et la PR 18
  a montré que la revue de code ne suffit pas : trois écrans avaient déjà
  contourné le chemin audité sans que personne ne le voie.

## Ma recommandation

**Option A**, et pas pour une raison de sécurité abstraite : le produit traite
des données d'enfants, le journal est le seul moyen de répondre à « qui a
regardé », et aujourd'hui il peut répondre faux. C'est une migration et des
tests, dans une livraison à elle seule — pas dans celle de la phase F, qui
touche déjà l'interface de vingt écrans.

Si l'option A est retenue, elle mérite sa propre PR, auditée, avec les tests
pgTAP qui tentent la lecture directe par l'API REST et vérifient le refus.
