# ADR 0093 — Trois gestes de l'administration native passent par le site

**Date :** 2026-12-26 · **Statut :** accepté · **Décidé par Ibrahima**
**Phase :** lot A5-S de [`docs/plan-admin-natif.md`](../plan-admin-natif.md)

## Contexte

L'administration est réécrite dans les deux applications
([ADR 0092](0092-l-administration-est-native-dans-les-deux-applications.md)). Presque
tout y parle droit à la base, avec la session du membre de l'équipe. Trois gestes ne
le peuvent pas, parce qu'ils exigent une clé secrète :

- **inviter un membre** et **créer une famille de test** : créer un compte
  d'authentification demande la clé de service, celle qui contourne la RLS ;
- **aligner une formule sur Stripe** : la clé secrète de Stripe.

Une clé posée dans une application est une clé publiée : il suffit d'ouvrir le paquet.

`CLAUDE.md` place la logique dans Postgres ou dans des Edge Functions, « pas dans
Next.js ». Ces trois gestes vivaient déjà dans le site, avec leurs clés posées sur
Vercel. Le plan laissait la question ouverte.

Question posée à Ibrahima le 2026-12-26 : « Es-tu d'accord pour que les apps passent
par le site pour ces trois actions ? » Sa réponse : **« Oui, par le site »**.

## Décision

Le site ouvre **un point d'entrée par geste, et aucun autre**, sous `/api/admin/`. Le
contrat, pour écrire les applications, est dans
[`docs/admin-natif-briques.md`](../admin-natif-briques.md).

### 1. Un jeton dans l'en-tête, aucun cookie

Les points d'entrée ne lisent que `Authorization: Bearer <jeton>`. Un navigateur
connecté, qu'un autre site ferait appeler, enverrait son cookie : il ne sert à rien
ici. Il n'y a donc pas de requête intersites à craindre, et aucun en-tête CORS.

### 2. Vérifier avant de toucher une clé

Dans cet ordre : le serveur d'authentification valide le jeton, puis la base dit si
c'est un administrateur au second facteur (`is_staff`). Le corps n'est lu qu'ensuite,
et la clé de service ou Stripe ne sont touchés qu'après. Une épreuve note chaque appel
et vérifie qu'un refus n'atteint jamais les clés.

### 3. Une règle, écrite une fois

La page du site et le point d'entrée appellent la même fonction : `inviteStaff`,
`createTestFamily`, `alignPlanWithStripe`. Trois règles ont été gardées telles quelles :

- le **rôle** est donné avec la session de l'administrateur, pour que le journal nomme
  son auteur ; la clé de service ne fait que créer le compte ;
- l'**adresse de test** est vérifiée par la base avant la création, et le compte est
  supprimé si la suite échoue ;
- la **formule** est relue en base : l'application envoie son code, jamais un montant.

Aligner deux fois en même temps créait deux prix chez Stripe, dont un que plus rien ne
désignait. La création porte maintenant une clé d'idempotence, pour le site aussi.

### 4. Une lecture, pour la même raison

_Ajouté le 2026-12-26, avant les écrans du lot A5._

L'écran des formules dit si chacune correspond à son prix chez Stripe. Le savoir demande
la clé secrète de Stripe : sans réponse du site, une application montrerait comme bonne
une formule dont le paiement est refusé. Un quatrième point d'entrée,
`/api/admin/formules-etat`, rend donc cet état par code de formule, et si Stripe est
configuré. Ni clé, ni objet Stripe, ni montant. Il passe par les mêmes contrôles, ne
change rien, et partage son calcul avec la page (`readPlanStates`).

## Ce qui a été écarté

- **Des Edge Functions Supabase.** C'est la place que `CLAUDE.md` leur donne. Il aurait
  fallu copier la clé de Stripe chez un second hébergeur, récrire en Deno trois gestes
  déjà éprouvés, et tenir deux versions tant que la page du site garde la sienne.
- **Garder ces trois gestes sur le site seulement.** Contraire à la parité demandée.

## Conséquences

- **Une exception à « pas dans Next.js », et une seule.** Un point d'entrée de plus
  demande la même raison : une clé secrète. Une règle métier n'en est pas une.
- **Si le site est arrêté, ces trois gestes le sont aussi dans les applications.** Le
  reste de l'administration continue : il ne passe pas par lui.
- **Le verrou du mode enfant n'est pas vérifié ici.** Sur le site il tient à un cookie ;
  dans une application, c'est l'état de l'appareil, tenu avant d'ouvrir
  l'administration (ADR 0092). Le serveur ne peut pas le connaître.
- **Aucune limite de fréquence ne s'ajoute.** Il faut déjà être administrateur au second
  facteur ; l'envoi des courriels garde la limite du service d'authentification.
