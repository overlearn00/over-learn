# Captures d'écran — phase 1

Régénérées par `pnpm screens` (base locale démarrée, `supabase start`).

Chaque écran existe en deux largeurs : **375 px** (téléphone) et **1280 px**
(ordinateur). Le numéro suit l'ordre du parcours, de la page d'accueil à la
suppression du compte. Les pages sont capturées entières (`fullPage`), pas
seulement la partie visible.

Le compte utilisé est créé à chaque exécution avec une adresse unique
(`captures.<horodatage>@overlearn.test`) : aucune capture ne contient de donnée
réelle. Le prénom affiché, « Fatou », est inventé pour l'occasion.

| #   | Écran                              | Chemin                           |
| --- | ---------------------------------- | -------------------------------- |
| 01  | Accueil public                     | `/`                              |
| 02  | Conditions générales d'utilisation | `/mentions/cgu`                  |
| 03  | Politique de confidentialité       | `/mentions/confidentialite`      |
| 04  | Connexion                          | `/connexion`                     |
| 05  | Mot de passe oublié                | `/mot-de-passe-oublie`           |
| 06  | Inscription                        | `/inscription`                   |
| 07  | Vérifiez votre boîte               | `/verifier-courriel`             |
| 08  | Consentement (porte)               | `/bienvenue`                     |
| 09  | Création du code parental          | `/bienvenue/code`                |
| 10  | Premier profil enfant              | `/bienvenue/enfant`              |
| 11  | Qui joue ?                         | `/qui-joue`                      |
| 12  | Mode enfant                        | `/enfant`                        |
| 13  | Verrou du code parental            | `/espace-parent/verrou`          |
| 14  | Verrou — code faux                 | idem, après une erreur           |
| 15  | Espace parent                      | `/espace-parent`                 |
| 16  | Liste des profils                  | `/espace-parent/enfants`         |
| 17  | Ajouter un enfant                  | `/espace-parent/enfants/nouveau` |
| 18  | Modifier / supprimer un profil     | `/espace-parent/enfants/<id>`    |
| 19  | Réglages                           | `/espace-parent/reglages`        |
| 20  | Changer le code parental           | `/espace-parent/code`            |
| 21  | Code parental oublié               | `/espace-parent/code/oublie`     |
| 22  | Lien de réinitialisation envoyé    | `/mot-de-passe-oublie`           |
| 23  | Nouveau mot de passe               | `/nouveau-mot-de-passe`          |
| 24  | Page introuvable                   | n'importe quelle URL inconnue    |
