# ADR 0043 — L'administration en tables, et le contenu du site public en base

Date : 2026-11-10 · Statut : accepté

## Contexte

Vingt-et-un écrans d'administration, construits phase après phase, tous bâtis
sur le même motif : une **pile de cartes**, une carte par élément, chacune
empilant son titre, son statut, ses dates et ses boutons — et, pour les thèmes,
les matières, les badges et les images, un **formulaire d'édition par carte**.

Trois conséquences, toutes vérifiées à l'écran.

1. **On ne peut pas comparer.** Sur quarante exercices, la pile fait quarante
   écrans de haut. « Lesquels sont encore en brouillon, et lequel n'a pas bougé
   depuis trois semaines » demande de défiler entre les lignes.
2. **Les formulaires répétés sont inutilisables au clavier.** Quatre thèmes,
   quatre champs `label`, quatre identifiants `label` dans le même document :
   chaque `<label for="label">` désigne le PREMIER, donc cliquer sur « Nom » de
   la quatrième ligne met le curseur dans la première, et un lecteur d'écran
   annonce quatre fois le même champ. Ce n'était pas un défaut de style.
3. **Le site public n'était pilotable que par la recherche.**
   `/admin/textes-interface` sait tout corriger — c'est une recherche sur mille
   clés. Elle répond à « où est le mot que j'ai vu » et pas du tout à
   « qu'est-ce qui s'écrit sur la page d'accueil ».

Et deux manques précis, hérités des phases B et C : les cinq groupes de la
colonne d'administration n'avaient pas d'intitulé (il aurait fallu une
migration), et les six questions fréquentes étaient douze clés `ui_strings` avec
leurs numéros écrits dans le code de la page — donc ni réordonnables, ni
complétables par une septième.

## Décision 1 — les listes sont des tables, et il n'y a qu'un formulaire

`components/admin-table.tsx` porte les briques : `DataTable` (en-têtes
`<th scope="col">`, légende qui dit le nombre de lignes, zone défilable
atteignable au clavier), `RowHead` (`<th scope="row">`, donc le lecteur d'écran
répète le titre de la ligne devant chaque cellule), `StatusPill`, `RowActions`,
`EmptyRow`, `Toolbar`.

Les écrans qui éditaient en ligne (thèmes, matières, badges, images, et la
nouvelle FAQ) ouvrent désormais **un seul formulaire**, par
`?modifier=<identifiant>` ou `?nouveau=1` — le parti pris déjà retenu pour les
formules d'abonnement, pour la raison écrite ci-dessus.

Ce qui reste des cartes : les blocs qui ne sont pas des listes (l'envoi d'une
image, l'invitation d'un membre, les compteurs par statut).

## Décision 2 — les questions fréquentes sont du CONTENU, pas des libellés

Table `faq_items` : `question` et `answer` en JSONB par langue (`fr`
obligatoire), `sort_order`, `status` à quatre états, RLS deny par défaut,
lecture publique du seul `published`. La migration **déplace** les six questions
existantes mot pour mot et supprime les clés devenues inutiles.

L'ordre se change par `move_faq_item(id, direction)`, **en SQL** : la fonction
verrouille les deux lignes et les échange. Côté formules, le même geste est
écrit en TypeScript ; cela marche sur le web et nulle part ailleurs. iOS et
Android réordonneront la FAQ avec le même appel.

## Décision 3 — la syntaxe des textes est vérifiée par la BASE

Depuis la PR 19, un texte peut porter un pluriel ICU. Le formateur ne devine
jamais : devant une accolade orpheline ou une branche `other` absente, il rend
le texte tel quel — donc avec ses accolades, sur l'écran d'un enfant.

`icu_message_error()` et un trigger sur `ui_strings` refusent trois familles de
fautes (OL061 accolades, OL062 pluriel, OL063 trou ou format inconnu). En base
et non dans l'écran, parce qu'un `ui_string` s'écrit depuis l'administration,
depuis un import CSV, depuis une migration, et demain depuis iOS. La migration
passe le corpus entier au crible et échoue si une ligne livrée est déjà
fautive : une règle installée sans vérifier l'existant laisse une base qui ne
respecte pas sa propre règle.

## Décision 4 — le visuel du bandeau est remplaçable, pas remplacé

Le bandeau de l'accueil montre l'écran RÉEL de l'élève dans un cadre de
téléphone, et c'est un bon choix : une capture vieillit le jour où l'écran
change, ce balisage non. Le réglage `site_hero_media_id` (nature `media`,
nouvelle) permet d'y poser une image de la médiathèque ; **vide par défaut**, le
repli est l'écran réel — jamais un carré gris. L'image doit être publiée, sinon
un visiteur ne la verrait pas.

## Conséquences

- Les tests de bout en bout qui désignaient `div.ol-card` désignent maintenant
  des rangées (`tbody tr`, `rowheader`). Cinq fichiers de tests mis à jour.
- Trois défauts trouvés en chemin et corrigés ici, parce qu'ils rendaient faux
  ce que l'administration affiche ou promet :
  1. **un texte d'interface ne pouvait pas être supprimé, en silence** :
     `ui_strings_role_guard` garde aussi le DELETE et finissait par
     `return new`, donc NULL — et un trigger BEFORE qui rend NULL annule la
     ligne. `delete` répondait « DELETE 0 » sans rien dire ;
  2. **le repli français était tronqué à mille textes** : PostgREST borne toute
     réponse à mille lignes sans erreur, et le corpus les a dépassées en phase
     F. L'export perdait les soixante-quatorze clés de l'espace professeur.
     `scripts/i18n-pull.mjs` pagine et VÉRIFIE le total annoncé ;
  3. **cinq libellés manquaient** : les trois actions de journal des formules
     (PR 21) et deux groupes de réglages (`lecture`, `site`) s'affichaient en
     clé brute.
- Une nature de réglage de plus (`media`) : `app_settings_validate` est
  redéfinie pour la connaître. C'était le point de conception à respecter —
  une nature inconnue est refusée.
