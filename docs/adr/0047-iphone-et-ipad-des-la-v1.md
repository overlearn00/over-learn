# ADR 0047 — iPhone **et** iPad dès la V1

**Date :** 2026-11-29 · **Statut :** accepté · **Phase :** I0

## Contexte

Une application iOS peut être publiée pour l'iPhone seul. Un iPad l'exécute
alors en mode compatibilité : une fenêtre à la taille d'un iPhone, agrandie,
avec du texte flou et des cibles tactiles mal placées.

Pour ce produit, la question n'est pas théorique. **L'enfant qui lit un texte de
trois pages et écoute la synthèse vocale le fait souvent sur l'iPad familial**,
pas sur le téléphone du parent. C'est l'appareil du devoir du soir, du canapé,
de la table de cuisine ; le téléphone sert plutôt au parent qui regarde la
progression.

Deux options :

1. **iPhone d'abord, iPad en V2.** Moins de mises en page à vérifier tout de
   suite, mais une expérience dégradée sur l'appareil le plus probable pour la
   lecture. Et « V2 » voudrait dire : refaire la navigation, revoir chaque écran
   au-delà de 1024 points, rejouer toutes les captures.
2. **Les deux, dès le début.**

## Décision

**Les deux, dès la V1** (`TARGETED_DEVICE_FAMILY = 1,2`).

### Ce que cela engage concrètement

- **La mise en page suit les classes de taille**, jamais le modèle d'appareil.
  Le web a déjà fait ce travail : quatre largeurs de référence (375, 768, 1024, 1440) dans `tokens.json`, et l'accueil de l'élève range sa colonne latérale à
  droite **au-delà de 1024 px** par un placement explicite de grille. Les mêmes
  décisions se reposent sur iPad, avec `horizontalSizeClass`.
- **Les captures de recette sont faites sur trois appareils**, et le plan iOS le
  dit déjà pour I6 : un iPhone SE (le plus étroit), un grand iPhone, un iPad.
  C'est ce qui rend la décision tenable : la vérification est écrite dans le
  plan, pas laissée à la bonne volonté.
- **Multitâche et fenêtre partagée** : l'application doit supporter d'être
  réduite à la moitié de l'écran, parce que c'est le comportement par défaut
  d'une app iPad et que le refuser (`UIRequiresFullScreen`) est un réglage qu'on
  regrette. Conséquence : la largeur n'est jamais déduite de l'appareil.
- **L'orientation** : les deux, sur iPad. Sur iPhone, le portrait suffit pour la
  V1 — un lecteur de texte en paysage sur un écran de 4,7 pouces montre trois
  lignes, et le mode enfant n'a aucun écran qui gagne à tourner. À rouvrir si la
  recette avec les familles dit le contraire.

### Ce que cela ne veut pas dire

Pas d'écran **spécifique** à l'iPad en V1 : pas de vue à deux colonnes
maître-détail, pas de barre latérale permanente. Les mêmes écrans, respirant
mieux, avec une largeur de lecture bornée (`prose.measure`, `child.measure`,
`page.container` existent déjà dans les tokens de composant). Un écran de plus
est un écran de plus à tenir ; une largeur maximale est une ligne de token.

## Conséquences

- Chaque PR iOS fournit ses captures **iPhone et iPad**, clair et sombre — c'est
  déjà la règle du plan, cette ADR en explique le pourquoi.
- Le clavier matériel d'un iPad doit permettre de parcourir l'application : la
  navigation clavier est une exigence du projet (`CLAUDE.md`, §5), et sur iPad
  elle n'est plus hypothétique.
- Le visuel de l'App Store demandera des captures iPad à la soumission
  (phase I7) : prévu, puisque I6 les produit déjà.
- Android reposera la question avec les tablettes, et la réponse sera
  probablement la même, pour la même raison.
