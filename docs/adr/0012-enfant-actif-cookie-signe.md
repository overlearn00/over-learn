# ADR 0012 — L'enfant actif vit dans un cookie signé, et rien d'autre

**Date :** 2026-11-06 · **Statut :** accepté · **Phase :** 1

## Contexte

Un compte parent porte plusieurs profils enfants. Après l'écran « qui joue ? »,
l'application doit se souvenir du profil choisi, d'une page à l'autre et d'un
jour à l'autre. Où garder ce choix ?

1. **Une colonne en base** (`parents.active_child_id`). Mais le choix dépend de
   l'APPAREIL : la tablette du salon et le téléphone du parent ne jouent pas le
   même enfant. Une colonne unique les ferait se contredire.
2. **Le stockage local du navigateur** (`localStorage`). Inaccessible au rendu
   serveur : la première page s'afficherait sans savoir qui joue, puis
   changerait sous les yeux de l'enfant. Et illisible par le serveur, donc
   inutilisable pour protéger une route.
3. **Un cookie.**

## Décision

Un cookie `ol_child`, **signé** (HMAC-SHA256), `httpOnly`, `SameSite=Lax`,
`secure` en production, d'une durée d'un mois.

Ce qu'il contient : **l'identifiant du profil, et rien d'autre.** Pas le
prénom, pas le niveau. Un cookie qui porterait le prénom d'un enfant serait une
donnée personnelle déposée sur l'appareil, lisible par quiconque l'ouvre — y
compris sur un ordinateur partagé. Le prénom affiché en mode enfant vient d'une
lecture en base, soumise à la RLS.

La charge signée contient aussi **l'identifiant du compte** et une **date
d'expiration** :

- lier le compte empêche de réutiliser le cookie d'une session dans une autre
  (changement de compte sur le même appareil) ;
- la signature empêche d'écrire à la main l'identifiant de l'enfant d'une autre
  famille. La RLS refuserait de toute façon de le lire — c'est elle la vraie
  barrière — mais autant que la valeur soit déjà invalide.
- la vérification compare les signatures en **temps constant** : une comparaison
  naïve fuit le secret octet par octet, par le temps de réponse.

Le même mécanisme porte le second cookie applicatif, `ol_parent_unlocked`, qui
retient que le code parental vient d'être validé (trente minutes).

Le secret de signature est `OVERLEARN_COOKIE_SECRET`. En **production** il est
obligatoire, et d'au moins 32 octets : l'application refuse de servir sans lui.

Le repli sur la clé secrète Supabase, présent dans la première version, a été
retiré de la production lors de l'audit. Réutiliser la clé qui contourne la RLS
pour signer des cookies mélange deux rôles sans rapport : on ne peut plus la
faire tourner sans invalider tous les cookies, ni changer la signature sans
toucher à la clé la plus sensible du projet, et une seule fuite coûte deux
fois. En développement le repli reste, pour qu'une base locale neuve démarre
sans réglage supplémentaire.

## Conséquences

- Trois cookies en tout, tous strictement nécessaires : la session Supabase,
  le verrou parental, l'enfant actif. Un quatrième, non signé, retient la
  langue — il ne décide d'aucun accès. Voir
  [ADR 0013](0013-pas-de-bandeau-cookies.md).
- Changer le secret invalide les deux cookies signés : les parents reverront
  l'écran du code et celui du choix d'enfant. Sans conséquence sur les données.
- Le profil choisi ne suit pas d'un appareil à l'autre. C'est voulu.
- Si le profil est supprimé, le cookie est effacé dans la foulée, et une valeur
  périmée renvoie simplement à « qui joue ? ».
