# ADR 0065 — Le compte de fumée est éphémère, et la clé secrète est lue à la demande

**Date :** 2026-12-08 · **Statut :** accepté
**Phase :** après I2, sur la chaîne de déploiement

## Contexte

Le job `fumee` ([ADR 0060](0060-un-test-de-fumee-apres-le-deploiement.md)) joue
deux parcours sur le site réellement en ligne. Il lui faut un compte parent :
une adresse, un mot de passe, un code parental.

La version livrée les attendait dans trois secrets GitHub,
`FUMEE_PARENT_EMAIL`, `FUMEE_PARENT_PASSWORD`, `FUMEE_PARENT_PIN`. Elle n'a
donc jamais tourné : les poser demande un mot de passe, et `CLAUDE.md` dit
qu'aucun agent ne voit, ne tape, ne fabrique ni ne stocke un identifiant. La
journée du 8 décembre a produit deux réponses à ce mur, toutes deux mauvaises :

1. **le 8 à 2:47**, un agent a généré un mot de passe et l'a écrit dans un
   fichier en clair pour qu'Ibrahima le colle. La règle interdit exactement
   cela, et la faute n'est pas la permission du fichier : c'est qu'un agent
   soit devenu l'**auteur d'un identifiant** ;
2. **le 8 au soir**, un script (`scripts/fumee-setup.sh`) a été écrit pour
   qu'Ibrahima tape ces valeurs lui-même, sans qu'aucun agent les voie. La
   règle était tenue — et le coût retombait sur lui : une saisie, un secret
   stocké chez GitHub, et une personne à déranger chaque fois qu'il faut le
   changer.

Décision d'Ibrahima, le 8 décembre, citée telle quelle — c'est elle qui
autorise la lecture de la clé secrète par le runner, et aucun agent ne se l'est
accordée :

> « he must not be asked for test passwords or PINs anymore. Keep the rule that
> no agent sees, types or stores a credential, by removing the stored
> credentials entirely […] fetch the Recette service key from the Management API
> with the existing `SUPABASE_ACCESS_TOKEN` (masked with `::add-mask::`), create
> an ephemeral auto-confirmed user with a random password generated in the
> runner »

## Décision

**Le compte de fumée n'existe pas entre deux exécutions.** Le job le crée, s'en
sert, puis l'efface — même quand le test échoue.

Il n'y a donc **aucun secret `FUMEE_*`**, plus aucun identifiant de recette
**web** stocké où que ce soit, et rien à taper. Les recettes **iOS** ont encore
leur compte durable : c'est l'objet de
[la proposition](../ios/recette-compte-ephemere.md), et le mot de passe de
`ios.recette@test.overlearn.fr` reste à faire tourner. La règle n'est plus tenue par la discipline de
celui qui garde le secret : elle est tenue parce que **l'objet à protéger n'a
plus de durée de vie**.

| Ce qu'il faut              | D'où ça vient                                                                                                       |
| -------------------------- | ------------------------------------------------------------------------------------------------------------------- |
| La clé secrète du projet   | Lue à la demande par l'API Management, avec `SUPABASE_ACCESS_TOKEN`                                                 |
| Un mot de passe            | `openssl rand -hex 24`, tiré dans le runner                                                                         |
| Un code parental           | Six chiffres tirés de `/dev/urandom`                                                                                |
| Une adresse                | `fumee+<exécution>-<tentative>@example.com`, confirmée d'office                                                     |
| Le consentement et le code | `current_legal_version`, `record_consent`, `reset_parent_pin` — appelés avec la clé publiable et le jeton du compte |

## Pourquoi la clé secrète est acceptable ici, et ce que ça coûte

`CLAUDE.md` dit que la clé `service_role` ne quitte jamais le serveur. Un runner
de CI est du côté serveur, et cet ADR ajoute la précision à la règle plutôt que
de la contourner en silence.

**Ce job ne gagne aucun pouvoir.** `SUPABASE_ACCESS_TOKEN` est déjà dans ce
workflow, pour `migrate`, et ce jeton permet à lui seul de révéler la clé
quand on veut. La portée de ce workflow sur la Recette était donc déjà totale :
le job ne fait qu'employer ce qu'il détenait.

**Le risque résiduel, nommé.** Pendant deux étapes courtes, le runner tient de
quoi lire et écrire toute la Recette. Une dépendance compromise qui tournerait
dans ces étapes pourrait l'exfiltrer. Trois mesures le réduisent, aucune ne
l'annule :

1. **L'ordre des étapes.** `pnpm install` et l'installation du navigateur
   passent AVANT, le test APRÈS. La clé ne vit que dans le shell de l'étape qui
   prépare le compte et dans celui du nettoyage.
2. **Jamais dans `GITHUB_ENV`.** Seules l'adresse, le mot de passe et le code y
   passent. L'environnement de `pnpm fumee` — et de tout ce que `pnpm` charge —
   n'a pas la clé. Le nettoyage la relit plutôt que de la faire voyager.
3. **`::add-mask::` avant tout usage**, posé dès l'extraction : GitHub remplace
   alors la valeur partout dans le journal, y compris dans un message d'erreur
   que nous n'avons pas écrit.
4. **Aucune trace Playwright sur ce parcours** (`trace: 'off'` dans
   `playwright.fumee.config.ts`). Une trace enregistre les corps de requêtes —
   donc le jeton du compte — et les valeurs saisies, et la pièce jointe part
   AVANT le nettoyage, pour trois jours, téléchargeable. C'est la relecture de
   cette PR qui l'a trouvé.

**La clé est reconnue à sa VALEUR, pas à son étiquette.** Le nom d'une clé est
choisi par un humain : une clé publiable nommée « secret » passerait un filtre
sur le nom. On trie donc sur le préfixe, `sb_secret_` ou `sb_publishable_`, et
l'on ne retombe sur le nom historique que pour la génération précédente, dont
les clés sont des JWT sans préfixe et dont les noms n'étaient pas modifiables.
Si les deux clés lues sont identiques, le job refuse de continuer.

Le mot de passe du compte est **hexadécimal** : rien à échapper, ni pour le
shell, ni pour JSON. Le code fait **six** chiffres et non quatre, parce qu'un
masque sur quatre chiffres effacerait aussi des durées et des compteurs dans
tout le journal, et rendrait les échecs illisibles.

## Le nettoyage, et ce qui se passe s'il échoue

L'étape de suppression est en `always()` : sans cela, un test rouge laisserait
un compte derrière lui à chaque fusion. `parents.id` référence
`auth.users (id) on delete cascade`, donc effacer l'utilisateur efface le
parent, ses enfants et tout ce qui pend dessous — y compris le profil `[QA]` si
le test est mort avant de le supprimer lui-même.

**Deux chemins, parce qu'un seul laissait un trou.** Si l'identifiant est
connu, on efface par identifiant. S'il manque — création réussie côté serveur et
perdue côté client, ou job annulé entre les deux appels —, on cherche le compte
**par son adresse**, qui sort vers `GITHUB_OUTPUT` _avant_ la création. Sans
cela, un compte parent vivant, dont personne ne détient le mot de passe,
resterait dans la Recette sans que rien ne le balaye. C'est la relecture de
cette PR qui l'a trouvé.

Si la suppression échoue, l'étape écrit en clair **qu'un compte est resté et
lequel**, et sort en erreur — et l'identifiant est écrit dans le journal dès la
création, pour qu'il soit sous la main. Un nettoyage qui se dérobe en silence
serait la même faute que le job qui se sautait en silence.

Chaque appel capture le corps de la réponse d'erreur et le rapporte. Sous
`set -Eeuo pipefail`, un `curl` en échec dans une substitution tue l'étape avant
le message prévu : le refus de la base — un OL005, par exemple — se perdrait
alors dans un code de sortie. D'où la forme `if ! x="$(…)"` partout.

## Conséquences

- Plus rien à poser, plus rien à renouveler, plus personne à déranger.
- `scripts/fumee-setup.sh` est supprimé : il demandait encore une frappe.
- Une exécution de plus consomme deux appels à l'API Management et crée un
  compte qui vit quelques minutes dans la Recette.
- Les trois variables `FUMEE_PARENT_*` restent le contrat d'environnement du
  test Playwright. Ce ne sont plus des secrets : le job les écrit lui-même.
- La même méthode est proposée pour les recettes iOS, où Ibrahima tape encore
  un mot de passe : `docs/ios/recette-compte-ephemere.md`.

## Ce qu'on ne fait pas, et pourquoi

- **Ranger la clé secrète dans un secret GitHub.** Ce serait un secret de plus
  à faire tourner à la main, pour un pouvoir que `SUPABASE_ACCESS_TOKEN` donne
  déjà. Lue à la demande, elle suit la rotation sans que personne n'y pense.
- **Créer le compte par `signup` plutôt que par l'API d'administration.** Un
  `signup` attend une confirmation par courriel, et `example.com` ne reçoit
  rien. Il faudrait alors une vraie boîte, donc un compte durable, donc le
  problème qu'on vient de supprimer.
- **Garder un compte durable « pour aller plus vite ».** C'est précisément ce
  qui a fait écrire un mot de passe en clair dans un fichier.
