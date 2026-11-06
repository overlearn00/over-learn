# ADR 0013 — Pas de bandeau cookies, et pourquoi c'est légitime

**Date :** 2026-11-06 · **Statut :** accepté · **Phase :** 1

## Contexte

Le brief demandait de trancher la question et de l'écrire : faut-il un bandeau
de consentement aux cookies ?

## Ce que la loi exige réellement

L'article 82 de la loi Informatique et Libertés (transposition de la directive
« vie privée et communications électroniques ») impose le consentement
**préalable** pour tout accès ou inscription d'information sur le terminal de
l'utilisateur — **sauf** si l'opération est :

- strictement nécessaire à la fourniture d'un service de communication en ligne
  **expressément demandé** par l'utilisateur, ou
- destinée exclusivement à permettre ou faciliter la communication.

La CNIL cite explicitement comme exemptés : les cookies d'authentification, le
panier d'achat, la mémorisation d'un choix de langue, et les cookies de
sécurité.

## Les cookies déposés par Over'Learn

| Cookie               | Rôle                                     | Exempté ?                                         |
| -------------------- | ---------------------------------------- | ------------------------------------------------- |
| `sb-…-auth-token`    | session du compte parent (Supabase Auth) | Oui — authentification demandée par l'utilisateur |
| `ol_parent_unlocked` | le code parental vient d'être validé     | Oui — sécurité du service demandé                 |
| `ol_child`           | quel profil enfant joue sur cet appareil | Oui — fourniture du service demandé               |
| `ol_locale`          | langue d'affichage choisie               | Oui — cité par la CNIL                            |

Et ce qu'il n'y a **pas**, par décision de projet : aucun traceur publicitaire,
aucune mesure d'audience (même « anonyme »), aucun pixel, aucun partage avec un
tiers, aucun service externe chargé par la page. `poweredByHeader` est désactivé
et la télémétrie Next est éteinte.

## Décision

**Aucun bandeau de consentement aux cookies.**

Un bandeau pour des cookies strictement nécessaires serait non seulement
inutile, mais trompeur : il laisserait croire qu'il y a un choix à faire, et
entraînerait à cliquer « accepter » sans lire — exactement l'habitude que la
réglementation cherche à défaire. Pour une application utilisée par des enfants,
afficher une fenêtre de plus à fermer avant de travailler est un mauvais geste
pédagogique autant qu'un mauvais geste juridique.

En revanche, la liste des cookies et leur rôle **figurent dans la politique de
confidentialité** (section « Ce que nous ne faisons pas »), qui est lue et
acceptée à l'inscription.

## Ce qui ferait changer cette décision

L'ajout de **n'importe laquelle** de ces briques imposerait un bandeau, avec
refus aussi simple que l'acceptation, et devrait repasser par un ADR :

- une mesure d'audience, même auto-hébergée, si elle dépose un identifiant ;
- un lecteur vidéo, une police ou une carte chargés depuis un tiers ;
- un outil de support en direct, un pixel publicitaire, un test A/B.

Stripe en mode test (phase 2) sera à examiner : ses cookies de prévention de la
fraude sont généralement considérés comme nécessaires à la transaction demandée,
mais la page de paiement elle-même devra être revue à ce moment-là.
