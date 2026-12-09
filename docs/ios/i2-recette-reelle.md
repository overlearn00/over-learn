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

---

# Ce qui s'est réellement passé — 7 décembre 2026, 23 h 48

Ibrahima a tapé son mot de passe. **L'application ne va pas plus loin que
l'aiguillage** : écran `ecran-echec-aiguillage`, bandeau
« Quelque chose n'a pas fonctionné. Réessayez. » et un bouton « Continuer ».
Le réessai redonne le même écran : **c'est reproductible, pas un hasard de
réseau.**

Et c'est exactement le cas que la consigne de lecture annonçait : **le texte
affiché est `error.generic`, pas un `error.OLxxx` précis.** Donc le défaut n'est
pas dans les textes, il est dans ce que la base renvoie.

## Ce qui marche, prouvé

- **Le réseau et la clé.** `Library/Caches/ui_strings.fr.json` existe dans le
  conteneur de l'application : **1 099 textes** tirés de la Recette.
- **La clé embarquée est la bonne.** Elle est identique à celle de
  `Config/Local.xcconfig`, et un appel direct à `account_state()` avec elle
  répond `42501 permission denied` — réponse normale pour un appelant anonyme,
  et surtout **preuve que la clé authentifie**.
- **Point 8 : acquis, depuis la Recette réelle.** Les six clés semées le matin
  sont dans le cache de l'application, avec leurs textes :
  `licences.title`, `licences.intro`, `licences.menu`, `billing.ios.readOnly`,
  `staff.onWeb.title`, `staff.onWeb.body`. Il reste à voir l'écran des licences
  lui-même (cinq entrées attendues), inaccessible tant que l'aiguillage échoue.

## Le diagnostic, et il tient en deux chemins

`account_state()` n'a que deux façons d'échouer
(`20261111140500_account_state_timezone.sql`) :

| Chemin                             | SQLSTATE                       | Ce que l'application afficherait         |
| ---------------------------------- | ------------------------------ | ---------------------------------------- |
| `auth.uid()` est nul               | `42501` insufficient_privilege | « Vous n'avez pas accès à cet élément. » |
| Aucune ligne dans `public.parents` | `P0002` no_data_found          | **`error.generic`** — rien ne le traduit |

`OverlearnErrorKeys.database(code:)` traite nommément `42501`, `23001`, `23514`
et `22P02` ; **`P0002` ne tombe sous aucun cas** et finit sur `generic`.

L'écran montre `generic`, **pas** le texte de `42501`. La chaîne tient, mais
**elle n'est pas établie, et la différence compte** : elle suppose que l'appel
qui échoue est bien `account_state()`. N'importe quel autre appel tombant sur un
code non traité — ou un décodage qui échoue — donnerait le même `generic`. C'est
un raisonnement par élimination sur un ensemble dont je ne sais pas qu'il est
complet.

Et il y a une raison de douter : `20261106090200_accounts.sql:66` crée le
déclencheur `on_auth_user_created` sur `auth.users`, qui insère la ligne
`public.parents` **à toute création de compte**. Si la Recette porte ce
déclencheur — et ses migrations sont appliquées —, un compte créé là-bas devrait
avoir sa ligne. **Trois hypothèses, donc** : le compte connecté n'est pas celui
qu'on croit ; le déclencheur n'a pas joué ; ou l'appel qui échoue n'est pas
celui-là. On ne corrige rien tant qu'on ne sait pas laquelle.

C'est précisément ce qu'un faux backend ne pouvait pas montrer.

## Les deux défauts que cela révèle

1. **`P0002` n'a pas de texte.** Un compte sans ligne parent est un état réel et
   nommable — « ce compte n'est pas un compte parent » — et l'application dit
   « Quelque chose n'a pas fonctionné ». Ni le parent ni le développeur
   n'apprennent rien. La barrière du lot D ne pouvait pas l'attraper : il ne
   manque aucune clé **citée**, il manque une **correspondance** entre un
   SQLSTATE réel et une clé. C'est la limite de la barrière, et elle est ici
   payée pour de bon.
2. **L'écran d'échec est nu.** Pas de titre, pas de piste, pas de sortie : ni
   déconnexion, ni retour. Un parent bloqué là n'a qu'un bouton qui échoue à
   nouveau. Le commentaire du code dit « un écran vide laisserait croire à un
   compte cassé alors que c'est le réseau » — or ici ce **n'est pas** le réseau,
   et l'écran ne permet pas d'en sortir.

Rien n'est corrigé : les deux sont des décisions de produit, et le brief de I2
n'ouvre pas ce chantier.

## Ce que j'ai d'abord pris pour une clé périmée, et qui est autre chose

J'ai relevé que la clé publiable du **dépôt principal** était refusée en `401`
alors que celle du worktree répond `200`, et j'en ai conclu « deux clés, une
seule encore valable ». **C'est faux, et la vraie raison est plus utile.**

```
dépôt principal : NEXT_PUBLIC_SUPABASE_URL = http://127.0.0.1:54321
worktree        : NEXT_PUBLIC_SUPABASE_URL = https://rpqlcqtzoeqyaajoxlrz.supabase.co
```

Le dépôt principal pointe sur la **base Supabase locale**. Sa clé n'est donc pas
une clé de Recette périmée : c'est la clé **locale**, qui ne vaut évidemment
rien contre le projet distant. Les deux fichiers sont cohérents, chacun avec sa
base.

Ce n'est pas un détail de forme. C'est la cause exacte du défaut de la phase 0 :
le repli français avait été régénéré depuis une base locale et avait emporté
`common.direction` plus quinze `foundations.*` qui n'existent que dans
`supabase/seed.sql`. D'où la règle, déjà écrite en tête de
`scripts/i18n-pull.mjs` et qui tient toujours : **le repli commité se génère
depuis la Recette cloud, et depuis elle seule.**

## Les points qui restent bloqués

2 (consentement), 3 (code parental et `OL001`), 4 (enfant `[QA]`), 5 (`OL002`),
6 (mode enfant), 7 (drapeaux du Trousseau) : **tous derrière l'aiguillage.**
Ils reprendront dès qu'un compte parent sera connecté. Le point 9 (suppression de
compte) attend toujours un compte jetable et un accord explicite.
