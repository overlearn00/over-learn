# ADR 0079 — Une lecture de `ui_strings` impossible dégrade la page, elle ne l'éteint pas

**Date :** 2026-12-10 · **Statut :** accepté · **Phase :** repli i18n

## Le problème

`CLAUDE.md` promet une cascade : **langue demandée → français en base →
français embarqué**. Le troisième niveau existe, il est généré par
`pnpm i18n:pull`, il est dans le bundle — et il ne servait jamais quand la base
tombait, parce que le chargeur levait avant d'y arriver :

```ts
if (error) throw new Error(`Lecture de ui_strings impossible : ${error.message}`);
```

Le 2026-11-06, premier déploiement Vercel, base distante encore vide :
« Lecture de ui_strings impossible : Could not find the table
'public.ui_strings' ». Le site **entier** a répondu 500. Pas une page sans
textes, pas une page en anglais : rien. Un hoquet de lecture d'un fichier de
textes éteignait un produit qui portait ces textes dans son propre bundle.

La cascade couvrait le trou d'**une clé**. Elle ne couvrait pas la perte de
**toutes** les clés d'un coup, qui est pourtant le même problème à une autre
échelle.

## La décision

**Une panne de lecture de `ui_strings` est un état traversé, pas une erreur de
programmation.** Quatre choix la rendent exploitable.

### 1. On attrape dans `loadUiStrings`, et nulle part ailleurs

Par élimination :

| endroit                  | pourquoi non                                                                                                                                                                                              |
| ------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| chez l'appelant          | six appels aujourd'hui, un de plus par écran. Une protection qu'il faut penser à écrire est déjà perdue, et l'oubli ne se voit qu'en production, sur la page qu'on n'a pas protégée                       |
| `createServerTranslator` | il reçoit deux dictionnaires déjà constitués. À ce niveau, « la base est tombée » et « la base est vide » ont la même forme — deux objets sans clés — et la trace ne pourrait plus dire laquelle des deux |
| `loadUiStrings`          | **le seul endroit qui voit la panne**, et le seul par lequel passent les trois clients. Il connaît le code d'erreur de Postgres, la langue demandée, et il est à un seul endroit du dépôt                 |

Le `try` englobe aussi l'appel : supabase-js emballe d'ordinaire la panne
réseau dans `error`, mais une URL absente, un client mal construit ou une
requête abandonnée **lèvent** avant qu'il y ait un objet de réponse. Ces
chemins produisaient le même 500, pour la même mauvaise raison.

### 2. Tout ou rien sur l'erreur, clé par clé sur le reste

`data` peut revenir **avec** des lignes **et** une erreur (délai dépassé en
cours de lecture, requête interrompue). Dans ce cas les lignes lues sont jetées
en bloc et le fichier embarqué porte toute la page.

Mélanger une base à moitié lue et le fichier embarqué donnerait un écran où
certains textes datent de la dernière génération et d'autres de maintenant,
**sans que rien, à l'écran ni dans le journal, ne dise lesquels**. Un écran
incohérent qu'on ne peut pas diagnostiquer coûte plus cher qu'un écran
uniformément vieux de quelques heures.

La fusion clé par clé, elle, reste en place quand la lecture **réussit** : une
clé qu'Aïda vient d'ajouter n'est pas encore dans le fichier embarqué, et une
clé supprimée en base y est encore. C'est la cascade du projet, et elle
travaille au grain de la clé — pas du dictionnaire entier.

Une ligne lue dont la valeur est vide ou blanche est traitée comme non lue :
sinon un `value = ''` masquerait le texte embarqué et rendrait un trou à
l'écran, ce que personne n'a demandé en vidant un champ.

### 3. La panne se voit dans les journaux du serveur, une ligne par lecture

```
[i18n] lecture de ui_strings impossible (langue demandée : en) : 42P01 Could not find the table 'public.ui_strings' — repli français embarqué servi, les textes publiés depuis la dernière génération de fallback.fr.json ne paraissent pas
```

Sur la sortie d'erreur, préfixée `[i18n]` comme le reste du dépôt
(`[paiement]`). Vercel l'archive dans ses journaux d'exécution ; en local elle
sort dans le terminal. **Pas d'analytics, pas de service tiers** : le projet
n'en a aucun et n'en aura pas.

Volontairement **une ligne par lecture échouée**, et non une seule au premier
échec : c'est le volume qui attire l'œil. Un repli silencieux pendant trois
jours est le piège qu'on veut rendre impossible — personne ne le remarque, et
les textes qu'Aïda publie ne paraissent jamais.

La valeur de retour porte aussi l'information (`degraded: true`), pour qu'un
appel direct ne prenne pas une panne pour une base vide, et pour qu'un futur
bandeau d'administration n'ait pas à relire le journal.

### 4. Un visiteur anglophone reçoit du français, et c'est assumé

Pendant la panne, le seul dictionnaire disponible est `fallback.fr.json` :
**français, par construction**. Les trois issues possibles étaient :

- **une page vide ou un 500** : le visiteur ne peut rien faire, et le parent qui
  payait son abonnement non plus ;
- **les clés brutes** (`home.cta.start`) : interdit par `CLAUDE.md`, et illisible ;
- **du français** : la page fonctionne, les boutons mènent où ils doivent, et un
  anglophone comprend qu'il se passe quelque chose.

Le français gagne, pour une panne qui se compte en minutes et qui est tracée.
Embarquer aussi l'anglais doublerait l'artefact généré à chaque client (web, iOS,
Android) pour servir une traduction tout aussi périmée.

**Conséquence tenue pour acquise, et à corriger plus tard :** le `<html lang>`
du document continue d'annoncer `en` alors que le texte servi est français. Un
lecteur d'écran lira donc du français avec une voix anglaise. L'attribut est posé
dans `apps/web/app/layout.tsx` à partir du cookie seul, sans lire `ui_strings` ;
le faire dépendre de l'état de la lecture demanderait de partager un état de
requête entre le `layout` et la page. Hors de ce lot, nommé ici pour ne pas être
découvert deux fois.

## Ce que cet ADR ne couvre pas

- **Les autres lectures de base.** Rien ici ne dit qu'une erreur de lecture doit
  être avalée en général : un exercice qu'on ne peut pas lire n'a pas de repli
  embarqué, et une page d'erreur y est la bonne réponse. La règle vaut pour les
  **textes d'interface**, parce qu'eux seuls ont une copie dans le bundle.
- **La fraîcheur du fichier embarqué.** Il est généré depuis la base et sa dérive
  est déjà tenue par la CI (`pnpm i18n:pull` puis `git diff --exit-code`).
- **iOS et Android**, qui lisent le même `fallback.fr.json` par leur propre
  chemin et ne passent pas par ce chargeur.
- **Une alerte active** (courriel, bandeau d'administration) quand la base tombe.
  Le journal est une trace, pas une alarme.

## Les traces

- Le chargeur et son raisonnement complet : `packages/i18n/src/load.ts`.
- La cascade au grain de la clé : `packages/i18n/src/strings.ts`.
- La preuve, dans les deux sens : `packages/i18n/src/load.test.ts`.
- La règle de test qui rend la preuve possible : ADR 0081.
