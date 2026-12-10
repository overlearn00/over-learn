# Brief C2 — les captures Android quittent la machine d'Ibrahima

> **Ce brief a été rédigé par Claude (session de tête), et non par Ibrahima.**
> Il est recopié ici VERBATIM, contexte compris, avant toute ligne de code —
> sans cela, on ne sait plus ce qui a été demandé.
>
> **Ce qu'Ibrahima a écrit, en entier, mot pour mot :**
>
> > « Captures en CI »
>
> Deux mots : c'est la décision, et c'est tout ce dont la session de tête
> disposait. Tout le reste de ce brief est l'interprétation de ces deux mots par
> la session de tête. On doit pouvoir le vérifier — d'où cette distinction, en
> tête de fichier.

## Contexte transmis par la session de tête

Over'Learn est une app éducative pour élèves français (CP → Terminale), en français, anglais et mathématiques. Monorepo pnpm + Turborepo, TypeScript strict. Trois clients : `apps/web` (Next.js, déjà en production sur Vercel), `apps/ios` (SwiftUI) et `apps/android` (Compose, Gradle, projet à `apps/android`, pas à la racine — ADR 0067). Backend unique : Supabase région EU, projet nommé « Recette ».

Les règles non négociables sont dans `CLAUDE.md` à la racine : rien en dur (ni texte d'interface, ni couleur, ni `px`), RLS activée partout, `app_now(parent_id)` jamais `now()`, et surtout — **seul le workflow de déploiement écrit dans la base de Recette, après fusion dans `main`** (ADR 0064). Aucun `db push`, aucun éditeur SQL, aucune écriture MCP ou REST sur le projet distant, depuis aucune session. Tout passe par une pull request, la documentation comprise ; aucune poussée directe sur `main`.

Depuis vingt heures, trente pull requests ont été fusionnées : la parité Android est complète (voix hors ligne, relecture pendant une série, réglages de l'enfant, neuf états vides nommés), l'icône de lancement est branchée, le logo est sur le site. Il manque UNE chose, et toujours la même : **les captures d'écran Android**. Deux pull requests, #81 et #82, attendent des images pour être fusionnées.

Un instrument complet existe pour les produire : `scripts/recette-android.sh`, mûri sur quatre itérations. Il crée un compte parent éphémère dans la Recette, compile l'application avec l'URL et la clé publiable, l'installe sur un émulateur, s'y connecte EN TAPANT DANS L'APPLICATION, prend les captures en thème clair et sombre, puis efface le compte — y compris en cas d'échec, de Ctrl-C ou de fermeture du terminal.

Cet instrument n'a jamais pu aller au bout. **Cinq tentatives, cinq arrêts, zéro image.** Le Mac (M4, 16 Go) est partagé avec un autre projet, DIPTV, qui lance et relance son propre émulateur Android sans coordination. Deux émulateurs Android simultanés ont déjà gelé cette machine. La contrainte n'est pas technique, elle est humaine : personne n'arbitre l'ordre de passage.

Ibrahima a tranché en deux mots — « Captures en CI » — et c'est la bonne réponse : le Mac sort de l'équation, définitivement.

Ibrahima est développeur autodidacte : explique le POURQUOI des choix importants, pas seulement le comment. Les rapports se rédigent en français et listent **chaque point du brief non livré, avec sa raison**.

## Tâche

Tu déportes la recette Android sur un émulateur hébergé par GitHub, pour que les captures ne dépendent plus de la machine d'Ibrahima.

### Ce qui existe déjà, et que tu ne réécris pas

`scripts/recette-android.sh` sait faire le travail. Quatre itérations l'ont mûri : il pilote l'application par `adb`, tape dans les champs au lieu d'injecter des données, prend les captures en clair et en sombre, et **arme son nettoyage avant de créer quoi que ce soit** — le compte éphémère disparaît même si le script est tué.

**Lis-le en entier avant d'écrire une ligne.** Son en-tête explique ses formes, et elles sont délibérées : une clé se reconnaît à son préfixe et jamais à son nom, `if ! x="$(…)"` partout parce que sous `set -Eeuo pipefail` un `curl` qui échoue dans une substitution tue l'étape avant la ligne qui explique pourquoi.

Ta tâche n'est pas de le remplacer. Elle est de **lui retirer sa dépendance au Mac**.

Un seul point l'y attache : ligne 77, il lit son jeton Management dans le trousseau macOS.

```
if jeton_management="$(security find-generic-password -w -s "$service_du_jeton" 2>/dev/null)"; then
```

Sur un runner Linux, il n'y a pas de trousseau. Rends la source du jeton **enfichable** : le trousseau quand il existe, la variable `SUPABASE_ACCESS_TOKEN` sinon. Modification minimale, et le script doit continuer à marcher à l'identique sur le Mac — c'est le même script qui sert aux deux, pas une copie qui divergera.

### Le workflow

Un fichier neuf, `.github/workflows/captures-android.yml`.

**Ibrahima t'autorise explicitement à écrire dans `.github/` pour ce lot** — c'est le sens de sa décision. Cette autorisation ne couvre QUE ce fichier neuf. **Tu ne touches pas à `deploy.yml`** : une autre étape y attend sa décision, séparée, et tu la laisses intacte.

- `runs-on: ubuntu-latest`. C'est là qu'est KVM ; les runners macOS n'ont pas de virtualisation imbriquée fiable, et un émulateur sans accélération met une éternité.
- **Déclenchement `workflow_dispatch` uniquement**, avec une entrée pour choisir le lot (le script lit déjà `OVERLEARN_LOT`). Pas sur `push`, pas sur `pull_request` : un travail d'émulateur dure un quart d'heure, et la consommation d'Actions est un sujet sur ce dépôt. Les captures se demandent, elles ne se subissent pas.
- Le job `android` de `.github/workflows/ci.yml` te donne déjà les bonnes briques : `actions/checkout@v7`, `actions/setup-java@v5` en Temurin 21, `gradle/actions/setup-gradle@v5` avec `cache-read-only` hors de `main`. Reprends-les telles quelles ; elles ont été réfléchies.

### Les clés, et c'est le point où tu ne improvises pas

Les deux secrets dont tu as besoin **existent déjà** sur le dépôt : `SUPABASE_ACCESS_TOKEN` et `SUPABASE_PROJECT_REF`. Ibrahima n'a rien à créer.

Le chemin autorisé est celui d'**ADR 0065**, et il est strict :

- un runner de CI est du côté serveur : il peut lire la clé du projet par l'API Management, **à la demande, masquée, et seulement dans l'étape qui en a besoin** ;
- `echo "::add-mask::$cle"` dès qu'une clé est en main, avant tout usage ;
- **jamais par `GITHUB_ENV`** — une valeur qui y passe devient visible dans toutes les étapes suivantes, y compris celles qui n'ont rien à en faire ;
- la clé `service_role` ne quitte jamais le serveur. Un artefact téléchargeable n'est pas le serveur : **aucune clé, aucun jeton, aucun identifiant ne doit se retrouver dans une capture, un journal ou un artefact.** Le script trace déjà avec `OVERLEARN_TRACE` : vérifie ce que cette trace contient avant de la publier.

Le compte éphémère reste éphémère : créé puis effacé dans la même exécution, connu de personne. Vérifie que le nettoyage s'arme bien **avant** la création, comme sur le Mac, et qu'un job annulé ne laisse pas un compte derrière lui.

### Où vont les images

**En artefact de workflow** (`actions/upload-artifact`), pas en commit poussé depuis la CI.

C'est volontaire : « tout passe par une pull request, la documentation comprise », et une CI qui pousse sur une branche contourne cette règle sans rencontrer la moindre barrière. Je télécharge les artefacts et je les commite moi-même, par PR, sur les branches de #81 et #82.

Nomme l'artefact de façon qu'on sache sans l'ouvrir de quelle exécution et de quel lot il vient.

### Ce que tu ne fais pas

**Tu ne lances aucun émulateur sur ce Mac.** C'est tout l'objet du lot. Tu écris du YAML et du shell, tu valides par `bash -n`, par `actionlint` s'il est disponible, et par une exécution réelle du workflow sur ta propre branche — ce qui est précisément la preuve attendue.

Tu ne prends pas non plus les captures de #81 et #82 toi-même : tu livres la machine à captures, pas les captures. Si le workflow tourne vert et dépose des images lisibles, le lot est fini.

### La décision, écrite

Un ADR dans `docs/adr/`, le prochain numéro libre est **0086**. Il dit pourquoi les captures quittent la machine : non pas parce que le Mac est trop faible, mais parce que **deux projets partagent une machine sans arbitre**, et qu'une recette qui dépend d'une ressource qu'un tiers peut reprendre à tout moment n'est pas une recette — c'est un pari. Cinq tentatives, cinq arrêts, zéro image : c'est la donnée qui justifie l'ADR, cite-la.

Et recopie le brief : `docs/brief-c2-captures-en-ci.md`. Il dit en tête qu'il a été rédigé par Claude, et cite les mots exacts d'Ibrahima — « Captures en CI » — car c'est tout ce qu'il a écrit, et on doit pouvoir le vérifier.

### Ce que j'attendrai de toi

Une PR, et dedans : le lien d'une exécution réelle du workflow qui a produit des images, le nom de l'artefact, et ce que tu as vérifié sur son contenu — en particulier qu'aucune clé n'y figure.

Dis-moi aussi, franchement, ce que l'émulateur hébergé **ne saura pas** faire que le Mac faisait. Je m'attends à au moins une chose : la voix hors ligne a besoin d'un moteur de synthèse, et une image système de CI n'en a pas forcément. Si c'est le cas, ne le cache pas et ne le contourne pas : nomme-le, je le traiterai.

Si tu bloques sur un point que seul Ibrahima peut trancher, arrête-toi et demande — tu as le droit de poser une question plutôt que de deviner.
