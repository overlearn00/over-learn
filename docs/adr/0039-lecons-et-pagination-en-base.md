# ADR 0039 — La leçon est une table, et la pagination vit en base

Date : 2026-11-08 · Statut : accepté

## Contexte

Les maquettes de la design v1 ouvrent un onglet « Cours » qui mélange des
« textes thématiques » et des « leçons », affichent « Page 1 sur 3 », et
proposent de « reprendre une ressource » là où on s'était arrêté. Trois choses
manquaient : un type de contenu, un découpage en pages, un avancement.

## Décision 1 — `lessons` est une table, pas une colonne sur `texts`

Trois raisons, dans l'ordre d'importance :

1. **la forme n'est pas la même.** Un texte est un corps de texte par langue ;
   une leçon est une suite de sections titrées, validée par un schéma JSON
   versionné — exactement comme un exercice depuis la phase 0 ;
2. **les règles de publication ne sont pas les mêmes.** Un texte doit porter un
   thème d'intérêt publié ; une leçon doit porter un résumé et une première
   section non vide ;
3. **une colonne « type » sur `texts` aurait rendu la moitié des colonnes
   facultatives**, et une colonne facultative est une colonne qu'on finit par
   oublier de remplir.

Ce que les deux partagent — matière, niveau, statut, historique, RLS, flux de
publication, import — passe par les **mêmes fonctions**. L'écran de lecture est
le même, et c'est ce que désigne le couple `(resource_type, resource_id)` :
le même motif que `content_revisions` depuis la phase 0.

## Décision 2 — le découpage en pages est calculé par Postgres

C'est contre-intuitif : découper un texte ressemble à de la mise en page.

Mais le numéro de page est **enregistré**. Si le web, iOS et Android ne
découpent pas à l'identique, « page 2 sur 3 » ne désigne pas le même passage
d'un appareil à l'autre, et l'enfant qui reprend ne retrouve pas où il en
était. Une règle écrite côté web ne serait appliquée que sur un client sur
trois — c'est la règle du projet depuis le départ.

`paginate_body` coupe sur les **paragraphes**, jamais au milieu d'un mot, et
ne coupe pas un paragraphe plus long qu'une page : mieux vaut une page longue
qu'une phrase tranchée en deux. La longueur visée est un **réglage**
(`reading_page_chars`, 900 par défaut), parce qu'elle devra être ajustée après
des tests avec de vrais élèves.

Une leçon, elle, n'est pas découpée : **une section = une page**, décidée par
l'autrice. C'est tout l'intérêt d'une leçon par rapport à un texte.

## Décision 3 — l'avancement se compte en pages VUES

`reading_progress.pages_seen` est un tableau de numéros de page, pas un
compteur. Un compteur laisserait croire qu'un enfant qui saute à la dernière
page a tout lu, et la barre d'avancement montrée au parent serait fausse.

Trois conséquences assumées :

- la table **n'a aucune politique d'écriture** et aucun privilège
  `INSERT`/`UPDATE`. Tout passe par `record_reading_progress`, qui compte les
  pages depuis la RESSOURCE et jamais depuis ce que dit le client. Sans cela,
  « terminé » s'obtiendrait en une requête ;
- le nombre de pages dépend de la **langue lue** : une traduction peut ne pas
  avoir le même nombre de paragraphes. En changeant de langue, `pages_total`
  est recalculé et les pages vues au-delà sont écartées — l'avancement se
  répare au lieu de mentir ;
- changer `reading_page_chars` redécoupe les textes, donc déplace les numéros
  déjà enregistrés. C'est pour cela que la ligne garde `pages_total` : une
  ressource redécoupée repart d'un avancement recalculé, et non d'un
  pourcentage impossible.

## Ce qui n'est pas fait

**La définition d'un mot touché.** Les maquettes la promettent ; la lecture à
voix haute est faite, la définition non. Il faudrait une source de définitions
adaptées du CP à la terminale, et ce choix appartient à Aïda — dictionnaire
sous licence, rédaction interne, API tierce : chacun a un coût et des
conséquences RGPD différentes. Plutôt qu'un bouton qui ne fait rien, un réglage
fermé (`reading_word_definitions_enabled`) : l'écran ne promet la définition
que le jour où la source existe.
