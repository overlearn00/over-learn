# Parité web / iOS — inventaire écran par écran

> Phase **I0** du plan `docs/plan-ios.md`. Relevé le 29/11/2026 en lisant les
> fichiers réels (`apps/web/app/**/page.tsx`, leurs `actions.ts`, `apps/web/lib/`
> et `apps/web/proxy.ts`), jamais de mémoire. Aucune ligne de Swift, de SQL ni de
> code applicatif n'accompagne ce document : I0 ne livre que de la
> documentation.

Ce fichier sert à **comparer** : quand un écran iOS sera écrit, on vient ici
vérifier qu'il lit les mêmes fonctions, écrit par les mêmes RPC et affiche les
mêmes clés de texte que le web. Tout écart doit être une décision écrite, pas un
oubli.

## Comment lire une fiche

- **Rôle** — ce que l'écran sert à faire, en une ligne.
- **Lit** — les lectures de données : nom de la fonction SQL (`rpc`) ou de la
  table, et la fonction `lib/` qui l'appelle. Un nom de fonction SQL est un
  contrat : iOS appelle exactement le même.
- **Écrit** — l'action serveur et le RPC ou la table derrière.
- **Textes** — les préfixes de clés `ui_strings` employés. Sur iOS, mêmes clés.
- **État serveur** — cookies et redirections dont l'écran dépend.
- **Point dur iOS** — ce qui n'a pas d'équivalent direct en SwiftUI.

Trois mécanismes reviennent partout et ne sont donc pas répétés dans chaque
fiche :

1. **`requireParent()` / `requireOnboardedParent()` / `requireUnlockedParent()`**
   (`lib/session.ts`) — session valide par `auth.getUser()` (validation du jeton
   auprès du serveur d'authentification, pas simple lecture de cookie), puis
   `rpc('account_state')`, puis redirections d'aiguillage. iOS : un
   `AccountState` chargé une fois par lancement et rafraîchi, et une barrière
   équivalente avant chaque écran.
2. **`getPage(client, state.locale)`** (`lib/i18n.ts`) — locale + traducteur
   (`ui_strings`, repli français). Chaque écran sans exception passe par là.
3. **`export const dynamic = 'force-dynamic'`** sur **toutes** les pages de la
   partie famille : rien n'est mis en cache, chaque affichage relit la base.
   C'est la règle à reproduire sur iOS — pas de cache métier, sauf les textes.

---

## 1. Public et authentification

### `/` — accueil public (`app/page.tsx`)

- **Rôle** : page de vente. Pour iOS, **seul l'état « parent déjà connecté »
  compte** : le reste (bandeau, étapes, exemple, tarifs, FAQ, établissements) ne
  part pas sur l'App Store (voir « Hors périmètre »).
- **Lit** : `getOptionalUser()` (session facultative) · `getSiteSettings()`
  (table `app_settings`) · `getActiveSubjects()` (`subjects`) ·
  `getAppSettingInt('subscription_trial_days')` ·
  `getAppSettingInt('max_children_per_account')` · `listActivePlans()` (`plans`)
  · `listPublishedFaq()` (`faq_items`) ·
  `getAppSettingText('site_hero_media_id')` + `getMedia()` +
  `signedMediaUrl()`.
- **Écrit** : rien.
- **Textes** : `welcome.*`, `site.*`, `nav.*`, `practice.*` (exemple de
  question), `billing.children.covered`.
- **État serveur** : aucun cookie exigé. La barre affiche « Espace parent » /
  « Se déconnecter » dès que `signedIn`.
- **Point dur iOS** : sans objet — l'app native ouvre directement sur l'écran de
  connexion ou sur `apres-connexion`. **Ce qu'il faut en retenir** :
  `signUpOpen` (`app_settings`) décide si l'inscription est ouverte ; l'app doit
  lire le même réglage avant d'afficher un bouton d'inscription.

### `/connexion` (`app/connexion/page.tsx`)

- **Rôle** : connexion par courriel et mot de passe.
- **Lit** : textes seulement.
- **Écrit** : `signInAction` (`app/auth/actions.ts`) →
  `auth.signInWithPassword()`, puis `unlockParentArea()`,
  `releaseChildLock()`, `clearActiveChildId()`, puis `redirect(next)`.
- **Textes** : `auth.signIn.*`, `common.email`, `common.password`,
  `error.*`.
- **État serveur** : pose les trois cookies applicatifs dans leur état « un
  adulte vient de prouver qu'il tient le compte ».
- **Point dur iOS** : `signInAction` est la seule action à **répondre** au lieu
  de rediriger (`useActionState`, `lib/form-state.ts`), pour garder l'adresse
  saisie. Sur iOS c'est le comportement naturel d'un formulaire, donc rien à
  porter : c'est le web qui rattrapait un handicap.

### `/inscription` (`app/inscription/page.tsx`)

- **Rôle** : créer un compte parent, **si l'inscription est ouverte**.
- **Lit** : `getSiteSettings()` → `signUpOpen`. Fermée, l'écran affiche
  `signup.closed.*` et renvoie vers la démonstration.
- **Écrit** : `signUpAction` → `auth.signUp()` avec
  `emailRedirectTo=/auth/callback?next=/apres-connexion`.
- **Textes** : `auth.signUp.*`, `signup.closed.*`, `common.*`, `legal.*`.
- **Point dur iOS** : la confirmation passe par un **lien de courriel** qui
  ouvre un navigateur. Il faudra un lien universel (Associated Domains) pour
  revenir dans l'app, ou accepter que la confirmation se fasse dans Safari puis
  que le parent revienne à l'app et se connecte. À trancher en I2.

### `/verifier-courriel` (`app/verifier-courriel/page.tsx`)

- **Rôle** : écran d'attente après inscription (« regardez vos courriels »).
- **Lit** : rien. L'adresse vient de `?email=`.
- **Textes** : `auth.confirm.*`.
- **Point dur iOS** : aucun.

### `/mot-de-passe-oublie` (`app/mot-de-passe-oublie/page.tsx`)

- **Rôle** : demander un courriel de réinitialisation.
- **Écrit** : `requestPasswordResetAction` → `auth.resetPasswordForEmail()`.
  **La réponse est identique que le compte existe ou non** : ce formulaire ne
  doit pas dire qui est inscrit. À tenir à l'identique sur iOS.
- **Textes** : `auth.reset.request.*`.

### `/nouveau-mot-de-passe` (`app/nouveau-mot-de-passe/page.tsx`)

- **Rôle** : poser le nouveau mot de passe, après le lien de courriel.
- **Écrit** : `updatePasswordAction` → `auth.updateUser({ password })`, puis
  `unlockParentArea()` + `releaseChildLock()`.
- **Textes** : `auth.reset.update.*`, `common.password*`.
- **État serveur** : protégé par le proxy (`matcher`), donc exige un cookie de
  session — celui que pose `/auth/callback`.
- **Point dur iOS** : même question de lien universel que l'inscription. Et le
  jeton de récupération arrive dans l'URL : sur iOS il faut l'échanger par
  `supabase-swift` au lieu de laisser un navigateur poser un cookie.

### `/apres-connexion` (`app/apres-connexion/page.tsx`)

- **Rôle** : **aiguillage**, et rien d'autre. Aucun rendu.
- **Lit** : `rpc('account_state')` via `requireParent()`.
- **Ordre des redirections, à reproduire exactement** :
  1. `staff_role && staff_needs_mfa` → `/admin/securite` (`MFA_PATH`) ;
  2. `needs_consent` → `/bienvenue` ;
  3. `needs_pin` → `/bienvenue/code` ;
  4. `children_count === 0` → `/bienvenue/enfant` ;
  5. sinon `/qui-joue`.
- **Point dur iOS** : ce n'est pas un écran mais une **machine d'aiguillage**.
  Sur iOS, c'est la racine de l'app : une vue qui lit `account_state` et choisit
  la destination. Le cas 1 (équipe sans second facteur) n'a pas de destination
  iOS, puisque l'administration reste web — l'app doit alors afficher un
  message et renvoyer vers le site, pas boucler.

### `/mentions/[type]` — `cgu` et `confidentialite`

- **Rôle** : lire un texte légal publié. **Accessible sans compte.**
- **Lit** : `legal_documents` (`version, title, body, published_at`), filtré par
  la RLS sur les versions publiées.
- **Textes** : `legal.*`, `consent.version` ; le **titre** vient du document,
  pas de `ui_strings`.
- **Point dur iOS** : le corps est rendu par un mini-balisage maison
  (`renderBody` : `## ` **et `# `** → titre de niveau 2, `**` retirés, lignes
  vides supprimées, le reste en paragraphes). **Aucune bibliothèque Markdown**,
  et surtout aucun HTML brut. iOS doit refaire ce découpage à l'identique, sinon
  les deux plateformes n'affichent pas le même document — c'est un texte
  opposable.

### `/auth/callback` (`app/auth/callback/route.ts`)

- **Rôle** : gestionnaire de route, pas un écran : échange le `code` ou le
  `token_hash` d'un lien de courriel contre une session, puis redirige.
- **Point dur iOS** : à remplacer entièrement par
  `supabase-swift` (`exchangeCodeForSession` / `verifyOTP`) derrière un lien
  universel. Le commentaire du fichier garde un piège utile : une redirection
  construite à la main **n'emporte pas** les cookies posés par `cookies()`. Sans
  objet sur iOS, où la session vit dans le Trousseau.

---

## 2. Mise en route (onboarding)

### `/bienvenue` — consentement

- **Rôle** : accepter CGU et politique de confidentialité, **avant tout le
  reste**.
- **Lit** : `legal_documents` (`doc_type, version, title`) ·
  `state.terms_version` / `state.privacy_version` d'`account_state` pour savoir
  s'il s'agit d'un **renouvellement** (`consent.updated.notice`).
- **Écrit** : `recordConsentAction` →
  `rpc('record_consent', { p_terms_version, p_privacy_version })`.
- **Textes** : `consent.*`.
- **État serveur** : `!needs_consent` → renvoi vers `/apres-connexion`.
- **Point dur iOS** : aucun, mais **obligatoire** : la version acceptée est
  horodatée et stockée (ADR 0010). Une app qui sauterait cet écran créerait un
  compte sans consentement.

### `/bienvenue/code` — choix du code parental

- **Lit** : `account_state` (`needs_pin`).
- **Écrit** : `createPinAction` → `rpc('set_parent_pin', { p_new_pin })`, puis
  `unlockParentArea()`. Deux contrôles **de saisie** avant l'appel : format
  `^[0-9]{4,6}$` et égalité des deux champs.
- **Textes** : `onboarding.pin.*`, `pin.gate.wrong`.
- **Point dur iOS** : le clavier numérique et le champ masqué, rien de plus. Le
  format est aussi vérifié en base : le refaire côté client est du confort, pas
  une règle.

### `/bienvenue/enfant` — premier profil

- **Lit** : `getActiveLevels()` (`school_levels`).
- **Écrit** : `createChildAction` (partagée avec l'espace parent) → insertion
  dans `children`, puis `setActiveChildId()` si aucun enfant actif.
- **Textes** : `onboarding.firstChild.*`, `common.firstName`, `common.level`.
- **État serveur** : `children_count > 0` → `/qui-joue`.

---

## 3. Côté parent

### `/qui-joue` — qui joue ?

- **Rôle** : choisir le profil enfant. Écran **adressé à l'enfant** : aucune
  déconnexion, aucun vocabulaire de gestion.
- **Lit** : `listChildren(client, userId, locale)` — `children` +
  `school_levels(label)`, **filtré explicitement sur `parent_id`** (voir le
  point dur).
- **Écrit** : `selectChildAction` → vérifie l'appartenance du profil, puis
  `setActiveChildId()`, `writeThemeCookie(préférences de l'enfant)`,
  `lockParentArea()`, `engageChildLock()`, puis `/enfant`.
- **Textes** : `children.picker.*`, `nav.parentArea`.
- **Point dur iOS** : le filtre `parent_id` **n'est pas décoratif**. `children`
  porte deux politiques de lecture, dont `children_select_staff` (toute la base,
  pour l'assistance). Un compte à la fois famille **et** équipe — celui
  d'Ibrahima, celui d'Aïda — voyait sinon les prénoms de tous les enfants du
  produit. L'app iOS doit filtrer de la même façon : la RLS ne suffit pas pour
  cette lecture.

### `/espace-parent` — tableau de bord

- **Lit** : `listChildren()` · `getActiveSubjects()` · puis, par enfant :
  `rpc('child_metrics')`, `rpc('child_streak')`, `listChildBadges()`
  (`badges` + `student_badges`), `getLastActivity()` (`attempt_sessions`),
  `getAvatarState()` (`avatar_items`, `children.avatar`,
  `rpc('avatar_message_today')`).
- **Écrit** : rien (liens seulement).
- **Textes** : `parent.area.*`, `parent.overview.*`, `progress.*`,
  `child.home.level`, `child.home.streak`, `nav.childMode`.
- **État serveur** : `requireUnlockedParent('/espace-parent')` — verrou parental
  obligatoire.
- **Point dur iOS** : une lecture par enfant et par source, en parallèle. Sur un
  réseau mobile, cinq appels par enfant se verront. À regarder en I2 : soit une
  vue de synthèse en base (voir `docs/ios/logique-a-deplacer.md`, lot **S3**),
  soit un affichage progressif.

### `/espace-parent/enfants` — liste des profils

- **Lit** : `listChildren()` · `state.children_count`, `state.max_children`,
  `state.can_add_child` (d'`account_state`).
- **Textes** : `children.*`, `error.OL002` (limite atteinte).
- **Point dur iOS** : aucun. `can_add_child` vient de la base : l'app ne compte
  rien elle-même.

### `/espace-parent/enfants/nouveau`

- **Lit** : `getActiveLevels()`.
- **Écrit** : `createChildAction` → insertion dans `children`. La **limite** est
  un trigger (`children_limit_guard`, OL002), pas un contrôle d'écran.
- **Textes** : `children.add.*`, `common.*`.

### `/espace-parent/enfants/[id]` — modifier ou supprimer

- **Lit** : `children` (`id, first_name, level_code`) filtré sur le compte ·
  `getActiveLevels()`.
- **Écrit** : `updateChildAction` (`children.update`) ·
  `deleteChildAction` (`children.delete`, puis `clearActiveChildId()` si c'était
  l'enfant actif).
- **Textes** : `children.edit.*`, `common.*`.
- **Point dur iOS** : la suppression est **définitive et en cascade**. Sur iOS,
  une confirmation destructive explicite, et le même effacement de l'« enfant
  actif » local.

### `/espace-parent/enfants/[id]/progres` — progression, côté parent

- **Lit** : `children` (filtré sur le compte) · `rpc('child_metrics')` ·
  `rpc('child_to_review')` · `getActiveSubjects()` · dernière session
  `kind = 'placement'` de `attempt_sessions` (`result.suggested_level`).
- **Textes** : `progress.*`, `placement.*`.
- **Point dur iOS** : le **détail réponse par réponse n'est pas lisible** tant
  que `attempts_parent_visibility` vaut `aggregate` — la RLS le ferme, même par
  l'API REST. L'app ne doit donc pas promettre un détail qu'elle n'obtiendra
  pas, et doit dire **pourquoi**, comme le web.

### `/espace-parent/code` — changer le code

- **Lit** : textes.
- **Écrit** : `changePinAction` →
  `rpc('set_parent_pin', { p_new_pin, p_current_pin })`, puis
  `unlockParentArea()` + `releaseChildLock()`.
- **Textes** : `pin.change.*`, `onboarding.pin.*`, `error.OL001`.
- **Point dur iOS** : la fonction rend un **statut** (`ok`, `wrong`, `locked`) et
  non une exception, pour que l'échec compté survive à la transaction. Le client
  Swift doit lire la valeur de retour, pas seulement l'absence d'erreur.

### `/espace-parent/code/oublie` — code oublié

- **Lit** : `rpc('parent_pin_state')` (le verrou est-il actif, la connexion
  est-elle assez fraîche).
- **Écrit** : `resetPinAction` → `rpc('reset_parent_pin', { p_new_pin })`
  (exige une connexion de moins de cinq minutes, OL004, ADR 0011) ·
  `signOutForFreshLoginAction` (déconnexion volontaire pour se reconnecter).
- **Textes** : `pin.reset.*`, `error.OL004`, `settings.delete.freshLogin`.
- **Point dur iOS** : « se reconnecter » veut dire **fermer la session et
  reprendre le mot de passe**. Sur iOS, il faut effacer la session du Trousseau
  et ramener à l'écran de connexion, sans rien conserver.

### `/espace-parent/verrou` — porte du code parental

- **Lit** : `isChildLockEngaged(userId)` et `getActiveChildId(userId)` pour
  **dire pourquoi** le code est demandé · `internalPath(next)`.
- **Écrit** : `verifyPinAction` → `rpc('verify_parent_pin', { p_pin })`, puis
  `unlockParentArea()` + `releaseChildLock()`, puis `next`.
- **Textes** : `pin.gate.*`, `onboarding.pin.field`, `children.picker.title`,
  `error.OL001`.
- **Point dur iOS** : c'est **l'écran central du portage** (voir
  [ADR 0050](../adr/0050-verrou-parental-et-mode-enfant-sur-un-appareil.md)).
  Il apparaît dans trois situations différentes et doit le dire ; et sa sortie
  dépend de `next`, qui sur iOS n'est pas une URL mais une destination de
  navigation.

### `/espace-parent/reglages` — réglages du compte

- **Lit** : `account_state` (nom affiché, langue, versions de consentement) ·
  `getActiveLanguages()` (`languages`) · cookie de thème.
- **Écrit** : `updateProfileAction` (`parents.display_name`, `parents.locale` +
  cookie de langue) · `setThemeAction` (cookie `ol_theme`, et
  `children.reading_preferences.theme` si un enfant joue) ·
  `changePasswordAction` (`auth.updateUser`) · `deleteAccountAction`
  (`rpc('delete_account')`).
- **Textes** : `settings.*`, `theme.*`, `common.*`, `auth.reset.update.confirm`,
  `pin.change.title`, `pin.gate.forgot`.
- **Point dur iOS** :
  - le **mot à recopier** pour supprimer le compte vient de `ui_strings`
    (`settings.delete.keyword`) et la comparaison est **exacte, casse
    comprise** : une recette a supprimé un compte avec « supprimer » en
    minuscules. À reproduire tel quel ;
  - la suppression du compte **dans l'app** est exigée par l'App Store
    (règle 5.1.1(v)) : c'est déjà le cas, et c'est `delete_account` qui fait le
    travail ;
  - le thème est un **cookie** sur le web. Sur iOS, un réglage local (voir
    [ADR 0050](../adr/0050-verrou-parental-et-mode-enfant-sur-un-appareil.md)
    pour l'endroit où vivent ces drapeaux).

### `/espace-parent/abonnement`

- **Lit** : `rpc('access_state')` (droit d'accès, statut, fin de période,
  `trial_ends_at`, `max_children`) · `listActivePlans()` (`plans`) ·
  `stripeIsConfigured()`.
- **Écrit** : `startCheckoutAction` → crée une session Stripe Checkout **côté
  serveur** et redirige vers son URL.
- **Textes** : `billing.*`, `site.pricing.provisional`, `common.back`.
- **Point dur iOS** : **l'achat n'existe pas en V1 sur iOS** (plan, phase I2 :
  « statut d'abonnement en lecture seule »). Un achat d'abonnement dans une app
  iOS passe par StoreKit, pas par Stripe Checkout (phase I8). L'écran iOS lit
  donc `access_state` et **n'affiche aucun bouton d'achat**.

### `/espace-parent/messages` — notifications

- **Lit** : `notifications` (`id, kind, payload, created_at, read_at`) ·
  `parents.notification_prefs` · `app_settings` (heures calmes).
- **Écrit** : `markNotificationsReadAction` → `rpc('mark_notifications_read')` ·
  `setNotificationPrefsAction` → `parents.notification_prefs`
  (`{ in_app, email: false }`).
- **Textes** : `notifications.*`, `common.saved`.
- **Point dur iOS** : le seul canal est « dans l'application ». Des
  **notifications poussées** (APNs) seraient un canal **nouveau**, donc une
  décision produit et un service tiers — hors périmètre V1, et à ne pas
  introduire par la petite porte.

---

## 4. Mode enfant

Tous les écrans de `/enfant/**` partagent trois gestes :

- `mustEnterChildMode(userId)` → `redirect(childEntryPath(chemin))` si le verrou
  parental est encore ouvert **ou** si le marqueur « mode enfant engagé »
  manque ;
- `getActiveChild()` → `/qui-joue` si aucun profil actif (ou si le cookie
  désigne un profil que la RLS ne rend pas) ;
- la coquille `ChildShell` avec son onglet actif.

### `/enfant/entrer` (gestionnaire de route, pas un écran)

- **Rôle** : refermer le verrou parental, **poser** le marqueur « mode enfant
  engagé », puis afficher l'écran demandé (`?next=`, borné à `/enfant/**`).
- **Point dur iOS** : ce gestionnaire n'existe que parce qu'**une page rendue
  côté serveur ne peut pas écrire de cookie**. Sur iOS, ce détour disparaît : on
  écrit le drapeau et on navigue. C'est une des rares simplifications franches
  du portage.

### `/enfant` — accueil de l'élève

- **Lit** : `getActiveSubjects()` · `rpc('child_streak')` ·
  `rpc('daily_exercise')` · `rpc('resume_reading')` · `getAvatarState()`
  (`avatar_items`, `children.avatar`, `rpc('avatar_message_today')`) ·
  `listChildBadges()`.
- **Écrit** : `startSessionAction` (depuis « Exercice du jour » et depuis une
  matière) → `rpc('start_attempt_session')` · `replyToAvatarAction` →
  `rpc('record_avatar_reply')`.
- **Textes** : `child.home.*`, `child.settings.menu`, `avatar.menu`,
  `badges.*`, `child.switch`, `help.menu`, `practice.*`, `resource.meta`.
- **Point dur iOS** : l'avatar (voir §6), et le fait que **l'ordre du document**
  porte une décision d'accessibilité : le contenu d'abord, la colonne latérale
  ensuite, rangée à droite au-delà de 1024 px. Sur iPad, c'est la même question
  et elle se pose à nouveau.

### `/enfant/entrainement` — choisir une matière

- **Lit** : `rpc('access_state')` (si l'accès est fermé → `Paywall`) ·
  `getActiveChild()` · `getActiveSubjects()` · existence d'exercices
  `positioning` pour le niveau.
- **Écrit** : `startSessionAction` → `rpc('start_attempt_session')`
  (`p_kind` = `practice` ou `placement`, `p_level_code` = niveau de l'enfant,
  `p_subject_code`, `p_text_id` facultatifs).
- **Textes** : `practice.*`, `practice.placement.*`, `child.home.level`,
  `paywall.*`.
- **Point dur iOS** : le **mur d'accès** ne montre jamais de prix à un enfant et
  ne propose aucun achat (`components/paywall.tsx`). Sur iOS c'est aussi une
  exigence de l'App Store, et une évidence produit.

### `/enfant/serie/[id]` — le lecteur d'exercice

- **Lit** : `attempt_sessions` (la ligne de la série) ·
  `rpc('attempt_session_state')` (où en est-on : essais par question,
  `max_tries`, `show_timer`, fin) · `listExercises()` (`exercises`, filtré
  niveau/matière/texte) · `rpc('settled_exercise_answer')` (la bonne réponse,
  **seulement** si la question est réglée) · à la fin :
  `rpc('child_metrics')`, `student_badges` + `badges` bornés à
  `session.started_at`, `getAvatarState()`.
- **Écrit** : `answerAction` → `rpc('record_attempt')` ; sur OL012 (exercice
  dépublié pendant la série) un **second appel** avec
  `p_outcome = 'skipped'`, et la série continue · `endSessionAction` →
  `rpc('end_attempt_session')`.
- **Textes** : `practice.*` (y compris `practice.done.*`, `practice.skipped`,
  `practice.try.again`, `practice.explanation`, `practice.correct.answer`).
- **Points durs iOS** :
  - **l'état n'est jamais gardé par le client.** La page le redemande à chaque
    affichage. Sur iOS, la tentation sera de garder la série en mémoire : c'est
    exactement ce qu'il ne faut pas faire, parce qu'un état local est modifiable
    et perdu au redémarrage ;
  - le **retour sur la réponse** passe aujourd'hui par l'URL (`?f=`, `?x=`,
    `?left=`) : la question réglée n'est plus la question « en cours ». Sur iOS,
    c'est un état de vue explicite, et il faut le modéliser avant d'écrire
    l'écran, sinon l'explication disparaît au moment où elle doit être lue ;
  - `p_client_elapsed_ms` est envoyé par le client et **borné en base** : il ne
    sert qu'au confort de lecture du parent.

### `/enfant/lire` — l'onglet « Cours »

- **Lit** : `rpc('access_state')` (sinon `Paywall`) ·
  `rpc('child_library', …)` (textes et leçons du niveau, filtrables par type et
  matière) · `getActiveSubjects()`.
- **Textes** : `courses.*`, `resource.meta`.
- **Point dur iOS** : les filtres sont dans l'URL (`?type=`, `?matiere=`) ; sur
  iOS, un état de vue.
- **Livré le 2026-12-09 (I4)** : `CoursesView` + `ReadingStore`. Les filtres sont
  un état de vue **qui repart en arguments** de `child_library` (la base
  refiltre, l'appareil ne cache pas une liste). L'accès vient de `ChildStore`,
  déjà lu par l'accueil. Entrée : un bouton « Cours » sur l'accueil de l'enfant
  — iOS n'a pas encore la barre d'onglets du web, et c'est une différence de
  **chrome**, pas d'accès.

### `/enfant/lire/[type]/[slug]` — le lecteur paginé

- **Lit** : `getResourceBySlug()` (`texts` ou `lessons`) ·
  `rpc('resource_pages')` — **le découpage en pages vient de la base** ·
  `getActiveSubjects()` · `getAvatarState()` ·
  `getAppSettingBool('reading_word_definitions_enabled')` ·
  `children.reading_preferences` · `listExercises()` (questions
  `comprehension` rattachées au texte) · `signedMediaUrl()` pour
  l'illustration.
- **Écrit** : `saveReadingPreferencesAction` (`children.reading_preferences`,
  valeurs **bornées côté serveur**) · `recordReadingProgressAction` →
  `rpc('record_reading_progress')` (échec **avalé** : noter une page est un
  effet de bord, pas le but) · `startSessionAction` pour passer aux questions.
- **Textes** : `reading.*`, `speech.*`, `lesson.kind.*`, `common.back`.
- **Points durs iOS** :
  - **la pagination est en base** (`paginate_body` / `resource_pages`), et ce
    n'est pas de la mise en page égarée : le numéro de page est **enregistré**,
    donc iOS, Android et le web doivent découper à l'identique. Un
    `Text` SwiftUI qui paginerait tout seul casserait « page 2 sur 3 » ;
  - **la voix** : `SpeechSynthesis` du navigateur → `AVSpeechSynthesizer` sur
    iOS, voix française du système, **rien ne sort de l'appareil**. Même
    contrepartie (qualité selon l'appareil) et même repli lisible quand aucune
    voix n'est installée ;
  - **toucher un mot** le fait lire. Sur le web, chaque mot est un bouton avec
    un seul arrêt de tabulation ; sur iOS, c'est un problème de rendu de texte
    interactif (`Text` composé, ou `TextKit`) **et** de VoiceOver — à traiter
    sérieusement en I4, pas en passant ;
  - l'**adresse signée** de l'illustration expire : pas de cache d'image à
    longue durée.
- **Livré le 2026-12-09 (I4)** : `ReadingView` + `SpeechReader`. Une lecture de
  pages (`resource_pages`), une de confort (`children.reading_preferences`), une
  écriture d'avancement (`record_reading_progress`, échec **avalé** comme sur le
  web) et une de confort (`set_reading_preferences`, bornes en base).
  La reprise se fait sur `last_page`, **rendu par `child_library`**.
- **Non livré, et pourquoi** : l'**illustration**. `child_library` ne rend ni le
  chemin de l'image ni son texte de remplacement, et les afficher demanderait de
  recopier en Swift la fenêtre de publication que `lib/resources.ts` pose en
  TypeScript — la troisième copie d'une règle de produit. Proposée en SQL :
  voir « PR H » dans [logique-a-deplacer.md](logique-a-deplacer.md).
- **Non livré** : « Passer aux questions » depuis le lecteur (ouvre une série,
  donc le chemin inverse de I3) et la **définition d'un mot**
  (`reading_word_definitions_enabled` est à `false`, et un bouton qui ne fait
  rien est pire qu'une fonction absente).
- **Trouvé en recette, corrigé** (2026-12-09) : les paragraphes d'un texte sont
  séparés par `\n\n`, et une rangée qui passe à la ligne ne lit pas un retour
  chariot. Posé comme un blanc ordinaire, le saut collait les deux paragraphes
  (« longtemps.Au rayon »). `ReadingWord.isBreak` le signale, `WrappingRow`
  ferme la ligne dessus. Le web n'a pas ce point dur : le navigateur compose le
  texte lui-même.
- **Réserve de rendu, commune au web** : en police dys, l'espace fait 0,847 em
  (0,28 em en Lexend) — c'est la chasse du fichier `opendyslexic-400-latin`
  embarqué, pas la mise en page. Les deux plateformes affichent donc le même
  écart.
- **Livré le 2026-12-09 (I5)** : « **Passer aux questions** » sur la dernière
  page. iOS lit la même liste que le web
  (`exercises` filtrée par `text_id` et le type `comprehension`) **pour savoir
  s'il y en a**, puis ouvre la série par `start_attempt_session(p_text_id := …)`
  — la série est construite par la base, jamais par cette liste. Deux écarts
  assumés : iOS ne rouvre pas une série en cours depuis le lecteur (le web a un
  paramètre `retour`, iOS referme le lecteur AVANT d'ouvrir la série, pour
  qu'un retour ne tombe pas sur une page de texte au milieu d'un exercice), et
  l'accent du bouton de sortie bascule au contour quand le pont existe — un
  seul accent par écran.

### `/enfant/progres`

- **Lit** : `rpc('child_metrics')` (source **unique** des chiffres, la même que
  l'écran de fin de série) · `getActiveSubjects()` · `rpc('child_streak')` ·
  `listChildBadges()` · `rpc('child_to_review')`.
- **Textes** : `progress.*`, `child.home.streak`, `child.menu.practice`.
- **Point dur iOS** : aucun, sinon la règle de présentation : **pas de
  pourcentage, pas de classement, pas de rouge**.
- **Livré le 2026-12-09 (I5)** : `ChildProgressView` + `RewardsStore`. Les
  mêmes cinq lectures, et **aucun calcul dans l'app** : les trois chiffres
  viennent de `child_metrics` (dont `solved_without_hints`), la série de
  `child_streak`, « À revoir » de `child_to_review`. L'avancement par matière
  est une barre dessinée à partir de `by_subject`, sans pourcentage écrit. Une
  lecture perdue laisse les autres : l'écran porte le refus et garde ce qu'il a
  lu, au lieu de se vider.

### `/enfant/badges`

- **Lit** : `listChildBadges()` (`badges` + `student_badges`).
- **Textes** : `badges.*`.
- **Point dur iOS** : les icônes de badge sont des **formes dessinées**
  (`components/badge-icon.tsx`, clé `badges.icon_name`), même famille de
  problème que l'avatar (§6).
- **Livré le 2026-12-09 (I5)** : `BadgesView`. Les icônes sont les **mêmes
  fichiers lucide** que le web, exportés en PDF vectoriel dans le catalogue
  d'images (`scripts/ios-icones.mjs`, licence ISC recopiée) et teintés par un
  token ; `icon_name` vient de la base, et un nom inconnu retombe sur `award`
  plutôt que de laisser un vide. L'état d'un badge n'est **pas** porté par la
  seule couleur : aplat et contour, plus la phrase « Gagné le … » ou la
  condition. L'ordre est celui de la base (gagnés d'abord, les plus récents en
  tête, puis `sort_order`).

### `/enfant/avatar` — l'éditeur d'avatar de l'enfant

- **Lit** : `avatar_items` (`key, category, label, shape_key,
unlock_badge_code`) · `children.avatar` · `listChildBadges()` pour savoir ce
  qui est débloqué et afficher le badge qui ouvre une pièce.
- **Écrit** : `saveAvatarAction` → `rpc('set_child_avatar')` — **aucun contrôle
  de déblocage côté client** : la base refuse une pièce non gagnée, inconnue ou
  rangée dans la mauvaise catégorie.
- **Textes** : `avatar.*`, `common.save`, `common.back`.
- **Point dur iOS** : voir §6 et
  [ADR 0051](../adr/0051-format-des-pieces-d-avatar-pour-le-natif.md).
- **Livré le 2026-12-09 (I5)** : `AvatarEditorView` + `AvatarArt`. **Aucun
  contrôle de déblocage dans l'app**, comme le web : une pièce fermée est
  affichée désactivée avec le badge qui l'ouvre, et c'est `set_child_avatar` qui
  refuse — l'écran ne fait que dire le refus de la base (`OL017` pour une pièce
  non débloquée, `OL016` pour une pièce inconnue ou mal rangée). Le choix est
  **relu** après l'enregistrement : l'écran montre ce qui est enregistré, pas ce
  qu'on croit avoir envoyé. La géométrie des pièces est **recopiée à la main**
  depuis `components/avatar.tsx` : c'est la dette que l'ADR 0051 annonce, et une
  barrière de CI (`scripts/check-avatar-shapes.mjs`, « avatar-vocabulaire »)
  compare désormais les deux vocabulaires pour qu'une pièce ne vive pas sur un
  seul client.
- **Pas livré en I5, livré en J puis K** : les cartes d'enfant de l'espace parent
  et de « Qui joue ? » gardaient un **rond tokenisé**, parce que le dessin
  existait mais que la donnée manquait — `children_for_device` ne rendait pas
  `children.avatar`. Lire l'avatar enfant par enfant depuis le client aurait
  ajouté une requête par carte à un écran qui en fait déjà quatre, et écrire la
  migration en I5 sortait du lot (ADR 0064) : d'où la « PR J » proposée dans
  `docs/ios/logique-a-deplacer.md`.

  C'est fait. Le lot J
  (`20261209190000_children_for_device_avatar.sql`) ajoute aux deux fonctions le
  couple `avatar` / `avatar_shapes`, et le lot K le dessine sur les deux écrans
  (`ChildCardAvatar`, `apps/ios/Overlearn/Parent/ChildCards.swift`). **Aucun
  appel de plus** : les deux champs arrivent avec la carte. Le rond reste, avec
  un autre sens — c'est l'état d'un enfant qui n'a rien composé, et non la place
  d'un dessin à venir.

### `/enfant/aide` — la carte d'aide

- **Lit** : rien. Les trois numéros (`119`, `3114`, `15`) sont **dans le code**,
  volontairement : ce ne sont pas des contenus qu'Aïda règle. Leurs libellés
  sont dans `ui_strings`.
- **Textes** : `help.*`.
- **Point dur iOS** : les numéros sont des liens `tel:`. Sur iOS, `tel:` ouvre
  le composeur — c'est exactement l'effet voulu, et c'est **plus** direct que
  sur le web. Rien n'est journalisé, aucune notification n'est créée : à tenir.

### `/enfant/reglages` — confort de lecture et thème

- **Lit** : `children.reading_preferences`.
- **Écrit** : `saveReadingPreferencesAction` · `setThemeAction` (cookie **et**
  `reading_preferences.theme`).
- **Textes** : `child.settings.*`, `reading.*`, `speech.rate`, `theme.*`,
  `common.save`.
- **Point dur iOS** : le thème de l'**enfant** voyage avec ses préférences de
  lecture (ADR 0044) ; sur l'appareil, il faut à la fois le réglage local (quel
  thème peindre avant de savoir qui joue) et la synchronisation au moment où le
  profil est choisi. Même mécanique que le cookie `ol_theme` + `writeThemeCookie`
  dans `selectChildAction`.

---

## 5. Hors périmètre iOS

À ne pas porter, et à ne pas laisser arriver par un lien :

| Hors périmètre                 | Pourquoi                                                                                                                                                                  |
| ------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `app/admin/**`                 | L'administration **reste web** (plan iOS, « SCOPE »). Elle est derrière un second facteur et un marqueur de verrou ; la porter doublerait la surface d'attaque pour rien. |
| `app/etablissements`           | Page de prospection pour les établissements : elle s'adresse à des acheteurs publics, pas à une famille sur un téléphone.                                                 |
| `app/demo`                     | Démonstration **sans compte**, faite pour qu'un visiteur essaie depuis le site. Une app installée a déjà franchi l'étape que cette page sert à éviter.                    |
| `app/dev/**`                   | Pages de preuve fermées par drapeau d'environnement (`/dev/couleurs`, anciennement `/dev/themes`).                                                                        |
| `app/foundations`              | Page de preuve des tokens et des composants. Son équivalent iOS, s'il en faut un, sera un aperçu Xcode.                                                                   |
| Le contenu **visiteur** de `/` | Bandeau, étapes, exemple de question, parents, établissements, tarifs, FAQ : c'est une page de vente. Seul l'état « parent connecté » intéresse iOS.                      |
| `app/api/stripe/webhook`       | Gestionnaire serveur, clé `service_role`. Ne doit jamais approcher un client.                                                                                             |

---

## 6. Les points durs, rassemblés

Ce que le portage doit résoudre, par ordre de risque :

1. **L'avatar est dessiné dans le code React**, pas stocké en fichier image
   (ADR 0020). Il n'y a donc **aucun SVG d'avatar à convertir** : la question
   n'est pas « SVG vers quoi », mais « où vit la géométrie ». Les **icônes**, en
   revanche, viennent de `lucide-react` (licence ISC) et sont de vrais SVG
   monochromes — deux objets différents, deux réponses. Décision :
   [ADR 0051](../adr/0051-format-des-pieces-d-avatar-pour-le-natif.md).
   **État au 2026-12-09 (I5)** : la géométrie est **transcrite à la main** en
   `Path` SwiftUI (`AvatarArt.swift`), donc **écrite deux fois**. La barrière
   « avatar-vocabulaire » tient la parité des deux **vocabulaires** (coiffures,
   tenues, accessoires, fonds, bornes de nuances), mais **pas** celle des
   tracés : une forme redessinée différemment des deux côtés ne tombe dans
   aucune barrière. La tâche `packages/avatar/shapes.json` (une géométrie, un
   fichier) reste donc **à faire**, et c'est elle qui supprimera la recopie.
2. **Les cookies signés** portent trois états : enfant actif, verrou parental
   (trente minutes), marqueur « mode enfant engagé ». Décision :
   [ADR 0050](../adr/0050-verrou-parental-et-mode-enfant-sur-un-appareil.md).
3. **La pagination de lecture vient de la base** et le numéro de page est
   enregistré. iOS ne pagine pas lui-même.
4. **Le rendu du texte légal** (`renderBody`) est un mini-balisage maison. Même
   découpage, ou deux documents différents.
5. **Les liens de courriel** (confirmation d'inscription, réinitialisation du
   mot de passe) passent par un navigateur. Lien universel à prévoir en I2.
6. **Les redirections comme logique** : `apres-connexion`, `enfant/entrer`,
   `?next=`, `?e=`, `?ok=`, `?f=`. Sur iOS, ce sont des états de navigation à
   modéliser **explicitement**. Le piège est de les reproduire en « URL
   internes » ; le bon réflexe est de nommer les états.
7. **`revalidate` n'existe pas** : toute la partie famille est
   `force-dynamic`. Rien à porter, mais rien à mettre en cache non plus, hors
   `ui_strings` et les tokens.
8. **La synthèse vocale et le mot touchable** du lecteur : la plus grosse pièce
   de I4. **Livré le 2026-12-09** : `AVSpeechSynthesizer` avec une voix du
   système choisie dans la langue d'affichage, aucun fichier audio produit ni
   envoyé ; les mots sont découpés par `readingWords` (même règle que le web :
   les insécables de la typographie française ne coupent pas), le mot prononcé
   est surligné depuis le `NSRange` que le synthétiseur annonce, et le panneau
   de texte est **un seul élément d'accessibilité** — l'équivalent iOS du
   `roving tabindex` du web.
9. **Le détour `/enfant/entrer`** disparaît sur iOS (une vue peut écrire un
   drapeau). À ne pas reproduire par mimétisme.

## 6 bis. Relevé d'I6 — la relecture écran par écran, le 2026-12-09

I6 a relu ce document contre le code livré, écran par écran, sur ses trois
contrats : **mêmes fonctions SQL**, **mêmes clés `ui_strings`**, **aucun cache
métier**. Voici tout ce qui s'écartait, et ce qu'il en a été fait. Un écart non
réparé est une décision écrite, avec sa raison — jamais un oubli silencieux.

### Réparé en I6

| Écart                                   | Ce qui manquait                                                                                           | Ce qui est livré                                                                                                                                                                        |
| --------------------------------------- | --------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| « Reprendre » sur l'accueil             | la section n'existait pas : `resume_reading` n'était appelée par personne                                 | section lue à chaque affichage, ordre et longueur décidés en base (`app_setting_int('resume_reading_count', 3)`), état vide dit en mots                                                 |
| « Relire le texte » depuis une question | le web l'offre, iOS non : un enfant bloqué ne pouvait pas revoir le texte                                 | le lecteur s'ouvre **devant** la série (qui ne bouge pas) et son action principale devient « Revenir aux questions » ; un texte dépublié depuis dit pourquoi, avec le retour            |
| Les badges gagnés en fin de série       | l'écran de fin n'en parlait pas                                                                           | lus dans `student_badges` **bornés par `attempt_sessions.started_at`** : « à l'instant » est la réponse de la base, pas l'horloge de l'appareil. Une lecture en échec reste silencieuse |
| Les réglages de l'enfant                | `/enfant/reglages` n'avait pas d'équivalent : thème et confort n'étaient atteignables que dans le lecteur | `ChildSettingsView`, accessible sans le code parental, avec **le même** panneau de confort que le lecteur (un seul composant) et une phrase d'exemple rendue aux réglages en cours      |

### Vérifié, et conforme

- **Aucun cache métier.** Chaque écran relit la base à l'affichage (`.task`), y
  compris les nouvelles sections. Seuls les **textes** (`ui_strings`) et les
  **tokens** sont gardés, comme le web qui met tout le côté famille en
  `force-dynamic`.
- **Dynamic Type** agit partout : les tailles passent par
  `OverLearnTextSize.relativeTo`, jamais par un nombre de points écrit dans une
  vue. Le confort de lecture de l'enfant **multiplie** ce token sans le
  remplacer, donc les deux réglages s'ajoutent.
- **Cibles tactiles** : 48 pt pour un bouton (`OverLearnSize.control`), 44 pt
  minimum pour une pastille — jamais une valeur en dur.
- **Icônes** : toutes `accessibilityHidden(true)` et accompagnées d'un mot. Une
  icône seule ne porte aucune information nulle part.
- **Aucun geste sans bouton** : pas un seul `onTapGesture` dans
  `apps/ios/Overlearn`, donc tout est atteignable au clavier externe et annoncé
  par VoiceOver comme un bouton.

### Écarts assumés, qui restent

1. **Pas de barre d'onglets — et ce n'est pas qu'une question de décor.**
   Relu franchement le 2026-12-09, au lieu d'être rangé sous « différence de
   chrome ».

   Les faits : l'accueil de l'enfant porte huit boutons, et **chaque
   destination du web y est à un seul appui** (cours, progression, avatar,
   réglages, aide, badges, entraînement, sortie du mode enfant). Mais entre
   deux destinations **sœurs**, le web demande un appui et iOS en demande
   deux : de « Cours » à « Progression », il faut repasser par l'accueil.
   L'accès est entier, le **chemin** est plus long.

   Ce qui ne bloque pas : les cinq clés existent déjà en base
   (`nav.tab.home`, `nav.tab.exercises`, `nav.tab.courses`,
   `nav.tab.progress`, `nav.tabs.label`). Écrire la barre d'onglets ne
   demanderait donc **ni migration ni texte nouveau** — seulement du code.
   Dire « ça attend » serait donc une commodité, pas une décision.

   Ce qui se décide, et par qui : une barre d'onglets permanente montre
   « Progression » et « Exercices » à un enfant **pendant qu'il lit**, et la
   charte v2 tient au contraire à un seul accent et à un seul geste suivant par
   écran. Faut-il un hub calme (l'accueil) ou une barre toujours là ? C'est une
   question de **design pour un enfant**, pas de portage : elle appartient à
   Aïda. La poser est le travail d'I6 ; y répondre ne l'est pas.

   Le **lien d'évitement** (`common.skipToContent`), lui, n'a pas d'équivalent :
   VoiceOver saute d'élément en élément et il n'y a pas d'en-tête à traverser.
   Celui-là est bien une décision, et définitive.

2. **`packages/avatar/shapes.json` n'existe toujours pas** : la géométrie est
   écrite deux fois (point dur n° 1 ci-dessus). Rien de neuf en I6 : la dette
   est connue, bornée par la barrière de vocabulaire, et elle coûte une tâche
   entière.
3. **Le confort de lecture n'a pas les mêmes commandes des deux côtés**, et
   l'écart est plus gros qu'un nom de clé. Relevé en lisant le composant du web
   le 2026-12-09 :

   |                                 | Web                                                                                                           | iOS                                                         |
   | ------------------------------- | ------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------- |
   | Taille du texte                 | une LISTE de quatre choix nommés — Petit, Moyen, Grand, Très grand (`reading.size.small/medium/large/xlarge`) | deux boutons « A− » « A+ », sans indication du cran courant |
   | Interligne, espacement, vitesse | trois curseurs (`range`)                                                                                      | les mêmes « A− » « A+ »                                     |

   Conséquence pour l'enfant : **sur iOS, il ne sait pas où il en est.** Le web
   affiche « Grand » ; iOS affiche deux boutons et un texte qui change. Les
   quatre clés nommées existent en base et ne sont employées par personne côté
   iOS.

   Ce n'est pas un défaut de portage à corriger les yeux fermés : la barre du
   lecteur emploie « A− / A+ » à dessein, parce qu'un enfant qui lit règle sa
   taille sans quitter sa page, et deux commandes différentes pour le même
   réglage seraient pires que l'écart actuel. Le choix — afficher le cran en
   toutes lettres à côté des boutons, ou passer l'écran de réglages à une liste
   nommée comme le web — appartient à Aïda. Rien ne le bloque techniquement.

   S'y ajoute le nom des clés : iOS réemploie `reading.size.smaller` / `.bigger`
   (« A− », « A+ ») pour l'interligne, l'espacement ET la vitesse. Les libellés
   d'accessibilité, eux, sont justes et dits en mots — un test le tient
   désormais (`AccessibiliteUITests`).

4. **`record_avatar_reply` n'est appelée par personne**, ni sur le web ni sur
   iOS : vérifié en I5. Son absence côté iOS n'est donc **pas** un écart de
   parité, et l'écrire serait livrer une fonction que personne n'emploie.
5. **Pas de message propre quand le réseau manque.** ~~Une panne tombe sur
   `error.generic`.~~ **Refermé côté iOS le 2026-12-10** : `error.offline` est
   posée par la migration
   `20261210020000_ui_strings_english_parity_and_offline.sql`, et l'écran
   l'affiche sans changement de code. **Reste ouvert côté web** : personne ne
   lit encore l'indicateur `degraded` de `packages/i18n/src/load.ts`, donc le
   site sert le français embarqué sans le dire.

### Écarts refermés, et par quoi

Cette section existe pour une raison précise : **les numéros de la liste
ci-dessus bougent quand un écart se referme**, et des fichiers qui ne se
modifient pas les citent. La migration du lot J pointe par exemple sur « § Écarts
assumés, qui restent, point 2 » — et une migration ne se réécrit jamais après
coup. Un lecteur qui suit ce renvoi doit donc trouver ici ce que ce point
disait, et ce qui l'a refermé.

- **L'ancien point 2 — « `children_for_device` ne rend pas l'avatar », donc les
  cartes de l'espace parent et de « Qui joue ? » montrent un rond là où le web
  dessine l'avatar.** Refermé le **2026-12-09**, en deux lots, parce que la
  cause était en base et que le dessin était déjà écrit :

  1. **Lot J** — `20261209190000_children_for_device_avatar.sql` ajoute à
     `children_for_device()` et `child_for_device(uuid)` les deux champs que les
     trois clients dessinent : `avatar` (le choix stocké, `null` si l'enfant n'a
     rien composé) et `avatar_shapes` (la table `clé de pièce -> clé de forme`,
     restreinte aux pièces **portées et publiées**, `null` si aucune).
  2. **Lot K** — iOS les dessine. `ChildCardAvatar`
     (`apps/ios/Overlearn/Parent/ChildCards.swift`) remplace
     `ChildAvatarPlaceholder` dans `ChildOverviewCard` et `ChildPickerCard`,
     c'est-à-dire sur les deux seuls écrans qui montraient le rond. Les deux
     champs arrivent avec la carte : **aucun appel de plus**, et c'était le
     critère.

  Ce qui reste du rond : l'état d'un enfant qui n'a **rien composé**, au premier
  lancement. `null` n'est pas une erreur, et le repli garde la place exacte du
  portrait (`OverLearnSize.avatarSmall` / `avatarLarge`) pour qu'une carte ne
  change pas de hauteur selon l'avatar.

  **Un écart nouveau, et assumé celui-là** : le web ne dessine PAS l'avatar sur
  `/qui-joue` — c'est une liste de boutons `Submit`
  (`apps/web/app/qui-joue/page.tsx`). iOS passe donc **devant** le web sur cet
  écran. C'est délibéré : « Qui joue ? » s'adresse à un enfant qui cherche son
  prénom, et son avatar est ce qu'il reconnaît le plus vite. Le web pourra
  suivre ; en attendant, l'écart est dans ce sens-là et il est écrit.

  **Ce que Android n'a pas encore** : le même dessin sur ses cartes. La donnée
  est là pour lui aussi (les deux clients lisent la même fonction), et son
  décodeur ignore les clés inconnues — rien n'est cassé, l'avatar manque
  simplement. C'est un lot à lui, hors de K.

### Le parcours d'accessibilité du 2026-12-09, et ce qu'il a trouvé

Parcouru sur iPhone 17 Pro (iOS 27), en taille de texte **« accessibilité
XXL »** puis en taille normale, écran par écran. Deux défauts, tous deux
invisibles en lecture de code — c'est précisément pourquoi le parcours existe.

1. **Les pastilles de badge se chevauchaient.** En XXL, « Dix sur dix » et
   « Gagné » se superposaient dans la capsule : un `HStack` ne s'enroule pas, il
   comprime puis tronque. Corrigé : aux tailles d'accessibilité, les trois
   morceaux s'empilent (`AnyLayout`, qui échange la disposition sans recréer les
   vues, donc sans perdre l'élément d'accessibilité combiné), et la capsule
   devient le rectangle arrondi des cartes — une capsule haute de trois lignes
   n'est plus une pastille.
2. **« Atkinson Hyperlegible » sortait de sa carte.** `WrappingRow` mesurait ses
   éléments sans borne (`.unspecified`), donc une étiquette longue répondait
   plus large que l'écran et se faisait rogner au bord. Corrigé en deux temps :
   on demande d'abord la taille idéale, et **on ne borne que l'élément qui
   dépasse à lui seul la rangée**. Mesure bornée pour tous, la première version
   faisait s'étaler « A− » et « A+ » sur toute la largeur, parce qu'un bouton de
   la charte porte `frame(maxWidth: .infinity)` — régression vue à l'écran, puis
   corrigée.

Ce qui tient, vérifié à l'œil en XXL : l'accueil, la section « Reprendre », les
réglages de l'enfant (titres, crans, pastilles de police, phrase d'exemple), les
huit boutons de l'accueil et l'écran « Qui joue ? ». Rien n'est coupé, rien ne
se chevauche, tout s'enroule.

Ce qui **se vérifie désormais à chaque exécution** :
`OverlearnUITests/AccessibiliteUITests` parcourt les écrans de l'enfant et
exige, pour chaque bouton atteignable, un libellé non vide (c'est ce que
VoiceOver prononce), 44 points de haut au moins, et aucune étiquette tout en
capitales. Il exige aussi que les crans du confort soient annoncés **en mots**,
et non par le « A− » écrit dessus.

Ce qui **ne se vérifie pas automatiquement**, et qu'il faut dire : l'ordre de
lecture au balayage, la justesse d'une formulation à l'oreille, et le
comportement du rotor. Ces trois-là se regardent, et ils l'ont été ce jour-là.

### Barrières ajoutées par I6

`scripts/check-no-hardcoded.mjs` ne lisait **aucun** fichier `.swift` : les
quatre règles de la charte (couleur en dur, taille en dur, règles dys, propriété
physique) existaient pour le TypeScript et le Kotlin, pas pour le client le plus
avancé. Elles sont posées, et la barrière passe de 419 à **512 fichiers
contrôlés**. Deux exceptions, écrites avec leur raison : `Tokens.swift` (généré,
c'est la palette elle-même) et un test qui fabriquait un nom d'hôte en
capitales, réécrit en toutes lettres.

## 6 ter. I8 — l'illustration à l'écran, le 2026-12-09

Le lot H (`bacc763`) a fait descendre dans Postgres la jointure qui décide
quelle illustration une ressource montre. I8 l'affiche, sur iOS seulement.

**Ce que l'écran de lecture fait maintenant**, et ce que le web fait aussi :

| Fait                  | Web                                                | iOS                                                    |
| --------------------- | -------------------------------------------------- | ------------------------------------------------------ |
| La fiche et les pages | `resource_detail`, un appel                        | `resource_detail`, un appel                            |
| L'adresse de l'image  | signée par le serveur, avec la session du visiteur | signée sur l'appareil, avec le jeton du parent         |
| Durée de l'adresse    | une heure                                          | une heure, la même valeur                              |
| Pas d'illustration    | rien ne s'affiche                                  | rien ne s'affiche, et rien n'est demandé au stockage   |
| Échec du chargement   | l'image manque, le texte reste                     | l'image manque, le texte reste, aucun message d'erreur |
| La description        | `alt` de la balise                                 | `accessibilityLabel` ; sans elle, l'image est MASQUÉE  |

**Deux choix qui méritent d'être su**, parce qu'ils ne se devinent pas à la
lecture du code :

1. **L'adresse signée ne sort pas de la passerelle.** `illustrationBytes(path:)`
   signe, lit, et rend des octets. Une adresse qui remonterait dans l'état d'un
   écran serait gardée plus longtemps qu'elle n'est valable, afficheable dans un
   journal, et écrite dans une sauvegarde d'état. Les octets, eux, n'ouvrent
   rien. Rien ne touche le disque : la session HTTP de l'application est
   éphémère et sans cache d'URL.
2. **Un échec d'image ne pose aucune clé d'erreur.** `errorKey` fait paraître un
   bandeau en travers de l'écran ; pour une image qui manque alors que le texte
   est là, un enfant y lirait qu'il a cassé quelque chose. L'échec se rend donc
   exactement comme une absence — ce qui est, mot pour mot, ce que le lot H a
   rendu possible en base.

**Les captures** : `docs/screens/ios/i8/`, claires et sombres, un texte **avec**
illustration et une leçon **sans**. La marche XCUITest exige l'illustration dans
le premier cas et son absence dans le second : une capture d'un écran vide
passerait sinon pour une preuve.

**Ce qui reste à faire ailleurs** : Android affichera l'illustration dans un lot
à lui, après A5 et A6. La base, elle, n'a plus rien à livrer pour cela.

---

## 6 quater. I9 — ce que l'enfant lit quand le réseau manque, le 2026-12-09

Sixième écart du relevé de parité : une panne de réseau était traitée comme un
refus du serveur, et l'enfant lisait « Quelque chose n'a pas fonctionné. Réessayez. »
— un texte qui invite à refaire ce qui vient d'échouer, sans dire que le
problème est ailleurs et sans donner de geste à faire.

### Ce que la couche HTTP rend réellement

Lu dans les sources du paquet, pas supposé :

| Cas                                    | Ce qui remonte                                                                                                          | Où cela se décidait                                                     |
| -------------------------------------- | ----------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------- |
| Mode avion, Wi-Fi perdu, délai dépassé | `URLError`, **non emballée** — `HTTPClient.send` ne la rattrape pas, `PostgrestBuilder.execute` la relance telle quelle | `else` final de `OverlearnRequestFailure(postgrest:)` → `error.generic` |
| Refus du serveur (RLS, OL0xx)          | `PostgrestError` avec son SQLSTATE                                                                                      | `OverlearnErrorKeys.rpc(code:)` → la bonne clé                          |
| Réponse illisible                      | `DecodingError`                                                                                                         | `error.generic` (notre faute, pas celle du parent)                      |

La panne tombait donc dans le même seau que l'inconnu. Elle a maintenant sa
branche, **avant** le fourre-tout et **après** `PostgrestError` : un refus
apporté par un bon réseau reste un refus.

Neuf codes comptent comme « la demande n'est jamais arrivée »
(`OverlearnErrorKeys.isOffline`). `cancelled` n'en fait pas partie : une tâche
annulée est un geste de l'application — l'enfant a tourné la page, fermé
l'écran — et n'a aucun message à produire.

### Un piège trouvé en lisant : la bibliothèque réessayait seule

`PostgrestClient` a `retryEnabled = true` par défaut : **trois nouvelles
tentatives** sur les lectures GET qui échouent sur le réseau, avec 1, 2 puis
4 secondes d'attente. Avec notre délai de 10 secondes par demande, un appareil
hors ligne mettait jusqu'à ~47 secondes avant de montrer quoi que ce soit.

Et c'était incohérent : un appel `rpc` est un POST, que ce client ne réessaie
jamais. Le même réseau coupé rendait la main en 10 secondes sur un écran et en
47 sur un autre.

`retryEnabled: false` sur les trois clients. Ce qu'on perd : la reprise
silencieuse d'un 503 passager. Ce qu'on gagne : la panne est dite tout de
suite, et refaire devient un geste que l'enfant décide.

### Ce qui survit à une panne, écran par écran

Vérifié dans le code, et tenu par des épreuves :

| Geste                                              | Ce qu'il fait hors ligne                | Pourquoi                                                                                                               |
| -------------------------------------------------- | --------------------------------------- | ---------------------------------------------------------------------------------------------------------------------- |
| Tourner une page                                   | **Fonctionne**                          | Les pages sont en mémoire (`OpenResource.pages`) ; noter la page est un effet de bord dont l'échec est avalé depuis I3 |
| Régler le confort (taille, police dys, interligne) | **Fonctionne**                          | L'écran suit tout de suite, la base enregistre ensuite ; l'échec est avalé                                             |
| L'illustration                                     | Reste absente, sans message             | État `failed` du lot I8 : un échec n'empêche pas de lire le texte                                                      |
| Revenir à la bibliothèque                          | La liste **déjà reçue** est toujours là | `entries` n'est affecté qu'en cas de succès ; la panne ne vide rien                                                    |
| Ouvrir un autre texte                              | Message + bouton                        | Le texte n'est jamais arrivé ; c'est **ce texte** qu'on propose de redemander                                          |
| Recharger la bibliothèque                          | Message + bouton                        | C'est la bibliothèque qu'on propose de redemander                                                                      |
| L'accueil de l'enfant                              | Message + bouton                        | Tout ou rien : quatre appels dans un seul `run`                                                                        |

Autrement dit : **une panne survenue en cours de lecture ne retire rien**. Elle
ne peut que refuser d'apporter la suite.

### Le bouton, et ce qu'il n'est pas

Un bouton, pas une boucle : un appui, un appel. S'il échoue encore, il revient.
Un écran qui se relance seul devant un réseau coupé vide la batterie et
n'apprend rien à l'enfant, qui voit un tourniquet revenir sans comprendre.

Il n'apparaît que là où refaire a un sens — `ReadingStore.retryable` et
`ChildStore.homeFailedOffline` ne sont posés que sur une panne de réseau. Sous
un refus du serveur, le message reste seul : un bouton « Réessayer » inviterait
à retaper le même mur.

Les écrans parents reçoivent le meilleur message mais **pas** le bouton : un
geste parent (enregistrer un profil, changer un code) ne se rejoue pas d'un
bouton sans savoir ce qui était saisi. C'est un choix de périmètre, écrit dans
`ParentStore.isOffline`.

### Deux clés attendues, et une notion nouvelle dans la barrière

> **Mise à jour du 2026-12-10 :** il n'en reste qu'UNE. `error.offline` est
> posée par la migration
> `20261210020000_ui_strings_english_parity_and_offline.sql`, en français et en
> anglais, sur décision de la session de tête — le repli du site savait
> survivre à une base injoignable, mais aucun texte ne pouvait le dire. La clé a
> donc quitté `OverlearnErrorKeys.awaited` et `cles-dynamiques.json` : c'est
> une clé ordinaire, rendue par le traducteur. La valeur posée est une valeur
> INITIALE, qu'Aïda reformule depuis l'administration. Seule `common.retry`
> reste attendue. Le paragraphe ci-dessous décrit l'état d'avant.

`error.offline` et `common.retry` n'existent pas en base : c'est Aïda qui les
pose depuis l'administration, et aucune session n'écrit dans `ui_strings`
(ADR 0064). Le code les demande donc avec un repli explicite
(`translator(_:orElse:)`) : l'écran affiche `error.generic` et `common.back`
en attendant, jamais une clé brute, jamais du vide. Le jour où elles arrivent,
le texte change **sans redéploiement**.

La barrière « clés iOS » connaît maintenant cette notion
(`clesAttendues` dans `apps/ios/cles-dynamiques.json`) et elle la surveille par
cinq contrôles : le repli déclaré doit exister dans le fichier français ; une
entrée sans raison échoue ; une clé attendue **qui est arrivée** en base échoue
aussi, pour que la déclaration ne survive pas à son besoin ; et la table Swift
que l'application lit (`OverlearnErrorKeys.awaited`) doit dire exactement la
même chose que la déclaration, dans les deux sens. Les cinq ont été éprouvés en
les faisant échouer exprès.

**Ce que la première capture a trouvé, et que les épreuves n'avaient pas vu.**
`StatusMessage` affichait `errorKey` par le traducteur ordinaire : `error.offline`
sortait donc BRUTE à l'écran en DEBUG, et serait sortie VIDE en Release — le
défaut exact que cette barrière existe pour empêcher, contourné par notre propre
déclaration. Les écrans passent maintenant par `OverlearnErrorKeys.fallback(for:)`,
et deux épreuves tiennent la règle pour toute la table, pas pour deux clés
écrites à la main.

La même capture a montré deux autres mensonges : un bouton « Retour » qui
rechargeait (le repli du bouton dit maintenant ce que le bouton fait,
`site.sample.again`), et un « Chargement… » qui restait sous le message de
panne, alors que plus rien n'était attendu.

### La capture, et ce qu'elle ne prouve pas

**Le simulateur ne sait pas couper son réseau** : il n'a pas de mode avion, il
emprunte la pile du Mac, et le Conditionneur de lien d'Apple agit sur toute la
machine. La capture injecte donc l'erreur à la frontière du transport
(`-OLFakeOffline 1`, DEBUG seulement) ; tout ce qui suit est du code de
production — reconnaissance, clé, repli, message, bouton.

La distinction elle-même est prouvée par les épreuves, sur de vraies `URLError`
et une vraie `PostgrestError` décodée depuis le corps que PostgREST renvoie :
`OfflineDistinctionTests` (6), `ExpectedKeyTests` (5), `ReadingOfflineTests`
(8), `ChildHomeOfflineTests` (3).

## 6 quinquies. N4 — les défauts d'I4 fermés sans appareil, le 2026-12-10

Trois défauts de [l'audit rétroactif d'I4](audit-i4.md) refermés. Les deux
autres (D2, l'état d'« Écouter » sur deux lectures enchaînées ; D3, les mots
inatteignables par VoiceOver) demandent une oreille et un lecteur d'écran, et
restent ouverts.

### D1 — le bouton de fin de lecture ne porte plus un titre d'écran

Le grand bouton corail de la dernière page affichait `courses.title`
(« Cours »), c'est-à-dire le titre de l'onglet et l'étiquette du bouton
d'entrée sur l'accueil. Il affiche désormais **`common.back`**, qui est la clé
que le web emploie **aux deux mêmes endroits** de cet écran
(`components/reading-screen.tsx` : la barre d'outils, ligne 312, et l'action
principale, ligne 485) et que l'en-tête d'iOS portait déjà
(`bouton-retour-cours`). **L'écart de clé est donc refermé, pas déplacé**, et la
barrière « lecture-parité » refuse qu'il revienne.

Reste une proposition pour Aïda, qui n'est pas un écart mais un progrès
possible : une clé propre à cette sortie, `reading.back.to.courses`
(« Revenir aux cours »), sur le modèle de `reading.back.to.questions`, à écrire
en base puis à employer **sur les deux clients à la fois**. Ce lot ne l'a pas
inventée — un agent ne crée pas de clé `ui_strings`.

### D4 — une reprise qui n'aboutit pas ne redescend plus à « Qui joue ? »

Nouvelle surface **sans équivalent web** : `childResumeWaiting`
([ADR 0083](../adr/0083-une-reprise-qui-n-aboutit-pas-reste-en-mode-enfant.md)).
Le motif affiché est celui d'I9 et rien d'autre : `StatusMessage` avec son
message et son bouton « Réessayer », **aucune nouvelle clé**. Depuis le lot N2,
`error.offline` **existe en base** (« Pas de connexion pour l'instant. ») et
n'est plus une clé attendue ; `common.retry` l'est encore, et son emprunt
(`site.sample.again`) tient toujours.

**ET CE N'EST PAS UN ÉCART ASSUMÉ : C'EST UNE AVANCE SUR LE WEB, QUI PORTE LE
MÊME DÉFAUT.** Trouvé en vérifiant cette ligne au lieu de la supposer :

```ts
// apps/web/lib/session.ts, activeChild(…)
const { data } = await client.rpc('child_for_device', { p_child_id: childId });
if (!data) return null;
// apps/web/app/enfant/page.tsx:67
if (!child) redirect('/qui-joue');
```

`supabase-js` ne lève pas : il rend `{ data, error }`. Une lecture qui
n'aboutit pas — délai dépassé, 503 — donne donc `data` nul **exactement comme
un refus**, l'`error` est jetée, et la page redirige vers `/qui-joue`. C'est
mot pour mot le défaut D4, sur le client qui sert le plus d'enfants
aujourd'hui.

Ce lot ne l'a pas corrigé : il porte sur iOS, et `apps/web/` est tenu par une
autre session au même moment. **C'est un chantier à ouvrir**, et il demande
plus qu'un `if` : une page server-side n'a pas d'état d'attente, donc il faut
décider ce que `/enfant` rend quand la lecture échoue sans refus (un écran
d'attente sur la même adresse, avec un rechargement, plutôt qu'une
redirection).

### D5 — les bornes du confort ont une barrière

`scripts/check-lecture-parite.mjs`, dans `pnpm guards`. Elle lit les
`least(greatest(…))` de la migration la plus récente qui définit
`set_reading_preferences` et les compare aux constantes **Swift et web** :
bornes, les quatre crans de taille, les défauts, et le pas d'un geste. Avant
elle, l'épreuve qui s'en réclamait comparait `ReadingComfort` à
`ReadingComfort` ; son titre a été corrigé pour dire ce qu'elle prouve
réellement.

Elle tient aussi la clé du bouton de D1 : c'est le même écran, et la même
sorte de dérive.

## 7. Les décisions prises par la phase I0

| ADR                                                                   | Décision                                                |
| --------------------------------------------------------------------- | ------------------------------------------------------- |
| [0045](../adr/0045-organisation-du-depot-pour-ios.md)                 | `apps/ios` + paquet `OverlearnKit` dans le monorepo     |
| [0046](../adr/0046-version-minimale-ios-17.md)                        | cible minimale iOS / iPadOS 17                          |
| [0047](../adr/0047-iphone-et-ipad-des-la-v1.md)                       | iPhone **et** iPad dès la V1                            |
| [0048](../adr/0048-supabase-swift-comme-client.md)                    | `supabase-swift`, trois modules, rien d'autre           |
| [0049](../adr/0049-observable-et-swift-concurrency.md)                | `@Observable` + Swift Concurrency, aucun cadre tiers    |
| [0050](../adr/0050-verrou-parental-et-mode-enfant-sur-un-appareil.md) | trois drapeaux dans le Trousseau, et la garantie réelle |
| [0051](../adr/0051-format-des-pieces-d-avatar-pour-le-natif.md)       | avatar redessiné, icônes en PDF vectoriel               |
| [0052](../adr/0052-licences-des-polices-pour-l-embarquement.md)       | les quatre polices sont embarquables (OFL 1.1)          |
| [0053](../adr/0053-tests-ios-et-vecteurs-de-pluriels-partages.md)     | Swift Testing + XCUITest + vecteurs ICU partagés        |
| [0054](../adr/0054-ci-ios-job-filtre-puis-xcode-cloud.md)             | job macOS filtré par chemins, puis Xcode Cloud          |

Les deux autres documents de I0 : `logique-a-deplacer.md` (ce qui doit descendre
en base, et les six PR candidates) et `etat-des-generateurs.md` (l'état réel des
tokens Swift et du repli français).

## 8. Ce que ce document ne dit pas

- **Aucune maquette iOS.** Le plan dit « pas de maquette : on développe
  directement » ; les écrans se décident sur captures en revue de PR.
- **Aucun ordre d'écran pour iOS.** Les phases I1 à I5 du plan le fixent déjà.
- **Aucun nom de vue Swift.** Les nommer ici reviendrait à décider
  l'architecture dans un inventaire.

### Captures du 2026-12-09

`docs/screens/ios/i6/`, quatre écrans en clair et en sombre, pris sur le faux
client par `scripts/ios-captures.sh` :

| Capture                           | Ce qu'elle prouve                                               |
| --------------------------------- | --------------------------------------------------------------- |
| `accueil-reprendre`               | « Reprendre une ressource » avec l'avancement rendu par la base |
| `reglages-enfant`                 | Les réglages de l'enfant, thème et confort, sans code parental  |
| `serie-bouton-relire`             | « Relire le texte » sur une question de compréhension           |
| `relecture-revenir-aux-questions` | Le lecteur devant la série, et son retour en corail             |

Le parcours de capture a lui-même trouvé deux choses : la première question
d'une série est une reformulation, qui ne porte aucun texte — donc pas de bouton
« Relire », et c'est juste ; et l'écran `ecran-relecture` n'existe QUE pour le
refus : quand le texte s'ouvre, c'est le lecteur ordinaire qui se dessine.

### Les nombres de disposition, comptés plutôt que supposés (2026-12-09)

L'audit d'I6 a relevé que `taille-en-dur-swift` laissait passer les nombres
d'espacement, et que la justification écrite dans le script — « rare, et déjà
couvert par la revue » — n'en était pas une : une revue humaine n'est pas une
barrière.

Comptage sur tout le Swift applicatif (hors tests, hors tokens générés) :
**cinq nombres de disposition, tous à `0`**, et pas un seul non nul.

| Fichier                             | Nombre                       | Pourquoi il reste                                          |
| ----------------------------------- | ---------------------------- | ---------------------------------------------------------- |
| `Child/ChildComponents.swift:272`   | `frame(height: 0)`           | Ancre de défilement invisible                              |
| `Child/ReadingView.swift:253`       | `frame(width: 0, height: …)` | Blanc d'un saut de paragraphe, hauteur portée par un token |
| `Child/ReadingView.swift:219`       | `WrappingRow(spacing: 0, …)` | Les mots portent leur propre blanc                         |
| `Child/AvatarEditorView.swift:181`  | `VStack(spacing: 0)`         | Deux lignes de texte qui s'appuient sur leur interligne    |
| `Child/ChildProgressView.swift:115` | `VStack(spacing: 0)`         | Idem, une étiquette au-dessus de son chiffre               |

Aucun n'exprime une valeur de charte : `0` dit « pas d'espace en plus », et
l'espace réel vient alors de l'interligne de la typographie, qui est un token.

La règle `espacement-en-dur-swift` est donc ajoutée, et elle réclame un token
dès qu'un nombre non nul est écrit comme marge, rayon, interstice ou épaisseur.
Six sondes l'ont mise en échec avant de la croire : `padding(12)`,
`padding(.horizontal, 24)`, `cornerRadius(8)`, `spacing: 14`, `minHeight: 44`,
`lineWidth: 2` — six écritures, six détections.

Deux exclusions, écrites dans le script avec leur raison : `AvatarArt.swift`,
dont les nombres sont la géométrie de l'avatar sur sa grille de 100 points
(ADR 0051), partagée au point près avec `packages/avatar/shapes.json` ; et les
littéraux pris dans un nom, sans quoi le token `OverLearnSpace.stack2xs` serait
lui-même signalé onze fois.

Ce que la règle ne voit pas, dit pour que personne ne s'y fie : un nombre passé
par une variable, un `offset(x:y:)`, et tout calcul.
