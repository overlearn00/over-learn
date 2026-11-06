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
- À défaut d'`amr` (jeton minimal), on retombe sur `iat`. Si rien n'est
  exploitable, la fonction **refuse** : un doute sur la fraîcheur ferme la
  porte, il ne l'ouvre pas.
- Le simple rafraîchissement d'un jeton n'apparaît pas dans `amr` : une session
  laissée ouverte toute la journée ne rajeunit pas.
- L'heure utilisée est `app_now(parent)`, pas `now()`. Conséquence pratique :
  sur un compte de test, avancer l'heure vieillit la connexion, donc le refus
  se teste en une seconde au lieu d'attendre cinq minutes. Le sens du décalage
  joue d'ailleurs du bon côté — avancer l'heure resserre la fenêtre.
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
- Un compte de test au décalage **négatif** verrait une fenêtre élargie. Les
  décalages n'existent que sur les comptes de test, et le trigger l'impose ;
  c'est le prix de la testabilité, et il est écrit ici.

## Vérifications

`supabase/tests/91_pin_reset_fresh_login.sql` : connexion fraîche acceptée,
connexion vieillie refusée (OL004), jeton sans trace refusé, verrou levé après
réinitialisation, suppression de compte refusée sur connexion ancienne.
Côté interface : `apps/web/e2e/02-code-parental.spec.ts`.
