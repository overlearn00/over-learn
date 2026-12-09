# Brief — réparer le repli i18n

> **Ce brief a été rédigé par Claude, pas par Ibrahima.** Il est recopié ici
> verbatim, comme l'exige `CLAUDE.md` : sans cela, on ne sait plus ce qui a été
> demandé. Reçu par la session de lot le 2026-12-10.

---

Répare le repli i18n : aujourd'hui, une panne de lecture de `ui_strings` renvoie 500 et coupe le site entier.

## Le défaut, localisé

`packages/i18n/src/load.ts`, ligne 25 :

```ts
if (error) throw new Error(`Lecture de ui_strings impossible : ${error.message}`);
```

Constaté le 2026-11-06 sur le premier déploiement Vercel, base distante encore vide : « Lecture de ui_strings impossible : Could not find the table 'public.ui_strings' ». Le site entier a rendu une erreur 500.

Le fichier `packages/i18n/fallback.fr.json` existe, il est généré depuis la base, et il est déjà embarqué dans le bundle. Il n'est simplement pas employé quand la base tombe.

## Ce qu'il faut obtenir

La cascade promise par `CLAUDE.md` — **langue demandée → français en base → français embarqué** — doit couvrir aussi la panne de base. Un hoquet de Supabase doit dégrader le site, pas l'éteindre.

## Les questions que tu dois trancher, et écrire

1. **Où attraper.** Dans `loadUiStrings`, dans `createServerTranslator`, ou plus haut ? Choisis par élimination et écris pourquoi dans le code, comme le reste du dépôt le fait.
2. **Que faire d'une lecture partielle.** `data` peut revenir avec des lignes mais incomplet. Une fusion silencieuse entre une base à moitié lue et le fichier embarqué est-elle souhaitable, ou faut-il tout ou rien ? Tranche et justifie.
3. **Comment la panne se voit.** Un site qui retombe silencieusement sur le français embarqué pendant trois jours est un piège : personne ne le remarque, et les textes qu'Aïda publie ne paraissent jamais. Il faut une trace côté serveur. Pas un analytics — le projet n'en a aucun et n'en aura pas — mais une trace lisible dans les journaux.
4. **Ce que voit un visiteur dont la langue n'est pas le français** quand la base est tombée : il reçoit du français. Est-ce acceptable, et le dis-tu quelque part ? Écris ta réponse dans la PR plutôt que de la laisser implicite.

## Le périmètre

**Tu possèdes** `packages/i18n/` et les endroits d'`apps/web/` qui appellent le chargeur.

**Tu ne touches pas** : `packages/i18n/fallback.fr.json` (généré, jamais édité à la main), la base, iOS, Android.

## La preuve attendue

Un test qui **simule l'échec de lecture** et vérifie que la page rend le français embarqué au lieu de lever. Puis l'inverse : base saine, les textes de la base l'emportent sur le fichier embarqué — sinon tu aurais pu rendre le fichier tout le temps et personne ne l'aurait vu.

Fais échouer ton propre test avant de l'annoncer : un test qui ne peut pas échouer ne prouve rien. C'est la leçon de la soirée d'hier, consignée dans `docs/adr/0078-une-commande-qui-attend-ne-mesure-pas.md`.

## Avant de coder

Recopie ce brief VERBATIM dans `docs/brief-repli-i18n.md`, en notant en tête qu'il a été rédigé par Claude et non par Ibrahima. C'est une règle du projet : sans cela, on ne sait plus ce qui a été demandé.

Si ta correction est une décision d'architecture, écris un ADR dans `docs/adr/`. Le premier numéro libre est **0079** — vérifie-le toi-même sur `origin/main` plutôt que de me croire.

## Pour finir

Une PR, titre en anglais, portée courte. Le corps dit ce qui est livré **et ce qui ne l'est pas, avec la raison**. Ne fusionne pas : la session de tête audite et fusionne.

La machine est partagée et le disque est bas : ne lance ni émulateur, ni simulateur, ni Docker, ni `supabase start`. `pnpm` et la CI suffisent à ce lot.
