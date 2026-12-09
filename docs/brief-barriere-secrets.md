# Brief — la barrière qui refuse un secret

> **Ce brief a été rédigé par Claude, pas par Ibrahima.** Il a été écrit par la
> session de tête le 2026-12-09 au soir, après la bascule du dépôt en public, et
> envoyé tel quel à la session de lot. Il est recopié ici VERBATIM, comme
> l'exige `CLAUDE.md`, pour qu'on sache plus tard ce qui a été demandé — et par
> qui.

---

Écris la barrière qui manque : un contrôle qui refuse un secret avant qu'il n'entre dans le dépôt.

## Pourquoi maintenant

Le dépôt est public depuis hier soir. Nos barrières attrapent une couleur en dur et laisseraient passer une clé API. Un secret commité par erreur est désormais récupéré par des robots en quelques minutes, et le retirer d'un fichier ne le retire pas de l'historique.

## Ce qu'il faut construire

**Un script de barrière**, sur le modèle de ceux qui existent déjà dans `scripts/` : `check-no-hardcoded.mjs`, `check-ios-keys.mjs`, `check-android-liens.mjs`, `check-android-accent.mjs`. Lis-en au moins deux avant d'écrire le tien — ils ont une forme commune, ils disent ce qu'ils ne voient pas, et ils donnent fichier, ligne et le geste correctif.

Puis **branche-le dans `pnpm guards`** et dans la CI.

## Ce qu'il doit attraper, au minimum

- Les JWT (`eyJ...` suivi d'un point et d'un second segment) — c'est la forme des anciennes clés Supabase.
- Les clés Supabase nouvelles : `sb_secret_...`, `sb_publishable_...`.
- Les clés Stripe : `sk_live_`, `sk_test_`, `rk_live_`.
- Les jetons GitHub : `ghp_`, `github_pat_`.
- Les clés Google : `AIza...`.
- Les clés privées : `-----BEGIN ... PRIVATE KEY-----`.
- Les fichiers qui ne devraient jamais être suivis : `.env` (hors `.env.example`), `*.p8`, `*.p12`, `*.pem`, `*.key`, un JSON portant `"type": "service_account"`.

## Les trois pièges, qui font toute la difficulté

1. **Les fausses valeurs d'épreuve doivent passer.** Le dépôt contient délibérément `sb_secret_FAUSSE_VALEUR_D_EPREUVE` et `sb_publishable_FAUSSE_VALEUR_D_EPREUVE`, qui servent à prouver qu'une clé mal formée est refusée. Une barrière qui les refuse sera débranchée en deux jours. Trouve une règle qui les distingue — et écris-la, parce que c'est elle qu'un lecteur futur devra comprendre.

2. **Une barrière qui crie au loup est une barrière morte.** C'est la leçon la plus coûteuse d'hier soir : un contrôle d'empreintes de captures a failli être écrit sans figer la barre d'état, et il aurait alerté à chaque exécution. Mesure ton taux de fausses alertes sur le dépôt réel avant d'annoncer quoi que ce soit : si ton script sort en erreur sur `main` tel quel, il n'est pas fini.

3. **Dis ce que ta barrière NE voit PAS.** Elle ne voit pas un secret déjà dans l'historique. Elle ne voit pas un mot de passe qui ressemble à un mot ordinaire. Elle ne voit pas une clé découpée en deux chaînes. Écris-le dans le script, comme `check-android-accent.mjs` le fait pour ce qu'il ignore.

## Une décision que tu dois trancher et justifier

**Barrière locale avant commit, barrière de CI, ou les deux ?** Un hook `pre-commit` protège vraiment — il agit avant que le secret n'existe dans un commit — mais il s'installe sur la machine d'Ibrahima et peut être contourné par `--no-verify`. Un contrôle de CI ne protège plus rien une fois le commit poussé sur un dépôt public : le secret est déjà lisible. Pèse les deux, choisis, et écris pourquoi. Si tu proposes un hook, **ne l'installe pas toi-même** : donne la commande à Ibrahima, qui décidera.

## La preuve attendue

**Falsifie ta propre barrière.** Fabrique, dans un dossier temporaire hors du dépôt, un fichier portant une fausse clé de chaque forme, et montre que le script sort en erreur avec le fichier, la ligne et le geste correctif. Puis montre qu'il passe sur `main` tel quel. Les deux sens, comme l'exige `docs/adr/0078-une-commande-qui-attend-ne-mesure-pas.md`.

N'écris jamais une vraie clé nulle part, même dans un fichier d'essai, même hors du dépôt. Toutes tes valeurs d'épreuve sont inventées et visiblement fausses.

## Avant de coder

Recopie ce brief VERBATIM dans `docs/brief-barriere-secrets.md`, en notant en tête qu'il a été rédigé par Claude et non par Ibrahima.

Le choix entre hook local et CI est une décision d'architecture : écris un ADR dans `docs/adr/`. Le premier numéro libre est **0079** — vérifie-le toi-même sur `origin/main` plutôt que de me croire, et sache qu'une autre session travaille en parallèle et pourrait en prendre un.

## Pour finir

Une PR, titre en anglais, portée courte. Le corps dit ce qui est livré **et ce qui ne l'est pas, avec la raison**. Ne fusionne pas : la session de tête audite et fusionne.

Ne lance ni émulateur, ni simulateur, ni Docker, ni `supabase start` : la machine est partagée et le disque est bas.
