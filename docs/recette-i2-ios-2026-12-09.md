# Recette I2 — iOS, seconde passe, 9 décembre 2026

Parcours de `docs/ios/i2-seconde-recette.md`, rejoué en entier sur une
**compilation signée « Sign to Run Locally »** (donc trousseau utilisable), avec
`scripts/recette-ios.sh` et ses comptes éphémères.

- Appareil : simulateur `iPhone 17 Pro` (`C09D4DD3-9536-4DC8-9912-9FBFD9766E96`), iOS 26.
- Projet : `rpqlcqtzoeqyaajoxlrz` (recette), vérifié par le script avant tout.
- Captures : `apps/ios/Captures/recette-2026-12-09/` (dossier ignoré par git ; les
  fichiers restent sur le Mac d'Ibrahima).

Trois comptes éphémères se sont succédé, parce que le parcours ne tient pas dans
une seule session (voir « Ce que le parcours impose », en bas) :

| Compte | Identifiant                            | Ce qu'il a servi                           | Fin de vie                                    |
| ------ | -------------------------------------- | ------------------------------------------ | --------------------------------------------- |
| A      | `1638baf5-66dd-4312-9204-d94976f2e696` | bloqué d'emblée par un trousseau sale (D7) | effacé par le script                          |
| B      | `e1c18c99-78b1-4213-8ad2-d10697038fbb` | gestes 1, 3, 4, 5, 6, 7, 8, 9, 10, puis 2  | effacé par le script                          |
| C      | `75abb289-4a43-4b8e-a2c8-bc2e6d8d00f2` | geste 11 (suppression du compte)           | **effacé par `delete_account`, depuis l'app** |

## Les onze gestes

### 1 — Se connecter

- **Attendu** : la connexion automatique du script ouvre l'app sur l'espace famille, sans écran de connexion.
- **Observé** : conforme. Journal : `recette-connexion-auto issue=armee`, puis `trousseau-ecriture issue=fait`, puis `etat-connexion issue=connecte`.
- **Capture** : `g01-connexion.png`, `g01-espace-famille.png`.

### 2 — Réglages → « Me reconnecter maintenant » (C0)

- **Attendu** : l'écran de connexion revient tout de suite, sans écran intermédiaire ni impasse.
- **Observé** : conforme. Le trousseau est vidé au passage : `trousseau-effacement issue=fait detail=cle=supabase.auth.token`, puis `deconnexion issue=faite`, puis `etat-deconnexion issue=deconnecte`.
- **Capture** : `g02-retour-connexion.png`.

### 3 — Porte du code parental, clavier numérique (C1, C2)

- **Attendu** : le champ du code ouvre un pavé **numérique**, et iOS ne propose rien à remplir.
- **Observé** : conforme. Pavé 1–9 + 0 + retour arrière, aucune barre de suggestion, aucune proposition de trousseau.
- **Capture** : `g03-pave-numerique.png`.

### 3 bis — C4, l'espace parent sur un compte neuf

- **Attendu** : trois anneaux **vides** et « Pas encore commencé » sous chacun, l'anneau d'anglais en lilas.
- **Observé** : conforme. C4 est bien corrigé dans l'app qui tourne, pas seulement dans le diff.
- **Capture** : `g03b-espace-parent-c4-anneaux-vides.png`.

### 4 — Toucher le champ du code une seconde fois (C2)

- **Attendu** : après une validation réussie, un second appui sur le champ ne déclenche **aucune** proposition de remplissage automatique.
- **Observé** : conforme. Champ vide, curseur, pavé numérique, rien d'autre.
- **Capture** : `g04-second-appui-aucun-remplissage.png`.

### 5 — Prénom en minuscules → majuscule automatique (C8)

- **Attendu** : saisir `lea` donne `Lea` à l'enregistrement.
- **Observé** : conforme. Le profil s'affiche « Lea », niveau CP.
- **Captures** : `g05-majuscule-automatique.png`, `g05b-profil-enregistre.png`.

### 6 — Modifier, enregistrer, naviguer → la bannière disparaît (C5)

- **Attendu** : « Profil enregistré. » s'affiche, puis disparaît dès qu'on change d'écran ; elle ne suit pas la navigation.
- **Observé** : conforme.
- **Captures** : `g06a-profil-enregistre-sur-la-liste.png`, `g06b-banniere-disparue.png`.

### 7 — Supprimer un profil sans cocher (C6, C7)

- **Attendu** : le refus remonte jusqu'à l'écran, en clair.
- **Observé** : le refus remonte bien. **Mais** la boîte de dialogue iOS de confirmation s'ouvre **avant** la garde : l'app demande « êtes-vous sûr ? » alors que la demande sera de toute façon refusée (D2, voir plus bas).
- **Captures** : `g07a-D2-dialogue-avant-la-garde.png`, `g07b-remontee-au-refus.png`.

### 8 — Supprimer le dernier profil, premier essai (C7)

- **Attendu** : la suppression passe du premier coup, sans second essai ni rechargement manuel.
- **Observé** : conforme.
- **Capture** : `g08-profil-supprime.png`.

### 9 — « Espace parent » sur l'état vide (C3)

- **Attendu** : sans aucun profil, le bouton « Espace parent » reste accessible.
- **Observé** : conforme.
- **Capture** : `g09-espace-parent-sur-etat-vide.png`.

### 10 — Recréer, mode enfant, revenir → le code est redemandé (ADR 0050)

- **Attendu** : revenir à l'espace parent après un passage en mode enfant redemande le code.
- **Observé** : conforme. Écran « Code parental — Cette partie est réservée à l'adulte », avec l'explication « Le code est redemandé régulièrement, pour qu'un appareil posé sur la table redevienne fermé. »
- **Capture** : `g10-code-redemande.png`.

### 11 — Supprimer le compte (C0, 5.1.1(v))

Joué sur le compte C, en restant dans la fenêtre de connexion fraîche de 300 s
exigée par `require_fresh_login` dans `delete_account`.

- **Attendu (a)** : le mot de confirmation est comparé tel quel ; une variante refusée.
- **Observé (a)** : saisi `supprimer` en minuscules → refus serveur **« Le mot saisi ne correspond pas. »** (OL068). La garde est sensible à la casse et elle tient.
- **Capture (a)** : `g11a-mot-minuscules-refuse.png`.

- **Attendu (b)** : avec `SUPPRIMER` et le code parental, le compte est supprimé et **l'écran de connexion revient de lui-même**.
- **Observé (b)** : conforme. Après la boîte de dialogue, l'app revient seule à « Se connecter ». Journal : `trousseau-effacement issue=fait`, `deconnexion issue=faite`, `etat-deconnexion issue=deconnecte`.
- **Capture (b)** : `g11b-retour-connexion-apres-suppression.png`.

- **Attendu (c) — cascade** : le compte n'existe plus côté Auth, donc `parents`, `children`, `consents`, `app_time_offsets` et `parent_pin_attempts` tombent avec lui par clé étrangère.
- **Observé (c)** : le nettoyage du script a tenté `DELETE /auth/v1/admin/users/75abb289-…` et a reçu :

  ```
  {"code":404,"error_code":"user_not_found","msg":"User not found"}
  ```

  La ligne `auth.users` n'existait donc plus. C'est la preuve directe que
  `delete_account` a bien effacé le compte, et la cascade part de cette ligne.

- **Le compte éphémère est bien supprimé à la fin.** Aucun des trois comptes ne
  survit : A et B par le nettoyage du script, C par `delete_account` lui-même.

## Défauts ouverts

| #      | Gravité           | Ce que c'est                                                                                                                                                                                                                                                                                                                                                                                           |
| ------ | ----------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| **D2** | moyen             | La boîte de dialogue iOS de confirmation s'ouvre **avant** que les gardes serveur soient interrogées. Le parent confirme une action qui sera refusée. L'ordre juste : vérifier d'abord, demander confirmation ensuite — ou au moins ne pas présenter la confirmation comme le dernier verrou.                                                                                                          |
| **D5** | mineur            | Quand une garde refuse dans la zone sensible, le message (« Le mot saisi ne correspond pas. ») s'affiche **en haut de Réglages**, très loin du formulaire qui l'a provoqué : il faut redescendre pour comprendre. Le message devrait être à côté du champ fautif.                                                                                                                                      |
| **D6** | moyen (outillage) | `scripts/recette-ios.sh` traite le `404 user_not_found` du nettoyage comme un **échec** et affiche « LE COMPTE ÉPHÉMÈRE N'A PAS ÉTÉ EFFACÉ … À supprimer à la main ». C'est faux et alarmant : c'est le cas normal quand le parcours a supprimé le compte depuis l'app. Le nettoyage doit lire `user_not_found` comme un succès.                                                                       |
| **D7** | moyen (outillage) | Un trousseau laissé par une exécution précédente empoisonne la suivante : l'app relit le jeton mort, désarme la connexion automatique (`recette-connexion-auto issue=ignoree detail=session-deja-relue`) et le parcours démarre sur un refus. Il faut `xcrun simctl uninstall fr.overlearn.famille` + `xcrun simctl keychain <appareil> reset` avant chaque passe, ou que le script le fasse lui-même. |

**D3 est retiré** : le champ « Confirmer le code » est bien masqué. Ce qui avait
été pris pour un champ en clair lors de la première passe était le dévoilement
transitoire du dernier caractère, comportement normal d'un `SecureField` iOS.

**D1 ne s'est pas reproduit.** Lors de la première passe, l'app restait bloquée
après la suppression ; ici l'écran de connexion revient seul. L'écart le plus
probable : dans la première passe la suppression n'était pas vraiment passée
(fenêtre de connexion fraîche dépassée), et l'app restait sur un écran mort au
lieu de dire pourquoi. **Ce point n'est pas démontré** : il faudrait rejouer la
suppression hors fenêtre pour trancher, et le relevé du 8 décembre reste à
corriger sur ce point une fois tranché.

**D4** (le mot `SUPPRIMER` en capitales, contraire à la règle dys de la charte)
reste une décision d'Aïda, pas un défaut technique.

## Ce que le parcours impose, et qui n'est pas un défaut

Le geste 2 déconnecte, et **personne ne connaît le mot de passe du compte
éphémère** : ni Ibrahima, ni aucun agent, ni le script lui-même (ADR 0065). Une
fois déconnecté, le compte est inutilisable. Le geste 2 doit donc être joué en
dernier dans sa session, et le geste 11 dans une session à lui, lancée pour ça.
C'est pourquoi cette passe a consommé trois comptes.

De même, le code parental posé par le script n'est jamais affiché : la seule
façon légitime d'entrer dans l'espace parent est « Code oublié », qui repose un
code neuf par `reset_parent_pin`. C'est ce qui a été fait à chaque fois.

## Ce qui n'est PAS vérifié, et pourquoi

- **Le contenu de `account_deletion_events`.** La fonction y écrit le nombre
  d'enfants et l'auteur avant d'effacer. Le lire demande une session admin ou la
  clé secrète du projet ; la lecture de cette clé par un agent a été refusée, et
  je ne l'ai pas contournée. L'absence de la ligne `auth.users` prouve la
  suppression, pas le contenu de la trace.
- **La cascade table par table.** Elle est démontrée par construction (toutes
  ces tables pendent de `parents`, qui pend de `auth.users` en
  `on delete cascade`) et par la disparition de la ligne racine, pas par une
  lecture de chaque table après coup — qui demanderait la même clé.
