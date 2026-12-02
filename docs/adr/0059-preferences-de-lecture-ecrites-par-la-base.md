# ADR 0059 — Les préférences de lecture s'écrivent par la base, et un argument absent ne touche à rien

**Date :** 2026-11-29 · **Statut :** accepté · **Phase :** I0 (avant I4)

## Contexte

Le confort de lecture d'un enfant — taille du texte, interligne, espacement des
lettres, vitesse de lecture à voix haute, police, thème — vit dans une seule
colonne JSONB, `children.reading_preferences`
([ADR 0044](0044-choix-du-theme-et-trois-teintes-de-la-charte.md) pour le thème
rangé là plutôt que sur le compte parent).

Deux endroits de `apps/web` l'écrivaient, et chacun tenait une part de la règle :

| Endroit                        | Ce qu'il tenait                                                                                                                                                                               |
| ------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `saveReadingPreferencesAction` | **cinq `clamp`** (taille 1 → 1,6 ; interligne 1,4 → 2,6 ; espacement 0 → 0,12 ; vitesse 0,5 → 1,4), la validation de la police contre une liste, et la recopie du thème pour ne pas l'effacer |
| `setThemeAction`               | la **fusion** : relire `reading_preferences`, y poser le thème, réécrire l'objet entier                                                                                                       |

C'est le déplacement **S1** de
[`docs/ios/logique-a-deplacer.md`](../ios/logique-a-deplacer.md), et il doit
être fait **avant I4** (l'écran de lecture iOS), pour une raison simple : ce
lot-là sera le premier à écrire cette colonne depuis un deuxième client.

## Décision

Une fonction SQL, `public.set_reading_preferences(p_child_id, p_size, p_line,
p_letter, p_rate, p_font, p_theme)`, qui rend les préférences **complètes après
écriture** — ou `null` si aucune ligne n'a été touchée. Tous les arguments de
réglage ont `default null`. Les deux actions serveur l'appellent et ne décident
plus rien.

### Pourquoi les bornes descendent en base

**Parce qu'une borne est une protection, et qu'elle protège l'enfant, pas le
navigateur.** Tant qu'il n'y avait qu'un client, la distinction était
théorique. Elle cesse de l'être en I4 : le jour où une version iOS envoie une
taille de `2.0` — un `Slider` mal borné, une valeur de test oubliée, une
migration de réglages ratée — elle est écrite telle quelle. L'enfant ouvre
alors un texte dont trois mots tiennent à l'écran, ne sait pas pourquoi, et
**le réglage le suit sur tous ses appareils** puisqu'il est enregistré. Il faut
un adulte, et du temps, pour comprendre.

Le raisonnement est celui de `CLAUDE.md` : une règle écrite côté web ne
s'applique qu'à un client sur trois. La seule place d'où elle s'applique aux
trois est Postgres.

Les valeurs ont été **recopiées une fois** depuis
`apps/web/lib/reading.ts` (`DEFAULT_READING_PREFERENCES`) et
`apps/web/lib/theme.ts` (`DEFAULT_THEME`). À partir de maintenant, c'est la
fonction qui fait référence ; le web n'en garde qu'une copie de présentation.

### Pourquoi un nombre est ramené et une police refusée

Les deux cas n'ont pas la même cause, donc pas la même réponse.

- **Un nombre hors bornes est ramené** (`least(greatest(…))`). Un curseur qui
  glisse trop loin reste un geste : rendre le réglage le plus proche de ce que
  l'enfant voulait est utile, lui rendre un écran inchangé sans explication ne
  l'est pas.
- **Une police ou un thème hors liste est refusé** — `OL070` et `OL071`. Les
  deux listes sont fermées et l'interface n'offre que leurs valeurs : une autre
  valeur ne vient d'aucun geste, donc d'un client modifié ou d'un défaut de
  programmation. Un repli silencieux sur `lexend` ferait disparaître le
  problème dans les réglages d'un enfant, et personne ne le verrait.

Le doc S1 laissait le cas du **thème inconnu** à décider. Il est refusé, pour
la même raison exactement — c'est une liste fermée de trois valeurs — et parce
qu'un thème traité différemment de la police serait une incohérence à
expliquer à chaque relecture.

**Ce que ce refus coûte, et c'est assumé.** Les deux `raise` partent AVANT
l'`update` : un appel qui porte une police hors liste **et** quatre nombres
valides n'écrit rien du tout, les nombres partent avec le refus. Avant ce lot,
une police inconnue retombait sur le défaut et les nombres étaient quand même
enregistrés. Le choix est volontaire : écrire la moitié d'un appel qu'on vient
de déclarer invalide laisserait la ligne dans un état que personne n'a demandé,
et l'interface web ne peut pas produire ce cas — `ReadingSettings` n'offre que
les trois polices. Un client qui tombe dessus a un vrai défaut à corriger, et
le refus entier est ce qui le lui dit.

La comparaison reste **aussi** côté client (`isReadingFont`, `resolveTheme`) :
`setThemeAction` passe `resolveTheme(formData.get('theme'))` et ne peut donc
pas déclencher `OL071`. C'est du confort — un refus sans aller-retour — et
c'est légitime tant que **le refus final vient de la base**.

### Pourquoi un argument à `null` veut dire « ne touche pas à cette clé »

**Parce que la fusion côté client était une course.** « Lire, modifier,
réécrire » depuis deux appareils veut dire que le dernier écrivain gagne tout :
un enfant qui règle son interligne sur la tablette réécrit l'objet entier avec
le thème qu'il avait lu **avant** que son frère ne choisisse le sombre sur le
téléphone. Le thème du frère disparaît, et rien ne le dit.

Avec un argument absent, la fusion est faite par Postgres dans **une seule
instruction** `update` — trois `||` empilés — donc dans une seule transaction.
Les deux appareils peuvent écrire en même temps : chacun ne touche que ses
propres clés.

C'est aussi ce qui permet à `setThemeAction` de perdre sa lecture préalable :
elle n'envoie que `p_theme`, et les cinq autres clés restent où elles sont
parce qu'elles ne sont pas transmises — et non parce qu'on a pensé à les
recopier.

### Pourquoi `SECURITY DEFINER` et le privilège retiré à l'appelant

Cette section disait d'abord l'inverse, et il faut dire pourquoi elle a changé :
c'est l'erreur la plus instructive du lot.

La première version raisonnait ainsi : la politique `children_owner_all`
vérifie déjà la filiation en écriture (`using` et `with check` sur
`parent_id = auth.uid()`), donc `SECURITY INVOKER` suffit, et on évite un
privilège emprunté à auditer. Ce raisonnement est **juste sur la filiation**, et
il **passe à côté de l'essentiel**.

L'essentiel : `20261106090500_rls.sql` accorde `update` sur **toute** la table
`public.children` au rôle `authenticated`. La RLS décide _quelles lignes_, pas
_quelles colonnes_. Donc un client modifié — ou un client futur écrit un peu
vite — faisait

```sql
update public.children set reading_preferences = '{"size": 9}' where id = ...;
```

sur son propre enfant, et écrivait ce qu'il voulait. Les bornes, la liste des
polices et la liste des thèmes étaient contournables **sans toucher à la
fonction**. Tout l'ADR ci-dessus décrit une règle que rien n'obligeait à
emprunter. Le commentaire de la migration affirmait « seule cette fonction écrit
cette colonne » : c'était un souhait, pas un fait.

La correction tient en deux gestes, et l'ordre compte :

1. **retirer le privilège.** `revoke update on public.children from
authenticated`, puis le rendre **colonne par colonne** sauf
   `reading_preferences`. Révoquer sans rendre aurait empêché un parent de
   renommer son enfant : une panne, pas une sécurité ;
2. **rendre la fonction `SECURITY DEFINER`.** Sans cela, l'appelant qui vient de
   perdre le privilège ne pourrait pas écrire par la fonction non plus — on
   aurait fermé les deux portes.

Ce que `DEFINER` coûte, et comment c'est payé :

- **la RLS ne garde plus l'écriture.** La filiation est donc vérifiée à la main,
  par `and c.parent_id = auth.uid()` **dans le `where` de l'`UPDATE`**. Dans le
  `where`, et non dans un `if` séparé : c'est ce qui conserve le comportement
  décrit plus bas — zéro ligne touchée, `null` rendu, aucune exception qui
  révélerait qu'un identifiant existe ;
- **`set search_path = ''` cesse d'être une précaution** pour devenir une
  obligation : sur une fonction `DEFINER`, un `search_path` libre laisse un
  appelant détourner un nom non qualifié. Tous les noms du corps sont qualifiés ;
- **qui peut appeler devient la vraie frontière.** `DEFINER` élève le privilège
  de ses appelants, donc l'exécution reste refusée à `anon` et à `public`.

Le piège du compte à la fois famille et équipe — la leçon de l'audit de la
PR 18 — est toujours tenu, mais **par le prédicat et non plus par la RLS** :
`children_select_staff` ouvre le `SELECT` sur tous les enfants à un
administrateur, et c'est précisément pourquoi le `parent_id = auth.uid()` doit
être écrit dans la fonction. Un `DEFINER` sans ce prédicat aurait transformé un
droit de lecture élargi en droit d'écriture. C'est vérifié en pgTAP depuis un
compte sans aucun lien de filiation.

### Pourquoi `null` plutôt qu'une exception quand rien n'est touché

L'enfant d'un autre compte et un identifiant inventé donnent le **même**
résultat : `null`. Lever « enfant introuvable » apprendrait à un appelant
curieux quels identifiants existent, et la filiation est précisément ce qu'on
ne veut pas lui laisser deviner. Le client, de son côté, n'a rien à faire
d'autre : il n'avait aucun réglage à afficher.

### Deux détails décidés ici, parce qu'il fallait les décider

- **`NaN` et les infinis ne sont pas « hors bornes »** : ils ne disent rien.
  Ils sont donc traités comme un argument absent, et la clé reste où elle est.
  Côté navigateur, `JSON.stringify(NaN)` donne déjà `null` : les deux chemins
  racontent la même histoire. Sans cette règle, `least(greatest(x, min), max)`
  ramènerait `NaN` au **maximum**, parce que dans l'ordre des `numeric` `NaN`
  est plus grand que tout.
- **Les valeurs déjà stockées ne sont pas ramenées dans les bornes.** Une clé
  absente ou d'un ancien type retombe sur son défaut — exactement comme
  `readPreferences` côté web, et c'est ce que le doc S1 demande — mais un
  nombre stocké hors bornes est laissé tel quel : il n'est pas la demande de
  l'appelant. L'ancienne action bornait déjà à l'écriture, donc aucune ligne
  existante ne peut en porter, et cette fonction est désormais la seule à
  écrire cette colonne.
- **Une clé inconnue de la fonction survit.** Le premier `||` repart de l'objet
  stocké : une clé posée par un client plus récent n'est pas détruite au
  passage par un client plus ancien. C'est le même principe que l'écriture
  partielle, appliqué aux clés qu'on ne connaît pas encore.

## Conséquences

- `apps/web/app/enfant/lire/actions.ts` perd ses cinq `clamp`, sa validation de
  police et sa recopie du thème ; son paramètre `theme` disparaît de la
  signature, puisqu'il n'y a plus rien à préserver.
- `apps/web/app/actions.ts` (`setThemeAction`) perd sa lecture préalable et son
  `update` : un appel, `p_theme` seul. Le cookie `ol_theme` et la redirection
  `sameOriginReferer()` ne changent pas — le cookie reste la source du **rendu**
  (le serveur ne connaît pas l'enfant actif quand il pose `<html>`), la colonne
  reste la **mémoire**.
- `apps/web/lib/reading.ts` ne fait plus référence. Il garde ce qui sert à
  **afficher** : `READING_SIZES` (les crans du curseur), `READING_FONTS` et
  `DYS_FONT` (les étiquettes et le bouton « Police dys »), `isReadingFont` et
  `readPreferences` (lire prudemment une ligne déjà écrite, pour le rendu). Ses
  défauts sont désormais une **copie** : s'ils doivent changer, ils changent
  d'abord en base.
- Deux codes de refus nouveaux, `OL070` (police) et `OL071` (thème), inscrits
  dans `OWN_CODES` (`apps/web/lib/errors.ts`) et accompagnés de leurs lignes
  `ui_strings` en français et en anglais. **Aujourd'hui, aucun écran du web ne
  les montre**, et il faut le dire franchement : les deux actions serveur
  avalent l'échec dans `console.error` et rendent `void`, donc `dbErrorKey`
  n'est jamais appelé sur ces chemins. C'est voulu — un curseur de confort ou
  un changement de couleurs ne vaut pas un écran d'erreur au milieu d'une
  lecture. Les phrases existent pour le client qui les montrera : iOS mappera
  le code en I4, et une phrase à écrire au dernier moment est une phrase
  qu'Aïda n'aura pas relue. Et parce qu'elles vivent dans `ui_strings` et non
  dans du Swift, elle peut les reformuler **depuis l'admin, sans migration ni
  déploiement** — avant comme après le jour où iOS les affiche. C'est la
  promesse de l'[ADR 0004](0004-textes-en-base.md), tenue y compris pour un
  texte que personne ne lit encore.
- iOS (I4) appelle la même fonction, avec les mêmes bornes, et n'a **aucune
  borne à porter en Swift**. C'est le but du lot.
- **Le rôle `authenticated` perd `update` sur `children.reading_preferences`.**
  C'est la conséquence qui change le statut de tout ce document : la règle n'est
  plus seulement écrite, elle est **opposable**. Le privilège est rendu colonne
  par colonne, et **uniquement** sur les trois colonnes qu'un parent modifie
  depuis un écran : `first_name`, `level_code` et `avatar`.
  `id`, `parent_id` et `created_at` ne sont pas rendues. La première version de
  ce lot les gardait pour préserver le refus parlant **OL007** du trigger
  `children_parent_is_immutable`, vérifié par `90_consent_and_children.sql`.
  C'était le mauvais arbitrage : un privilège d'écriture qu'aucun écran
  n'emploie reste une porte ouverte dans une table de mineurs, et le confort
  d'un message d'erreur ne le paie pas. Le refus arrive donc plus tôt, au
  privilège, et il est nu (`42501`). Le trigger n'est pas pour autant sans
  couverture : il garde toujours les rôles qui ont le privilège
  (`service_role`, les semences, l'admin), et `C2_reading_preferences.sql`
  (section H bis) vérifie son **OL007** depuis un tel rôle. La liste exacte des
  colonnes rendues est en outre épinglée par `has_column_privilege` (section
  H ter) : une migration future qui réaccorderait `parent_id` fait échouer la
  CI avant d'atteindre une base.
- Ce qui n'est pas fait ici : aucune migration de données. Les lignes existantes
  ne sont pas réécrites, elles seront remises en forme au premier réglage —
  **remises en forme, pas bornées** : une valeur hors bornes déjà stockée avant
  cette migration ressort telle quelle si on ne la touche pas.

## La version de la migration, et la barrière qui l'aurait dit

Ce fichier s'est d'abord appelé `20261129100000_set_reading_preferences.sql`.
Le lot 1 (PR 32) datait la sienne du même `20261129100000`, et le lot 2 du
`20261129110000` : trois lots écrits le même jour dans trois branches séparées,
chacun datant sa migration sans voir celle du voisin. Le jour où les lots 1 et 3
auraient été tous deux sur `main`, `supabase db push` aurait échoué sur la
version en double, et `deploy.yml` avec lui.

La migration est donc renommée `20261129120000_set_reading_preferences.sql`,
après celle du lot 2. **Cela ne contredit pas la règle « une migration ne se
modifie pas après coup »** : cette règle existe pour empêcher un fichier de
diverger de ce qui a déjà été appliqué quelque part. Celui-ci n'a été appliqué
sur aucune base — ni en ligne, ni chez Ibrahima — et vit dans une branche non
fusionnée. Le gel devient réel le jour où il arrive sur `main` ou touche une
base ; à partir de là, une correction est une nouvelle migration.

Une barrière est ajoutée à `scripts/check-no-hardcoded.mjs`
(`version-de-migration-en-double`), lancée par `pnpm guards`, donc déjà dans
`pnpm verify` et dans la CI. Elle est volontairement posée **là** et non dans
`.github/workflows/ci.yml`, que la PR 33 réécrit de fond en comble : y toucher
serait se fabriquer un conflit.

Il faut être exact sur sa portée, parce qu'une barrière dont on surestime la
couverture est pire qu'aucune : **elle ne lit que les fichiers de la branche où
elle tourne**. Elle n'aurait donc **pas** attrapé cette collision sur la PR du
lot 3 seule, où un seul des deux fichiers existe. Elle se déclenche au premier
passage où les deux migrations sont réunies — sur `main`, après la première
fusion — et `pnpm guards` y tourne **avant** le `db push` de `deploy.yml`. La
collision est donc attrapée avant le déploiement, jamais pendant. Ce n'est pas
la détection la plus précoce imaginable ; c'est celle qui ne laisse pas partir
un `push` qui échouera.

## À vérifier plus tard

Le jour où une borne doit changer (une taille plus grande demandée par une
famille, par exemple), elle change dans une **nouvelle migration** — une
migration déjà posée ne se modifie pas — et la copie de présentation de
`lib/reading.ts` suit. Si cela arrive plus d'une ou deux fois, ces bornes
deviendront des **réglages** (`app_settings`, [ADR 0026](0026-les-reglages-se-decrivent-eux-memes.md)),
pour qu'Aïda les change sans migration. Ce n'est pas fait maintenant : quatre
plages de valeurs qui n'ont jamais bougé ne justifient pas un contrat de plus.
