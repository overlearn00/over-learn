# ADR 0004 — Textes d'interface en base, repli français généré

**Date** : 2026-11-06 · **Statut** : accepté

## Contexte

Aïda, non développeuse, doit corriger un libellé sans déploiement. L'app doit
afficher quelque chose avant la réponse réseau et fonctionner hors-ligne.

## Décision

Table `ui_strings` (`key`, `lang`, `value`, `context`). Les champs traduisibles
du contenu sont du JSONB par langue, avec le français obligatoire (contrainte
`has_fr`). Le fichier `packages/i18n/fallback.fr.json` est **généré** depuis la
base par `pnpm i18n:pull`.

## Pourquoi

Un fichier JSON édité à la main deviendrait une seconde source de vérité, qui
divergerait. Généré, il reste une photo de la base, et la CI échoue s'il n'est
pas à jour.

## Conséquences

- `t(key)` ne prend pas de texte par défaut en argument : impossible d'écrire un
  libellé en dur par distraction.
- Une clé introuvable rend une chaîne vide et s'inscrit dans `t.missing` :
  jamais un `home.cta.start` affiché à un élève.
- L'ordre de repli est : langue demandée → français de la base → français embarqué.
