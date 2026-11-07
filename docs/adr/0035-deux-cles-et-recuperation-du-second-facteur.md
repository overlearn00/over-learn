# ADR 0035 — Deux clés par compte d'équipe, et une procédure de récupération écrite

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** 4

## Contexte

Depuis la phase 3d, `is_staff()` ne rend vrai qu'en `aal2` : un membre d'équipe
sans second facteur n'a accès à rien. C'est la bonne décision, et elle a une
conséquence qui n'avait pas été traitée.

**Un téléphone perdu ferme l'administration à son titulaire.** Et si ce
titulaire est le dernier administrateur, elle est fermée à tout le monde : il
n'existe personne pour effacer son facteur, et le garde-fou du dernier
administrateur (phase 0) empêche justement qu'il y ait zéro administrateur.

Over'Learn compte deux personnes. Le scénario n'est pas théorique.

## Décision

### Deux facteurs TOTP par compte, pas un, pas dix

L'écran de sécurité propose d'inscrire une seconde clé dès qu'une première est
vérifiée, et refuse la troisième.

- **Une seule** rend la perte d'un appareil irrécupérable.
- **Deux** couvrent le cas réel : une clé sur le téléphone, une dans le
  gestionnaire de mots de passe de l'ordinateur.
- **Au-delà**, on ne sait plus combien de clés traînent sur combien de machines,
  et chaque clé est une porte d'entrée de plus.

### Un seul champ de code, même avec deux clés

Deux formulaires porteraient deux fois l'étiquette « Code à six chiffres » :
un lecteur d'écran les annoncerait de façon indistinguable. Le choix de la clé
passe donc par une liste, affichée seulement quand il y en a plusieurs.

### Pas de code de récupération à usage unique

Un code de récupération est un secret qu'il faut montrer une fois, que l'on
range dans un fichier, et qui reste valable des mois. Une seconde clé TOTP
rend le même service sans créer ce secret-là. Si l'usage montre que ça ne suffit
pas, la décision se révise ; elle ne se devine pas maintenant.

### La procédure est écrite, et elle suppose un accès à la base

`docs/recuperation-second-facteur.md`. Elle couvre les trois cas : une clé
perdue sur deux, les deux clés perdues avec un autre administrateur disponible,
et les deux clés perdues sans autre administrateur — ce dernier cas exigeant la
console Supabase, c'est-à-dire un accès que seul Ibrahima a.

## Conséquences

- Retirer sa dernière clé reste possible depuis l'écran : l'écran de sécurité
  s'ouvre en `aal1`, donc le compte peut en inscrire une nouvelle. Ce n'est
  jamais un cul-de-sac tant que l'accès au courriel et au mot de passe est
  conservé.
- `supabase/config.toml` autorise déjà dix facteurs côté serveur ; la borne à
  deux est posée par l'application. Un changement d'avis ne demande donc pas de
  migration.
- Ce qui n'est PAS fait : aucune alerte quand un membre d'équipe n'a qu'une
  seule clé. L'écran le dit quand il y va, et rien ne le rappelle autrement.
