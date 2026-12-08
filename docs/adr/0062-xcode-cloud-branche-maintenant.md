# ADR 0062 — Xcode Cloud est branché maintenant, et ce qu'il exige du dépôt

**Date :** 2026-12-03 · **Statut :** accepté, **bloqué sur une décision produit**
**Phase :** après I1, pendant I2

> **RIEN N'EST BRANCHÉ À CE JOUR (2026-12-08).** Le titre de cet ADR dit
> « maintenant » ; c'était l'intention de la session qui l'a écrit, pas une
> décision d'Ibrahima. Brancher Xcode Cloud engage un compte Apple et du temps
> de machine payé : la décision est la sienne, et elle attend son accord écrit.
> Aucune session ne connecte quoi que ce soit avant.

## Contexte

[ADR 0054](0054-ci-ios-job-filtre-puis-xcode-cloud.md) a tranché : **aucun job
iOS chez GitHub Actions, jamais** — une minute macOS compte dix contre le quota
gratuit — et la vérification iOS se fait en deux temps : en local, collée dans la
pull request (temps 1, ADR 0057), puis chez **Xcode Cloud** dès qu'un projet
Xcode compile (temps 2). Elle parquait deux questions pour la fin de I1 :
brancher Xcode Cloud, et le Team ID.

I1 est fusionnée (PR #37) et le projet compile. Ibrahima a répondu
**« maintenant »** le 03/12/2026 : le temps 2 commence.

## Décision

**Xcode Cloud est branché sur `overlearn00/over-learn` dès maintenant**, avec un
premier périmètre volontairement étroit, et il remplace la barrière locale comme
preuve de compilation à partir de la phase I3.

### Le premier workflow, et lui seul

|              |                                                                                                                                  |
| ------------ | -------------------------------------------------------------------------------------------------------------------------------- |
| Déclencheur  | pull request vers `main`                                                                                                         |
| Action       | `Build` + `Test`                                                                                                                 |
| Scheme       | `Overlearn` (déjà partagé dans `xcshareddata`)                                                                                   |
| Simulateurs  | iPhone SE (3ᵉ gén.), un grand iPhone, iPad — les trois appareils que les captures de chaque PR iOS montrent déjà                 |
| Signature    | aucune (`CODE_SIGNING_ALLOWED=NO` tant que le Team ID manque)                                                                    |
| Distribution | **aucune.** Pas de TestFlight : c'est la phase I7, et elle demande des textes légaux validés et un projet Supabase de production |

Pas de workflow sur `main`, pas de workflow nocturne : les heures incluses ne se
dépensent pas pour reprouver un arbre déjà vert (même raisonnement
qu'[ADR 0056](0056-ne-pas-reverifier-un-arbre-deja-verifie.md)).

### Ce que le dépôt doit livrer avant que ce workflow serve à quelque chose

`apps/ios/Config/Overlearn.xcconfig` est versionné mais **ses deux valeurs
d'environnement sont vides** (`OVERLEARN_SUPABASE_HOST`,
`OVERLEARN_SUPABASE_PUBLISHABLE_KEY`) : elles vivent dans
`apps/ios/Config/Local.xcconfig`, ignoré par git, sur le Mac d'Ibrahima. Un
clone frais — c'est exactement ce que fait Xcode Cloud — construit donc une
application **sans adresse de backend**. Les tests de `OverlearnKit` passeraient
quand même ; tout test d'interface qui touche la connexion échouerait, et
personne ne comprendrait pourquoi.

Décision : **un script `apps/ios/ci_scripts/ci_post_clone.sh`** qui écrit
`Local.xcconfig` depuis les variables d'environnement du workflow Xcode Cloud.

Pourquoi pas simplement remplir le fichier versionné, puisque ces deux valeurs
sont **publiques** (la clé publiable est déjà dans le navigateur de chaque
visiteur, et ce n'est pas elle qui protège les données, c'est la RLS) ? Parce que
la convention du dépôt est déjà celle-là pour le web : les `NEXT_PUBLIC_*` ne
sont pas committées, elles sont injectées par environnement (Vercel,
`.env.local`). Garder la même règle laisse le **choix de l'environnement**
dehors — recette aujourd'hui, production un jour — sans toucher au code. Ce n'est
donc pas une mesure de sécurité, et il ne faut pas la présenter comme telle :
c'est de la configuration.

### Le blocage, et il est à Ibrahima

Brancher Xcode Cloud **exige une fiche d'application dans App Store Connect**,
avec l'identifiant de paquet enregistré : la documentation d'Apple le demande,
et ses notes de version décrivent même l'échec d'intégration quand l'équipe n'a
aucune application enregistrée. Or le brief d'orchestration du 03/12/2026 dit, à
la lettre : « bundle id fr.overlearn.famille (**register nothing in App Store
Connect**) ».

**Les deux ne peuvent pas être vrais en même temps.** Enregistrer
`fr.overlearn.famille` engage le nom de l'application chez Apple et se change
très mal après le premier téléversement. C'est une décision produit, pas une
étape technique : elle revient à Ibrahima, et cet ADR reste **bloqué** jusqu'à sa
réponse. Rien n'est créé chez Apple en attendant.

### Ce que Claude ne fait pas, et ne fera pas

Aucun identifiant Apple saisi, aucun mot de passe, aucun code à usage unique,
aucune autorisation OAuth accordée à l'application GitHub d'Apple. La connexion
du compte dans Xcode (Settings → Accounts), l'autorisation d'accès en lecture au
dépôt et la création de la fiche d'application sont faites **par Ibrahima, à son
clavier**. Même règle qu'[ADR 0054](0054-ci-ios-job-filtre-puis-xcode-cloud.md),
et elle ne bouge pas parce que la décision a été prise.

## Conséquences

- `ci.yml` et `deploy.yml` ne gagnent **toujours** aucun job iOS. ADR 0054 tient.
- La barrière locale (`swift test` + `xcodebuild test` collés dans la PR) reste
  obligatoire pour I2, et jusqu'à ce qu'un workflow Xcode Cloud ait tourné vert
  une première fois. On ne retire pas une barrière avant que la suivante ait
  prouvé qu'elle existe.
- Le `.gitignore` garde `apps/ios/Config/Local.xcconfig` : le script CI l'écrit,
  il ne le commite pas.
- Le **Team ID** reste demandé (clé `DEVELOPMENT_TEAM` posée, valeur vide). Il
  n'est pas secret ; il est nécessaire à partir d'un appareil réel et de
  TestFlight (I7), pas pour un simulateur.
- Si Ibrahima refuse l'enregistrement de l'identifiant de paquet, le temps 2
  n'ouvre pas et la barrière locale reste la seule — à redire ici, avec la date.

## Voir aussi

- [ADR 0054](0054-ci-ios-job-filtre-puis-xcode-cloud.md) — pourquoi aucun
  coureur macOS chez GitHub
- [ADR 0057](0057-mode-gratuit-brouillon-d-abord.md) — brouillon d'abord, une
  seule exécution par PR
- `docs/brief-ci-ios.md` — les trous CI à fermer sur Linux, en PR séparée
