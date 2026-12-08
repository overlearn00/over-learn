# I2 — la seconde recette contre la Recette : les gestes à faire

> **Qui tape** : Ibrahima, et lui seul. Aucun agent ne connaît ni ne tape un mot
> de passe. Le compte `ios.recette@test.overlearn.fr` existe toujours sur la
> Recette ; son mot de passe a été changé par Ibrahima, et personne d'autre ne
> le connaît.
>
> **Ce que la session worker a préparé** : le build passe, les sept corrections
> sont en place, les tests sont verts. Rien n'a été lancé contre la Recette.

## Avant de commencer

1. L'application à installer est celle du commit de code de ce lot, construite
   en **Debug** (le journal de diagnostic n'existe qu'en Debug).
2. Ouvrir le journal **avant** de commencer, dans un terminal à côté — il se lit
   aussi après coup, mais l'avoir sous les yeux évite de refaire un parcours
   pour une ligne manquée :

```bash
log stream --predicate 'subsystem == "fr.overlearn.diagnostic"' --info --style compact
```

La couche d'authentification, instrumentée pour ce lot, est la catégorie
`session` :

```bash
log show --last 30m --info --predicate 'subsystem == "fr.overlearn.diagnostic" AND category == "session"' --style compact
```

On y lit, dans l'ordre : `etat-connexion`, `trousseau-ecriture`,
`trousseau-lecture`, `trousseau-effacement`, `jeton`, `etat-deconnexion`.
Jamais un jeton, jamais une adresse, jamais un identifiant de compte : les
valeurs du trousseau sont réduites à un nombre d'octets.

## Les gestes, dans cet ordre

Les sept premiers rejouent les points corrigés. Les suivants reprennent le
parcours complet, parce qu'une correction qui casse autre chose ne se voit
qu'en refaisant tout.

| #   | Geste                                                                                                                | Ce qui doit se passer                                                                                                                                                                       | Vérifie      |
| --- | -------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------ |
| 1   | Se connecter                                                                                                         | L'espace famille s'ouvre                                                                                                                                                                    | —            |
| 2   | Réglages → « Me reconnecter maintenant »                                                                             | **L'écran de connexion revient, tout de suite.** C'est le point qui ne marchait pas.                                                                                                        | C0           |
| 3   | Se reconnecter, aller à la porte du code                                                                             | Le clavier est **numérique**. Aucune bannière « Enregistrer le mot de passe ? ». Aucune touche de remplissage au-dessus du clavier.                                                         | C1, C2       |
| 4   | Toucher le champ de code une seconde fois (après l'avoir validé une fois)                                            | iOS ne propose **rien** à remplir                                                                                                                                                           | C2           |
| 5   | Enfants → ajouter un profil, taper un prénom en minuscules                                                           | La **première lettre passe en majuscule** toute seule                                                                                                                                       | C8           |
| 6   | Modifier un profil, enregistrer, puis naviguer : liste → sommaire → Réglages                                         | « Profil enregistré. » se lit **sur la liste**, puis **disparaît** dès l'écran suivant                                                                                                      | C5           |
| 7   | Dans Réglages, descendre tout en bas et toucher « Supprimer définitivement mon compte » **sans** avoir coché la case | L'écran **remonte** jusqu'au message de refus, qui est lisible                                                                                                                              | C6, C7       |
| 8   | Supprimer le profil du dernier enfant                                                                                | Le profil part **du premier essai**, et un message le dit                                                                                                                                   | C7           |
| 9   | Sur l'écran « Ajouter un premier enfant » qui suit, chercher la sortie                                               | Un bouton **« Espace parent »** est présent en bas. Il mène à la porte du code, puis aux Réglages, à la déconnexion et à la suppression de compte. **C'est l'exigence App Store 5.1.1(v).** | C3           |
| 10  | Recréer un enfant, repasser en mode enfant, revenir                                                                  | Le code est redemandé                                                                                                                                                                       | ADR 0050     |
| 11  | Supprimer le compte (voir ci-dessous)                                                                                | L'écran de connexion revient                                                                                                                                                                | C0, 5.1.1(v) |

## Le geste 11 en détail : la suppression du compte et sa cascade

**Ce qu'il faut noter AVANT**, sinon la vérification est impossible après : dans
le tableau de bord Supabase, onglet **Authentication**, relever l'**UUID** du
compte `ios.recette@test.overlearn.fr`. C'est une lecture d'écran, elle est
autorisée (ADR 0064, « Lecture seule »).

Puis, dans l'application : cocher la case, recopier `SUPPRIMER`, taper le code
parental, confirmer. La base exige en plus une **connexion de moins de cinq
minutes** (OL004) : si le refus tombe, le bouton « Me reconnecter maintenant »
est juste en dessous — et depuis ce lot, il ramène vraiment à la connexion.

L'écran de connexion doit revenir **de lui-même**, sans relancer l'application.

### La vérification de la cascade, par les voies autorisées

ADR 0064 interdit **l'éditeur SQL du tableau de bord**, lectures comprises :
il n'apparaît nulle part ci-dessous. Ce qui reste permis est la lecture REST
avec la clé publiable, sur la session d'Ibrahima — qui est `admin`.

**Lecture 1 — la fonction a tourné, et elle a vu les bons enfants.**
`account_deletion_events` est lisible par un `admin` (politique
`account_deletion_events_admin_read`), et c'est la seule trace qui **survit** à
la suppression : elle ne porte volontairement **aucun identifiant de compte**
(RGPD), seulement l'heure, le nombre d'enfants et l'auteur.

```bash
curl -s "$SUPABASE_URL/rest/v1/account_deletion_events?order=occurred_at.desc&limit=3" \
  -H "apikey: $SUPABASE_PUBLISHABLE_KEY" \
  -H "Authorization: Bearer $JETON_DE_SESSION"
```

Attendu : une ligne neuve, `deleted_by = "parent"`, et `children_count` égal au
nombre de profils que le compte avait.

**Lecture 2 — les profils du compte ont disparu.** Un `admin` lit tous les
profils (politique `children_select_staff`), donc l'absence se mesure :

```bash
curl -s "$SUPABASE_URL/rest/v1/children?parent_id=eq.<UUID-RELEVÉ>&select=id" \
  -H "apikey: $SUPABASE_PUBLISHABLE_KEY" \
  -H "Authorization: Bearer $JETON_DE_SESSION"
```

Attendu : `[]`.

**Lecture 3 — le compte lui-même n'existe plus.** Tenter de se reconnecter avec
l'adresse supprimée : le refus doit être « Adresse ou mot de passe incorrect. »
(`invalid_credentials`), et non un autre message.

### Pourquoi ces trois lectures suffisent, et il faut le dire

Elles ne comptent pas treize tables une par une, et ce n'est pas un raccourci :
la cascade n'est pas un comportement de la fonction, c'est une **contrainte du
schéma**. `delete_account` fait une seule chose, `delete from auth.users`, et
Postgres suit les clés étrangères. Toutes sont déclarées `on delete cascade` :

```
auth.users
└── parents                          (accounts.sql)
    ├── children                     (accounts.sql)
    │   ├── attempt_sessions         (attempts.sql)
    │   ├── attempts                 (attempts.sql)
    │   ├── student_badges           (badges_rules.sql)
    │   ├── reading_progress         (reading_progress.sql)
    │   ├── avatar_messages          (avatar_messages_and_notifications.sql)
    │   └── consents (child_id)      (accounts.sql)
    ├── consents (parent_id)         (accounts.sql)
    ├── app_time_offsets             (app_time.sql)
    ├── parent_pin_attempts          (parent_pin_rate_limit.sql)
    ├── subscriptions                (subscriptions.sql)
    └── notifications                (avatar_messages_and_notifications.sql)
```

Si la lecture 2 rend `[]`, les rangées enfants ont bien été effacées — et une
clé étrangère **interdit** qu'une tentative, un badge ou une progression
référence un enfant qui n'existe plus. Il n'y a donc aucun état où `children`
serait vide et `attempts` encore peuplée : la suppression aurait échoué au lieu
de laisser des orphelins.

Relevé fait en écrivant ce document : **aucune** référence vers `parents`,
`children` ou `auth.users` n'est sans cascade, **sauf** sept colonnes d'auteur
(`created_by`, `changed_by`, `actor_id`) en `on delete set null`, toutes sur des
tables de contenu et d'audit. C'est volontaire — supprimer un membre d'équipe
ne doit pas effacer les exercices qu'il a écrits — et sans effet pour un compte
famille, qui n'écrit aucun contenu.

## Ce qu'il faut noter pendant le parcours

Pour chaque défaut : l'écran, le geste, ce qui était attendu, ce qui s'est
passé, et **la ligne du journal correspondante** s'il y en a une. C'est cette
dernière colonne qui manquait à la troisième tentative de suppression du
8 décembre, et c'est pour elle que la couche d'authentification a été
instrumentée.

Si l'application s'arrête à nouveau sur « Quelque chose n'a pas fonctionné »,
la ligne à chercher est un `ÉCHEC` dans la catégorie `requetes` (elle nomme
l'appel et le code) ou un `jeton issue=absent` dans la catégorie `session` (la
session avait disparu). **Les deux étaient indiscernables jusqu'ici.**
