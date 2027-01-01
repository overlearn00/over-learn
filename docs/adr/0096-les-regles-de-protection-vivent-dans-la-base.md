# ADR 0096 — Les règles de protection vivent dans la base, et un lien dit quel compte il ouvre

**Date :** 2026-12-31 · **Statut :** accepté
**Phase :** audit complet, lot sécurité ([plan](../plan-audit-complet.md))

## Contexte

Le site, l'iPhone et Android parlent à la même base, et son API répond à toute personne
connectée. Une règle n'a donc de valeur que si la base elle-même l'applique. L'audit a
repris une à une les promesses du produit pour que chacune soit tenue par Postgres.

Migration : `20261231120000_rules_held_by_the_database.sql`. Elle ne modifie et
n'efface aucune ligne existante. Preuves : `supabase/tests/X1_rules_held_by_database.sql`,
qui tente chaque accès interdit et rejoue chaque usage légitime.

## Décision

### 1. Un contenu ne se supprime pas à la main, et sa clé ne change jamais

`delete_content` refuse un contenu sur lequel un enfant a travaillé, et inscrit le geste au
journal. Le droit de suppression directe disparaît donc des dix tables de contenu et de
référentiel, et leurs politiques ne couvrent plus que lire, ajouter et modifier.

`delete_content` connaît cinq types : exercice, texte, leçon, question fréquente, formule.
Le reste ne se supprime pas : badges, thèmes et pièces d'avatar s'archivent ; matières,
niveaux et langues se désactivent ; un texte d'interface se corrige. Les images (`media`)
gardent leur règle : les écrans d'administration s'en servent, et leur suppression est
déjà bornée. Les textes et leçons qui montraient l'image la perdent, sans disparaître.

**La clé d'une ligne est fixée à sa création** (`OL074`), pour tous les rôles, sur ces dix
tables et sur les questions fréquentes, les formules, les images et les textes légaux.
Plusieurs clés étrangères suivent un renommage en cascade, et d'autres données désignent
une ligne par sa clé sans que la base le sache. Un déclencheur plutôt qu'un retrait de
droit : les applications enregistrent un texte en renvoyant sa clé inchangée, ce qui
demande le droit de l'écrire. Un renommage nécessaire passe par une migration, qui suspend
le déclencheur en le disant.

**Le mot qui confirme la suppression d'un compte** reste modifiable, mais doit pouvoir être
recopié : de 3 à 40 lettres ou chiffres (`OL075`). `delete_account` refuse un mot plus
court ; mal choisi, il fermerait la suppression à tous les parents.

Même tri pour l'équipe, les réglages et les décalages d'horloge : la lecture reste, et
la modification d'un réglage aussi ; le reste passe par les fonctions existantes.

### 2. Un texte légal en vigueur ne bouge plus

Des consentements le désignent (ADR 0027). Dès que sa date de publication est passée, la
ligne entière est figée et ne se supprime plus, pour tous les rôles, clé de service
comprise.

**Un brouillon et une publication programmée restent gérables** : tant qu'une version
n'est pas entrée en vigueur, personne n'a pu l'accepter. On peut la corriger, la
reprogrammer, l'annuler ou la supprimer. Une version naît brouillon, et une date de
publication ne s'écrit pas au passé.

### 3. Un consentement s'écrit par `record_consent`

La fonction fixe la date et n'accepte que les versions en vigueur. L'écriture directe
est fermée.

### 4. Cinq essais, même simultanés

Vérifier un code parental, c'est lire un compteur puis l'écrire. La ligne du parent est
verrouillée avant la lecture : les essais passent l'un après l'autre. La règle vaut pour
la vérification, le changement de code, la suppression d'un profil et celle du compte.

pgTAP travaille dans une seule connexion et ne peut pas le prouver. La preuve est
`scripts/preuve-code-parental-simultane.mjs` : deux cents appels en parallèle, cinq
codes comparés. Elle refuse toute adresse qui n'est pas locale.

### 5. Ce qu'un parent écrit est borné

- un profil naît avec un prénom et un niveau ; l'avatar passe par `set_child_avatar`,
  qui vérifie les pièces ;
- prénom : 60 caractères ; nom affiché : 100 ; résultat d'une série : 2 000. Au-delà,
  `OL073`, avec sa phrase ;
- préférences de notification : les deux interrupteurs connus, et rien d'autre.

Un déclencheur plutôt qu'une contrainte : il ne regarde que les valeurs nouvelles. Un nom
ancien trop long n'empêche ni la migration de passer, ni ce parent de changer de langue.

### 6. Une réponse porte sur une question qui existe

Un exercice contient une question : son numéro est zéro. Tout autre numéro est refusé
(`OL012`). Le jour où un exercice en aura plusieurs, c'est cette ligne qui changera.

### 7. Le contenu demande un compte

Décision d'Ibrahima. Exercices, textes, leçons, badges, thèmes, pièces d'avatar et images
ne se lisent plus sans compte.

Restent publics : textes d'interface, langues, textes légaux, réglages, formules,
questions fréquentes, matières et niveaux. C'est ce que lisent l'accueil, la
démonstration, l'inscription et les écrans des deux applications avant la connexion. **Une
seule image** reste visible : celle que l'administration a choisie pour l'accueil.

### 8. Un lien reçu dit quel compte il ouvre

Un lien vérifié prouve l'accès à une boîte, pas que la personne qui le suit est celle à
qui ce compte appartient. `/auth/callback` n'entre sans question que dans deux cas : le
compte est déjà celui qui est ouvert, ou c'est un lien `code` — qui ne s'échange que dans
le navigateur qui l'a demandé — et aucun autre compte n'est ouvert.

Sinon `/auth/confirmer` montre l'adresse du compte, et prévient si un autre sera fermé.
**Rien n'est posé ni remplacé avant « Continuer »** ; « Annuler » laisse l'appareil
comme il était et ferme la session que le lien avait ouverte. Le lien, lui, a servi dès son
ouverture : l'écran le dit et propose d'en recevoir un nouveau. Rouvert pendant que la
question attend, le même lien ramène à la question.

Entre les deux, ce que le lien ouvre attend dans `ol_pending_link` : signé, invisible aux
scripts, envoyé aux seules adresses sous `/auth`, dix minutes. Ni l'adresse ni la page ne
portent de jeton. L'accord vaut pour l'adresse affichée : un second lien suivi dans un
autre onglet redemande.

Le prix est un appui de plus sur les liens de réinitialisation et d'invitation suivis sur
un appareil sans session. La confirmation d'une inscription, dans le même navigateur, n'en
demande pas.

### 9. Le second facteur passe avant le nouveau mot de passe

Le serveur d'authentification refuse le changement de mot de passe d'un compte qui a un
second facteur tant que celui-ci n'est pas présenté. `/nouveau-mot-de-passe` demande donc
le code d'abord, puis le mot de passe. L'action revérifie. Les réglages de l'espace parent
suivent la même règle.

## Conséquences

- Les applications déjà installées ne se servent d'aucun des droits retirés : la
  vérification a porté sur le code du site, de l'iPhone et d'Android.
- La recette Android lit les niveaux avec la clé de service qu'elle emploie déjà.
- Un nouveau besoin public (une image, un extrait) se décide ici, puis s'ouvre colonne
  par colonne. Il ne suffit plus de publier.
- L'écran des mentions légales montre encore une version programmée en lecture seule,
  alors que la base permet de la reprendre.
