# ADR 0003 — Design tokens en trois couches

**Date** : 2026-11-06 · **Statut** : accepté

## Contexte

La charte graphique n'est pas encore livrée. Il faut construire des écrans sans
connaître les couleurs finales, et sans refonte à leur arrivée.

## Décision

`packages/design-tokens/tokens.json`, trois couches :
`primitives` (gris chauds, échelles) → `semantic` (`surface.page`,
`text.primary`, `feedback.*`) → `component` (`button.primary.bg`, `card.padding`).
Un composant ne référence jamais une primitive : le générateur échoue si c'est
le cas.

## Pourquoi

Quand la charte arrivera, seule la couche `semantic` sera remappée. Sans cette
couche intermédiaire, chaque composant référencerait une couleur et la refonte
serait un chantier.

## Conséquences

- Les sorties (`tokens.css`, `tokens.ts`, `Tokens.swift`, `Tokens.kt`) sont
  générées et committées ; la CI échoue si elles divergent de `tokens.json`.
- Tailwind v4 reçoit `--color-*: initial` : la palette par défaut est
  **supprimée**, donc `bg-blue-500` n'existe pas et ne peut pas être écrit.
- Le contraste WCAG AA est vérifié par script sur les paires déclarées dans
  `tokens.json`, en thème clair ET sombre (30 paires en phase 0).
- Le fond de page est un gris chaud, jamais du blanc pur (lisibilité dys).
