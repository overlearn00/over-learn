# ADR 0040 — La base migre avant l'application, et c'est GitHub Actions qui déploie

Date : 2026-11-08 · Statut : accepté

## Contexte

`main` portait les phases 0 à 4 depuis le 2026-11-07 et n'était pas en ligne.
Deux causes, de nature différente :

1. **Le plan Hobby de Vercel refuse un déploiement Git dont l'auteur du commit
   n'est pas membre de l'équipe** sur un dépôt privé. Comme le dépôt est privé
   et que les commits d'Over'Learn ne sont pas tous signés par le compte
   propriétaire, les déploiements automatiques étaient rejetés. Le contournement
   trouvé — fusionner depuis une seule machine, avec une seule adresse — n'est
   pas une solution : il fait dépendre la mise en ligne d'un poste.
2. **Rien ne liait l'ordre des deux déploiements.** Vercel part dès que `main`
   bouge ; les migrations, elles, n'avancent que si quelqu'un lance
   `supabase db push`. L'application neuve rencontrait donc l'ancienne base.
   Le 2026-11-06, le site en ligne affichait « Lecture de `ui_strings`
   impossible » : l'application attendait une table que la base distante
   n'avait pas encore.

Le second point est le vrai sujet. Le premier n'est qu'une contrainte de plan
tarifaire — mais les deux ont la même réponse.

## Décision — une seule chaîne, dans un ordre imposé

Un workflow `deploy.yml` déclenché par `push` sur `main` enchaîne trois étapes
liées par `needs` :

```
ci (workflow_call sur ci.yml) → migrate (supabase db push) → deploy (vercel deploy --prod)
```

Et le déploiement automatique de Vercel est **coupé**, dans le dépôt, par
`apps/web/vercel.json` :

```json
{ "git": { "deploymentEnabled": { "main": false } } }
```

### Pourquoi la base d'abord

Une migration ajoute presque toujours quelque chose que l'application nouvelle
utilise : une colonne, une fonction, une clé de `ui_strings`. L'ordre inverse
donne une fenêtre — quelques secondes ou quelques heures — pendant laquelle
l'application demande ce qui n'existe pas encore. L'inverse est bien plus sûr :
une base migrée en avance porte des colonnes que l'ancienne application
n'utilise pas, et elle ne s'en plaint pas.

Corollaire tenu par le `needs` : **une migration qui échoue ne déploie rien.**
L'application reste celle d'avant, qui fonctionnait avec la base d'avant.

### Pourquoi par jeton et non par l'intégration Git

Parce que `vercel deploy` ne passe pas par la vérification de l'auteur du
commit, et parce que la décision du déploiement appartient alors au dépôt, pas
au tableau de bord d'un tiers. Le réglage est lisible, versionné, relu en
revue — un interrupteur dans une interface web ne l'est pas.

### Pourquoi réutiliser `ci.yml` plutôt que recopier ses jobs

`workflow_call`. Une seule définition des barrières : ce qui bloque une _pull
request_ bloque une mise en ligne. Deux copies auraient divergé, et c'est la
copie la plus permissive qui aurait été celle du déploiement.

Conséquence assumée : `ci.yml` ne se déclenche plus sur `push: main`, sinon les
trois jobs tourneraient deux fois à chaque fusion. Les minutes d'Actions d'un
dépôt privé sont comptées — c'est aussi pourquoi le job `e2e` est sauté quand un
changement ne touche que de la documentation, et pourquoi la construction de
l'application est faite par Vercel et non par le runner.

## Ce qui reste manuel, et pourquoi

- **Nommer le premier administrateur** (`docs/premier-admin.md`) : une migration
  donnerait l'administration à une adresse personnelle sur toute base où les
  migrations tournent, celle de la CI comprise.
- **Charger le contenu de démonstration**
  (`supabase/snippets/contenu-demo.sql`) : du contenu n'est pas du schéma, et il
  doit pouvoir partir d'un clic.
- **Les réglages du tableau de bord Supabase** (TOTP, inscriptions, URL de
  redirection, modèle de courriel d'invitation, SMTP) : ils n'ont pas de
  représentation dans le dépôt. D'où la liste de `docs/environnements.md`.

## Conséquences

- Une fusion dans `main` met en ligne sans qu'aucune machine particulière soit
  impliquée, et sans qu'on ait à se souvenir de l'ordre.
- Six secrets vivent dans GitHub, créés et collés par Ibrahima. Aucun ne figure
  dans le dépôt, et aucun n'est affiché dans les traces d'exécution.
- Un environnement de **production** séparé sera créé plus tard : il lui
  suffira d'un second workflow, ou du même avec d'autres secrets. L'ordre, lui,
  ne changera pas.
