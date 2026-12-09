# Seconde recette I2 — relevé du 2026-12-09

Parcours joué sur le simulateur `iPhone 17 Pro` (`C09D4DD3-9536-4DC8-9912-9FBFD9766E96`),
sur une **compilation signée « Sign to Run Locally »** (jamais `CODE_SIGNING_ALLOWED=NO` :
le trousseau y rend `-34018` et tout le reste serait faux), avec le compte éphémère
créé et effacé par `scripts/recette-ios.sh` — adresse `ios-recette+20261208232641-1098@example.com`,
identifiant `df84dc91-9372-4236-b3c0-8251bfce4613`. Personne n'a tapé de mot de passe
ni de code : ni Ibrahima, ni aucun agent.

## Ce qui est vérifié, et par quelle preuve

| Point                                                 | Résultat | Preuve lue, pas supposée                                                                                                                                                                              |
| ----------------------------------------------------- | -------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Connexion automatique de recette                      | tenue    | `recette-connexion-auto issue=armee` → `trousseau-ecriture issue=faite detail=cle=supabase.auth.token octets=1811` → `connexion issue=acceptee` → `etat-connexion issue=connecte`                     |
| C3 — « Espace parent » atteignable depuis l'état vide | tenu     | bouton présent sur « Ajouter un premier enfant », et il mène à la porte du code (App Store 5.1.1(v))                                                                                                  |
| C1 / C2 — porte du code                               | tenus    | pavé numérique, aucune barre de remplissage automatique, aucune bannière « enregistrer le mot de passe », et **le chiffre arrive bien dans le champ** (un point s'affiche) — le doute ancien est levé |
| « Code oublié »                                       | tenu     | `reset_parent_pin` dans la fenêtre de 300 s ouvre l'espace parent avec « Nouveau code parental enregistré. »                                                                                          |
| Le compte a bien disparu de la base                   | tenu     | l'application, **jeton valide en main**, reçoit `P0002 Compte parent introuvable.` de `account_state()` ; et une tentative de connexion sur l'adresse rend `invalid_credentials`                      |

## Défauts relevés

### D1 — après la suppression, l'application reste coincée (sérieux)

Le compte parent n'existe plus, mais l'application **garde sa session** : aucun
`etat-deconnexion`, aucun `trousseau-effacement` dans le journal, et le trousseau
contient toujours `supabase.auth.token` (1811 octets) d'un compte effacé.

L'écran de connexion ne revient donc **pas de lui-même**, contrairement à ce
qu'exige le geste 11. À la place : « Quelque chose n'a pas fonctionné.
Réessayez. » et un bouton « Continuer » qui rejoue la même requête et retombe
sur le même `P0002`. **Aucune sortie.**

Reproduit proprement : application arrêtée puis relancée, le jeton périmé est
relu (`relecture issue=session presente` → `etat-relecture issue=connecte`), et
l'impasse revient à l'identique. Ce n'est donc pas un accident de parcours.

Ce que ça vaut pour un vrai parent : il supprime son compte, ou son compte est
supprimé depuis un autre appareil, et l'application devient inutilisable sans
désinstallation. Une erreur d'authentification irrécupérable doit déconnecter,
effacer le trousseau et rendre l'écran de connexion.

### D2 — le dialogue de confirmation passe avant la garde (moyen)

Case non cochée, champs vides : le bouton « Supprimer définitivement mon compte »
ouvre d'abord **le dialogue iOS de confirmation**. C'est seulement après l'avoir
confirmé que l'écran refuse, remonte en haut et affiche la bannière rouge « Je
comprends que la suppression est définitive ».

La garde tient — mais on montre un dialogue destructeur pour une action qui ne
peut pas aboutir, et on apprend au parent que confirmer est sans conséquence.
Les gardes doivent passer avant le dialogue.

### D3 — le second champ de code n'est pas masqué (mineur)

Écran « Code parental oublié » : « Nouveau code » s'affiche en points,
« Confirmer le code » affiche le chiffre en clair. Deux champs du même secret,
deux traitements.

### D4 — « SUPPRIMER » est en capitales (connu, décision d'Aïda)

Le mot de confirmation est en capitales, contre la règle dys de la charte tenue
par la barrière `lisibilite-dys`. Il vient de `ui_strings`
(`settings.delete.keyword`), donc du contenu, pas du code — la barrière ne le
voit pas. À trancher avec Aïda, pas ici.

## Ce qui n'est PAS vérifié, et pourquoi

**Les lectures 1 et 2 de la cascade** (`account_deletion_events` et
`children?parent_id=eq.<uuid>`) demandent une session `admin` ou la clé secrète
du projet. Aucun agent ne détient de session `admin`, et la lecture de la clé
par l'API Management a été refusée sur cette machine. La disparition des profils
enfants n'est donc **pas mesurée** : elle est déduite du schéma
(`children.parent_id references parents (id) on delete cascade`).

**Un désaccord reste ouvert et doit être levé avant de clore I2.** Le nettoyage
du script a écrit « compte df84dc91-… effacé, en cascade », et il n'écrit cela
qu'après un `DELETE /admin/users/<id>` rendu en succès (`curl --fail-with-body`).
Or `delete_account` ne fait qu'un `delete from auth.users`, qui aurait dû
rendre ce compte introuvable et faire échouer ce `DELETE`. Deux lectures
possibles, et une seule est vraie :

1. l'API d'administration rend un succès sur un compte déjà absent — alors le
   message du nettoyage ment sans conséquence, et il faut le corriger ;
2. le compte `auth.users` existait encore — alors `delete_account` n'a pas
   supprimé ce qu'il annonce, et c'est un défaut RGPD, pas un détail.

Une ligne dans `account_deletion_events` (`deleted_by = "parent"`,
`children_count` juste) tranche en une lecture. Elle demande la permission
ci-dessus.
