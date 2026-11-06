# Tables restantes : qui crée quoi, et quand

**Écrit le 2026-11-06, renuméroté le 2026-11-06** (voir
[`brief-phase-1.md`](brief-phase-1.md) : la phase 1 livre les comptes familles,
l'apprentissage passe en phase 2, l'administration en phase 3).
Complète [ADR 0008](adr/0008-perimetre-phase-0-et-tables-reportees.md),
qui explique pourquoi ces tables n'ont pas été créées en phase 0, et
[ADR 0009](adr/0009-modele-de-contenu-valide.md) pour le modèle de contenu.

Les quatre premiers points de l'audit sont livrés (contenu validé par schéma
JSON, révisions, profil enfant, code parental, suppression du contenu de
démonstration). Restent neuf tables. Chacune attend l'écran qui l'utilise :
une table livrée sans écran fige une hypothèse qu'il faudra migrer.

| Table               | Phase        | Créée avec                     | Pourquoi pas avant                                                                                                                                                                                                                                |
| ------------------- | ------------ | ------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `themes`            | **2**        | les premiers écrans d'exercice | Aujourd'hui `texts.theme` est un texte libre. Le passer en référentiel demande de connaître les thèmes réels qu'Aïda utilise, pas ceux qu'on imagine.                                                                                             |
| `media`             | **2**        | la première image              | **Plus de dépendance à la lecture à voix haute** (tranchée le 2026-11-06 : synthèse vocale du terminal) : aucun fichier audio à stocker. La table reste nécessaire pour les images, avec les politiques d'accès du stockage Supabase.             |
| `attempts`          | **2**        | l'écran d'exercice jouable     | La colonne la plus lourde de conséquences du projet. Il faut savoir ce qu'on mesure (temps, tentatives, indices, abandon) avant de l'écrire : c'est la base des séries, des badges et du suivi parental.                                          |
| `student_badges`    | **2**        | le tableau de bord élève       | Dépend de `attempts` : un badge se gagne sur des tentatives.                                                                                                                                                                                      |
| `avatar_items`      | **2**        | l'écran de création d'avatar   | `children.avatar` stocke déjà les choix. Le catalogue des pièces disponibles vient avec l'écran qui les propose, et avec la charte graphique, qui n'est pas là.                                                                                   |
| `avatar_messages`   | **2**        | les échanges avec l'avatar     | Point sensible : le document MVP prévoit des « mots-clés d'urgence » alertant la famille. Cela touche des mineurs en détresse et demande une décision écrite (que déclenche une alerte, qui la reçoit, que conserve-t-on) avant la moindre table. |
| `subscriptions`     | **2**        | l'intégration Stripe           | Écriture serveur uniquement, par webhook. Créer la table avant de connaître le modèle Stripe (abonnement 1 ou 2 enfants, engagement 6 mois, rétractation 14 jours) garantit une migration.                                                        |
| `tutor_leads`       | **3**        | l'espace tuteur                | Les tuteurs sont explicitement repoussés après la phase « 100 % exercices » dans ton propre document MVP. Ils arrivent avec l'administration, en phase 3.                                                                                         |
| `legal_documents`   | **1 — fait** | le consentement parental       | Livrée le 2026-11-06 : CGU et politique de confidentialité versionnées, modifiables par l'administration sans migration.                                                                                                                          |
| `app_settings`      | **1 — fait** | la limite d'enfants            | Livrée le 2026-11-06 : réglages numériques (dont `max_children_per_account`) modifiables sans migration.                                                                                                                                          |
| `content_revisions` | **0 — fait** | —                              | Livrée le 2026-11-06 avec son trigger.                                                                                                                                                                                                            |

## Règles qui s'appliqueront à chacune

Sans exception, et vérifiées par pgTAP :

1. RLS activée, deny par défaut ; privilèges retirés puis accordés table par
   table, colonne par colonne quand c'est utile.
2. Un parent n'accède qu'aux données de ses enfants ; les clients ne lisent que
   le contenu publié.
3. Aucune donnée nouvelle sur l'enfant sans raison écrite : la règle reste
   prénom + niveau scolaire.
4. Toute date métier passe par `app_now(parent_id)`, jamais `now()`.
5. `subscriptions` : aucune écriture cliente, même authentifiée. Le webhook
   Stripe écrit avec la clé secrète, côté serveur.

## Ce qui doit être décidé avant la phase 2

- **`attempts`** : que mesure-t-on exactement ? (à trancher avec un enseignant)
- **`avatar_messages`** : protocole d'alerte sur mots-clés d'urgence — qui est
  prévenu, sous quel délai, que conserve-t-on, et que dit-on à l'enfant.
- ~~Lecture à voix haute~~ — **tranché le 2026-11-06** : synthèse vocale du
  terminal. `SpeechSynthesis` (Web Speech API) sur le web, `AVSpeechSynthesizer`
  sur iOS, `TextToSpeech` sur Android. Aucun fichier audio n'est produit, stocké
  ni servi : le texte part à la voix du système, rien ne transite par nos
  serveurs. Conséquences : coût nul, hors-ligne possible, aucune donnée envoyée
  à un tiers — et donc rien à déclarer côté RGPD pour cette fonction. En
  contrepartie, la qualité de voix dépend du terminal et ne se contrôle pas ;
  il faudra prévoir un repli lisible (vitesse réglable, surlignage du mot lu)
  plutôt qu'une voix parfaite.
- **Thèmes** : la liste réelle, venant d'Aïda.
