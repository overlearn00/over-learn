# ADR 0036 — Une cellule d'export n'est jamais une formule

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** 4

## Contexte

Excel et LibreOffice EXÉCUTENT une cellule qui commence par `=`, `+`, `-`, `@`,
une tabulation ou un retour chariot. C'est le mécanisme de l'injection de
formule CSV : le fichier n'est pas un programme, mais le tableur le traite
comme tel à l'ouverture.

Le chemin complet existait dans le produit : un titre d'exercice écrit
`=HYPERLINK(...)` par quelqu'un ayant accès à l'import ressortait tel quel dans
l'export, et s'exécutait **chez Aïda, sur sa machine, hors du navigateur et de
toutes ses protections**.

## Décision

À l'écriture (`buildCsv`), une cellule qui commence par l'un de ces caractères
est préfixée d'une apostrophe, que le tableur comprend comme « ceci est du
texte ».

À la lecture (`parseCsv`), l'apostrophe est retirée **quand elle précède l'un de
ces caractères**. Sans cette symétrie, un export réimporté accumulerait les
apostrophes à chaque aller-retour.

### La donnée n'est pas mutilée

Le titre reste en base tel que l'auteur l'a écrit. C'est la SORTIE vers le
tableur qui est neutralisée, pas le contenu : un texte qui commence réellement
par un tiret doit pouvoir exister.

### `-` est dans la liste, et c'est le choix inconfortable

« -5 » est un nombre pour un humain et une soustraction pour un tableur. La
colonne n'a aucun moyen de distinguer « -5 » de
« -5+cmd|'/c calc'!A1 », donc on préfixe aussi les nombres négatifs. Une cellule
qui affiche `-5` avec une apostrophe invisible est moins grave qu'un fichier
d'export qui ouvre un terminal.

### Le prix assumé

Un texte qui commencerait vraiment par `'-` perd son apostrophe au réimport.
C'est le seul cas de perte, et il est documenté dans `lib/csv.ts`.

## Conséquences

- Le modèle d'import, l'export des textes et l'export des exercices passent tous
  par `buildCsv` : la correction couvre les trois sans qu'aucun ne le sache.
- Un test de bout en bout importe un titre `=HYPERLINK(...)`, vérifie qu'il est
  stocké tel quel, et que l'export le rend neutralisé.
