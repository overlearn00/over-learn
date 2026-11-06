# ADR 0014 — Six profils enfants par compte, réglables sans migration

**Date :** 2026-11-06 · **Statut :** accepté · **Phase :** 1

## Contexte

Un compte parent peut créer des profils enfants. Sans limite, une boucle de
trois lignes contre l'API REST publique de Supabase en crée dix mille : c'est
un abus gratuit à commettre et coûteux à subir. Il faut donc une borne.

Deux questions distinctes : **quel nombre**, et **où l'écrire**.

## Décision

### Le nombre : six

Au-delà de six, ce n'est plus une famille mais une classe, et l'usage change :
un enseignant a besoin de groupes, de suivi collectif, d'une autre facturation.
Six couvre les fratries réelles, y compris recomposées, et garde une borne
contre la création automatisée. La base refuse tout réglage hors de l'intervalle
1–12.

### L'endroit : `app_settings`, appliqué par un trigger

- La valeur vit dans la table `app_settings` (`max_children_per_account`),
  lisible par tous, écrivable par le rôle `admin` seulement. L'administration
  pourra l'ajuster en phase 3 **sans migration ni déploiement**, comme pour les
  niveaux scolaires et les textes d'interface.
- Un trigger `children_limit_guard` sur `children` la fait respecter, et lève
  `OL002`. Il verrouille au passage la ligne du parent (`for update`) : deux
  insertions simultanées ne doivent pas passer la limite chacune de leur côté.
- `app_settings` n'est **pas** un fourre-tout : un trigger de validation refuse
  toute clé inconnue. Ajouter un réglage demande une migration, donc d'écrire
  quelque part ce que ce réglage veut dire. Sans cela, la table deviendrait
  l'endroit où les règles métier viennent se cacher.
- Un second trigger interdit de changer le compte propriétaire d'un profil
  (`OL007`) : sans lui, déplacer un enfant d'un compte à l'autre contournerait
  la limite — et ce n'est de toute façon pas un geste produit.

Côté interface, le bouton « ajouter un enfant » disparaît à la limite et laisse
place au message `error.OL002`. Ce n'est qu'un affichage : la base refuserait
l'écriture de toute façon.

## Conséquences

- La limite peut changer en production sans déploiement. Elle peut donc aussi
  être changée par erreur : d'où l'intervalle 1–12 imposé par la base.
- Le nombre est lu à chaque insertion. Une lecture d'une ligne indexée par clé
  primaire : négligeable.
- Si l'offre évolue vers un usage scolaire, ce n'est pas cette limite qu'il
  faudra lever, c'est un autre produit qu'il faudra concevoir.

## Vérifications

`supabase/tests/90_consent_and_children.sql` : six profils acceptés, le septième
refusé (OL002), limite abaissée appliquée immédiatement, parent incapable de
relever la limite (écriture sans effet), clé de réglage inconnue refusée,
changement de propriétaire refusé (OL007).
