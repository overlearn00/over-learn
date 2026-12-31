# ADR 0095 — Une preuve d'adulte avant de toucher au compte

**Date :** 2026-12-31 · **Statut :** accepté
**Phase :** audit complet, lot sécurité ([plan](../plan-audit-complet.md))

## Contexte

L'enfant joue dans la session de son parent. Ni la base, ni le serveur
d'authentification ne peuvent donc dire lequel des deux tient l'appareil : seuls des
cookies signés le savent, et ils sont posés par le site. Une session ouverte ne prouve
pas qu'un adulte est là.

Deux règles de Next comptent ici. Le proxy regarde si un cookie est présent, pas s'il
est signé. Et une action serveur est désignée par son identifiant, pas par la page qui
l'affiche : la garde d'une adresse n'est pas la garde d'une action.

## Décision

### 1. Un mot de passe se choisit après un lien reçu, ou dans les réglages

`/nouveau-mot-de-passe` demande la preuve d'un lien vérifié, `ol_password_link` : un
cookie signé, lié au compte, invisible aux scripts, valable quinze minutes et effacé
dès qu'il a servi. La page **et** l'action le demandent.

`/auth/callback` le pose, et lui seul, quand le serveur d'authentification confirme une
réinitialisation ou une invitation d'équipe :

- lien `token_hash` (nos modèles de courriel, donc aussi ceux des applications) : le
  serveur n'accepte un jeton que sous le type pour lequel il l'a émis ;
- lien `code` (modèle par défaut de Supabase) : la session rendue nomme son origine
  dans `amr`.

`next` ne prouve rien : n'importe qui l'écrit dans une adresse.

La preuve vaut aussi sur un appareil en mode enfant : un parent doit pouvoir suivre son
lien sur la tablette familiale. Entrer en mode enfant l'efface. Sans elle, on arrive au
code parental si un enfant a la main, sinon à l'écran qui envoie un nouveau lien.

### 2. Chaque action de l'espace parent vérifie elle-même

`requireUnlockedParent` est la garde commune : mot de passe des réglages, code
parental, profils enfants, abonnement, messages, suppression du compte. Trois cas à
part :

- **code oublié** : la connexion récente exigée par la base doit être restée celle d'un
  adulte. Passer en mode enfant oblige à se reconnecter ;
- **consentement** : une nouvelle version des textes n'est pas acceptée pendant qu'un
  enfant a la main. La porte du code s'ouvre donc aussi à un compte dont l'accord est à
  renouveler, sinon les deux écrans se renverraient l'un à l'autre ;
- **administration** : inchangée, le marqueur du mode enfant la ferme déjà.

### 3. Se déconnecter vide l'appareil, avec ou sans réseau

Sur Android, l'effacement est fait par l'application quoi que réponde le serveur,
annulation comprise. Sur iOS, la bibliothèque efface déjà avant d'appeler ; l'écran
suit désormais ce qui reste dans le Trousseau, et non la réponse du réseau.

### 4. En-têtes de sécurité, sans règle sur les scripts

Le site refuse d'être affiché dans un cadre, et borne la destination des formulaires à
lui-même et à Stripe Checkout. `script-src` attend : Next écrit des scripts dans la
page, donc la règle exige un jeton par requête et rend toutes les pages dynamiques.
C'est une décision à prendre à part.

### 5. Les actions de CI sont épinglées par empreinte

Une étiquette se déplace, un commit non. Une mise à jour devient une ligne à relire, et
`.github/forme-des-workflows.test.sh` refuse toute action tierce sans empreinte.

## Conséquences

- Un lien de mot de passe ouvert puis laissé quinze minutes est à redemander.
- Créer ou modifier un profil redemande le code si la fenêtre de trente minutes a
  expiré pendant la saisie.
- Les actions de CI ne se mettent plus à jour toutes seules : quelqu'un doit suivre
  leurs versions.
