# ADR 0008 — Périmètre de la phase 0 : les tables reportées en phase 1

**Date** : 2026-11-06 · **Statut** : accepté · **Décision à confirmer par Ibrahima**

## Contexte

Un audit demande d'« aligner sur `docs/brief-phase-0.md` » en ajoutant neuf
tables (`themes`, `content_revisions`, `media`, `attempts`, `student_badges`,
`avatar_items`, `avatar_messages`, `subscriptions`, `tutor_leads`), un contenu
d'exercice typé validé par JSON Schema via `pg_jsonschema`, un code PIN
parental, des préférences de lecture et un avatar sur `children`.

**La prémisse est inexacte.** Le brief ne contient aucune de ces tables : il
liste onze tables et place explicitement en « Hors phase 0 » l'avatar, les
tentatives et la progression, les badges gagnés, les tuteurs, Stripe et les
abonnements. Il n'y a donc pas d'écart à corriger entre le code et le brief —
il y a une proposition d'élargir le périmètre.

## Décision

La phase 0 reste fermée sur son périmètre. Ces éléments sont du travail de
phase 1, à ouvrir explicitement.

## Pourquoi

1. **Une table sans écran est une hypothèse figée.** `attempts` suppose qu'on
   sait déjà ce qu'on mesure (temps de réponse ? tentatives multiples ?
   indices ?). `subscriptions` suppose un modèle Stripe arrêté. Écrire ces
   schémas avant les écrans, c'est inventer des colonnes qu'il faudra migrer.
2. **Chaque table coûte sa sécurité.** Neuf tables, ce sont neuf jeux de
   politiques RLS et leurs tests de tentative d'accès. Sur des données
   d'enfants, poser des tables non exercées par un écran est un risque net.
3. **`pg_jsonschema` est une dépendance à instruire.** L'extension n'est pas
   activée par défaut sur Supabase et elle contraindrait le format du contenu
   avant qu'Aïda ait produit un seul exercice réel.
4. Le brief a été validé tel quel avant exécution. L'élargir en cours de route
   sans le dire reviendrait à livrer autre chose que ce qui a été approuvé.

## Ce qui est tout de même retenu de l'audit

Les points de sécurité et d'outillage, eux, étaient justes et sont appliqués :
privilèges `EXECUTE` repris à `anon`, `app_now` vérifiant l'appelant,
protection du dernier administrateur, tests associés, CI corrigée, et le Pitch
rétabli comme document de référence (CP → Terminale).

## Conséquences

- Ces neuf tables, le JSON Schema, le PIN parental et les champs d'avatar sont
  inscrits dans `TACHES.md` comme chantier de phase 1.
- Si Ibrahima veut les voir en phase 0, c'est une décision produit : le brief
  doit être modifié d'abord, et les écrans correspondants pensés en même temps.
