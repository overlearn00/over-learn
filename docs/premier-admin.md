# Nommer le premier administrateur

Procédure **à faire une seule fois par base**, à la main, par le propriétaire du
projet. Elle n'a pas sa place dans une migration, et encore moins dans
l'application.

## Pourquoi elle existe

`grant_staff_role` refuse de nommer qui que ce soit si l'appelant n'est pas déjà
administrateur :

```sql
if not public.is_staff(array['admin']::public.staff_role[]) then
  raise exception 'Seule l''administration nomme un membre de l''équipe.';
end if;
```

C'est voulu : sans cette garde, n'importe quel parent connecté se nommerait
administrateur et lirait le travail des enfants des autres familles.

Mais sur une base neuve, **personne n'est administrateur**. Il faut donc un
premier geste qui vient d'ailleurs que de l'application : une écriture directe,
faite par quelqu'un qui a déjà les clés de la base.

## Pourquoi ce n'est pas une migration

Une migration s'applique sur toutes les bases, y compris celles des
développeurs et celle de la CI. Y inscrire une adresse reviendrait à :

- écrire une adresse personnelle dans le dépôt, donc dans l'historique Git ;
- donner l'administration à cette personne sur **toute** base où les migrations
  tournent, y compris une base de test montée par quelqu'un d'autre ;
- rendre le geste invisible : plus personne ne saurait quand ni par qui le
  premier administrateur a été nommé.

C'est une opération d'exploitation, pas une évolution du schéma.

---

## Étape 1 — la personne doit avoir un compte

`staff_members.user_id` référence `auth.users`. On ne nomme pas quelqu'un qui
n'existe pas : la fonction le dit elle-même, « la personne doit d'abord
s'inscrire ».

**En local** : s'inscrire normalement sur <http://localhost:3000/inscription>,
puis confirmer l'adresse depuis Mailpit (<http://127.0.0.1:54324>), la boîte de
test du stack local. Aucun courriel ne part à l'extérieur.

> Attention : `supabase db reset` rejoue le jeu de données et **efface les
> comptes créés à la main**. En local, le compte `admin@overlearn.test` /
> `demo-admin` est déjà administrateur par le seed : c'est lui qu'il faut
> utiliser au quotidien. Nommer son adresse personnelle en local n'a de sens
> que pour éprouver cette procédure avant de la jouer en production.

**En production** : les inscriptions sont **fermées** tant que les textes
juridiques ne sont pas relus. Deux chemins, dans cet ordre de préférence :

1. **Créer le compte depuis le tableau de bord Supabase** :
   Authentication → Users → _Add user_ → _Create new user_, avec
   « Auto Confirm User » coché. Rien n'est envoyé, et les inscriptions restent
   fermées.
2. Rouvrir les inscriptions le temps de s'inscrire, puis **les refermer
   immédiatement**. À éviter : la fenêtre est ouverte pour tout le monde.

> Un compte créé ainsi est un compte parent ordinaire : le trigger
> `handle_new_user` lui crée sa ligne dans `public.parents`. C'est normal, et
> cela ne gêne rien — un membre de l'équipe peut avoir ses propres enfants sur
> le produit.

## Étape 2 — vérifier que le compte existe

Dans le **SQL Editor** de Supabase (production) ou avec `psql` (local) :

```sql
select id, email, email_confirmed_at
  from auth.users
 where lower(email) = lower('ADRESSE@EXEMPLE.FR');
```

Une ligne, avec `email_confirmed_at` renseigné. Si la colonne est vide, le
compte existe mais l'adresse n'est pas confirmée : la connexion échouera.

## Étape 3 — nommer l'administrateur

```sql
-- NOMMER LE PREMIER ADMINISTRATEUR. À exécuter UNE SEULE FOIS, par le
-- propriétaire du projet. Remplacer l'adresse, et rien d'autre.
do $$
declare
  v_email text := 'ADRESSE@EXEMPLE.FR';
  v_user_id uuid;
begin
  select u.id into v_user_id
    from auth.users as u
   where lower(u.email) = lower(btrim(v_email))
   limit 1;

  if v_user_id is null then
    raise exception 'Aucun compte avec l''adresse %. Créer le compte avant de le nommer.', v_email;
  end if;

  insert into public.staff_members (user_id, role)
  values (v_user_id, 'admin')
  on conflict (user_id) do update set role = excluded.role;

  raise notice 'Administrateur nommé : % (%)', v_email, v_user_id;
end;
$$;
```

Le bloc **échoue bruyamment** si l'adresse n'existe pas, plutôt que de ne rien
faire en silence. Et il est rejouable : relancé, il ne crée pas de doublon.

## Étape 4 — contrôler

```sql
select s.role, u.email, s.created_at
  from public.staff_members as s
  join auth.users as u on u.id = s.user_id
 order by s.created_at;
```

## Étape 5 — inscrire le second facteur, tout de suite

L'administration est **fermée tant que le second facteur n'est pas inscrit** :
`requireStaff` renvoie vers l'écran de sécurité, et la base refuse tout à une
session en `aal1`.

1. Se connecter, puis ouvrir **`/admin/securite`** — c'est le seul écran de
   l'administration qui s'ouvre à une session sans second facteur, puisque
   c'est lui qui la fait passer en `aal2`.
2. « Inscrire un second facteur ». Une clé d'une trentaine de caractères
   s'affiche **une seule fois**. Dans l'application d'authentification, choisir
   **« saisir une clé »** plutôt que « scanner un code », et la recopier.
3. Entrer le code à six chiffres, confirmer.
4. **Inscrire une seconde clé, sur un autre appareil.** C'est le seul moyen de
   récupération : avec une clé unique, un appareil perdu ferme l'administration
   à son titulaire — et s'il est le dernier administrateur, à tout le monde.
   Deux clés au maximum, parce que chacune est une porte d'entrée de plus.

> **Prérequis côté projet** : TOTP doit être activé dans
> Authentication → Multi-Factor. Sans lui, l'inscription d'un facteur échoue et
> l'administration reste fermée à tout le monde.

Si les deux clés sont perdues :
[`docs/recuperation-second-facteur.md`](recuperation-second-facteur.md).

### Deux pièges rencontrés en déroulant cette procédure

- **Le lien de réinitialisation ne vaut que dans le navigateur qui l'a
  demandé.** Le jeton est en `pkce_` : le vérificateur reste côté navigateur.
  Ouvert ailleurs, le lien répond « Ce lien n'est plus valable », ce qui
  ressemble à une expiration sans en être une. Demander le lien depuis le
  navigateur où l'on va cliquer.
- **Après la première connexion, l'application demande le consentement
  parental** (`/bienvenue`), parce qu'un membre de l'équipe a aussi un compte
  parent. `/admin` n'en a pas besoin et s'ouvre sans ; c'est `/espace-parent`
  qui le redemandera. C'est un acte juridique horodaté : il se coche par son
  titulaire, pas par un tiers.

## Étape 6 — nommer les suivants depuis l'application

**Cette procédure ne resservira pas.** Une fois le premier administrateur en
place, l'équipe se gère depuis **`/admin/equipe`** :

- saisir une adresse, choisir un rôle, **inviter**. La personne reçoit un lien,
  pose son mot de passe, puis arrive sur `/admin/securite` pour inscrire son
  second facteur. Son mot de passe ne nous regarde pas, et les inscriptions
  publiques peuvent rester fermées ;
- une adresse qui a **déjà** un compte (une famille, un ancien membre) ne reçoit
  aucun courriel : elle reçoit seulement son rôle ;
- l'invitation part du serveur de courriel du projet Supabase. Tant que le SMTP
  dédié n'est pas branché, la limite est de quelques messages par heure :
  `docs/environnements.md` explique comment poser Brevo ;
- `admin` : tout, y compris nommer et retirer des membres ;
- `editor` : le contenu — textes, leçons, exercices, thèmes, matières, images,
  import, textes d'interface. **C'est le rôle d'Aïda** ;
- `tutor` : réservé à la V2, aucun droit aujourd'hui ;
- `support` : assistance, sans écriture sur le contenu.

Chaque nomination et chaque retrait sont inscrits dans le journal d'audit
(`/admin/journal`), avec l'auteur et la date. Une écriture SQL directe, elle,
n'y figure pas — c'est une raison de plus de n'y recourir qu'une fois.

## Ce que la base refuse, et c'est voulu

- **Retirer le dernier administrateur** : `prevent_last_admin_removal` lève une
  erreur. Un dernier administrateur doit nommer son successeur avant de se
  retirer.
- **Se nommer soi-même** depuis l'application : `grant_staff_role` exige d'être
  déjà administrateur.
- **Lire la table `staff_members`** : un membre ne voit que sa propre ligne
  (`staff_select_self`) ; seul un administrateur voit toute l'équipe.
