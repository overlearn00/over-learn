# Lot P1 — une base de production, et un déploiement qui sait où il va

> **Ce brief a été rédigé par Claude**, pas par Ibrahima. Il naît du dépôt sur
> l'App Store préparé le 2026-12-10 : `docs/ios/depot-app-store.md` § 0.5 nomme
> « un projet Supabase de production » comme la dernière des cinq décisions, et
> la seule dont l'absence ne se voit pas. Ce brief décrit le travail ; la
> création du projet chez Supabase reste la décision et le geste d'Ibrahima.

## 1. Le danger, dit sans adoucissement

Tout vit sur **Recette** : le site public, l'administration d'Aïda, et la clé
publiable qu'emporte l'application iOS. Le fichier du dépôt le formule mieux
que moi — si on publie en l'état, « techniquement l'envoi passe et l'app
fonctionne, **c'est précisément ce qui la rend dangereuse** ». Les prénoms et
les niveaux des premières familles atterriraient dans la base où les tests
écrivent et effacent. Ce sont des données de mineurs.

Ce n'est pas une panne qu'on verrait : c'est un succès qui ment.

## 2. Ce que j'ai vérifié, et qui change la nature du lot

Le problème n'est pas « on ne sait pas déployer en production ». Il est pire,
et il est structurel :

**Les six secrets sont au niveau du dépôt** (`gh secret list` :
`SUPABASE_ACCESS_TOKEN`, `SUPABASE_DB_PASSWORD`, `SUPABASE_PROJECT_REF`,
`VERCEL_ORG_ID`, `VERCEL_PROJECT_ID`, `VERCEL_TOKEN`), et il n'existe **qu'un
seul environnement GitHub**, `recette` (`.github/workflows/deploy.yml:263`).

Conséquence : un travail « production » ajouté naïvement à ce workflow
hériterait des secrets du dépôt, donc du `SUPABASE_PROJECT_REF` de **Recette**,
et déploierait en production… sur la base de recette, en l'annonçant comme la
production. Deux autres endroits portent la même hypothèse en dur :

- `deploy.yml:56` — `concurrency: group: recette`, une chaîne fixe, commentée
  comme telle ;
- `deploy.yml:365` — la fumée vise
  `https://${{ secrets.SUPABASE_PROJECT_REF }}.supabase.co`, donc elle
  constaterait la bonne santé de Recette après un déploiement de production.

**Le premier travail de ce lot n'est donc pas d'ajouter une cible, c'est de
rendre la cible explicite.** Tant qu'elle est implicite, ajouter la production
est l'opération la plus dangereuse du dépôt.

## 3. Ce qu'il faut livrer

### 3.1 Des secrets portés par l'environnement, pas par le dépôt

Trois secrets désignent **une cible** et doivent vivre dans l'environnement
GitHub qui la nomme : `SUPABASE_PROJECT_REF`, `SUPABASE_DB_PASSWORD`,
`VERCEL_PROJECT_ID`.

Trois désignent **un compte** et restent au niveau du dépôt :
`SUPABASE_ACCESS_TOKEN`, `VERCEL_TOKEN`, `VERCEL_ORG_ID`.

Le lot **ne touche à aucune valeur de secret** : il livre la forme et la
procédure écrite, Ibrahima fait les gestes. Aucun agent ne lit ni n'écrit la
valeur d'un secret, ici comme ailleurs.

### 3.2 Un workflow qui nomme sa cible

`deploy.yml` prend un environnement en entrée, `recette` par défaut sur une
fusion dans `main`. Le groupe de concurrence et l'hôte de la fumée en
découlent, au lieu d'être écrits en dur. **La fumée interroge l'hôte qu'elle
vient de déployer** — c'est tout l'objet du § 2.

La production ne se déclenche pas sur une fusion : elle se demande, et elle
attend l'approbation humaine que porte la règle de protection de
l'environnement GitHub. Un déploiement de production qui part tout seul le jour
d'une fusion est le même défaut que celui du § 2, sous un autre nom.

### 3.3 Les trois clients, et où ils regardent

- **Web** : variables d'environnement Vercel, par projet Vercel.
- **iOS** : `apps/ios/Config/Local.xcconfig` porte l'hôte (hors dépôt), et la
  clé publiable est demandée à l'API Management au lancement — jamais écrite
  dans un fichier. Voir `scripts/recette-ios.sh`.
- **Android** : même principe, voir `scripts/recette-android.sh`.

**Attention à un garde-fou existant, à comprendre avant de le toucher** : les
scripts de recette lisent `OVERLEARN_RECETTE_PROJECT_REF`, versionné, pour
vérifier que l'hôte visé est bien celui de Recette **avant** de créer un compte
éphémère avec la clé secrète. Ce garde-fou existe pour qu'un script de test ne
crée jamais de compte sur la production. Le lot doit le renforcer, pas
l'affaiblir : après ce lot, viser la production depuis un script de recette
doit être **impossible**, et pas seulement improbable.

### 3.4 La procédure, écrite pour être suivie sans moi

Un document — `docs/mise-en-production.md` — qui dit dans l'ordre ce
qu'Ibrahima fait : créer le projet Supabase en région EU, créer le projet
Vercel, poser les trois secrets dans l'environnement `production`, approuver le
premier déploiement, vérifier la fumée. Avec, pour chaque étape, **ce qu'on
voit quand elle a marché**. Sur le modèle du § 6 de `docs/ios/depot-app-store.md`,
qui est écrit ainsi et qui est la bonne référence de ton.

## 4. Ce que ce lot ne fait pas, et ne doit pas tenter

- **Il ne crée rien chez un tiers** : ni projet Supabase, ni projet Vercel, ni
  domaine. Règle du projet, sans exception : rien n'est branché chez un tiers
  sans l'accord écrit d'Ibrahima, et c'est lui qui agit.
- **Il n'écrit pas sur la base de Recette** : ni `db push`, ni éditeur SQL, ni
  MCP, ni REST (ADR 0064). Seul le workflow de déploiement écrit, après fusion
  dans `main`.
- **Il ne copie aucune donnée** de Recette vers la production. Une base de
  production commence vide, et son contenu est publié par Aïda depuis
  l'administration.
- **Il ne lit ni n'écrit la valeur d'un secret**, même temporairement, même
  hors du dépôt.

## 5. Ce que « fini » veut dire

Le lot ne peut pas démontrer un déploiement de production tant que le projet
n'existe pas. Il doit donc prouver **autre chose**, et c'est exigible dès
maintenant :

1. Le chemin de Recette est **inchangé** : une fusion dans `main` déploie
   Recette exactement comme avant, `migrate`, `deploy` et `fumee` verts. C'est
   la preuve principale, parce que c'est ce que ce lot risque de casser.
2. Le travail de production, demandé à la main, **s'arrête à l'attente
   d'approbation** et n'a rien écrit nulle part. Donne l'URL de l'exécution.
3. La relecture montre qu'**aucune chaîne `recette` ne subsiste en dur** dans
   `deploy.yml` là où une cible est désignée.
4. Le garde-fou du § 3.3 : montre une exécution d'un script de recette visant
   un hôte qui n'est pas Recette, et son refus.
5. `docs/mise-en-production.md` existe et se lit sans connaître ce lot.
6. Un ADR dans `docs/adr/` pour le choix de structure (environnements GitHub
   plutôt qu'un second workflow, et pourquoi).

Le rapport final est en français et **liste chaque point non livré, avec la
raison**.

## 6. L'ordre dans lequel ce lot entre en jeu

Il peut commencer **avant** que le projet de production existe : les § 3.1
à 3.3 et les preuves 1, 3 et 4 n'en dépendent pas. Les preuves 2 et 5 attendent
qu'Ibrahima ait créé le projet et posé les secrets.

Si le lot arrive à ce point sans que ce soit fait, il s'arrête, le dit, et
n'invente pas de valeurs d'attente : une cible de production qui pointe sur
rien est exactement le genre de chose qu'on oublie branchée.
