# La recette réelle : ce qu'on va chercher, et ce qu'on a déjà

**Phase :** I2 (lot C) · **Écrit le :** 2026-12-07 · **État :** feuille **vide**,
rien n'a encore été observé. L'application attend sur l'écran de connexion.

## Le principe au-dessus de la liste

**La fausse base disait oui à tout. La Recette dira non, et c'est ce non qu'on
vient chercher.** Les onze parcours de la suite XCUITest tournent contre un
`TestBackend` qui rend ce qu'on lui demande de rendre : ils prouvent que
l'application _appelle_ la bonne fonction avec les bons arguments, jamais que la
base _répond_ ce qu'on croit. Chaque ligne ci-dessous note donc **ce qui s'est
réellement passé**, pas ce qui aurait dû.

Et une règle qui ne bougera pas : **aucun agent ne tape de mot de passe.** La
connexion est à Ibrahima, à chaque étape où il en faut un.

## Ce qui est déjà établi sans se connecter

Trois des neuf points ont une partie vérifiable en lecture de code. Autant ne pas
dépenser la session vivante dessus.

| Point                                | Établi d'avance                                                                                                                                               | Ce qui reste à voir en vrai                       |
| ------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------- |
| Refus en français (OL001)            | `error.OL001` existe dans le repli embarqué : « Trop d'essais. Le code est bloqué pour quinze minutes. »                                                      | que la base **renvoie bien** `OL001`              |
| Limite d'enfants (OL002)             | `error.OL002` existe : « Vous avez atteint le nombre maximal de profils enfants. »                                                                            | le **seuil** appliqué par la base                 |
| Mot de confirmation (OL068)          | `error.OL068` existe : « Le mot de confirmation ne correspond pas. »                                                                                          | que la comparaison se fait **en base**            |
| Aucun prénom d'enfant sur l'appareil | Les trois entrées du Trousseau sont `fr.overlearn.child`, `.unlocked`, `.childLock`, et `activeChild` reçoit **`childId`** — un identifiant, jamais un prénom | qu'aucune **autre** écriture n'apparaisse en vrai |

## Un trou que j'ai cru voir, et qui n'existe pas

`error.unknown` n'existe pas dans le repli. J'ai d'abord cru à un écran muet
pour tout code que Recette renverrait et que l'application ne connaît pas.
**C'est faux, et la vérification vaut d'être écrite, parce qu'elle dit comment
lire les refus de l'étape 3.**

`OverlearnErrorKeys.database(code:)` n'interpole `"error.\(code)"` **que** sous
`ownCodes.contains(code)` (`ErrorKeys.swift:64`). Tout le reste est traité
nommément — `42501` → `error.forbidden`, `23001` → `error.lastAdmin` — ou tombe
sur `generic`, c'est-à-dire **`error.generic`**, présent dans le repli : « Quelque
chose n'a pas fonctionné. Réessayez. » Idem pour `auth(code:)`, qui finit sur
`auth.error.generic`. Les quatre textes existent, vérifiés un par un.

Donc **aucune septième clé à semer** : une clé que rien ne fabrique est
exactement ce que la barrière du lot D apprend à refuser.

La troisième interpolation est la seule qui n'ait pas de `contains` :
`"billing.status.\(status)"` (`ParentModels.swift:304`). Elle est couverte
autrement — `cles-dynamiques.json` déclare ses six valeurs une par une, et ce
sont **exactement** les cinq de l'enum `subscription_status`
(`20261107100000_subscriptions.sql:19` : `trialing, active, past_due, canceled,
incomplete`) plus `none` quand il n'y a pas de ligne. C'est la barrière qui tient
ce fait, puisqu'elle vérifie chaque valeur et non le préfixe.

**D'où la consigne de lecture pour l'étape 3 :** chaque refus observé affichera
soit un **`error.OLxxx` précis**, soit ce **`error.generic`**. **Noter lequel des
deux, à chaque fois.** Un `error.generic` là où un code précis était attendu ne
serait pas un défaut de texte : ce serait la base qui ne renvoie pas le SQLSTATE
qu'on croit. C'est la raison d'être de l'étape, et seul un backend réel peut le
montrer.

## Les neuf points, dans l'ordre

Chaque ligne se remplit **pendant** la session, avec ce qui est arrivé.

1. **Connexion.** La session s'ouvre-t-elle, et en combien de temps sur réseau
   réel ? Un écran sans état d'attente se voit ici et nulle part ailleurs.
   → _à observer_
2. **Consentement.** `record_consent` écrit-il la **version des CGU** et
   l'**horodatage** ? À vérifier côté base, pas seulement à l'écran.
   → _à observer_
3. **Code parental.** `set_parent_pin`, puis `verify_parent_pin`. Puis **trois
   échecs volontaires** : le verrouillage `OL001` doit arriver et le refus
   s'afficher **en français**. Un refus muet ici est un défaut de clé, pas de SQL.
   Et pour chaque refus : **est-ce le texte précis d'`OL001`, ou `error.generic` ?**
   → _à observer_
4. **Enfant `[QA]`** : création, modification, suppression. À la suppression,
   **un mauvais code d'abord** : `delete_child` doit rendre `wrong_pin` et **ne
   rien supprimer**.
   → _à observer_
5. **La limite d'enfants (`OL002`)**, si elle est atteignable sans polluer le
   compte.
   → _à observer_
6. **Qui joue**, puis entrée en mode enfant : **l'espace parent doit se
   refermer** (ADR 0050). En ressortant, le code doit être **redemandé**.
   → _à observer_
7. **Les trois drapeaux du Trousseau** survivent à un arrêt/relance de
   l'application ; la **déconnexion efface les trois**. Et **aucun prénom
   d'enfant** n'est écrit sur l'appareil — c'est la règle qui compte le plus.
   → _à observer_
8. **Les six nouveaux textes** s'affichent depuis la Recette, où ils sont
   désormais en base. L'écran des licences doit montrer **cinq** entrées : quatre
   polices sous OFL et lucide sous ISC.
   → _à observer_
9. **Suppression du compte** : sur un **compte jetable uniquement**, et seulement
   après accord explicite — Ibrahima doit le créer. Le mot de confirmation est
   comparé **en base** (`OL068`) : le taper faux une fois le prouve.
   → _à observer, non autorisé pour l'instant_

## Ce qui ne sera pas fait ici

- **Aucun mot de passe tapé**, à aucune étape.
- **Aucune écriture sur un compte réel.** L'enfant porte le préfixe `[QA]` pour
  qu'une ligne oubliée se retrouve, et l'étape 9 attend un compte jetable.
- **Aucun `db push`**, aucune migration appliquée depuis cette session.
