# ADR 0028 — Journal d'audit, et ce que l'assistance peut voir

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** 3c

## Contexte

Depuis la phase 3a, Aïda publie, archive, règle et corrige des textes. Rien ne
gardait qui avait fait quoi.

Tant qu'une seule personne travaille, cela ne se voit pas. Dès qu'elles sont
deux, « qui a dépublié cet exercice ? » devient une question sans réponse — et
la seule façon d'y répondre après coup, c'est d'avoir commencé à écrire avant.

En parallèle, le rôle `support` existait depuis la phase 0 et ne servait à
rien : il pouvait lire `parents` et `children`, mais aucun écran ne lui disait
où chercher. Un parent qui écrit « mon abonnement ne marche pas » restait sans
réponse.

## Décision

### Le journal est écrit par des triggers, pas par les écrans

`admin_audit_log`, alimentée par des triggers `AFTER` sur les changements de
statut du contenu, les modifications de réglage, les rôles d'équipe et les
publications de textes légaux.

Pourquoi des triggers et non des appels depuis les actions serveur : un appel
qu'on peut oublier sera oublié. Et surtout, iOS et Android écriront dans les
mêmes tables — une trace posée côté web ne couvrirait qu'un client sur trois.

`AFTER` et non `BEFORE` : un journal qui enregistrerait des tentatives refusées
mélangerait ce qui s'est passé avec ce que quelqu'un a essayé.

Un trigger ne s'arme que si la valeur a vraiment changé
(`when (old.value is distinct from new.value)`). Sans cela, un
ré-enregistrement identique remplirait le journal de non-événements, et un
journal qu'on ne lit plus ne sert à rien.

### Aucune donnée personnelle dans le journal

On y écrit des statuts, des clés de réglage, des rôles. Pas de prénoms
d'enfants, pas d'adresses, pas de contenus.

**Une exception, et elle est volontaire** : la consultation d'un dossier
famille inscrit l'identifiant du compte consulté. Savoir qui a regardé quel
dossier est précisément ce qu'on veut pouvoir vérifier quand il s'agit de
familles.

### Le journal ne se modifie pas

Lecture `admin` seule, et **aucune** écriture cliente : ni `insert`, ni
`update`, ni `delete`, même pour un administrateur. Un journal qu'on peut
réécrire n'est pas un journal. Trois tests pgTAP tentent les trois.

Conservation réglable (`admin_audit_keep_days`, 365 jours par défaut, minimum
90), purgée chaque nuit par `pg_cron`. En dessous de 90 jours, une enquête sur
un incident ancien devient impossible.

### On nomme par adresse, et seulement un compte qui existe

`grant_staff_role(email, role)` cherche le compte par adresse et lève `OL040`
s'il n'existe pas. **On ne crée pas de compte à la place de quelqu'un** : il
faudrait choisir son mot de passe, donc le connaître. La personne s'inscrit,
puis reçoit un rôle.

Le garde-fou du dernier administrateur (phase 0) continue de s'appliquer :
`revoke_staff_role` ne le contourne pas, et son refus (`23001`) est traduit en
une phrase utile plutôt qu'en « quelque chose n'a pas fonctionné ».

### Ce que l'assistance voit, et ce qu'elle ne voit pas

`find_family(email)` rend l'**état** du compte : consentement à jour,
abonnement, prénoms et niveaux des enfants. C'est ce qu'il faut pour répondre à
« mon abonnement ne marche pas » ou « mon enfant ne voit pas ses exercices ».

Elle ne rend **pas** le travail de l'enfant : ni ses réponses, ni ses
tentatives, ni ses messages, ni son avatar. Et ce n'est pas l'écran qui le
décide — la fonction ne les rend pas, donc même une erreur d'affichage ne
pourrait pas les faire apparaître.

Recherche par adresse **exacte**. Par fragment, elle laisserait parcourir la
base des clients, ce qui n'est pas de l'assistance.

> **Un piège trouvé par un test de bout en bout.** `find_family` écrit (elle
> inscrit la consultation). Déclarée `stable`, PostgREST l'expose en `GET` et
> l'exécute dans une transaction en **lecture seule** : l'insertion échouait,
> la fonction rendait une erreur, et l'écran affichait « aucun compte avec
> cette adresse » sur un compte qui existe. En SQL direct, la même fonction
> marchait. Elle est désormais `volatile`, ce qui est la vérité.

## Conséquences

- La validation des réglages a été factorisée au passage : trois phases de
  suite avaient recopié `app_settings_validate` en entier pour y ajouter une
  clé. Elle lit maintenant les bornes dans la colonne `editor`, déjà publiée en
  phase 3b et non modifiable par un client. Une clé sans description est
  refusée — ce qui était déjà la règle, mais n'était vérifié nulle part.
- Un trigger d'audit ne peut pas écrire `new.slug` sur une table qui n'a pas
  cette colonne : PL/pgSQL résout les deux branches d'un `case` sur un record.
  Le trigger passe par `to_jsonb(new)`, qui rend `NULL` sans se plaindre.
- Le rôle `tutor` reste proposé dans l'écran d'équipe mais ne donne accès à
  rien : il attend la phase des tuteurs. Mieux vaut qu'il soit visible et
  inerte que caché et oublié.
