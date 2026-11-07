# ADR 0033 — Les outils de simulation vivent en base, et seulement pour les comptes de test

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** 4
**Révisé le 2026-11-07** après l'audit de la phase 4 (section « Durcissement »)

## Contexte

Trois des sept scénarios à éprouver se jouent dans le TEMPS : une série de sept
jours, un essai gratuit qui s'écoule, un abonnement qui expire. L'horloge
applicative (`app_now`, décalage par compte de test) existe depuis la phase 0,
mais rien ne permettait de la piloter sans écrire du SQL — et Aïda n'écrit pas
de SQL.

Il manquait aussi de quoi monter une famille jouable : créer un compte, le
consentement, le code parental et les profils enfants à la main prend dix
minutes et se rate une fois sur trois.

## Décision

### Quatre fonctions en base, pas quatre écrans

`setup_test_family`, `test_families`, `set_test_time_offset`,
`reset_test_family`, `test_child_view`. Chacune commence par
`is_staff(['admin'])` — donc exige aussi le second facteur — et chacune refuse
un compte qui n'est pas marqué compte de test.

L'écran ne décide rien. Conséquence directe : le jour où iOS voudra ces outils,
il n'y a rien à réécrire, et surtout rien à oublier de réécrire.

### Les comptes réels sont hors d'atteinte, et c'est la base qui le dit

Le décalage horaire était déjà refusé sur un compte réel par un trigger depuis
la phase 0. La remise à zéro et la vue enfant appliquent la même règle, avec un
code d'erreur lisible (`OL053`) plutôt qu'une violation de contrainte.

> **Cette protection avait un trou, relevé à l'audit : rien n'empêchait de
> transformer une famille réelle EN compte de test.** Voir « Durcissement »
> plus bas.

**Pourquoi cela compte plus qu'il n'y paraît :** « voir comme cet enfant » rend
le détail du travail d'un enfant. Le `CLAUDE.md` est net — l'assistance ne lit
pas le travail d'un enfant. Un outil qui s'ouvrirait sur n'importe quel compte
serait une fenêtre sur les enfants des clients, quelle que soit l'intention de
celui qui l'a écrit.

### « Voir comme cet enfant » rend des DONNÉES, pas une session

On n'usurpe pas l'identité d'un enfant. `test_child_view` est déclarée `stable`
— elle ne peut donc rien écrire, même si le code de la page se trompait — et
rend un instantané.

L'alternative, fabriquer un jeton au nom de l'enfant, aurait créé un mécanisme
d'usurpation : le jour où il existe pour les comptes de test, il existe. Mieux
vaut un écran en lecture qu'une porte qu'on promet de ne pas utiliser.

### Le décalage est une valeur ABSOLUE, pas une addition

L'écran envoie « sept jours », pas « ajoute sept jours ». Deux clics sur un
bouton relatif donneraient quatorze jours sans que personne ne l'ait voulu, et
une série de sept jours testée à quatorze n'est plus le même test.

### L'écran montre les DEUX dates

La réelle et la simulée, côte à côte, l'heure simulée venant de `app_now` et
non d'un calcul refait côté écran. Un décalage qu'on ne voit pas est un décalage
qu'on oublie : on finit par expliquer un bogue par une règle métier alors que
le compte vivait trois semaines dans le futur.

### La remise à zéro n'est pas une suppression

Partent : séries, tentatives, badges, messages d'avatar, notifications,
abonnement, décalage. Restent : le compte, les profils enfants, le consentement.

Supprimer les enfants obligerait à les recréer à chaque essai, changerait leurs
identifiants, et invaliderait les notes prises par les testeurs.
`delete_account` existe pour l'autre geste.

### La création du compte d'authentification passe par la clé de service

C'est le seul endroit de l'administration où cette clé est utilisée, et c'est
assumé : la base ne sait pas fabriquer un mot de passe utilisable par GoTrue.
Trois garde-fous : `requireStaff(['admin'])` AVANT tout appel, le reste du
travail fait avec la session de l'administrateur (et non avec la clé), et la
suppression du compte créé si la préparation échoue — sans quoi une adresse
resterait « déjà prise » pour un compte invisible.

## Conséquences

- Les scénarios 3 et 4 des tests de bout en bout passent par le MÊME écran que
  celui qu'Aïda utilisera. Un test qui décalerait l'heure avec la clé secrète
  prouverait que la base marche et laisserait l'outil sans vérification.
- Un compte de test ne devient pas un compte réel : le drapeau `is_test_account`
  n'est pas modifiable par un parent (privilèges de colonne, phase 0).
- Ce qui n'est PAS couvert : un compte réel passé en compte de test par un
  administrateur verrait son heure déplaçable. C'est voulu — c'est la seule
  façon d'enquêter sur un compte à problème — et c'est tracé au journal.

## Durcissement (audit de la phase 4)

### Le défaut

`setup_test_family` acceptait **n'importe quel compte parent existant**. Toutes
les protections décrites plus haut vérifiaient QUI appelle — administrateur,
second facteur franchi — et aucune ne vérifiait **SUR QUOI**.

Un administrateur, ou une session d'administrateur volée, pouvait donc désigner
une famille réelle : `is_test_account` passait à true, le code parental était
écrasé, un consentement était inscrit à sa place. À partir de là, tout ce que
cet ADR autorise sur un compte de test devenait permis sur une famille réelle —
déplacer son heure, lire le travail de ses enfants, effacer leur progression.

`createUser({ email_confirm: true })` acceptait de surcroît n'importe quelle
adresse : rien n'empêchait de créer un compte sur l'adresse d'une vraie
famille.

**Un pouvoir légitime exercé sur la mauvaise cible reste une prise de
contrôle.** C'est la leçon à retenir de ce défaut : l'autorisation et le
périmètre sont deux questions différentes, et celle du périmètre avait été
oubliée.

### Quatre barrières, qui ne se recouvrent pas

1. **Un domaine réservé.** Un compte de test porte une adresse dont le suffixe
   figure dans le réglage `test_account_email_domains`
   (`@test.overlearn.fr,.test` par défaut). Une adresse de famille réelle ne
   peut donc pas être désignée, même par erreur de copier-coller. L'écran
   vérifie l'adresse **avant** d'appeler `createUser` — un refus prononcé après
   laisserait un compte orphelin et une adresse « déjà prise ».
2. **Un compte neuf et vide.** Moins de dix minutes, aucun enfant, aucun
   consentement, aucun abonnement. Même quelqu'un qui créerait un compte dans
   le domaine réservé ne pourrait pas s'en servir pour s'emparer d'un compte
   déjà vivant.
3. **Un trigger sur `parents`,** qui est la vraie barrière : `is_test_account`
   ne passe pas de false à true sur un compte qui ne remplit pas les deux règles
   ci-dessus, **par aucun chemin** — fonction oubliée, écriture directe,
   correctif écrit à la hâte. Contrairement à la garde du consentement, il ne
   s'efface pas quand `auth.uid()` est nul : le chemin sans session (clé de
   service, migration, script) est justement l'un de ceux qu'il faut couvrir.
   Le sens inverse reste libre : un compte de test peut redevenir ordinaire,
   c'est la direction qui retire des pouvoirs.
4. **Un interrupteur.** Le réglage `simulation_enabled` ferme tous ces outils
   d'un coup, et vaut **false par défaut** — donc en production. Le jeu de
   données local le passe à true, et il ne tourne ni sur Paris ni sur une
   préversion (`supabase db push --remote` n'applique pas le seed). Un
   environnement que personne n'a ouvert sciemment ne simule rien.

### La fenêtre de dix minutes n'est PAS un réglage

Un réglage se change depuis l'administration, donc par celui-là même dont on se
méfie : porté à dix ans, il ne protégerait plus rien. **Une borne de sécurité
ne s'expose pas dans le même écran que ce qu'elle protège.** Elle est écrite
dans la migration, et la changer demande une migration.

Le domaine réservé, lui, est un réglage : élargir la liste est un geste visible
au journal d'audit, et il ne suffit pas — la règle du compte neuf et vide tient
toujours.

### Conséquences

- Un compte de test ne se « récupère » pas sur un compte existant : on en crée
  un neuf. C'est plus de clics, et c'est le but.
- Le jeu de données local passe `is_test_account` à true **avant** d'insérer les
  enfants et le consentement. L'ordre n'est plus cosmétique : inversé, le seed
  serait refusé par le trigger.
- Vingt-trois assertions pgTAP tentent le passage interdit, dont quatre par
  écriture directe dans la table — c'est-à-dire sans passer par les fonctions
  qu'on vient d'armer.
