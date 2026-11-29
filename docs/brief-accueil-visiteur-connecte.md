# Brief — l'accueil pour un visiteur déjà connecté

## Brief reçu d'Ibrahima le 2026-11-29, verbatim

> Small UI fix, next UI PR (no migration, merge after green CI, overlearn00): on
> the landing, when the visitor is signed in, (1) hide the "Sans compte, sans
> inscription" hint, which belongs to the demo button, and (2) the header menu
> shows "Espace parent" / "Se déconnecter" instead of "Connexion". e2e for both
> states. Report in French.

## Brief de travail, rédigé par Claude depuis celui-ci

> **Brief rédigé par Claude** (session principale), transmis à la session de ce lot.
> Il n'a pas été écrit mot pour mot par Ibrahima : ce fichier existe pour garder
> trace de ce qui a été demandé, conformément à la règle du projet.

Petite correction d'interface, AUCUNE migration, aucune nouvelle clé `ui_strings`
(les trois clés nécessaires existent déjà).

## Contexte

Le site public (accueil `/`, `/demo`, `/etablissements`) partage la coquille
`apps/web/components/site-shell.tsx`, écrite pour un visiteur SANS compte : la
barre propose « Connexion » et un bouton d'appel (« Créer un compte » ou
« Essayer la démo » selon le réglage `public_signup_open`). Mais un parent déjà
connecté peut tout à fait revenir sur l'accueil : le bandeau le sait déjà (il
affiche « Espace parent » à la place des deux boutons visiteur), la barre et
l'indice sous les boutons l'ignorent. C'est exactement ce que ce lot corrige.

## Ce qu'il faut livrer

### 1. `apps/web/app/page.tsx` — l'indice de la démo

La page connaît déjà `userId` (`const { client, userId } = await getOptionalUser()`).
Quand `userId` n'est pas nul, le bandeau affiche déjà le seul bouton « Espace
parent ». L'indice juste en dessous, `<p className="ol-hint">{t('site.cta.demo.hint')}</p>`
(« Sans compte, sans inscription. »), appartient au bouton de démonstration : il
ne doit plus s'afficher pour un visiteur connecté. `t('site.hero.note')` juste
après reste, lui, dans les deux états.

### 2. `apps/web/components/site-shell.tsx` — la barre

Ajouter une propriété REQUISE `signedIn: boolean` à `SiteShell`, et la
renseigner depuis `userId !== null` dans les quatre appels existants :
`apps/web/app/page.tsx` (1), `apps/web/app/demo/page.tsx` (2 appels),
`apps/web/app/etablissements/page.tsx` (1). Les trois pages appellent déjà
`getOptionalUser()` mais ne gardent que `client` : prendre `userId` aussi.

Préférer cette propriété explicite à un second `getOptionalUser()` dans la
coquille : `auth.getUser()` est un aller-retour réseau validé par le serveur
d'authentification, et la page vient de le faire.

Dans `ol-site-header__end`, quand `signedIn` est vrai, remplacer le lien
`/connexion` (`t('site.nav.signIn')`) par :

- un lien `ol-site-nav__link` vers `/espace-parent` portant `t('nav.parentArea')`
  (« Espace parent ») ;
- un `<form action={signOutAction}>` avec un bouton `type="submit"` portant
  `t('common.signOut')` (« Se déconnecter »). `signOutAction` vient de
  `@/app/actions` ; `apps/web/components/account-menu.tsx` montre le même motif
  (formulaire + action serveur, sans JavaScript), s'en inspirer pour les
  classes. L'action nettoie les cookies applicatifs et redirige vers `/`.

HORS PÉRIMÈTRE, à ne pas toucher : le bouton d'appel « Créer un compte » /
« Essayer la démo » de la barre reste tel quel dans les deux états. Si cela
paraît incohérent pour un parent connecté, le DIRE dans le rapport final, ne pas
le changer.

Tenir les règles de la charte : UN SEUL aplat corail par écran — le bouton de
déconnexion est au contour ou en élément de menu, jamais en corail, sinon il
entre en concurrence avec le corail du bandeau. Aucune couleur ni taille en
dur ; si une classe manque, réutiliser celles de `apps/web/app/globals.css`, ne
pas inventer de token.

### 3. e2e — les deux états

Dans `apps/web/e2e/16-site-public.spec.ts` (le fichier du site public, lire son
en-tête et son style : commentaires qui expliquent le POURQUOI, apostrophes
DROITES car c'est ce que contient le corpus `ui_strings`).

- État visiteur (déconnecté) : l'accueil montre « Sans compte, sans
  inscription. » et le lien « Connexion », et NE montre pas « Se déconnecter ».
  Un test existant peut être complété plutôt que dupliqué.
- État connecté : créer un compte par l'interface avec les aides de
  `apps/web/e2e/helpers.ts` (`uniqueEmail`, `signUpAndConfirm`, puis ce que le
  parcours exige — consentement, code parental, profil enfant), puis revenir sur
  `/` et vérifier que l'indice a disparu, que « Connexion » a disparu, et que
  « Espace parent » et « Se déconnecter » sont là. Vérifier aussi que le bouton
  de déconnexion marche : le cliquer, puis constater le retour à l'état visiteur
  sur `/`.
- Attendre les transitions, ne pas lire à travers une redirection : la PR 29 a
  été corrigée pour cela (`bbcec2f`), s'en inspirer plutôt que d'ajouter des
  `waitForTimeout`.

## Contrôles avant de pousser

- `pnpm verify` à la racine doit passer entièrement (tokens, barrières de code
  en dur et de lisibilité dys, format, lint, typecheck, build). C'est la
  barrière locale.
- NE PAS lancer `supabase start` ni `pnpm e2e` en local : Supabase local n'est
  pas gardé sur cette machine (règle de sobriété, disque à 93 %). Les e2e
  tournent en CI. Écrire les tests avec soin, puisque le premier essai est celui
  de la CI.
- Pas de fichier temporaire à la racine du dépôt.

## Fin de lot

1. Brancher sur une branche propre, commits en anglais (`fix(ui): ...`,
   `test(e2e): ...`).
2. Pousser et ouvrir la PR sur `overlearn00` (description en anglais, ce qui
   change et pourquoi, « no migration » explicite).
3. NE PAS fusionner : la fusion est faite en local par la session principale
   après CI verte.
4. Si la CI échoue, corriger et repousser jusqu'au vert, puis rendre compte.
5. Rapport final EN FRANÇAIS : ce qui a été livré, le numéro de PR, l'état de la
   CI, et chaque point du brief non livré avec sa raison.
