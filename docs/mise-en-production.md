# Ouvrir Over'Learn aux familles

Ce fichier dit, dans l'ordre, ce qu'Ibrahima fait pour qu'Over'Learn accueille
de vraies familles. Il est écrit pour être suivi un soir de fatigue, sans rien
connaître du lot qui l'a produit. Chaque étape dit **ce qu'on voit quand elle a
marché** : si ce n'est pas ce qui s'affiche, ne pas continuer — l'étape suivante
échouerait plus loin, avec un message qui ne parlerait plus de la vraie cause.

> **Ce document a été entièrement réécrit le 2026-12-22.** Jusque-là, il
> décrivait la **création d'un second projet** Supabase et Vercel. Ce n'est plus
> ce qui va se passer : décision d'Ibrahima, il n'y a **qu'une base**, et c'est
> celle d'aujourd'hui qui portera les familles
> ([ADR 0091](adr/0091-une-seule-base-assumee.md)). Un document faux sur une
> mise en ligne est pire que pas de document : l'ancienne version a donc
> disparu, elle n'a pas été complétée.

---

## La phrase à ne pas oublier

**Il n'y a qu'un projet Supabase et qu'un projet Vercel, et les deux cibles de
`.github/cibles.json` les désignent tous les deux.** Donc, dès qu'une famille
est inscrite :

> **TOUTE FUSION DANS `main` APPLIQUE SES MIGRATIONS ET DÉPLOIE SON CODE CHEZ
> LES FAMILLES.**

Il n'existe aucune base de répétition. Ce qui reste comme barrières : la revue
de la pull request, les tests pgTAP joués sur une base locale neuve avant la
fusion, et le refus de `migrate` quand l'environnement GitHub et la table des
cibles ne s'accordent pas. Ce sont des barrières réelles ; aucune n'est une
répétition générale.

Ce document ne discute pas cette décision : elle a été prise en connaissance de
cause, faute de budget, et l'ADR 0091 dit ce qu'elle coûte.

---

## Ce qui est déjà en place, et qu'il n'y a pas à refaire

- `.github/cibles.json` déclare **les deux cibles en entier**, toutes deux sur
  `rpqlcqtzoeqyaajoxlrz` et sur le projet Vercel `over-learn` (lot P2). La
  production est donc **déployable** : ce n'est plus ce vide-là qui la tient
  fermée, c'est l'absence d'environnement GitHub, à l'étape 3 ci-dessous.
- Le groupe de concurrence de `deploy.yml` est une **constante** : une seule
  base, un seul couloir. Deux exécutions ne peuvent pas migrer en même temps.
- `migrate` et `fumee` comparent la référence que leur rend l'environnement
  GitHub à celle que déclare la table, et **s'arrêtent avant d'écrire** si elles
  diffèrent ([ADR 0089](adr/0089-la-cible-du-deploiement-est-nommee-et-verifiee.md)).
- Le compte éphémère de `fumee` ne peut plus entrer en collision avec celui
  d'une vraie famille, et rien n'est supprimé sans que la fiche du compte ait
  été relue (lot P2, [ecrivains-automatiques.md](ecrivains-automatiques.md)).
- Le script de sauvegarde existe, avec son test
  ([sauvegarde.md](sauvegarde.md)).
- Un travail quotidien lit la base pour qu'un projet gratuit ne soit pas mis en
  pause (`.github/workflows/maintien-base.yml`).

**Ce qui n'est pas en place** : les environnements GitHub `production` et
`production-depart`, la variable de la clé publiable, l'entrée du Trousseau et
l'agent `launchd` de la sauvegarde, et les réglages du tableau de bord
Supabase. Tout cela se fait à la main, par Ibrahima — aucun agent ne crée quoi
que ce soit chez un tiers, aucun n'installe de `launchd`, et aucun ne voit, ne
tape ni ne stocke un mot de passe.

---

## Les deux familles de secrets, et pourquoi la distinction compte encore

| Secret                  | Où il vit                       | Ce qu'il désigne          |
| ----------------------- | ------------------------------- | ------------------------- |
| `SUPABASE_PROJECT_REF`  | **l'environnement** de la cible | une **cible**             |
| `SUPABASE_DB_PASSWORD`  | **l'environnement** de la cible | une **cible**             |
| `VERCEL_PROJECT_ID`     | **l'environnement** de la cible | une **cible**             |
| `SUPABASE_ACCESS_TOKEN` | le **dépôt**                    | un **compte** (le tien)   |
| `VERCEL_TOKEN`          | le **dépôt**                    | un **compte** (le tien)   |
| `VERCEL_ORG_ID`         | le **dépôt**                    | l'**organisation** Vercel |

Les deux cibles visant la même base, **les trois secrets de cible auront la même
valeur dans les deux environnements**. On pourrait croire la distinction devenue
inutile : c'est l'inverse. **GitHub ne proteste pas si un secret manque dans un
environnement — il rend celui du dépôt.** C'est l'accord entre le secret et la
table, vérifié à chaque exécution, qui attrape un environnement mal rempli. Le
jour où une seconde base existera, ce sera la seule chose qui empêchera de
migrer l'une en croyant migrer l'autre.

---

## Étape 1 — Ranger les trois secrets de cible dans l'environnement `recette`

Si ce n'est pas déjà fait (lot P1). C'est le même geste que pour la production,
mais sur une cible déployée des dizaines de fois : c'est donc celui dont on voit
tout de suite s'il a marché.

GitHub → dépôt `overlearn00/over-learn` → **Settings** → **Environments** →
**recette** → _Environment secrets_ → **Add secret**, trois fois :

| Secret                 | Où reprendre la valeur                                                                                                                                                                          |
| ---------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `SUPABASE_PROJECT_REF` | `rpqlcqtzoeqyaajoxlrz` — ce n'est pas un secret : c'est dans l'URL du projet et dans `.github/cibles.json`.                                                                                     |
| `SUPABASE_DB_PASSWORD` | Le mot de passe de la base. Perdu : Project Settings → Database → _Reset database password_ — ce qui **invalide les chaînes de connexion en cours**, y compris celle de la sauvegarde nocturne. |
| `VERCEL_PROJECT_ID`    | Vercel → projet `over-learn` → Settings → General → _Project ID_.                                                                                                                               |

Puis **supprimer les trois secrets du même nom au niveau du dépôt**. Garder les
trois autres. Aucun autre workflow ne lit les trois premiers — vérifié le
2026-12-22 : `captures-android.yml` ne lit que `SUPABASE_ACCESS_TOKEN`,
`maintien-base.yml` ne lit aucun secret, et `ci.yml` non plus.

Il n'y a **rien à créer pour `recette-depart`** : GitHub crée tout seul un
environnement nommé dans un workflow et qui n'existe pas, sans aucune règle de
protection — ce qui est exactement ce qu'on veut pour la recette. **Ne rien y
ajouter.**

> **Réussi quand** : un _Run workflow_ → cible **recette** passe, le job `cible`
> annonce « Cible : Recette (recette) — … projet Supabase
> rpqlcqtzoeqyaajoxlrz », et `migrate` affiche « Cible « recette » : la
> référence de l'environnement et celle de la table s'accordent. »

**Si `migrate` échoue** sur « Aucun SUPABASE_PROJECT_REF pour « recette » » : le
secret a été retiré du dépôt sans être posé dans l'environnement. Rien n'a été
migré.

---

## Étape 2 — Créer l'environnement d'approbation `production-depart`

C'est **le seul endroit qui porte l'approbation humaine**.

Settings → **Environments** → **New environment** → nom exact
**`production-depart`** → **Configure** → cocher **Required reviewers** →
t'ajouter toi-même → **Save protection rules**.

Ne **rien** mettre d'autre dedans : aucun secret, aucune variable.

**Pourquoi un environnement séparé de `production`.** GitHub demande
l'approbation à **chaque** job qui nomme un environnement protégé. Si la
protection vivait sur `production` — celui qui porte les secrets, et que
`migrate`, `deploy` et `fumee` doivent nommer pour les lire —, il faudrait
approuver trois fois, et il serait possible d'approuver `migrate` puis de
s'arrêter : **base migrée, application pas déployée**. La décision se prend donc
une fois, et elle ouvre toute la chaîne.

> **Réussi quand** : la liste des environnements montre `production-depart` avec
> « 1 reviewer », et aucun secret.

---

## Étape 3 — Créer l'environnement `production` et y poser les trois secrets

Settings → **Environments** → **New environment** → nom exact **`production`** →
**Configure**. **Aucune règle de protection ici** : c'est `production-depart` qui
protège.

Puis _Environment secrets_ → **Add secret**, trois fois, avec **exactement les
mêmes valeurs qu'à l'étape 1** — mêmes projet Supabase, même mot de passe, même
projet Vercel. C'est voulu, et c'est l'ADR 0091 : deux noms, une base.

> **Réussi quand** : `production` montre **trois** secrets et **aucune** règle de
> protection, et `production-depart` **un** reviewer et **aucun** secret. Si les
> deux listes sont inversées, un déploiement de production partirait sans
> approbation : refaire les étapes 2 et 3.

---

## Étape 4 — La variable de la clé publiable, pour le maintien de la base

Un projet gratuit « peut » être suspendu après une semaine de faible activité
(voir plus bas). Le travail `Maintien de la base` fait une vraie lecture par
jour, et il lui faut la clé **publiable** — celle que le site sert déjà à chaque
visiteur, donc pas un secret.

Settings → **Environments** → **recette** → _Environment variables_ → **Add
variable** → nom **`SUPABASE_PUBLISHABLE_KEY`** → valeur : la clé publiable du
projet (Supabase → Project Settings → API Keys).

Puis Actions → workflow **Maintien de la base** → _Run workflow_.

> **Réussi quand** : le journal affiche « Lecture anonyme réussie : 1 ligne(s)
> rendue(s) par public.school_levels. » Si le travail échoue sur « la variable
> d'environnement SUPABASE_PUBLISHABLE_KEY est absente », c'est que la variable
> a été posée au niveau du dépôt et non dans l'environnement `recette`, ou
> rangée en « secret » au lieu de « variable ».

---

## Étape 5 — La sauvegarde, AVANT la première famille

**Cette étape vient avant d'ouvrir les inscriptions, et l'ordre n'est pas
négociable.** Le plan gratuit n'a **aucune sauvegarde** : « Database backups are
not available for download for Free Plan projects »
(<https://supabase.com/docs/guides/platform/going-into-prod>, lu le 2026-12-22).
Une famille inscrite avant que la sauvegarde ne tourne est une famille dont le
travail n'existe qu'à un seul endroit.

Tout est dans [sauvegarde.md](sauvegarde.md) : l'entrée du Trousseau, le premier
export à la main, puis l'agent `launchd`. Trois gestes, tous par Ibrahima.

> **Réussi quand** : `ls -lh ~/Sauvegardes/over-learn/quotidiennes` montre un
> fichier d'une taille plausible, et le journal finit par « Sauvegarde
> terminée ». Et deux jours plus tard : **deux** fichiers.

**Et ses deux limites, à connaître avant d'en dépendre** : jusqu'à 24 h de
données perdues, et ce n'est **pas** une sauvegarde hors site.

---

## Étape 6 — Les réglages du tableau de bord, le SMTP, l'administrateur, les textes

Ces réglages ne vivent pas dans le dépôt. La liste de référence est la section
« Réglages du projet Supabase » de [environnements.md](environnements.md). Trois
valeurs comptent particulièrement maintenant qu'il y aura des familles :

| Réglage                | Ce qu'il doit valoir                                                                                                             |
| ---------------------- | -------------------------------------------------------------------------------------------------------------------------------- |
| Inscriptions publiques | **fermées** jusqu'à l'étape 8                                                                                                    |
| `simulation_enabled`   | **faux, et pour toujours** — c'est l'outil qui décale les horloges                                                               |
| TOTP                   | **activé** — sans lui, `is_staff()` exige un `aal2` que personne ne peut obtenir, et l'administration est fermée à tout le monde |

Puis, dans cet ordre, les gestes qui ne sont pas des réglages :

1. **Le SMTP dédié** — sans lui, Supabase limite les courriels à trois par
   heure, et une famille sur quatre n'aura jamais son lien de confirmation. Voir
   `environnements.md`.
2. **Le premier administrateur** — [premier-admin.md](premier-admin.md).
3. **Les textes légaux**, publiés depuis l'administration par Aïda : sans eux,
   `record_consent` refuse tout consentement (OL005), donc **personne ne peut
   créer de compte**.

> **Réussi quand** : créer un compte parent de bout en bout sur
> <https://over-learn.vercel.app> fonctionne — courriel de confirmation reçu,
> consentement accepté, un profil enfant créé. Puis **supprimer ce compte**.

---

## Étape 7 — Le ménage, pendant qu'il est encore facile

La base porte aujourd'hui du contenu de démonstration (`is_demo`), des comptes
de test et, peut-être, des horloges décalées. Rien de tout cela n'est interdit à
côté de vraies familles — c'est la conséquence de l'ADR 0091 —, mais c'est
beaucoup plus facile à trier **avant** la première inscription.

1. **Le contenu de démonstration** : `/admin/simulation` → supprimer le contenu
   de démonstration. À garder seulement si Aïda s'en sert encore pour se former.
2. **Les comptes de test** : Authentication → Users. Tout ce qui porte
   `fumee+…`, `ios-recette+…`, `android-recette+…` **ne devrait pas être là** —
   ces comptes s'effacent tout seuls. Ceux qui restent sont les traces d'un
   nettoyage qui a échoué : les supprimer, et regarder le journal de l'exécution
   correspondante.
3. **Les décalages d'horloge** : `app_time_offsets`. Un décalage n'est autorisé
   que sur un compte de test (`is_test_account`). Vérifier qu'il n'en reste
   aucun sur un compte qui pourrait devenir réel.

> **Réussi quand** : Authentication → Users ne montre que des comptes que tu
> reconnais, et `select count(*) from public.app_time_offsets` rend ce à quoi tu
> t'attends.

---

## Étape 8 — Ouvrir les inscriptions

Supabase → Authentication → Sign In / Providers → **Allow new users to sign up**.

À partir d'ici, **la phrase du haut de ce document s'applique**.

> **Réussi quand** : quelqu'un qui n'est pas toi crée un compte, et il apparaît
> dans Authentication → Users.

---

## Étape 9 — Le déploiement « production », et ce qu'il prouve au juste

Onglet **Actions** → workflow **Déploiement** → **Run workflow** → _Use workflow
from_ `main` → **cible : production** → **Run workflow**.

> **Réussi quand** : l'exécution démarre et **s'arrête aussitôt** sur le job
> `cible`, avec le bandeau jaune **« Review pending deployments »** et
> `production-depart` en attente. **Si elle ne s'arrête pas**, l'approbation
> n'est pas armée : annuler l'exécution immédiatement et refaire l'étape 2.

Cliquer **Review deployments** → cocher `production-depart` → **Approve and
deploy**. Puis, dans l'ordre : `cible` annonce « Cible : Production
(production) », `migrate` affiche que la référence de l'environnement et celle de
la table s'accordent, `deploy` met en ligne, `fumee` crée un compte éphémère,
joue les deux gestes et l'efface.

**Ce que cette cérémonie prouve, et ce qu'elle ne prouve pas.** Elle prouve que
l'environnement `production` est bien rempli et que l'approbation est armée. Elle
ne met rien « de plus » en ligne que la dernière fusion : c'est la même base et
le même site. **Son seul intérêt durable** est le jour où une seconde base
existera — ou, en attendant, de forcer un redéploiement avec une décision
humaine derrière, par exemple après avoir changé une variable Vercel.

**Ce n'est donc pas la mise en ligne.** La mise en ligne a eu lieu à la dernière
fusion dans `main`, et elle aura lieu à la suivante.

---

## Les variables Vercel, si l'une d'elles change

Vercel → projet `over-learn` → Settings → **Environment Variables** → portée
**Production**. La liste complète est dans
[environnements.md](environnements.md). Deux rappels :

- **aucune** des variables de la section « À ne JAMAIS poser en ligne » :
  `OVERLEARN_DEMO_PARENT_*`, `OVERLEARN_FOUNDATIONS_PAGE`,
  `OVERLEARN_TUTOR_PREVIEW`. La dernière ouvre deux maquettes d'une fonction de
  la V2 : un parent qui les trouve en conclut que le tutorat existe ;
- les variables sont lues **à la construction**. Après en avoir changé une, il
  faut redéployer — c'est le bon usage de l'étape 9.

---

## Les clients iOS et Android : rien à basculer

C'est la seule simplification que l'ADR 0091 apporte, et elle est réelle :
**il n'y a pas de second projet vers lequel basculer.** L'hôte que chaque
application vise est réglé dans un fichier **hors du dépôt**, propre à la
machine de développement, et il nomme déjà ce projet-ci — puisqu'il n'y en a
qu'un.

- **iOS** : `apps/ios/Config/Local.xcconfig` (hors du dépôt) porte
  `OVERLEARN_SUPABASE_HOST = rpqlcqtzoeqyaajoxlrz.supabase.co`. Le fichier
  versionné, lui, laisse cette valeur **vide** : c'est voulu. **Ne pas toucher
  `OVERLEARN_RECETTE_PROJECT_REF`** (ligne 44 de `Overlearn.xcconfig`) : cette
  valeur dit devant quel projet une **marche de recette** a le droit de tourner,
  elle vit dans le fichier **versionné**, et les marches refusent de démarrer si
  le fichier local prétend la redéfinir — même à la bonne valeur.
- **Android** : même principe, `apps/android/local.properties`, dont
  `local.properties.example` montre la forme
  (`overlearn.supabaseUrl=https://VOTRE-PROJET.supabase.co`).

Et les marches de recette continuent de refuser tout hôte qui n'est pas
exactement celui-là :

```bash
bash scripts/garde-cible-recette.test.sh
```

> **Réussi quand** : « 11 cas, tous conformes. Viser autre chose que la recette
> depuis une marche de recette est refusé avant la moindre lecture de clé. »

**Mais il faut savoir ce que ce garde-fou ne fait plus.** Il empêchait de lancer
une recette devant la production. **La production étant devenue la recette, il
ne protège plus que contre un hôte frauduleux** — c'est lui qui refusait
`rpqlcqtzoeqyaajoxlrz.supabase.co.exemple-pirate.net`. Lancer
`scripts/recette-ios.sh` crée désormais un compte parent dans la base des
familles. Il n'a pas été affaibli ; c'est le monde autour de lui qui a changé.
Voir [ecrivains-automatiques.md](ecrivains-automatiques.md).

---

## La mise en pause, et ce qu'on en sait

Une seule phrase est publiée par Supabase, et c'est tout ce qu'on sait
(<https://supabase.com/docs/guides/platform/going-into-prod>, § Availability, lu
le 2026-12-22) :

> « We may pause applications on the Free Plan that exhibit low activity in a
> 7-day period to save on server resources. »

**« Low activity » n'est défini nulle part.** Ni un nombre de requêtes, ni un
type de requête, ni un seuil. La même page ajoute : « Upgrade to Pro to guarantee
that we won't pause your project for inactivity » — la seule garantie documentée
est payante.

`.github/workflows/maintien-base.yml` fait donc une vraie lecture par jour, et
**ne promet rien**. Si le projet est malgré tout mis en pause, le symptôme est
net : le site ne répond plus, et le travail quotidien passe au rouge en disant
quel code HTTP il a reçu. Le réveil se fait **à la main**, depuis
<https://supabase.com/dashboard/project/rpqlcqtzoeqyaajoxlrz> — « You can restore
paused projects from the Supabase dashboard », même page. Supabase ne documente
aucune autre façon de le faire.

La question du passage à Pro se repose au premier abonnement payé : c'est elle
qui apporterait, d'un coup, les sauvegardes quotidiennes, l'absence de mise en
pause, et la possibilité d'avoir enfin **deux** bases.

---

## Après quoi, le rituel de chaque fusion

1. La pull request est verte, relue, et ses migrations sont lues **comme si
   elles allaient tourner chez des familles** — parce que c'est le cas.
2. La fusion déclenche `migrate`, `deploy`, `fumee`. Regarder `fumee` : c'est la
   seule preuve que le site en ligne fonctionne vraiment.
3. Une fois par mois : regarder les sauvegardes et le journal de l'agent
   (`sauvegarde.md` § « Vérifier de temps en temps »).
4. Le jour où un nom de domaine arrive : il change `url_web` dans
   `.github/cibles.json` (les **deux** cibles) et `OVERLEARN_APP_URL` sur
   Vercel — dans une pull request, comme le reste.

## Voir aussi

- [ADR 0091](adr/0091-une-seule-base-assumee.md) — une seule base, assumée.
- [ADR 0089](adr/0089-la-cible-du-deploiement-est-nommee-et-verifiee.md) — la
  cible nommée et vérifiée.
- [environnements.md](environnements.md) — où tourne quoi, et quelles variables.
- [sauvegarde.md](sauvegarde.md) — la seule copie de la base.
- [ecrivains-automatiques.md](ecrivains-automatiques.md) — tout ce qui écrit
  dans cette base sans qu'un humain le décide.
