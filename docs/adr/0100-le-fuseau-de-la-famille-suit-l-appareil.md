# ADR 0100 — Le fuseau de la famille suit l'appareil

**Date :** 2027-01-02 · **Statut :** accepté · **Phase :** audit, lot 2

Complète l'ADR 0021, qui a créé `parents.timezone`.

## Contexte

`parents.timezone` dit ce qu'est « aujourd'hui » pour une famille. La valeur par défaut est
Paris, et rien ne l'écrivait. En Guadeloupe, une réponse à 19 h 30 comptait pour le
lendemain : trois jours de suite donnaient une série de 1, et aucun badge.

## Décision

À l'ouverture du compte, chaque client compare le fuseau de l'appareil à celui du compte.
S'il diffère, il appelle `remember_device_timezone(p_timezone)`.

- La fonction n'écrit que pour le compte appelant. La colonne reste fermée à l'écriture
  directe.
- Elle rend le fuseau **gardé**, et ne refuse jamais une valeur : inconnue, trop longue ou
  sans lieu (`UTC`, `GMT`, `Etc/…`), elle est ignorée.
- `Atlantic/Reykjavik` est ignoré aussi. C'est ce que Firefox et Tor annoncent quand ils
  masquent le fuseau. Le prix : une famille installée en Islande reste à l'heure de Paris.
- L'appel part une fois l'écran ouvert, et son échec se tait. Il n'empêche jamais d'entrer.

Aucune question n'est posée au parent : l'appareil sait déjà, et une question de plus à
l'inscription coûte plus qu'elle n'apporte.

### Où le web appelle

Sur « Qui joue ? », l'accueil de l'enfant et l'espace parent. **Pas dans l'administration** :
un formulaire ouvert y porte une heure de publication écrite dans le fuseau du compte, et ce
fuseau ne doit pas changer pendant qu'on le remplit.

## Ce qui change de sens

| Lecture                           | Effet                                                          |
| --------------------------------- | -------------------------------------------------------------- |
| série, badges de jours            | les jours passés sont recomptés dans le nouveau fuseau         |
| exercice du jour, message du jour | « aujourd'hui » est celui de l'appareil                        |
| heures calmes                     | 21 h – 8 h à l'heure de la famille                             |
| publication programmée            | l'heure saisie et affichée est celle de l'appareil de l'équipe |

L'heure **enregistrée** d'une publication est un instant : elle ne bouge pas quand le fuseau
change, seul son affichage change. Le nom du fuseau est écrit à côté du champ.

## Conséquences

- Les comptes existants se corrigent à leur prochaine ouverture, à condition que
  l'application soit à jour. Une ancienne application n'appelle rien et continue comme avant.
- Deux appareils dans deux fuseaux : le dernier ouvert l'emporte.
- Un voyage déplace les jours passés. Une série peut s'allonger ou se couper ; un badge gagné
  reste gagné.
- Le fuseau est une donnée du parent. La politique de confidentialité doit la nommer.

## Preuves

`supabase/tests/Z1_family_timezone.sql`, `apps/web/e2e/14g-fuseau-et-exercice-du-jour.spec.ts`,
`ParentStoreTests.swift`, `FuseauDeLaFamilleTest.kt`.
