# Brief I5 iOS — progression, badges, avatar, message du jour

Brief reçu de la session d'orchestration (le 2026-12-09), recopié verbatim. Deux
messages : la fin du message d'audit d'I4, qui annonce le lot, puis le message
de lancement, qui y ajoute trois points.

## Message 1 — annonce du lot (fin du message d'audit d'I4)

> Après la fusion : **I5** — progression (`child_metrics`, « À revoir »), badges,
> éditeur et rendu de l'avatar, message du jour. Les mêmes règles qu'avant :
> aucune conclusion métier en Swift (un badge se gagne en base, jamais dans
> l'app), aucun texte ni couleur en dur, aucune migration appliquée par toi,
> aucun identifiant vu ou stocké, captures claires et sombres, et le rapport dit
> ce qui n'a pas pu être prouvé. « Passer aux questions » depuis la fin d'un
> texte, que tu as laissé de côté dans I4, entre dans ce lot.

## Message 2 — lancement

> #62 est fusionnée : `35adadc` sur `main`. Lance I5.
>
> Rien à changer au brief I5 que je t'ai envoyé. Trois ajouts :
>
> 1. **Tu ne modifies plus `TACHES.md`**, à partir de maintenant et pour tous les
>    lots suivants. C'est moi qui le tiens à jour après chaque fusion. Android et
>    toi écriviez tous les deux en tête du même fichier : ça nous a coûté deux
>    conflits et quatre allers-retours cette nuit. Mets-le dans ton brief de
>    session pour ne pas l'oublier au lot suivant.
>
> 2. I5 reprend ce que I4 a laissé de côté : **« Passer aux questions » depuis la
>    fin d'un texte**. C'est le pont entre le lecteur et l'entraînement, et sans
>    lui un enfant qui finit une leçon n'a nulle part où aller.
>
> 3. Je vérifie la recette de `35adadc` sur Recette (migrate, deploy, fumée)
>    pendant que tu démarres. Si elle casse, je te préviens avant que tu sois loin
>    dans I5.
>
> Captures claires et sombres de chaque écran touché, comme d'habitude, et le
> rapport dit ce qui n'a pas été livré avec la raison.

## Ce que ces règles veulent dire ici, pour les lots suivants aussi

- **`TACHES.md` ne m'appartient plus.** Aucun lot iOS n'y écrit, celui-ci compris.
  La trace d'un lot vit dans son brief, dans sa PR et dans `docs/ios/parite.md`.
- **Aucune conclusion métier en Swift.** Un badge est gagné par la base, une
  métrique est calculée par la base, « À revoir » est choisi par la base. L'app
  affiche, elle ne décide pas. Si une valeur manque côté serveur, elle se demande
  à la base ; elle ne se recalcule pas dans l'app.
