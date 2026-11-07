# ADR 0029 — Le second facteur est obligatoire pour l'équipe

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** 3d

## Contexte

Un compte d'équipe donne accès au contenu que lisent des enfants, aux réglages
du produit, aux adresses des familles et au droit de nommer d'autres membres.
Jusqu'ici, un mot de passe suffisait à tout cela.

Un mot de passe réutilisé ailleurs et retrouvé dans une fuite ouvrait donc
l'administration d'un produit pour mineurs. Ce n'est pas un risque théorique :
c'est le scénario le plus courant.

## Décision

### `is_staff()` exige `aal2`

```sql
select public.auth_assurance_level() = 'aal2'
   and exists (select 1 from public.staff_members …)
```

Une seule fonction modifiée, et la portée est totale : toutes les politiques
RLS d'écriture du contenu, toutes les fonctions d'administration et tous les
écrans passent par elle. **Un membre d'équipe connecté avec son seul mot de
passe est traité exactement comme un parent** — aucun brouillon visible, aucune
écriture, aucun écran d'administration.

C'est ce qui rend la mesure crédible. Une vérification écrite dans chaque écran
aurait eu autant de trous que d'écrans, et iOS et Android auraient dû la
réécrire.

Un jeton **sans** `aal` est traité comme `aal1` : une valeur manquante ne doit
jamais ouvrir une porte.

### Ce qui reste au premier facteur, et pourquoi

`current_staff_role()` ne vérifie pas le niveau. Sans cela, l'application ne
saurait pas qu'elle a affaire à un membre d'équipe et le renverrait vers son
espace parent — sans jamais lui proposer d'inscrire son facteur. Cette fonction
ne donne aucun droit : elle rend à la personne son propre rôle, qu'elle connaît.

`account_state()` rapporte en plus `aal`, `staff_needs_mfa` et
`has_mfa_factor`, pour que l'écran choisisse entre « inscrivez un facteur » et
« entrez votre code ».

### L'écran de sécurité écrit, et c'est assumé

La clé secrète d'un facteur n'est renvoyée **qu'une fois**, dans la réponse à
`enroll()`. Une action serveur se termine par une redirection : elle ne peut
donc pas l'afficher, et la faire voyager par l'adresse l'inscrirait dans
l'historique du navigateur et dans les journaux du serveur.

C'est donc la page `/admin/securite?nouveau=1` qui appelle `enroll()` et rend
la clé dans le même souffle. Une page qui écrit est inhabituel ; ici c'est la
seule façon de ne pas faire circuler un secret.

La clé est montrée **en texte**, pas en code à photographier : un QR venu du
serveur d'authentification serait du balisage SVG injecté dans la page, et une
clé de trente-deux caractères se recopie.

### Retirer un facteur exige de l'avoir présenté

`unenrollFactorAction` refuse si la session n'est pas déjà en `aal2`. Sans
cela, un mot de passe volé suffirait à désactiver la protection qu'il est
censé ne pas pouvoir franchir.

## Conséquences

- **Tous les tests pgTAP ont changé.** Les sessions de test ne portaient que
  `sub` et `role` : elles décrivaient donc une session à mot de passe seul, et
  tous les tests d'équipe tombaient. Chaque claim porte maintenant
  `'aal', 'aal2'`, ce qui est le niveau réel d'une session d'équipe.
- **Les tests de bout en bout inscrivent un vrai facteur.** `staffSignIn` lit
  la clé sur l'écran d'inscription et calcule le code TOTP (RFC 6238, vingt
  lignes, sans dépendance). Ce n'est pas un détour de test : c'est le parcours
  réel. Quand la clé d'une exécution précédente n'est plus connue, les facteurs
  du compte de démonstration sont effacés avec la clé de service — comme un
  vrai membre d'équipe qui a perdu son téléphone n'a d'autre recours que d'en
  inscrire un nouveau.
- `auth_assurance_level()` et `has_verified_mfa_factor()` n'ont **aucun**
  privilège client : la liste blanche des fonctions ouvertes à `anon` est vide
  depuis la phase 0, et un test le vérifie.
- TOTP doit être activé dans `supabase/config.toml` (`enroll_enabled`,
  `verify_enabled`). Sans ces drapeaux, personne ne peut inscrire de facteur et
  l'administration est fermée à tous — y compris au dernier administrateur.
