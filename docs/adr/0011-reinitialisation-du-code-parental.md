# ADR 0011 — Réinitialiser le code parental oublié : la connexion récente

**Date :** 2026-11-06 · **Statut :** accepté · **Phase :** 1

## Contexte

Le code parental (4 à 6 chiffres) protège l'espace parent et la sortie du mode
enfant. Son attaquant n'est pas un inconnu sur Internet : c'est **l'enfant**,
qui tient le téléphone et se trouve déjà dans la session de son parent.

Il faut donc une sortie de secours quand le parent oublie son code, sans que
cette sortie devienne la porte d'entrée de l'enfant. Les options :

1. **Envoyer un courriel de réinitialisation.** Fonctionne, mais lent, et
   l'enfant a parfois accès à la boîte du parent sur le même appareil.
2. **Redemander le mot de passe du compte dans un formulaire**, le comparer
   nous-mêmes. Cela veut dire manipuler un mot de passe en clair dans notre
   code, pour refaire — moins bien — ce que fait déjà GoTrue.
3. **Exiger une connexion par mot de passe RÉCENTE**, vérifiée en base à partir
   du jeton signé.

## Décision

Option 3, fenêtre de **cinq minutes**, vérifiée par `public.reset_parent_pin()`.

- L'âge de la connexion est lu dans le jeton lui-même : `amr`, la liste des
  moyens d'authentification avec leur horodatage, signée par Supabase. Un
  client ne peut donc pas la falsifier, et nous n'avons aucun mot de passe à
  manipuler.
- **Seul `amr` fait foi.** Un jeton sans trace exploitable donne « âge
  inconnu », et l'inconnu est traité comme une connexion ancienne : un doute
  sur la fraîcheur ferme la porte, il ne l'ouvre pas.
- Méthodes acceptées : `password`, `otp`, `magiclink`, `recovery`,
  `email/signup` et `oauth`. Cette dernière est là pour « Se connecter avec
  Apple », prévu avec la version iOS : sans elle, ces comptes n'auraient
  aucune sortie de secours. Le rafraîchissement d'un jeton n'y figure pas —
  une session laissée ouverte toute la journée ne rajeunit pas.
- L'heure de comparaison est `now()`, **pas** `app_now()`
  ([ADR 0005](0005-app-now.md)) : `amr` est horodaté par le serveur
  d'authentification sur l'horloge réelle.
- La réinitialisation **lève le verrouillage** de quinze minutes : la preuve
  apportée (le mot de passe) est plus forte que le code qu'elle remplace.
- La même exigence (`require_fresh_login(300)`) protège la **suppression du
  compte**. Une fonction, deux appelants : les deux actions les plus
  irréversibles demandent exactement la même chose.

Côté interface, l'écran « code oublié » ne demande pas de mot de passe : il
propose de **se reconnecter**. C'est GoTrue qui vérifie, pas nous.

## Conséquences

- Un parent qui a oublié son code doit se reconnecter. C'est une friction
  assumée : c'est précisément ce que l'enfant ne peut pas faire.
- La fenêtre de cinq minutes est en dur dans l'appel (`require_fresh_login(300)`).
  La changer demande une migration — acceptable pour une valeur de sécurité, à
  l'inverse de la limite d'enfants ([ADR 0014](0014-limite-enfants-reglage.md)).
- Un jeton sans `amr` ferme la porte. Si un futur fournisseur d'identité n'en
  écrivait pas, ses comptes n'auraient pas de sortie de secours tant que sa
  méthode n'est pas ajoutée à la liste. C'est le bon sens du défaut : on
  ajoute une méthode en connaissance de cause, on n'en accepte pas une par
  inadvertance.

## Vérifications

`supabase/tests/91_pin_reset_fresh_login.sql` : connexion fraîche acceptée,
connexion par fournisseur externe acceptée, connexion vieillie refusée (OL004),
jeton **sans `amr` mais avec un `iat` tout frais** refusé, rafraîchissement de
jeton refusé, verrou levé après réinitialisation, suppression de compte refusée
sur connexion ancienne. Côté interface :
`apps/web/e2e/02-code-parental.spec.ts`.

## Révision du 2026-11-06 (audit)

La première version retombait sur `iat` quand `amr` manquait, et comparait avec
`app_now`. Les deux étaient faux : `iat` est réécrit à **chaque
rafraîchissement de jeton**, donc au moins toutes les heures, sans que personne
n'ait rien saisi — une session vieille de trois jours se présentait comme
neuve. Et une heure décalée ne se compare pas à une heure réelle. Les deux sont
corrigés par la migration `20261106160000_login_age_real_clock.sql`.
