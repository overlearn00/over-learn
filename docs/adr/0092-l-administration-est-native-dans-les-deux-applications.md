# ADR 0092 — L'administration est native, dans les deux applications

**Date :** 2026-12-26 · **Statut :** accepté · **Décidé par Ibrahima**
**Phase :** lot A1 de [`docs/plan-admin-natif.md`](../plan-admin-natif.md)

## Contexte

Jusqu'ici l'administration n'existait que sur le site. Le plan iOS l'écrivait
(« admin stays web »), et les deux applications s'arrêtaient devant un compte
d'équipe : « Ce compte s'utilise sur le site ».

Ibrahima, le 2026-12-26 :

> Je veux que le panel admin soit 100% parité entre web et les app ios et and...
> Prend pas de raccourci. Prend le temps et fais moi bien les choses

Un défaut a été trouvé en chemin. Les applications n'arrêtaient que les comptes
d'équipe **sans** second facteur. Un compte déjà vérifié était traité comme un
parent ordinaire. Rien ne fuyait, puisque la base décide, mais l'aiguillage était
faux.

## Décision

**L'administration est réécrite en SwiftUI et en Compose, écran par écran, avec
les mêmes actions, les mêmes rôles et les mêmes refus que le site.** Une action
absente d'une application est un manque à finir, pas une variante.

### 1. Pas de site affiché dans l'application

C'était le raccourci, et il a été écarté. Une page web dans l'application aurait
demandé de lui passer la session, donc de sortir les jetons du Trousseau et du
coffre Android, pour un écran pensé pour un clavier et un grand écran.

### 2. La base décide, l'application affiche

Aucune règle nouvelle n'est écrite dans les applications. `is_staff()` ne rend
vrai qu'en `aal2` (ADR 0029) : une application modifiée qui sauterait l'écran du
second facteur n'obtiendrait rien. Choisir quel bouton montrer reste un confort.

### 3. Le second facteur se présente et s'inscrit dans l'application

- Les jetons `aal2` remplacent les précédents **au même endroit** : Trousseau sur
  iOS, coffre du Keystore sur Android. Ils survivent au rafraîchissement et à une
  relance.
- La clé d'inscription se montre une fois, en texte, avec un bouton de copie. Elle
  n'est ni écrite, ni journalisée, ni gardée dans l'état que le système sauvegarde.
- Android pose `FLAG_SECURE` tant qu'elle est à l'écran : ni capture, ni vignette
  dans le sélecteur d'applications. iOS n'offre pas d'interdire une capture ; la
  clé y est masquée dès que l'application n'est plus active.
- Deux clés au plus, comme sur le site (ADR 0035).

### 4. Qui voit quoi

| Compte ou situation                | Ce qui s'ouvre                             |
| ---------------------------------- | ------------------------------------------ |
| parent                             | la famille ; aucun lien vers l'admin       |
| visiteur, démonstration            | rien de l'admin                            |
| un enfant a la main                | le mode enfant, même après une relance     |
| équipe, sans second facteur (aal1) | l'écran du second facteur                  |
| équipe, vérifiée (aal2)            | l'administration                           |
| équipe, « Espace parent » choisi   | sa famille, **derrière son code parental** |

Le choix « Espace parent » vit en mémoire. À la prochaine ouverture, un compte
d'équipe retrouve l'administration, sauf si un enfant avait la main.

Le verrou enfant est lu **avant** d'annoncer la session. Sans cet ordre, Android
pouvait ouvrir un instant la surface adulte à la relance.

### 5. Une seule liste dit ce qui est construit

`AdminEntry.available` sur iOS, `EntreeDAdministration.DISPONIBLES` sur Android.
Une entrée absente s'affiche avec « Pas encore dans l'application » et ne se
touche pas : du texte, pas un bouton mort.

## Conséquences

- **Un changement de l'administration se fait désormais trois fois.** C'est le
  prix de la parité, et le tableau de suivi du plan est là pour qu'il se voie.
- **La surface d'attaque grandit.** Un téléphone d'équipe déverrouillé, déjà en
  `aal2`, ouvre l'administration. C'est aussi vrai d'un navigateur resté ouvert,
  mais un téléphone se prête plus facilement. Le mode enfant ferme cet accès, à
  condition de l'engager avant de le tendre.
- **Les magasins doivent être prévenus.** L'application vise des enfants et
  contient maintenant un espace réservé à l'équipe. Apple refuse les fonctions
  cachées : les notes de revue doivent la décrire. Voir
  [`docs/ios/depot-app-store.md`](../ios/depot-app-store.md).
- **L'assistance et le tutorat arrivent sur « Sécurité »** tant que le lot A5 n'a
  pas livré « Familles » : c'est la seule entrée construite qu'ils ont le droit de
  voir.
- `staff.onWeb.title` et `staff.onWeb.body` ne sont plus employés par aucun
  écran. Ils restent dans la base, où des épreuves les citent ; les retirer est un
  ménage à part.

## Ce qui n'existe que dans Next.js

Relevé en portant le lot A1. Rien de tout cela n'est une barrière que la base
n'aurait pas, sauf mention contraire.

| Règle                                              | Où                          | Et la base ?                                           |
| -------------------------------------------------- | --------------------------- | ------------------------------------------------------ |
| deux clés au maximum                               | `admin/securite`            | **non** : le service d'authentification en accepte dix |
| être en `aal2` pour retirer une clé                | `admin/securite/actions.ts` | le service d'authentification l'exige aussi            |
| quels boutons de statut montrer                    | `allowedTransitions`        | la garde de statut refuse les autres                   |
| l'administration fermée quand un enfant a la main  | `requireAdultAtScreen`      | **non**, par nature : c'est l'état d'un appareil       |
| plafonds de 200, 100 et 60 lignes, sans pagination | `lib/admin.ts`              | sans objet                                             |

## Liens

- [ADR 0029](0029-second-facteur-obligatoire-pour-l-equipe.md), [ADR 0035](0035-deux-cles-et-recuperation-du-second-facteur.md)
- [ADR 0050](0050-verrou-parental-et-mode-enfant-sur-un-appareil.md), dont le point
  « l'administration n'existe pas dans l'app » ne tient plus
- [`docs/admin-natif-briques.md`](../admin-natif-briques.md) — pour écrire A2 à A5
