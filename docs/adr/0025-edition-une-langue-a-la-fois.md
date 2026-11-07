# ADR 0025 — L'administration édite une langue à la fois

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** 3a

## Contexte

Les champs traduisibles sont du JSONB par langue (`{"fr": "...", "en": "..."}`),
le français obligatoire. Il fallait décider à quoi ressemble le formulaire : les
langues côte à côte, ou une à la fois.

Pour un exercice, la question est plus sérieuse qu'une affaire de mise en page.
Les propositions portent des identifiants (`a`, `b`, `c`, `d`) qui relient la
bonne réponse enregistrée aux étiquettes de **toutes** les langues. Si une
traduction pouvait renommer ou réordonner ces identifiants, la bonne réponse ne
désignerait plus rien, et l'exercice deviendrait faux sans que personne ne voie
d'erreur.

## Décision

### Une langue à la fois, choisie par l'URL

`?lang=fr` ou `?lang=en`. Afficher les deux côte à côte doublerait la hauteur
de l'écran pour une traduction qui, le plus souvent, n'existe pas encore — et
rendrait invisible la seule règle qui compte : le français est obligatoire, le
reste est un bonus.

Quand la langue affichée est vide, l'écran le dit (« les enfants verront le
français ») au lieu de montrer des champs vides sans explication.

### La structure appartient au français

Dans un exercice :

- les **identifiants** de proposition viennent de la position dans le
  formulaire, jamais de la saisie ;
- le **nombre** de propositions se règle en français ; une autre langue traduit
  les étiquettes existantes et ne peut ni en ajouter ni en retirer ;
- la **bonne réponse** ne se règle qu'en français, parce qu'elle désigne une
  position et non un mot.

Dans un texte, le **thème** ne se règle qu'en français : ce n'est pas un champ
traduisible mais une clé de référentiel.

### Vider une langue la retire

Enregistrer un champ vide **supprime** la clé de langue au lieu d'écrire une
chaîne vide. La cascade de repli du projet (langue demandée → français → repli
embarqué) doit voir un trou et retomber sur le français ; une chaîne vide
afficherait un blanc à l'enfant.

Le français, lui, ne peut pas être vidé : l'écran refuse la saisie avant
d'écrire, et `has_fr` la refuserait de toute façon en base.

## Conséquences

- Traduire un exercice en anglais demande deux passages sur l'écran. C'est
  assumé : la traduction n'est pas le travail courant, la correction l'est.
- Changer l'ordre des propositions en français déplace la bonne réponse avec
  elles, puisqu'elle est recalculée depuis la position cochée. C'est le
  comportement attendu, et c'est pour cela que le formulaire la fait choisir
  explicitement à chaque enregistrement.
- Le type, la matière et le niveau d'un exercice ne se changent plus après la
  création : les tentatives déjà enregistrées deviendraient incomparables.
