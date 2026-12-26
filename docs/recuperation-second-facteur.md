# Perdre son second facteur — procédure

Depuis la phase 3d, un compte d'équipe sans second facteur n'a accès à **rien** :
ni brouillons, ni écriture, ni écran d'administration. `is_staff()` ne rend vrai
qu'en `aal2`, et cette règle vit dans la base, pas dans les écrans. Un
contournement côté application n'existe donc pas.

Ce document dit quoi faire quand le téléphone est perdu, cassé ou réinitialisé.

> Depuis l'ADR 0092, tout ce qui se fait ici sur `/admin/securite` se fait aussi
> dans les applications iPhone et Android, sous **Sécurité**.

## D'abord : inscrire une seconde clé AVANT d'en avoir besoin

C'est la seule mesure qui évite tout le reste. Sur `/admin/securite`, une fois
la première clé vérifiée, l'écran propose d'en inscrire une seconde. À faire sur
un **autre appareil** que le premier : l'ordinateur du bureau, ou un
gestionnaire de mots de passe qui sait générer des codes à six chiffres.

Deux clés au maximum, par choix : chaque clé est une porte d'entrée de plus
(ADR 0035).

## Cas 1 — une clé perdue sur deux

Rien d'exceptionnel à faire.

1. Se connecter avec le mot de passe, puis présenter la clé restante.
2. Sur `/admin/securite`, retirer la clé perdue (le bouton « Retirer cette
   clé » de la ligne correspondante).
3. Inscrire une nouvelle seconde clé sur l'appareil de remplacement.

## Cas 2 — les deux clés perdues, un autre administrateur est disponible

Le compte peut toujours se connecter avec son mot de passe : il arrive sur
`/admin/securite`, qui est le seul écran ouvert en `aal1`. Mais il ne peut pas
inscrire de nouvelle clé tant que les anciennes comptent dans la limite.

L'autre administrateur efface les facteurs du compte :

1. Ouvrir la console Supabase du projet, section **Authentication → Users**.
2. Chercher le compte par son adresse, ouvrir sa fiche.
3. Supprimer ses facteurs MFA.

Puis le titulaire se reconnecte : l'écran de sécurité lui propose d'inscrire une
clé, comme à son premier jour.

> **Pourquoi pas un bouton dans l'administration ?** Un administrateur pouvant
> effacer le facteur d'un autre administrateur depuis l'écran transformerait un
> mot de passe volé en prise de contrôle complète. Le détour par la console est
> délibéré : il demande un accès que l'application ne donne pas.

## Cas 3 — les deux clés perdues, et c'est le DERNIER administrateur

C'est le cas qui justifie à lui seul la seconde clé. Personne dans
l'application ne peut aider : le garde-fou du dernier administrateur (phase 0)
interdit de se retrouver à zéro administrateur, et aucun autre compte n'a le
droit d'effacer un facteur.

Seule issue : l'accès **propriétaire du projet Supabase** (Ibrahima).

1. Console Supabase → **Authentication → Users** → le compte → supprimer ses
   facteurs MFA.
2. Si l'accès au tableau de bord est lui-même perdu, la récupération passe par
   le compte Supabase et son propre second facteur. C'est la racine : aucune
   procédure interne au produit ne remplace cela.

**Conséquence à accepter telle quelle :** la continuité de l'administration
d'Over'Learn repose, en dernier ressort, sur l'accès au compte Supabase. Ce
n'est pas un défaut qu'on corrigera par du code ; c'est une raison de garder au
moins deux administrateurs, chacun avec deux clés.

## Ce que la procédure ne couvre pas

- **Aucun code de récupération à usage unique.** C'est un secret à montrer une
  fois, à ranger dans un fichier, et valable des mois. La seconde clé rend le
  même service sans créer ce secret (ADR 0035).
- **Aucune alerte** n'avertit un membre d'équipe qui n'a qu'une seule clé.
  L'écran de sécurité le dit quand il y va ; rien ne le lui rappelle.
- **Aucun facteur par courriel ou par SMS.** Un second facteur envoyé à la boîte
  qui sert aussi à réinitialiser le mot de passe n'est plus un second facteur.
