# La logique qui vit encore dans Next.js, et où elle doit aller

> Phase **I0** du plan `docs/plan-ios.md`. Relevé le 29/11/2026 en lisant les
> douze fichiers d'actions serveur de la partie famille, ligne par ligne. Aucune
> migration n'est écrite ici : I0 ne livre que de la documentation.

## La question posée à chaque action

`CLAUDE.md` est net : « les règles métier vivent dans Postgres (fonctions SQL,
RLS, triggers) ou dans des Edge Functions. Pas dans Next.js : web, iOS et
Android partagent le même backend, une règle écrite côté web ne serait appliquée
que sur un client sur trois. »

Chaque action serveur est donc classée en deux catégories, et une seule question
les sépare : **si iOS ne refait pas ce calcul, est-ce que le produit se comporte
mal ou devient faux ?**

- **(a) plomberie** — lire un formulaire, vérifier une saisie, appeler un RPC,
  rediriger, traduire un code d'erreur en clé de texte. iOS **réimplémente**
  sans rien dupliquer, parce qu'il n'y a pas de règle à dupliquer : la règle est
  déjà en base. La redirection devient une navigation, la clé d'erreur devient
  un message. C'est du travail, pas une dette.
- **(b) règle métier en TypeScript** — un calcul, une borne, une comparaison ou
  un enchaînement qui **décide** quelque chose, et qu'iOS devrait réécrire en
  Swift pour se comporter comme le web. Interdit par `CLAUDE.md`. Chacune a
  ci-dessous sa destination, sa signature proposée et sa conséquence RLS.

Une précision qui évite un malentendu : **un contrôle de saisie n'est pas une
règle métier.** Vérifier que deux champs « code » sont égaux est de la saisie —
la base ne peut pas le savoir, elle ne voit qu'une valeur. Vérifier qu'un code
fait quatre à six chiffres est une règle, mais elle est **déjà** en base, et la
refaire à l'écran ne fait que donner un message plus tôt. Les deux peuvent
rester côté client, et le commentaire de `app/bienvenue/actions.ts` le dit déjà
dans ces termes.

---

## 1. Le relevé, action par action

### `app/actions.ts`

| Action            | Classement            | Ce qu'elle fait                                                                                                                            |
| ----------------- | --------------------- | ------------------------------------------------------------------------------------------------------------------------------------------ |
| `setLocaleAction` | **(a)**               | Résout la langue (`resolveLocale`), écrit le cookie, écrit `parents.locale`. Sur iOS : réglage local + même écriture.                      |
| `setThemeAction`  | **(b)** — voir **S1** | Écrit le cookie de thème, **puis** relit `children.reading_preferences`, fusionne et réécrit. La fusion lecture-modification est la règle. |
| `signOutAction`   | **(a)**               | `auth.signOut()` + effacement des trois états locaux.                                                                                      |

### `app/auth/actions.ts`

| Action                       | Classement            | Ce qu'elle fait                                                                                                                                 |
| ---------------------------- | --------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------- |
| `signUpAction`               | **(a)**               | `auth.signUp()`. La longueur minimale du mot de passe est réglée dans GoTrue, pas ici — exactement comme il faut.                               |
| `signInAction`               | **(b)** — voir **S2** | `signInWithPassword()`, **puis trois décisions d'état** : ouvrir le verrou parental, lever le marqueur « mode enfant », effacer l'enfant actif. |
| `requestPasswordResetAction` | **(a)**               | `resetPasswordForEmail()`. Réponse identique que le compte existe ou non : à tenir sur iOS, c'est une règle de confidentialité, pas de confort. |
| `updatePasswordAction`       | **(b)** — voir **S2** | `updateUser({ password })` **puis** les mêmes décisions d'état.                                                                                 |
| `changePasswordAction`       | **(a)**               | `updateUser({ password })`. La fraîcheur de connexion est exigée par GoTrue (`secure_password_change`).                                         |
| `leaveChildModeAction`       | **(b)** — voir **S2** | Referme le verrou, **repose** le marqueur « mode enfant engagé », renvoie à la porte du code.                                                   |

### `app/bienvenue/actions.ts`

| Action                | Classement | Ce qu'elle fait                                                                                                                |
| --------------------- | ---------- | ------------------------------------------------------------------------------------------------------------------------------ |
| `recordConsentAction` | **(a)**    | Deux cases cochées (saisie), puis `rpc('record_consent')`. La version obsolète est refusée **en base**.                        |
| `createPinAction`     | **(a)**    | Format et égalité (saisie), puis `rpc('set_parent_pin')`, puis ouverture du verrou (voir **S2** pour la partie « ouverture »). |

### `app/enfant/entrainement/actions.ts`

| Action               | Classement | Ce qu'elle fait                                                                                                                                                              |
| -------------------- | ---------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `startSessionAction` | **(a)**    | Lit `children.level_code`, puis `rpc('start_attempt_session')`. La lecture du niveau est un **aller-retour évitable** (voir **S4**), mais rien n'y est décidé en TypeScript. |

### `app/enfant/serie/[id]/actions.ts`

| Action             | Classement            | Ce qu'elle fait                                                                                                                                                                |
| ------------------ | --------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `answerAction`     | **(b)** — voir **S5** | `rpc('record_attempt')`, puis **sur l'erreur OL012** un second appel avec `p_outcome = 'skipped'` pour que la série continue. C'est une règle de produit écrite en TypeScript. |
| `endSessionAction` | **(a)**               | `rpc('end_attempt_session')`, puis navigation. La date de fin est posée en base, sur l'heure applicative.                                                                      |

### `app/enfant/lire/actions.ts`

| Action                         | Classement            | Ce qu'elle fait                                                                                                                                                                     |
| ------------------------------ | --------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `saveReadingPreferencesAction` | **(b)** — voir **S1** | **Borne cinq valeurs** (taille 1→1,6 ; interligne 1,4→2,6 ; espacement 0→0,12 ; vitesse 0,5→1,4), valide la police contre une liste, et **réécrit le thème** pour ne pas le perdre. |
| `recordReadingProgressAction`  | **(a)**               | `rpc('record_reading_progress')`, échec **avalé** volontairement. Le comptage des pages est en base.                                                                                |

### `app/enfant/avatar/actions.ts`

| Action                | Classement | Ce qu'elle fait                                                                                                                 |
| --------------------- | ---------- | ------------------------------------------------------------------------------------------------------------------------------- |
| `saveAvatarAction`    | **(a)**    | Assemble les cinq catégories (une vide = omise) et `rpc('set_child_avatar')`. Le déblocage est vérifié **en base**. Exemplaire. |
| `replyToAvatarAction` | **(a)**    | `rpc('record_avatar_reply')`.                                                                                                   |

### `app/espace-parent/enfants/actions.ts`

| Action              | Classement            | Ce qu'elle fait                                                                                                                                                     |
| ------------------- | --------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `createChildAction` | **(b)** — voir **S6** | `children.insert`, **puis** : « si aucun enfant actif, celui-ci le devient ». La limite d'enfants, elle, est un trigger — très bien.                                |
| `updateChildAction` | **(a)**               | `children.update`. Pas de clause `parent_id` : la RLS protège, et l'ajouter laisserait croire autre chose.                                                          |
| `deleteChildAction` | **(b)** — voir **S6** | `children.delete`, **puis** « si c'était l'enfant actif, effacer le choix ».                                                                                        |
| `selectChildAction` | **(b)** — voir **S6** | Vérifie l'appartenance (`parent_id`), pose l'enfant actif, **recopie le thème de l'enfant vers l'appareil**, referme le verrou, pose le marqueur. Quatre décisions. |

### `app/espace-parent/code/actions.ts`

| Action            | Classement | Ce qu'elle fait                                                                                                                                                            |
| ----------------- | ---------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `verifyPinAction` | **(a)**    | `rpc('verify_parent_pin')`, lit le **statut** (`ok` / `wrong` / `locked`), puis ouvre le verrou. Le comptage des échecs et le verrouillage de quinze minutes sont en base. |
| `changePinAction` | **(a)**    | `rpc('set_parent_pin')` avec le code actuel, même lecture de statut.                                                                                                       |
| `resetPinAction`  | **(a)**    | `rpc('reset_parent_pin')`. La fraîcheur de connexion (cinq minutes, OL004) est en base, lue dans `amr` (ADR 0011).                                                         |

Ce fichier est le **modèle** de ce qu'on veut partout : trois actions, zéro
règle en TypeScript, et un commentaire qui explique pourquoi chaque règle est en
base. La seule chose qu'iOS doit reproduire est la lecture du **statut de
retour** plutôt que de l'absence d'erreur.

### `app/espace-parent/reglages/actions.ts`

| Action                       | Classement            | Ce qu'elle fait                                                                                                            |
| ---------------------------- | --------------------- | -------------------------------------------------------------------------------------------------------------------------- |
| `updateProfileAction`        | **(a)**               | `parents.update` (nom affiché, langue) + cookie de langue.                                                                 |
| `deleteAccountAction`        | **(b)** — voir **S7** | Case cochée (saisie), **puis comparaison exacte d'un mot traduit** lu dans `ui_strings`, **puis** `rpc('delete_account')`. |
| `signOutForFreshLoginAction` | **(a)**               | Déconnexion volontaire pour obtenir une connexion fraîche. Honnête et sans règle.                                          |

### `app/espace-parent/messages/actions.ts`

| Action                        | Classement | Ce qu'elle fait                                                                                                                      |
| ----------------------------- | ---------- | ------------------------------------------------------------------------------------------------------------------------------------ |
| `markNotificationsReadAction` | **(a)**    | `rpc('mark_notifications_read')`.                                                                                                    |
| `setNotificationPrefsAction`  | **(a)**    | `parents.notification_prefs = { in_app, email: false }`. Le `email: false` en dur est un **choix de produit** assumé, pas un calcul. |

### `app/espace-parent/abonnement/actions.ts`

| Action                | Classement                          | Ce qu'elle fait                                                                                                                                                    |
| --------------------- | ----------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `startCheckoutAction` | **(b)**, mais **à ne pas déplacer** | Retrouve la formule, le prix Stripe par `stripe_lookup_key`, **compare les deux** (`priceMatchesPlan`) et refuse si l'écart existe, puis crée la session Checkout. |

**Pourquoi celle-là ne part pas en base.** Elle manipule la clé secrète Stripe,
qui ne doit jamais quitter le serveur. Et iOS **n'en a pas besoin** : la V1 lit
l'abonnement sans l'acheter (plan, phase I2), et un achat dans une app iOS passe
par StoreKit, pas par Stripe Checkout (phase I8). Le jour où I8 arrive, le bon
endroit n'est pas une fonction SQL mais une **Edge Function** côté serveur,
appelée par les deux plateformes avec leurs fournisseurs respectifs. À décider à
ce moment-là, avec les prix.

---

## 2. Les sept déplacements, et ce qu'ils coûtent

Lecture d'ensemble : **il n'y a aucune règle pédagogique ni aucun calcul de
score dans Next.js.** Tout ce qui note, compte, débloque, limite ou autorise est
déjà en base — c'est ce que la phase 1 a cherché et ce que les audits ont tenu.
Ce qui reste est d'une seule famille : **l'état d'un appareil** (qui joue, quelle
porte est ouverte, quel confort de lecture), plus deux petites bornes et un
enchaînement.

### S1 — Les préférences de lecture : des bornes, et une fusion

**Où aujourd'hui** : `app/enfant/lire/actions.ts` (cinq `clamp`, validation de
la police) et `app/actions.ts` (`setThemeAction`, qui relit puis réécrit
`reading_preferences` pour ne pas perdre les autres clés).

**Le problème** : deux clients, deux jeux de bornes. Le jour où iOS envoie une
taille de `2.0`, elle est écrite telle quelle — et l'écran devient inutilisable
jusqu'à ce qu'un adulte comprenne pourquoi. Pire : la **fusion** est un motif
« lire, modifier, réécrire » depuis le client, donc une course entre deux
appareils. Un enfant qui règle son interligne sur la tablette pendant que son
frère change de thème sur le téléphone perd l'un des deux.

**Destination** : une fonction SQL, parce que c'est une écriture partielle d'un
JSONB avec bornes.

```sql
-- nouvelle fonction
public.set_reading_preferences(
  p_child_id uuid,
  p_size     numeric default null,
  p_line     numeric default null,
  p_letter   numeric default null,
  p_rate     numeric default null,
  p_font     text    default null,   -- 'lexend' | 'atkinson' | 'opendyslexic'
  p_theme    text    default null    -- 'auto' | 'light' | 'dark'
) returns jsonb   -- les préférences complètes après écriture
```

Chaque argument à `null` veut dire « ne touche pas à cette clé » : c'est ce qui
remplace la fusion côté client et clôt la course. Les bornes et la liste des
polices vivent dans la fonction ; les valeurs par défaut restent celles de
`lib/reading.ts` (`DEFAULT_READING_PREFERENCES`), qu'il faudra recopier **une
fois** dans la migration et qui cessent alors d'être la référence.

**RLS / `SECURITY DEFINER`** : `SECURITY INVOKER` suffit, et c'est préférable —
la politique d'écriture de `children` vérifie déjà la filiation, donc une
écriture sur l'enfant d'un autre compte ne touche aucune ligne. Pas de
`SECURITY DEFINER`, donc pas de `set search_path = ''` à surveiller. Rendre les
préférences complètes évite au client une seconde lecture.

**Ce que le web perd** : les `clamp` de `lib/reading.ts` disparaissent de
l'action ; le fichier garde ses constantes de **présentation** (`READING_SIZES`
pour les crans du curseur).

### S2 — Les trois états d'appareil, décidés par six endroits

**Où aujourd'hui** : `signInAction`, `updatePasswordAction`,
`leaveChildModeAction`, `createPinAction`, `verifyPinAction` / `changePinAction`
/ `resetPinAction`, `selectChildAction`, `signOutAction`, et le gestionnaire
`/enfant/entrer`. Chacun décide d'ouvrir le verrou parental, de lever ou de
poser le marqueur « mode enfant engagé », et d'effacer ou non l'enfant actif.

**Le problème** : la règle est un **tableau de transitions** et il n'est écrit
nulle part. Il se lit en recollant dix fichiers, et deux audits (PR 18, points 3
et 4) l'ont déjà corrigé en partie. Le réécrire en Swift, c'est garantir qu'une
des dix transitions sera oubliée — et une transition oubliée ici n'est pas un
défaut d'affichage : c'est l'administration qui reste ouverte derrière un enfant.

**Destination : pas une fonction SQL.** Et c'est le point important de ce
document. Ces trois états décrivent **l'appareil**, pas le compte : la tablette
du salon et le téléphone du parent ne jouent pas le même enfant et n'ont pas la
même porte ouverte. C'est exactement le raisonnement de l'[ADR
0012](../adr/0012-enfant-actif-cookie-signe.md), qui a refusé
`parents.active_child_id` pour cette raison. Les mettre en base maintenant
reviendrait à défaire cette décision.

**Ce qui se déplace est donc le tableau, pas l'état.** Un document unique —
`docs/ios/etats-d-appareil.md`, à écrire en **I2**, pas ici — qui liste les
transitions sous la forme « événement → (enfant actif, verrou parental, marqueur
mode enfant) », vérifié par les tests des deux plateformes. La source de vérité
reste le code, mais un seul tableau au lieu de dix fichiers.

**Pourquoi ce n'est pas de la triche** : `CLAUDE.md` interdit qu'une **règle
métier** vive dans un client. Un état d'appareil n'en est pas une : la base ne
peut pas le connaître, et la vraie barrière reste la RLS, qui refuserait les
données quoi qu'en pense l'appareil. Ce que ces drapeaux protègent est un
**usage** (l'enfant qui tient le téléphone), et cela est dit noir sur blanc dans
`app/espace-parent/verrou/page.tsx`.

**Conséquence** : ce lot ne contient **aucune migration**. Il est ici parce que
c'est la plus grosse pièce de logique encore côté client, et qu'il fallait
l'examiner avant de conclure. Décision :
[ADR 0050](../adr/0050-verrou-parental-et-mode-enfant-sur-un-appareil.md).

### S3 — Le tableau de bord parent : cinq appels par enfant

**Où aujourd'hui** : `app/espace-parent/page.tsx` appelle, par enfant,
`child_metrics`, `child_streak`, `listChildBadges`, `getLastActivity`,
`getAvatarState` (qui fait lui-même trois lectures).

**Le classement honnête** : ce n'est **pas** de la logique métier. Aucun calcul
n'est fait en TypeScript ; la page assemble, et l'assemblage est de la
présentation. Ce lot est donc **facultatif**, et il est listé pour une seule
raison : sur un réseau mobile français moyen, huit allers-retours par enfant se
voient, et la tentation sera alors de **cacher** les résultats dans l'app — ce
qui, cette fois, serait de la logique déplacée au mauvais endroit.

**Destination proposée** :

```sql
public.parent_overview()  -- aucun argument : auth.uid() suffit
returns jsonb             -- [{ child_id, first_name, level_code, level_label,
                          --    metrics, streak, last_activity, recent_badges,
                          --    avatar }]
```

**RLS / `SECURITY DEFINER`** : `SECURITY INVOKER`, et le corps **filtre
explicitement sur `auth.uid()`** — pas seulement par la RLS. C'est la leçon de
l'audit de la PR 18 : un compte à la fois famille et équipe lit tous les enfants
par `children_select_staff`, et une fonction qui s'en remettrait à la RLS lui
rendrait les enfants des autres familles.

**À ne faire que si I2 montre que c'est lent.** Une fonction d'agrégation en
base est un contrat de plus à faire vivre ; la justifier par un chronomètre, pas
par une intuition.

### S4 — `start_attempt_session` et le niveau de l'enfant

**Où aujourd'hui** : `startSessionAction` lit `children.level_code` pour le
passer en `p_level_code`.

**Le problème** : le niveau est déjà connu de la base, qui reçoit `p_child_id`.
Le client fait donc une lecture pour renvoyer à la base ce qu'elle sait déjà —
et, plus gênant, il **peut mentir** : un `p_level_code` forgé ouvrirait une
série d'un autre niveau. La fonction vérifie la filiation de l'enfant, pas
l'accord entre l'enfant et le niveau annoncé.

**Destination** : étendre la fonction existante.

```sql
public.start_attempt_session(
  p_child_id     uuid,
  p_kind         text,
  p_level_code   text default null,   -- devient facultatif
  p_subject_code text default null,
  p_text_id      uuid default null
) returns uuid
```

`p_level_code` à `null` → la fonction lit `children.level_code` elle-même. Un
`p_level_code` fourni et **différent** de celui de l'enfant → refus explicite
(un nouveau code `OLxxx`, à attribuer dans la migration), plutôt qu'un
remplacement silencieux : un client qui se trompe doit l'apprendre.

**RLS / `SECURITY DEFINER`** : la fonction est déjà `SECURITY DEFINER` (elle
écrit `attempt_sessions` et doit vérifier la filiation) ; elle garde donc son
`set search_path = ''` et ses noms qualifiés. Lire `public.children` dedans
n'ajoute aucune surface : la vérification de filiation y est déjà.

**Gain pour iOS** : un appel au lieu de deux, et un argument de moins à se
tromper.

### S5 — La question retirée pendant une série (OL012)

**Où aujourd'hui** : `answerAction`. Sur l'erreur OL012, l'action rappelle
`record_attempt` avec `p_outcome = 'skipped'` et poursuit la série.

**Le problème** : c'est une **règle de produit** — « si Aïda dépublie un
exercice pendant qu'un enfant est dessus, la question est sautée et la série
continue » — et elle est écrite dans un fichier TypeScript. iOS devrait la
réécrire à l'identique, y compris la reconnaissance du code d'erreur. Si iOS
l'oublie, un enfant perd sa série entière, exactement comme avant la correction
de la recette du 11 novembre 2026 (défaut n° 1).

**Destination** : la fonction existante, qui connaît déjà les deux gestes.

```sql
-- record_attempt : nouvel argument, défaut inchangé pour le web actuel
p_skip_if_unpublished boolean default false
```

À `true`, un exercice dépublié n'est plus une erreur : la fonction enregistre
elle-même la tentative `skipped` et rend un résultat qui le dit
(`{ "outcome": "skipped" }` au lieu de `{ is_correct, tries_left }`). Un appel,
une transaction, une règle.

**Pourquoi un argument et non un changement de comportement** : `record_attempt`
est appelée ailleurs (simulation, tests pgTAP). Changer son comportement par
défaut ferait passer un saut pour un succès dans un test qui vérifiait un refus.
Le défaut reste `false`, et les deux clients passent `true` depuis l'écran de
série.

**RLS / `SECURITY DEFINER`** : aucune nouvelle surface. La fonction est déjà
`SECURITY DEFINER` avec `set search_path = ''` ; elle fait déjà les deux
écritures, simplement depuis deux appels.

**Conséquence sur les chiffres** : aucune. Une question sautée ne compte dans
aucun agrégat (`child_metrics` n'agrège que les réponses), et c'est déjà le cas.

### S6 — Les suites d'une écriture sur un profil enfant

**Où aujourd'hui** : `createChildAction` (« premier profil → il devient
l'enfant actif »), `deleteChildAction` (« l'enfant actif supprimé → effacer le
choix »), `selectChildAction` (« le thème de l'enfant devient celui de
l'appareil »).

**Le classement** : ces trois-là touchent l'**état de l'appareil**, donc elles
relèvent de **S2** et non d'une fonction SQL — pour la même raison. Mais une
pièce de `selectChildAction` est, elle, une vraie lecture à garder en base :

```sql
public.child_for_device(p_child_id uuid)
returns jsonb   -- { id, first_name, level_code, level_label, reading_preferences }
                -- ou null si le profil n'appartient pas au compte appelant
```

**Pourquoi** : le filtre `parent_id` écrit à la main dans `selectChildAction` et
dans `listChildren` existe parce que la RLS **ne suffit pas** pour cette lecture
(`children_select_staff`). Deux clients, deux filtres écrits à la main, c'est
deux occasions d'en oublier un — et l'oublier a déjà installé le mode enfant sur
le profil d'un inconnu (audit de la PR 18, point 3). Une fonction qui filtre
elle-même sur `auth.uid()` rend l'erreur impossible.

**RLS / `SECURITY DEFINER`** : `SECURITY INVOKER`, avec un `where parent_id =
auth.uid()` **dans le corps**. Surtout pas `SECURITY DEFINER` : une fonction
privilégiée qui rend un profil d'enfant est précisément ce qu'on ne veut pas
écrire pour contourner un filtre.

**Conséquence** : `listChildren` passerait aussi par une fonction sœur
(`children_for_device()`, sans argument), ce qui retire le dernier filtre écrit
à la main côté client. C'est le vrai gain de ce lot : **une barrière au lieu de
trois recopies.**

### S7 — La suppression du compte et son mot à recopier

**Où aujourd'hui** : `deleteAccountAction` compare le mot saisi au texte
`settings.delete.keyword` lu dans `ui_strings`, **exactement, casse comprise**.

**Le problème** : la comparaison est une garde contre l'erreur humaine, et elle
dépend d'un texte traduit. iOS devra la refaire, et la refaire **à la casse
près** — la recette manuelle du 11 novembre a montré qu'une comparaison
insensible à la casse supprime un compte quand on voulait éprouver le refus.
C'est une règle fine, écrite deux fois, sur l'action la plus irréversible du
produit.

**Destination** : l'argument manquant de la fonction existante.

```sql
public.delete_account(
  p_parent_id uuid,
  p_confirmation text default null   -- le mot recopié par le parent
) returns void
```

La fonction compare `p_confirmation` au texte `settings.delete.keyword` de
`ui_strings` **dans la langue du compte** (`parents.locale`) et refuse sinon
(code d'erreur à attribuer). Elle garde ses trois gardes actuelles, dont
`require_fresh_login(300)`.

**Pourquoi la base peut le faire** : le mot attendu **est en base** — c'est une
ligne de `ui_strings`. Comparer en TypeScript, c'est faire voyager jusqu'au
client une valeur que la base possède déjà, et laisser deux clients décider de
la casse.

**RLS / `SECURITY DEFINER`** : la fonction est déjà `SECURITY DEFINER` (elle
supprime en cascade), donc `set search_path = ''` et noms qualifiés. La lecture
de `ui_strings` s'y fait sous ce privilège : acceptable, car `ui_strings` est
déjà lisible par tout client en lecture, et aucune donnée personnelle n'y
circule.

**À décider dans la PR** : garder la comparaison côté client **en plus**, pour
afficher le refus sans aller-retour. C'est du confort, pas la garde — et c'est
légitime, à condition que le refus final vienne de la base.

---

## 3. Les PR candidates

Chacune **s'arrête pour audit**, puisque chacune porte du SQL (règle du plan
iOS : « any SQL, RLS or auth change stops for audit »). Aucune n'est écrite ici.

### PR A — « Les préférences de l'enfant s'écrivent par la base » (S1)

- `set_reading_preferences(...)`, bornes et liste de polices dedans ;
- `saveReadingPreferencesAction` et `setThemeAction` l'appellent ;
- tests pgTAP : valeur hors bornes ramenée, police inconnue refusée, clé non
  fournie **inchangée**, écriture sur l'enfant d'un autre compte sans effet ;
- **s'arrête pour audit.** Taille : petite. À faire **avant I4** (lecture).

### PR B — « Une question retirée ne ferme plus la série, et la base le sait » (S5)

- `record_attempt` gagne `p_skip_if_unpublished` ;
- `answerAction` passe `true` et perd son second appel ;
- tests pgTAP : exercice dépublié + drapeau à `true` → tentative `skipped` et
  pas d'erreur ; drapeau à `false` → OL012 comme aujourd'hui (non-régression des
  tests existants) ; la question sautée ne change aucun agrégat ;
- **s'arrête pour audit.** Taille : petite. À faire **avant I3** (entraînement).

### PR C — « Le niveau d'une série vient de l'enfant » (S4)

- `start_attempt_session` : `p_level_code` facultatif, désaccord refusé ;
- `startSessionAction` perd sa lecture de `children` ;
- tests pgTAP : sans niveau → celui de l'enfant ; niveau d'accord → accepté ;
  niveau différent → refusé ;
- **s'arrête pour audit.** Taille : petite. À faire **avant I3**.

### PR D — « Un profil enfant se lit par une fonction qui filtre elle-même » (S6, et la part lisible de S2)

- `children_for_device()` et `child_for_device(p_child_id)` ;
- `listChildren`, `getActiveChild` et `selectChildAction` les appellent ;
- tests pgTAP : un compte **famille et équipe** ne voit que ses enfants (le cas
  qui a cassé) ; un identifiant d'une autre famille rend `null` ;
- **s'arrête pour audit.** Taille : moyenne. À faire **avant I2** (espace
  parent), parce que c'est le premier écran iOS qui liste des enfants.

### PR E — « Le mot de confirmation est vérifié par la base » (S7)

- `delete_account` gagne `p_confirmation` ;
- `deleteAccountAction` le passe ;
- tests pgTAP : mot exact accepté ; mauvaise casse refusée ; mot d'une autre
  langue refusé ; connexion ancienne refusée (OL004, non-régression) ;
- **s'arrête pour audit.** Taille : petite. À faire **avant I2**.

### PR F — « Une vue de synthèse pour le tableau de bord parent » (S3) — **conditionnelle**

- `parent_overview()` ;
- `app/espace-parent/page.tsx` l'appelle ;
- tests pgTAP : filtre sur `auth.uid()` même pour un compte d'équipe ;
- **s'arrête pour audit.** Taille : moyenne. **À n'ouvrir que si I2 mesure un
  temps de chargement gênant.**

### Ordre conseillé

`D` et `E` d'abord (elles débloquent I2), puis `B` et `C` (avant I3), puis `A`
(avant I4). `F` seulement si la mesure le demande. Aucune ne dépend d'une autre,
et aucune ne touche un écran : ce sont cinq petites PR, chacune relisible en une
fois.

---

## 4. Ce que ce document n'a pas trouvé, et c'est la bonne nouvelle

Pour que le relevé soit lisible dans six mois, voici ce qui **n'est pas** dans
Next.js — vérifié en lisant les actions, pas supposé :

- aucun calcul de justesse, de score, de progression ni de série de jours ;
- aucune attribution de badge (trigger sur `attempts`) ;
- aucun déblocage de pièce d'avatar (`set_child_avatar`) ;
- aucun comptage d'essais ni de limite de tentatives (`record_attempt`,
  `max_tries` réglable) ;
- aucun comptage d'échecs de code parental ni de verrouillage
  (`verify_parent_pin`) ;
- aucune limite d'enfants (`children_limit_guard`, OL002) ;
- aucun droit d'accès ni calcul d'essai gratuit (`access_state`, ADR 0022) ;
- aucune pagination de ressource (`paginate_body`, `resource_pages`) ;
- aucun `now()` dans une décision métier (`app_now`, ADR 0005) ;
- aucun prix écrit dans le code (`plans`, `stripe_lookup_key`, ADR 0023).

C'est précisément ce qui rend un portage iOS envisageable en huit phases plutôt
qu'en vingt.

---

## 5. Ce que la phase I3 a trouvé en plus (09/12/2026)

Ce relevé-ci avait lu les **actions serveur**, ligne par ligne. Il n'avait pas lu
le **rendu des pages** — et c'est là que dormait la dérivation de la série.
Trois conclusions vivent dans `apps/web/app/enfant/serie/[id]/page.tsx`, en
TypeScript, et nulle part en SQL :

1. **quelles questions** une série pose : `kind = 'placement'` → `positioning`
   seul ; un `text_id` → `comprehension` de ce texte ; sinon `reformulation` et
   `comprehension` ;
2. **si une question est réglée** : `correct` **ou** `skipped` **ou**
   `tries >= max_tries` ;
3. **laquelle est en cours** : la première non réglée, dans l'ordre de la base.

Ce n'est pas une donnée qui manque : `attempt_session_state` rend déjà les
essais, la réussite, le saut et `max_tries`. Il manque une **fonction qui
conclue**. Tant qu'elle n'existe pas, chaque client la réécrit — le web l'a
écrite, iOS vient de l'écrire dans `PracticeSeries.swift` (un seul endroit, pur,
testé, sans vue ni réseau, en-tête à l'appui), et Android l'écrirait une
troisième fois.

### PR G — « La série se lit par une fonction » — ✅ FAITE le 09/12/2026

- `practice_session_view(p_session_id)` rend, en un `jsonb` : la série
  (`kind`, `subject_code`, `text_id`, `ended_at`), `max_tries`, la **liste
  ordonnée** des questions publiées de la série avec pour chacune
  `exercise_id`, `tries`, `correct`, `skipped` et un booléen `settled`, et
  l'`exercise_id` de la question **en cours** (ou `null`) ;
- elle porte le filtre de type — c'est elle qui sait que `placement` ne pose que
  `positioning` — et la fenêtre de publication, aujourd'hui recopiée dans chaque
  client ;
- `app/enfant/serie/[id]/page.tsx` et `ChildStore.openSeries` l'appellent ;
  `PracticeSeries.swift` devient un décodeur, et son en-tête disparaît ;
- tests pgTAP : une série d'un enfant d'une autre famille ne rend rien ; un
  `max_tries` changé dans `app_settings` change la question en cours sans
  qu'aucun client bouge ; une question dépubliée en cours de série sort de la
  liste ; une série close rend `null` comme question en cours ;
- **s'arrête pour audit.** Taille : moyenne.

Pourquoi « avant Android » et non « avant I4 » : iOS et le web donnent
aujourd'hui la même réponse, et deux tests le tiennent de chaque côté. La
troisième copie est celle qui divergera, parce que personne ne relira les deux
autres en l'écrivant.

#### Ce que PR G a livré (09/12/2026)

`practice_session_view(p_session_id)` existe (migration `20261209120000`) et rend
la série en un `jsonb` : la ligne, le plafond, la **liste ordonnée** des
questions publiées avec `settled` pour chacune, et l'`exercise_id` de celle qui
est **en cours**. Chaque question y arrive dans la forme d'une ligne
d'`exercises`, jointure `texts` comprise, pour que les décodeurs qui existent la
lisent sans couche de traduction de plus.

Les deux clients sont dessus :

- `app/enfant/serie/[id]/page.tsx` : trois appels et trois conclusions →
  **un appel**, aucune conclusion. `getPracticeSessionView` (dans
  `lib/content.ts`) décode et traduit, rien d'autre ;
- iOS : `PracticeSeries.swift` est devenu le **décodeur** que son en-tête
  annonçait. `practiceTypes(kind:hasText:)` et `isSettled(_:)` ont disparu,
  `AttemptItemState` et `AttemptSessionState` avec elles. `ChildStore.openSeries`
  fait **une** lecture.

Ce que le lot a corrigé en passant : la relecture après une réponse relisait
l'état mais **gardait les questions** de la première lecture. Une question
dépubliée en cours de série restait donc affichée jusqu'à ce que
`record_attempt` la saute. La vue rend la liste à jour, et l'écran la suit.

Ce qui reste volontairement hors de la fonction : la **langue** (traduction et
typographie, qui sont l'affaire de l'affichage) et le **retour sur la réponse**
(`PracticeFeedback`), qui est un état de vue, pas une donnée.

`attempt_session_state` reste en base : elle ne lit aucun contenu, donc elle
répond même catalogue dépublié, et **Android s'en sert encore**. Le lot A3
d'Android, côté lecteur, doit appeler `practice_session_view` — c'est ce qui lui
évite d'écrire la troisième copie.

---

## PR H (proposée par I4) — l'illustration et la fiche d'une ressource

**Trouvée le 2026-12-09, en portant le lecteur sur iOS. Non écrite : signalée,
comme le brief le demande.**

### Ce que le web tire en TypeScript

`apps/web/lib/resources.ts` lit les tables `texts` et `lessons` **directement**,
et pose lui-même deux choses que la base devrait poser :

1. **la fenêtre de publication** — `.eq('status', 'published')` et
   `.or('publish_at.is.null,publish_at.lte.now')`, recopiés dans chaque lecture
   (`getResourceBySlug`, et les listes). Le commentaire du fichier l'assume :
   « la RLS reste la barrière ; ce filtre dit la règle de produit » ;
2. **la jointure `media(path, alt)`**, qui ne rend l'image que si sa fiche est
   publiée, puis une adresse signée (`signedMediaUrl`).

`child_library`, elle, ne rend **ni le chemin de l'image ni son texte de
remplacement** : la bibliothèque et le lecteur d'iOS n'ont donc aucun moyen
d'afficher l'illustration sans refaire ces deux filtres en Swift.

### Pourquoi iOS ne l'a pas écrite

Écrire la fenêtre de publication en Swift, c'est la **troisième copie** d'une
règle de produit — exactement ce que PR G a retiré de la série. Et une
illustration affichée selon un filtre recopié est pire qu'une illustration
absente : elle peut montrer à un enfant une image dont la fiche n'est pas
publiée.

### Ce qui est proposé

- étendre `child_library` (ou ajouter `resource_detail(p_resource_type,
p_resource_id, p_lang)`) pour rendre, en plus de ce qu'elle rend déjà, le
  **chemin de l'image** et son **texte de remplacement**, la jointure `media`
  étant faite **en base**, avec la publication de la fiche ;
- une migration horodatée, des tests pgTAP qui tentent l'accès interdit (une
  ressource en brouillon, une image non publiée sur une ressource publiée, une
  ressource d'un autre niveau), et le **web qui bascule dessus** dans la même PR
  pour que ses deux copies disparaissent ;
- iOS affiche alors l'illustration, avec son texte de remplacement — une
  illustration sans description n'existe pas pour un enfant qui utilise un
  lecteur d'écran.

Taille : petite à moyenne. Sans elle, l'illustration manque sur iOS, et c'est
écrit comme tel dans le rapport d'I4.

## PR I (proposée par I5) — une vue `child_badges`, rangée par la base

**Trouvée le 2026-12-09, en portant les badges sur iOS. Non écrite : signalée,
comme le brief le demande.**

### Ce que chaque client refait

Le web assemble la galerie dans `listChildBadges` (`apps/web/lib/badges.ts`) :
deux lectures (`badges` publiés, `student_badges` de l'enfant), un croisement,
puis un tri — **les gagnés d'abord, les plus récemment gagnés en tête, puis
`sort_order`**. iOS vient d'écrire le même croisement et le même tri dans
`SupabaseChildGateway.badges`, et Android l'écrira une troisième fois.

### Pourquoi ce n'est pas grave, et pourquoi il faut quand même le déplacer

Le classement honnête : ce tri est de la **présentation**, pas une règle métier.
Aucun badge n'est décerné là — `award_badges` le fait sur un déclencheur après
chaque tentative, et c'est la seule règle qui compte. Trois copies d'un tri ne
donnent donc jamais un badge à qui ne l'a pas gagné.

Mais elles donnent **trois galeries qui ne se ressemblent pas**. C'est déjà
arrivé une fois : la revue de la phase D a trouvé une carte qui annonçait « À
gagner » pour un badge venant d'être gagné. Un enfant qui voit « Premier pas »
en tête sur le téléphone et en queue sur le site croit avoir perdu quelque
chose.

### Ce qui est proposé

- une vue (ou une fonction) `child_badges(p_child_id, p_lang)` qui rend la
  liste **déjà croisée et déjà rangée** : `code`, libellé et description dans la
  langue, `icon_name`, `is_earned`, `awarded_at` ;
- la RLS porte la vue comme le reste (un parent ne voit que ses enfants, et un
  client ne lit que les badges publiés), avec des tests pgTAP qui tentent
  l'accès au badge d'un autre enfant et vérifient l'échec ;
- le web **et** iOS basculent dessus dans la même PR, pour que les deux copies
  disparaissent au lieu d'en faire une troisième.

Taille : petite. Sans elle, les trois clients tiennent un tri identique à la
main, et c'est écrit comme tel dans le rapport d'I5.

## PR J (proposée par I5) — `children_for_device` rend l'avatar

**Trouvée le 2026-12-09, en portant l'avatar sur iOS. Non écrite : signalée,
comme le brief le demande.**

> **ÉCRITE le 2026-12-09** (lot J) :
> `supabase/migrations/20261209190000_children_for_device_avatar.sql`, épreuves
> dans `supabase/tests/J1_children_avatar.sql`, brief dans
> `docs/brief-j-avatar-cartes.md`.
>
> Une différence avec la proposition ci-dessous, et elle compte : les deux
> fonctions rendent le COUPLE `avatar` + `avatar_shapes`, et non `avatar` seul.
> La table des formes des pièces portées voyage avec le profil, restreinte aux
> pièces publiées. Lire `avatar_items` depuis l'écran aurait été un second
> appel par carte, et le filtre « publié » aurait été recopié dans les trois
> clients. iOS et Android n'ont donc plus qu'à remplacer
> `ChildAvatarPlaceholder` par leur portrait, en passant les deux champs tels
> quels — aucun calcul, aucune lecture de plus.
>
> **CÔTÉ iOS : FAIT le 2026-12-09** (lot K), brief dans
> `docs/brief-k-avatar-ios.md`. `ChildCardAvatar`
> (`apps/ios/Overlearn/Parent/ChildCards.swift`) dessine `AvatarPortrait` quand
> l'enfant a composé quelque chose, et garde le rond sinon — les deux seuls
> écrans concernés sont `ChildOverviewCard` et `ChildPickerCard`. Zéro appel de
> plus, comme prévu. **Android attend encore son lot** : la donnée est là pour
> lui, son décodeur ignore les clés inconnues, l'avatar manque simplement.

### Ce qui manque, et où ça se voit

Les cartes d'enfant de l'espace parent et de « Qui joue ? » portent un **rond
tokenisé** à la place de l'avatar (`ChildAvatarPlaceholder`), et son commentaire
dit « jusqu'à I5 ». I5 sait maintenant dessiner l'avatar (`AvatarArt.swift`),
mais il lui manque la donnée : `children_for_device` rend `id`, `first_name`,
`level_code` et l'étiquette du niveau — **pas `children.avatar`**.

### Pourquoi iOS ne l'a pas contourné

Deux contournements existaient, et les deux sont pires que le rond :

1. **lire `children.avatar` par enfant** depuis le client : c'est une requête de
   plus par enfant sur un écran qui en fait déjà quatre, et le relevé de ce
   document dit précisément qu'il ne faut pas aller dans ce sens (S3) ;
2. **écrire la migration ici** : un lot client n'applique aucune migration, et
   une fonction SQL changée sans test pgTAP ni passage par le déploiement ne
   serait vérifiée par personne (ADR 0064).

### Ce qui est proposé

- `children_for_device` (et `child_for_device`, qui a le même contrat) rendent
  en plus **`avatar`**, l'objet déjà stocké sur la ligne. Aucune jointure, aucune
  donnée nouvelle collectée : la colonne existe, et elle est déjà lisible par le
  parent sous RLS ;
- les **formes** (`avatar_items.key → shape_key`) sont lues **une fois** pour
  tout l'écran, comme l'accueil de l'enfant le fait déjà — donc zéro requête par
  enfant ;
- test pgTAP : un parent qui lit les profils d'un autre compte n'obtient rien,
  avatar compris ;
- iOS remplace alors `ChildAvatarPlaceholder` par `AvatarPortrait` dans les deux
  écrans, et le web peut faire de même sur « Qui joue ? ».

Taille : petite. Sans elle, le rond tokenisé reste, et c'est écrit comme tel
dans le rapport d'I5.
