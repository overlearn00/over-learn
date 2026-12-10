# Captures du lot O3 — le verrou de marque sur le site

Prises le 2026-12-10 sur le serveur de développement (`pnpm --filter @over-learn/web run dev`),
par le Chromium du cache de Playwright. Aucune image n'a été téléchargée.

Le socle Supabase local n'était pas allumé, et CLAUDE.md interdit de le lancer sans
l'accord d'Ibrahima : les pages servies le sont donc avec les textes de repli
(`packages/i18n/fallback.fr.json`) et le contenu de démonstration. Cela ne change
rien à ce qu'on vient vérifier ici — le verrou, ses encres et ses tailles.

| Fichier                                                 | Ce qu'il montre                                                                 |
| ------------------------------------------------------- | -------------------------------------------------------------------------------- |
| `accueil-1280-{clair,sombre}.png`                       | l'accueil public. **Un seul corail** : « Essayer la démo ». Le verrou est indigo. |
| `accueil-375-{clair,sombre}.png`                        | la même, au téléphone : le verrou **en petit** dans la barre repliée              |
| `verrou-barre-{clair,sombre}.png`                       | ce verrou de barre, grossi six fois — bulle, « OL », sourire, pointe               |
| `accueil-375-texte-150-{clair,sombre}.png`              | au **plus gros réglage de taille de texte** du site (`--ol-text-scale` = 1,5)      |
| `verrou-texte-150-{clair,sombre}.png`                   | le verrou à ce réglage : il grandit avec le mot, aucune taille n'est figée         |
| `connexion-1280-{clair,sombre}.png`                     | l'écran de connexion : le symbole **une seule fois**, dans la barre du haut        |
| `pied-de-page-{clair,sombre}.png`                       | le pied de page : le logotype **seul**, sans symbole, comme déclaré                |

## Ce que les captures ont changé

La première série montrait `/connexion` avec **deux** verrous — celui de la barre
du haut et celui du panneau de marque. Le panneau a perdu son symbole à cause de
cette capture, et la raison est déclarée dans `scripts/check-logo-accent.mjs`.

## Ce qui n'est pas ici

La **barre du haut de l'application connectée** (`/espace-parent` et la suite) :
ces routes demandent une session, donc la base. `/connexion` montre la même barre,
et c'est elle qu'on voit en haut à gauche de ces captures.
