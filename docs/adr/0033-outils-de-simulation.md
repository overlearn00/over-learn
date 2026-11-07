# ADR 0033 — Les outils de simulation vivent en base, et seulement pour les comptes de test

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** 4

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
