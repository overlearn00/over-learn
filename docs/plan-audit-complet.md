# Plan de l'audit complet

> Rédigé par Claude le 2026-12-31, d'après `docs/brief-audit-complet.md`.
> Ibrahima a demandé d'écrire ce plan puis de lancer le lot 1.

## Pourquoi maintenant

L'administration native est finie, et la production Google Play comme
l'ouverture des inscriptions sont devant nous. Les audits précédents portaient
surtout sur un lot à la fois. Celui-ci cherche ce qui passe entre les lots.

## Méthode

1. **Un superviseur** tient le plan, vérifie les preuves et rend compte à
   Ibrahima. **Un auditeur par lot**, un seul à la fois.
2. **L'audit d'abord, sans rien corriger.** Chaque lot rend une liste classée.
   Ibrahima décide de ce qui se corrige.
3. **Un correcteur** prend un groupe de défauts liés. Il n'audite pas son propre
   travail : l'auditeur du lot relit le correctif, puis rend son rapport.
4. **Point d'arrêt après le lot 1** : coût réel et défauts trouvés, avant de
   décider de la suite.

## Règles

- **Une preuve par défaut** : test qui échoue, requête, capture ou chemin de
  code complet. Sans preuve, le point est rangé dans « à vérifier ».
- **Le dépôt est public.** Aucun constat de sécurité ouvert n'est écrit dans le
  dépôt, une branche, une PR ou un message de commit. Il reste dans le chat
  jusqu'à ce que le correctif soit en ligne.
- **La recette et la production partagent la même base (ADR 0091).** Les essais
  d'attaque se jouent sur la base locale jetable, jamais sur le projet distant.
- Aucun auditeur ne lit ni ne demande un identifiant.
- Un correctif suit les règles du dépôt : PR, nouvelle migration, test vu
  échouer puis passer.

## Gravité

| Niveau       | Sens                                                                    |
| ------------ | ----------------------------------------------------------------------- |
| **Bloquant** | Données d'un enfant ou argent exposés, ou parcours principal impossible |
| **Grave**    | Règle non négociable enfreinte, ou résultat faux pour une famille       |
| **Moyen**    | Défaut réel, mais contournable ou rare                                  |
| **Mineur**   | Finition                                                                |

## Les lots

| #   | Lot                     | Contenu                                                                                             | Où il se joue                              | État     |
| --- | ----------------------- | --------------------------------------------------------------------------------------------------- | ------------------------------------------ | -------- |
| 1   | Sécurité et RGPD        | RLS, privilèges, fonctions `SECURITY DEFINER`, rôles, code parental, secrets, stockage, suppression | Base locale, lecture du code des 3 clients | Terminé  |
| 2   | Moteur SQL              | Séries, badges, positionnement, droits d'accès, dates et fuseaux                                    | Base locale, comptes de test               | En cours |
| 3   | Paiement                | Stripe, webhook, résiliation, expiration, essai gratuit                                             | Base locale, Stripe en mode test           | Terminé  |
| 4   | Web                     | Parcours complets, erreurs, lenteur, réseau coupé                                                   | Navigateur, base locale                    | À faire  |
| 5   | iOS                     | Parcours, parité, réseau coupé                                                                      | Simulateur, sur un Mac                     | À faire  |
| 6   | Android                 | Parcours, parité, réseau coupé                                                                      | Émulateur de GitHub (ADR 0094)             | À faire  |
| 7   | Design et accessibilité | Charte, règles dys, clavier, lecteurs d'écran, tailles de texte                                     | Captures des trois clients                 | À faire  |
| 8   | Contenu et textes       | Exercices et explications, traductions, textes légaux                                               | Base locale                                | À faire  |
| 9   | CI et exploitation      | Barrières, dépendances, sauvegardes, déploiement                                                    | Lecture, exécutions passées                | À faire  |

Lot 1 : corrections en ligne (PR 150, 151 et 152). Lot 3 : corrections en ligne (PR 153 et
154, ADR 0098 et 0099). Lot 2 : audit rendu, écrans en ligne (PR 155) ; la base est
corrigée, à fusionner (ADR 0100 et 0101).

Ce que seul Ibrahima peut éprouver, sur de vrais téléphones : choix d'une photo,
import et export, et les gestes d'administration qui passent par le site.
