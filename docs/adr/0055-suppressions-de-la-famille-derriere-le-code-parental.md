# ADR 0055 — Les deux suppressions de la famille passent par une fonction, derrière le code parental

**Date :** 2026-11-29 · **Statut :** accepté · **Phase :** lot 1 du SQL avant le Swift

## Contexte

Deux gestes effacent des données d'enfant sans retour possible : **supprimer un
profil enfant** et **supprimer le compte**. Avant ce lot, ils ne se ressemblaient
pas du tout.

| Geste               | Chemin                            | Gardes                                                               |
| ------------------- | --------------------------------- | -------------------------------------------------------------------- |
| supprimer un profil | `delete from children` par la RLS | la filiation, par la politique `children_owner_all`                  |
| supprimer le compte | `rpc('delete_account')`           | une case cochée, un mot recopié **en TypeScript**, OL004 **en base** |

Trois problèmes, et ils se répondent.

**Le mot de confirmation était comparé dans le client.** Le mot attendu est
pourtant une ligne de `ui_strings` : la base le possède déjà. La comparaison est
sensible à la casse, et cette finesse-là a un prix connu — la recette manuelle
du 11 novembre 2026 a supprimé un compte en tapant « supprimer » en minuscules
pour éprouver le refus. Écrite deux fois (web, puis iOS), elle sera fausse une
fois.

**La lecture d'un profil dépendait d'un filtre recopié à la main.** `children`
porte deux politiques de lecture : `children_owner_all` (ses enfants) et
`children_select_staff` (toute la base, pour l'assistance). Un compte à la fois
famille et équipe remplit la seconde — c'est le cas d'Ibrahima et d'Aïda — et
l'audit de la PR 18 (point 3) a montré où cela mène : un identifiant forgé
installait le mode enfant sur le profil d'un inconnu. Le correctif avait été
d'écrire `.eq('parent_id', userId)` à la main, dans `listChildren`, dans
`selectChildAction`, puis dans la page de progression. Trois recopies, trois
occasions d'en oublier une, et iOS en aurait ajouté trois autres.

**Rien ne demandait le code parental.** Le web protège l'espace parent par un
verrou d'écran (`ol_parent_unlocked`, trente minutes, [ADR
0050](0050-verrou-parental-et-mode-enfant-sur-un-appareil.md)), mais c'est un
état d'**appareil** : la base ne le connaît pas, et [ADR
0012](0012-enfant-actif-cookie-signe.md) dit pourquoi elle ne doit pas le
connaître. Autrement dit, du point de vue du serveur, n'importe quelle session
valide pouvait effacer la progression d'un enfant — y compris celle d'un enfant
qui tient le téléphone de son parent, et c'est exactement la menace que le code
parental existe pour arrêter.

## Décision

**1. Les deux suppressions sont des fonctions SQL, et le code parental est
vérifié dedans.**

```sql
public.delete_child(p_child_id uuid, p_pin text default null)        returns text
public.delete_account(p_parent_id uuid, p_confirmation text default null,
                      p_pin text default null)                       returns text
```

Les deux appellent `public.verify_parent_pin(p_pin)`. Le comptage des échecs
(cinq essais) et le verrou de quinze minutes sont donc **une seule garde**,
partagée par le web, iOS et Android, et un essai raté sur la suppression d'un
profil compte comme un essai raté à la porte du code. C'est voulu : c'est le
même code, la même personne, la même menace.

**2. Un code faux rend un STATUT, il ne lève pas d'exception.**

Les deux fonctions rendent `'ok' | 'wrong_pin' | 'locked'`. La raison est
mécanique et a déjà coûté deux correctifs dans ce projet
(`20261106140200` sur `set_parent_pin`, `20261111140000` sur
`verify_parent_pin`) : **une exception annule la transaction**, donc l'échec que
`verify_parent_pin` vient d'écrire. Le compteur resterait à zéro, le verrou ne
tomberait jamais, et les 10 000 codes seraient essayables. Ce qui doit survivre
à l'appel ne peut pas être suivi d'un `raise`.

Conséquence assumée : **le code faux n'a pas de code d'erreur `OLxxx`**, alors
que la règle du projet en donne un à chaque refus distinct. L'écran réemploie
`pin.gate.wrong` et `error.OL001` — les mêmes phrases qu'à la porte du code,
pour la même situation. Les refus qui n'ont rien à conserver, eux, lèvent
normalement : OL004 (connexion trop ancienne), **OL067** (le profil n'est pas
celui du compte), **OL068** (le mot de confirmation ne correspond pas).

**3. La porte directe se ferme.**

Une garde posée dans une fonction ne vaut que si la fonction est le seul chemin.
Tant qu'un client authentifié peut faire `delete from children` par la RLS, il
supprime un profil sans code — et le code parental n'est alors qu'une formalité
d'écran. Donc :

- `children_owner_all` (`for all`) est découpée en `children_owner_select`,
  `children_owner_insert` et `children_owner_update` ;
- le privilège `DELETE` sur `public.children` est **retiré à `authenticated`**.

Les deux, parce qu'ils ne disent pas la même chose : le privilège ferme la
table, les politiques disent ce qui reste permis. Une politique `for all` qu'on
garderait laisserait croire que la suppression directe est encore prévue.

`delete_child` est donc `SECURITY DEFINER` — la table lui est fermée comme à
tout le monde — avec `set search_path = ''` et des noms qualifiés, et elle
vérifie la filiation dans son corps avant de toucher au code.

**4. La lecture des profils passe par deux fonctions qui filtrent elles-mêmes.**

```sql
public.children_for_device()                returns jsonb  -- [] sans session
public.child_for_device(p_child_id uuid)    returns jsonb  -- null si ce n'est pas le vôtre
```

`SECURITY INVOKER`, avec `where parent_id = auth.uid()` **dans le corps**.
Surtout pas `SECURITY DEFINER` : une fonction privilégiée qui rend un profil
d'enfant est précisément ce qu'on ne veut pas écrire pour contourner un filtre.
La RLS reste la barrière ; la fonction ajoute le filtre que la RLS seule ne
porte pas, **une fois pour les trois clients** au lieu de trois recopies par
client.

**5. Le chemin équipe n'est pas soumis au code parental.**

Un administrateur n'a pas le code parental de la famille qu'il supprime — c'est
tout l'intérêt d'un code parental. `delete_account` ne vérifie donc le code que
lorsque l'appelant est le parent lui-même (`auth.uid() = p_parent_id`). Il reste
soumis au **mot de confirmation**, qui est une garde contre le geste accidentel
et vaut pour lui aussi, et sa suppression reste tracée (`deleted_by = 'admin'`).

Un compte qui n'a **aucun** code défini reçoit `'ok'` de `verify_parent_pin`, et
la suppression passe. Ce n'est pas un trou : un compte qui possède un enfant a
forcément un code, puisque le trigger `children_require_onboarding` refuse la
création d'un profil sans lui (OL006). Un compte sans code est un compte sans
enfant, donc sans progression à protéger.

## Conséquences

- Le web perd trois filtres `parent_id` écrits à la main et son `delete` direct
  sur `children`. iOS n'aura jamais à les écrire.
- Les deux formulaires de suppression gagnent un champ de code parental, avec
  les clés `ui_strings` de la porte du code (`onboarding.pin.field`,
  `pin.gate.wrong`, `error.OL001`) — aucun libellé neuf pour dire une chose
  déjà dite.
- La comparaison du mot côté client **reste**, en confort : elle affiche le
  refus sans aller-retour. Le refus qui compte est OL068, et il vient de la
  base.
- L'écran nomme désormais le mot attendu par un trou
  (`settings.delete.step2Word`, `{word}`) et non dans sa phrase. Sans cela, un
  parent dont la langue d'affichage diffère de celle de son compte lisait
  « saisissez SUPPRIMER » alors que la base attendait `DELETE` : la langue
  d'affichage vient du cookie, le mot attendu de `parents.locale`.
- Les états d'appareil (enfant actif, verrou parental, marqueur mode enfant)
  **ne bougent pas** : ils restent dans les cookies signés du client, ADR 0012
  et ADR 0050. Les effets de bord de `deleteChildAction` (effacer l'enfant actif
  si c'était lui) restent donc côté web.

## Ce qui a été écarté

**Un code d'erreur `OLxxx` pour le code faux.** Il annulerait le comptage. Voir
décision 2.

**Garder le DELETE direct et se contenter de la fonction.** Deux chemins pour le
même geste, dont un sans code parental : la garde n'aurait existé que dans
l'écran qui veut bien la demander.

**Mettre le verrou parental en base pour que `delete_child` le vérifie.** Ce
serait défaire l'ADR 0012 : la tablette du salon et le téléphone du parent n'ont
pas la même porte ouverte, et la base ne peut pas savoir qui tient l'appareil.
Le code parental, lui, est une donnée de compte : c'est pour cela qu'il peut
servir de garde partagée.

**Accepter le mot de confirmation dans n'importe quelle langue active.** Plus
confortable, mais le mot cesse alors d'être un geste précis : on accepterait
`DELETE` d'un parent français qui n'a jamais vu ce mot à l'écran.
