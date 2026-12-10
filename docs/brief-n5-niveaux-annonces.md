# Lot N5 — n'annoncer que les niveaux servis

> **Ce brief a été rédigé par Claude**, pas par Ibrahima. Il naît d'un constat
> fait le 2026-12-10 en préparant le dépôt sur l'App Store : le garde-fou que
> `docs/ios/depot-app-store.md` § 0.3 présente comme gratuit — « n'annoncer que
> les niveaux servis, une ligne de données, pas de code » — n'est atteignable
> par personne aujourd'hui. Les décisions de § 0 restent celles d'Ibrahima ;
> celle-ci n'en est pas une, c'est un outil qui manque pour la prendre.

## 1. Pourquoi ce lot existe

L'application laisse choisir un niveau **du CP à la Terminale**. Les douze
niveaux sont semés `is_active = true`
(`supabase/migrations/20261106145000_reference_data.sql:30-41`), et **seule la
Quatrième a du contenu publié**. Un relecteur d'Apple qui crée un enfant en CP
voit une application vide : c'est le motif de rejet 2.1, le plus courant pour
une première soumission.

Le dessin de la base est juste, et il faut le dire avant de toucher quoi que ce
soit. `apps/web/lib/reference.ts:5` le pose en une phrase : ouvrir ou fermer un
niveau **doit rester une écriture dans `school_levels.is_active`, sans migration
ni déploiement**, et la RLS ne montre que les niveaux actifs — donc une liste
fermée côté client est impossible à oublier. Rien à redresser là.

Ce qui manque est l'**écran**. `school_levels` n'est lu nulle part ailleurs que
dans `reference.ts`, et l'administration n'a pas de page « niveaux ». Le levier
existe, personne ne peut l'actionner : ni Ibrahima, ni Aïda.

**Et il n'y a pas de migration à écrire pour y arriver.** La politique
`school_levels_write_staff`
(`supabase/migrations/20261106090500_rls.sql:38-41`) est déjà `for all` pour
`admin` et `editor`, donc le droit d'écriture **et** celui de lire les niveaux
fermés existent déjà. Si ce lot produit un fichier dans
`supabase/migrations/`, c'est le signe qu'il a dévié : revenir au brief.

## 2. Ce qu'il faut livrer

Un écran d'administration qui ouvre et ferme un niveau scolaire, sur le modèle
exact de celui des matières — `apps/web/app/admin/matieres/page.tsx` et
`actions.ts`, même forme : une table pour voir les douze **ensemble**, un
formulaire ouvert par `?modifier=<code>`, une case `is_active`.

Trois exigences propres à ce lot, et c'est là qu'il se gagne :

### 2.1 On ne ferme pas un niveau à l'aveugle

La colonne qui décide est **« a-t-il du contenu publié ? »**. Elle ne se
recompte pas : `public.content_coverage()` existe déjà
(`supabase/migrations/20261111120200_content_coverage.sql`) et
`apps/web/lib/coverage.ts` la sert déjà au tableau de bord
(`apps/web/app/admin/page.tsx`). **Réutiliser ces deux-là.** Un second comptage
dériverait du premier, et c'est le genre d'écart qu'on ne découvre qu'en
réunion.

Chaque ligne montre donc, à côté de l'interrupteur : le libellé, le cycle, et
ce que la couverture dit de ce niveau. Fermer un niveau qui a du contenu, ou
ouvrir un niveau qui n'en a pas, doit rester possible — mais vu.

### 2.2 Le piège : quatorze endroits lisent cette liste

`getActiveLevels` est appelée en **quatorze endroits**, onze dans
l'administration et trois dans l'espace famille :

```
apps/web/app/admin/exercices/page.tsx          apps/web/app/admin/lecons/page.tsx
apps/web/app/admin/exercices/nouveau/page.tsx  apps/web/app/admin/lecons/nouveau/page.tsx
apps/web/app/admin/exercices/[id]/page.tsx     apps/web/app/admin/lecons/[id]/page.tsx
apps/web/app/admin/textes/page.tsx             apps/web/app/admin/familles/page.tsx
apps/web/app/admin/textes/nouveau/page.tsx     apps/web/app/admin/simulation/page.tsx
apps/web/app/admin/textes/[id]/page.tsx

apps/web/app/bienvenue/enfant/page.tsx
apps/web/app/espace-parent/enfants/nouveau/page.tsx
apps/web/app/espace-parent/enfants/[id]/page.tsx
```

Deux conséquences à traiter, et **aucune ne se voit en regardant le nouvel
écran** :

**(a) La fiche d'un enfant déjà inscrit.**
`apps/web/app/espace-parent/enfants/[id]/page.tsx:39` construit le menu des
niveaux avec `getActiveLevels`. Fermer la Seconde pendant qu'un enfant y est
inscrit retire **son** niveau du menu : le parent ouvre la fiche et le champ ne
désigne plus ce que la base contient. Un enregistrement pourrait alors changer
le niveau de l'enfant sans que personne ne l'ait demandé. C'est le défaut le
plus grave de ce lot, et il vit **hors** de l'écran livré.
→ Le niveau que porte l'enfant doit rester présent et sélectionné dans sa
fiche, même fermé, et se lire comme tel. Un enfant inscrit ne perd ni ne change
de niveau parce qu'on a fermé le sien.

**(b) Le travail d'Aïda sur un niveau fermé.** Les onze écrans
d'administration ci-dessus filtrent par niveau avec la même liste. Si fermer la
Cinquième retire la Cinquième des filtres, le contenu qu'elle y écrit devient
introuvable dans l'outil même qui sert à l'écrire — alors que le but de la
fermeture est précisément de **préparer** l'ouverture.
→ Côté administration, la liste doit montrer les niveaux fermés, marqués comme
tels. Ce n'est pas une entorse à `reference.ts` : la politique
`school_levels_write_staff` donne déjà ce droit au personnel, et à lui seul.

### 2.3 Combien d'enfants ce niveau porte-t-il

Avant de fermer, l'écran dit combien d'enfants sont inscrits à ce niveau.
Aucune fonction ne le compte aujourd'hui (`children.level_code` existe,
`supabase/migrations/20261106090200_accounts.sql:21`, rien ne l'agrège). Si ce
compte exige du SQL, il vit **en base** comme la couverture, pas dans Next.js —
la règle du projet, et la même fonction servira à iOS et Android.

Le compte est un nombre, jamais une liste de prénoms : un écran d'équipe n'a
pas à nommer les enfants pour dire combien ils sont.

## 3. Les règles du projet qui s'appliquent ici

Elles ne sont pas décoratives, et la CI en tient plusieurs :

- **Aucun texte en dur.** Tout vient de `ui_strings`, par clé. Les nouvelles
  clés sont posées par migration en valeur initiale **française**, et Aïda les
  reformule depuis l'administration. Le repli `packages/i18n/fallback.fr.json`
  se régénère par `pnpm i18n:pull`, jamais à la main. *(C'est l'unique raison
  pour laquelle ce lot peut toucher `supabase/migrations/` : des clés de texte,
  rien d'autre — voir § 1.)*
- **Aucune couleur en dur, aucun `px` arbitraire.** Les tokens, et les
  composants existants (`admin-table`, `ui`) : pas de nouveau style.
- **Propriétés logiques uniquement** (`margin-inline-start`, jamais `left`).
- **Un seul accent par écran** : le corail habille le bouton qui fait avancer,
  et lui seul.
- **Pas de règle métier dans Next.js.** Le droit d'écrire vient de la RLS, pas
  d'un `if` dans une action serveur. L'action serveur écrit ; c'est la base qui
  refuse.
- **Un test pgTAP qui tente l'accès interdit et vérifie qu'il échoue** : un
  `tutor` et un `support` ne doivent pas pouvoir ouvrir ni fermer un niveau
  (`school_levels_write_staff` ne cite que `admin` et `editor`), et un parent
  non plus. Le test doit échouer si la politique s'élargit un jour.
- **Aucune écriture sur la base de Recette depuis la session** : ni `db push`,
  ni éditeur SQL, ni MCP, ni REST (ADR 0064). Seul le workflow de déploiement
  écrit, après fusion dans `main`.
- **Rien n'est fermé en vrai par ce lot.** Il livre l'outil. Quels niveaux
  rester ouverts est une décision d'Ibrahima et d'Aïda, prise depuis
  l'administration une fois l'écran en ligne.

## 4. Ce que « fini » veut dire

1. `pnpm lint`, `pnpm typecheck`, `pnpm test` et les barrières de la CI
   passent — y compris `lisibilite-dys`, le contrôle des couleurs en dur et
   celui du repli `fr`.
2. Le test pgTAP du § 3 passe, et **on l'a vu échouer** une fois en élargissant
   la politique à la main, sans quoi il ne prouve rien.
3. Une capture de l'écran, les douze niveaux visibles, dont au moins un fermé.
4. Une capture de la fiche d'un enfant inscrit à un niveau **fermé**, montrant
   que son niveau y est toujours, sélectionné. C'est la preuve du § 2.2 (a) ;
   sans elle, le lot n'est pas fini.
5. Un ADR si un choix de structure a été fait (par exemple : où vit le compte
   d'enfants par niveau).
6. Le rapport final en français **liste chaque point de ce brief non livré,
   avec la raison**.

## 5. Ce que ce lot ne fait pas

- Il ne publie aucun contenu : remplir les niveaux est le travail d'Aïda.
- Il ne touche ni iOS ni Android. Les deux liront la même liste par le même
  chemin, et ce lot ne change pas le chemin — mais la parité se vérifiera plus
  tard, avec un appareil.
- Il ne décide pas des niveaux à annoncer sur l'App Store ni sur Play.
- Il ne crée rien chez un tiers.
