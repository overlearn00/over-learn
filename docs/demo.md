# Démonstration en cinq minutes

Sur <https://over-learn.vercel.app> — l'environnement de **recette**. Aucune
famille réelle n'y est inscrite, et l'inscription publique y est fermée : on
montre donc la démonstration sans compte, puis un compte de test.

Minutage indicatif. Si le temps manque, sauter l'étape 5 : elle intéresse
Aïda et l'équipe, pas un parent.

---

## Avant (la veille, cinq minutes)

1. **Le contenu est là.** `/admin` → la grille de couverture. La case du niveau
   que vous allez montrer ne doit pas dire « Rien de publié ». Si elle le dit,
   publiez un exercice et une lecture à ce niveau, ou changez de niveau.
2. **La démonstration est ouverte.** `/admin/reglages` → `demo_mode_enabled`
   à vrai.
3. **Un compte de famille de test** existe, avec un enfant et un code parental
   que vous connaissez (`/admin/simulation` les liste).
4. **Deux onglets** préparés : le site public, et `/admin` déjà connecté avec
   le second facteur — l'écran de code à six chiffres au milieu d'une
   démonstration coûte une minute et toute l'attention.

---

## 1. Ce que le produit promet · 60 s · `/`

Le bandeau : la phrase, et à côté **l'accueil réel de l'élève** dans un cadre de
téléphone. Dire que ce n'est pas une image mais l'écran lui-même : il suit le
produit.

Descendre : les trois promesses, puis « Comment ça marche » en trois étapes.

**Jouer la question de reformulation** posée dans la page. Répondre **faux**
volontairement : c'est l'explication qui est le produit, pas la bonne réponse.

> Ce que vous montrez : on n'apprend pas en cochant juste, on apprend en lisant
> pourquoi.

---

## 2. Essayer sans compte · 90 s · bouton « Essayer la démo »

L'accueil d'un élève, un exercice avec son explication, une lecture.

Dire ce qui ne s'y passe pas : **aucun compte, aucune écriture**. Un parent
peut regarder avant de décider quoi que ce soit, et un établissement peut la
laisser ouverte sur un poste.

---

## 3. Une famille, pour de vrai · 90 s

Se connecter avec le compte de test, puis **« Qui joue ? »** → l'enfant.

- L'accueil : la série en cours, l'exercice du jour, une ressource à reprendre.
- Ouvrir l'exercice du jour, répondre, montrer le **panneau de retour** : la
  couleur, l'avatar, l'explication, et la bonne réponse dite en toutes lettres.
- Terminer la série jusqu'à l'écran de fin.

> Ce que vous montrez : l'enfant n'a ni adresse électronique, ni mot de passe,
> ni moyen d'acheter quoi que ce soit. Le compte est celui du parent.

---

## 4. Ce que le parent voit · 45 s · `/espace-parent`

Le **code parental** est demandé : le dire à voix haute, c'est la frontière
entre les deux espaces.

Une carte par enfant : série, un anneau par matière, derniers badges. Pas les
réponses de l'enfant une par une — montrer `/espace-parent/reglages` et le
réglage qui décide de ce que le parent voit.

---

## 5. Ce qu'Aïda change sans développeur · 45 s · `/admin`

1. Le **tableau de bord** : les quatre chiffres, puis la grille de couverture.
   Pointer une case vide : « voilà ce qu'on écrit cette semaine ».
2. `/admin/site` → ouvrir **Bandeau d'accueil**, corriger un mot, enregistrer.
3. Recharger l'onglet du site public : le mot a changé. **Aucun déploiement.**

Si le temps le permet : `/admin/faq`, ajouter une question, la publier, la
remonter d'un rang, et la montrer sur l'accueil.

---

## Si quelque chose ne marche pas

- **Une page met trois secondes.** C'est un démarrage à froid de la fonction
  serveur ; la seconde visite répond en moins de 300 ms. Recharger avant de
  commencer évite la question.
- **L'exercice du jour est déjà fait.** L'accueil le dit (« fait aujourd'hui »).
  Passer par l'onglet « Exercices » pour en lancer une autre série.
- **Un écran d'administration refuse une écriture.** Vérifier le rôle et le
  second facteur dans la barre du haut : les deux y sont écrits.
- **La démonstration est fermée.** `demo_mode_enabled` est à faux ; le site
  propose alors la connexion à la place, et le bouton change de libellé.

Les captures de tous les écrans, aux quatre tailles, sont dans
`docs/screens/design-v2/`.
