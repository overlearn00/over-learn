# ADR 0089 — La cible du déploiement est nommée, déclarée et vérifiée

**Date :** 2026-12-11 · **Statut :** accepté
**Phase :** lot P1, avant la publication sur l'App Store et sur Play

## Contexte

`docs/ios/depot-app-store.md` § 0.5 nomme « un projet Supabase de production »
comme la dernière des cinq décisions à prendre avant de déposer l'application,
et **la seule dont l'absence ne se voit pas** : si on publie en l'état,
techniquement l'envoi passe et l'app fonctionne. Les prénoms et les niveaux des
premières familles — des données de mineurs — atterrissent dans la base où les
tests écrivent et effacent.

En préparant ce travail, on a trouvé un problème qui vient avant celui-là, et
qui est structurel.

**Les six secrets vivaient au niveau du dépôt** (`SUPABASE_ACCESS_TOKEN`,
`SUPABASE_DB_PASSWORD`, `SUPABASE_PROJECT_REF`, `VERCEL_ORG_ID`,
`VERCEL_PROJECT_ID`, `VERCEL_TOKEN`), et il n'existait **qu'un seul
environnement GitHub**, `recette`, nommé par le seul job `deploy`.

Un travail « production » ajouté à ce workflow aurait donc hérité des secrets
du dépôt, donc du `SUPABASE_PROJECT_REF` de la **recette**, et aurait déployé
en production… sur la base de recette, en l'annonçant comme la production. Deux
autres endroits portaient la même hypothèse en dur :

- le groupe de concurrence était la chaîne fixe `recette` ;
- le test de fumée interrogeait `https://${{ secrets.SUPABASE_PROJECT_REF }}.supabase.co`,
  donc l'hôte du secret du dépôt : il aurait constaté la bonne santé de la
  recette après un déploiement de production, et l'aurait affichée verte.

Rien de tout cela n'était faux tant qu'il n'existait qu'un projet. **Le
problème n'était pas qu'on ne savait pas déployer en production : c'était que
la cible était implicite.** Tant qu'elle l'est, ajouter la production est
l'opération la plus dangereuse du dépôt.

## Décision

**Un seul workflow, et la cible est une donnée explicite, déclarée dans le
dépôt et vérifiée à l'exécution.**

### 1. Une table versionnée des cibles

`.github/cibles.json` porte, par cible, quatre valeurs qui **désignent**
quelque chose — `url_web`, `projet_vercel`, `ref_supabase`, `titre` — plus
l'environnement d'approbation et le fait qu'une approbation soit exigée.

Aucune n'est un secret : la référence d'un projet Supabase est dans l'URL
publique du projet, et `docs/environnements.md` écrit celle de la recette en
clair depuis le début. Cette table est là **pour être lue en revue**.

Une cible dont un champ est vide **n'est pas déployable**, et le job `cible` le
dit avant qu'une minute d'Actions ne soit dépensée. C'est ce qui tient la
production fermée aujourd'hui : son projet n'existe pas, donc ses champs sont
vides, donc rien ne part. Une cible de production qui pointe sur rien est
exactement le genre de chose qu'on oublie branchée.

### 2. Les secrets rangés selon ce qu'ils désignent

Trois secrets désignent une **cible** et vivent dans l'**environnement GitHub**
qui porte son nom : `SUPABASE_PROJECT_REF`, `SUPABASE_DB_PASSWORD`,
`VERCEL_PROJECT_ID`.

Trois désignent un **compte** et restent au niveau du **dépôt** :
`SUPABASE_ACCESS_TOKEN`, `VERCEL_TOKEN`, `VERCEL_ORG_ID`. Les dupliquer par
environnement créerait deux valeurs à faire tourner au lieu d'une.

### 3. La table et l'environnement doivent s'accorder

`migrate` et `fumee` comparent la référence que leur rend l'environnement à
celle que déclare la table, et **s'arrêtent avant d'écrire** si elles
diffèrent. `deploy` demande à Vercel le **nom** du projet que désigne
`VERCEL_PROJECT_ID` et le compare à celui de la table.

**C'est cette comparaison, et elle seule, qui rend l'héritage impossible.**
GitHub ne proteste pas si un secret manque dans un environnement : il rend
celui du dépôt. Un environnement `production` créé sans son propre
`SUPABASE_PROJECT_REF` retomberait donc sur celui de la recette — et le job
s'arrête, en le disant.

Aucune valeur n'est affichée : le contrôle ne dit que « égales » ou
« différentes », et la référence est de toute façon masquée par GitHub.

### 4. Une fusion ne vise jamais la production

La cible n'est lue dans l'entrée du `workflow_dispatch` que sur un
`workflow_dispatch`. Sur un `push`, elle vaut `recette` et l'entrée est
**ignorée**. Un déploiement de production qui part tout seul le jour d'une
fusion est le défaut du § Contexte sous un autre nom.

### 5. L'approbation humaine, une fois, dans un environnement à part

Chaque cible a un **environnement de départ**, `<cible>-depart`, nommé par le
job `cible` et par lui seul. C'est lui qui porte la règle de protection
« reviewers requis ». `recette-depart` n'en porte aucune ; `production-depart`
en porte une.

**Pourquoi deux environnements par cible plutôt qu'un.** GitHub demande
l'approbation à **chaque** job qui nomme un environnement protégé. Si la
protection vivait sur `production` — l'environnement des secrets, que
`migrate`, `deploy` et `fumee` doivent nommer pour les lire — il faudrait
approuver trois fois, et il serait possible d'approuver `migrate` puis de
s'arrêter : **base migrée, application pas déployée**. C'est mot pour mot
l'écart que l'[ADR 0040](0040-mise-en-ligne-base-avant-application.md)
interdit. La décision d'aller en production se prend donc une fois, avant tout,
et elle ouvre toute la chaîne.

### 6. Le garde-fou des marches de recette, renforcé

Trois marches lisent la clé **secrète** d'un projet Supabase et y créent un
compte parent éphémère : `scripts/recette-ios.sh`,
`scripts/recette-android.sh`, `scripts/demo-video-ios.sh`. Le contrôle qui les
empêchait de faire cela devant la production existait depuis le 2026-12-08
(ADR 0066) et **avait deux trous** :

1. `recette-ios.sh` et `demo-video-ios.sh` lisaient la référence ATTENDUE par
   la même fonction que tout le reste : `Overlearn.xcconfig` puis
   `Local.xcconfig`, la dernière affectation gagnant. Or `Local.xcconfig` est
   hors du dépôt, donc hors de toute relecture. Une ligne de plus dans ce
   fichier faisait comparer la production à elle-même, et le garde-fou disait
   oui. Il gardait contre la distraction, pas contre l'intention ;
2. la comparaison portait sur le premier morceau de l'hôte
   (`projet="${hote%%.*}"`). Donc
   `rpqlcqtzoeqyaajoxlrz.supabase.co.exemple-pirate.net` **passait**, et la clé
   secrète partait ensuite vers le suffixe ajouté.

Le contrôle vit maintenant en **un exemplaire**,
`scripts/lib/cible-de-recette.sh`, et il est plus strict : la référence
attendue ne se lit que dans le fichier **versionné**, une mention de cette clé
dans `Local.xcconfig` **arrête la marche** (même à la bonne valeur, parce que
ce n'est pas une valeur qu'on règle chez soi), la forme de la référence est
contrôlée, et l'hôte est comparé **en entier**.

`scripts/garde-cible-recette.test.sh` le fait refuser, onze cas, en CI. Un
contrôle de sécurité qu'on n'a jamais vu refuser n'est pas un contrôle : c'est
une affirmation.

## Ce qu'on a écarté, et pourquoi

**Un second workflow `production.yml`.** C'est la solution qui vient d'abord, et
elle est la pire : deux fichiers qui doivent rester identiques, sauf à trois
endroits. Le premier défaut du 2026-12-02 était une ligne perdue en recomposant
un workflow ; le second, un `if` absent d'un job sur deux. Dupliquer 670 lignes
de barrières chèrement acquises, c'est garantir qu'une correction n'arrivera un
jour que dans l'une des deux copies — et ce sera dans celle de la recette, qui
tourne tous les jours, pas dans celle de la production, qui tourne une fois par
mois.

**Un `environment` unique avec les secrets au dépôt.** C'est l'état d'avant :
le job annonce un environnement, et lit les secrets d'un autre. Le nom affiché
dans l'interface de GitHub devient alors un mensonge, et c'est le pire endroit
pour en mettre un.

**Déduire la cible de la branche.** `main` → production, une autre →
recette. Rejeté : une mise en production deviendrait la conséquence d'une
fusion, pas une décision. Et la recette est justement l'environnement dans
lequel on fusionne tout le temps.

**Mettre la référence de production dans la table seulement, sans secret
d'environnement.** Techniquement suffisant — la référence n'est pas un secret.
Rejeté pour deux raisons : le mot de passe de base et l'identifiant Vercel, eux,
doivent vivre dans l'environnement, et un seul endroit par cible se tient mieux
dans la tête qu'un et demi. Surtout, c'est la **divergence** entre les deux qui
sert de barrière : un secret se change en un clic sans relecture, une ligne de
la table ne se change qu'en pull request. Les faire s'accorder est le contrôle.

**Faire du contrôle d'identité Vercel une erreur sur toutes les cibles.** Il
l'est sur toutes sauf la recette, où un échec de lecture de l'API n'est qu'un
avertissement. Raison, nommée : la preuve principale du lot P1 est que le
chemin de la recette est **inchangé**, et cet appel n'avait jamais été joué avec
ce jeton. Un contrôle neuf ne doit pas pouvoir casser le chemin qu'il vient
surveiller. Une fois l'étape vue verte sur la recette, l'avertissement peut
devenir une erreur — une ligne à changer, et cet ADR le dit pour que la dette
soit écrite.

## Conséquences

- **Rien n'a changé pour la recette.** Une fusion dans `main` déploie la
  recette comme avant : même ordre, mêmes jobs, mêmes barrières. Un job
  `cible` s'ajoute en tête, qui ne fait que nommer et vérifier.
- Le workflow s'appelle maintenant **Déploiement** et non **Recette** : un
  workflow nommé « Recette » qui peut déployer la production est exactement le
  problème que cet ADR traite. `main` n'étant protégée par aucune vérification
  requise, le renommage ne casse aucune barrière.
- Trois contrôles mécaniques de plus dans la CI, sans dépendance :
  `.github/forme-des-workflows.test.sh` refuse un hôte de cible écrit en dur
  dans `deploy.yml`, refuse que le groupe de concurrence et l'environnement de
  départ calculent la cible différemment, et refuse que la table et le menu du
  `workflow_dispatch` ne déclarent pas les mêmes cibles.
- Une mise en production demande **un geste humain et une approbation**, chaque
  fois. C'est le coût accepté : une mise en production est une décision, jamais
  une conséquence.
- Ce que cet ADR **ne fait pas**, et qui reste à Ibrahima : créer le projet
  Supabase de production, le projet Vercel, les deux environnements GitHub, et
  poser les secrets. Aucun agent ne crée rien chez un tiers, et aucun ne voit,
  ne tape ni ne stocke un identifiant. La procédure est dans
  [mise-en-production.md](../mise-en-production.md), avec pour chaque étape ce
  qu'on voit quand elle a marché.
- La cible de production sera créée sur le **plan Free** (décision d'Ibrahima
  du 2026-12-11, « gratuit pour l'instant »), donc mise en pause après sept
  jours sans requête. Cela ne change rien à la structure décidée ici — une
  cible nommée reste une cible nommée, en pause ou non —, mais la procédure le
  dit, avec le symptôme et le geste de réveil, et la question du passage à Pro
  y est posée plutôt que tranchée.

## Voir aussi

- [ADR 0040](0040-mise-en-ligne-base-avant-application.md) — la base avant
  l'application, et pourquoi on n'annule jamais un déploiement en cours.
- [ADR 0064](0064-seul-le-deploiement-ecrit-dans-la-recette.md) — seul le
  workflow de déploiement écrit dans la base, après fusion dans `main`.
- [ADR 0065](0065-le-compte-de-fumee-est-ephemere.md) — le compte de fumée est
  éphémère, et la clé secrète est lue à la demande.
- [ADR 0066](0066-les-recettes-ios-ont-un-compte-ephemere.md) — les recettes
  iOS et le garde-fou que ce lot renforce.
