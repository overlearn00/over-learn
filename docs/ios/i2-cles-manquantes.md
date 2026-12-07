# Les six clés `ui_strings` que I2 demande et qui n'existent pas

**Phase :** I2 · **Écrit le :** 2026-12-03 · **Pour :** Aïda (admin → textes)

La règle du projet est « aucun texte d'interface dans le code ». Le brief de I2
ajoute : si une clé manque, **ne pas l'inventer et ne pas écrire le SQL** — la
lister, et livrer l'écran avec la clé branchée.

C'est ce qui a été fait. Les six écrans concernés appellent déjà la clé. Le jour
où Aïda la saisit dans l'admin, le texte apparaît sans toucher une ligne de
Swift et sans déployer. En attendant — et c'est la phrase que l'audit du 2026-12-07 a corrigée — le
traducteur rendait une **chaîne vide**, pas la clé. Conséquence : trois écrans
sont partis **muets**, et ça ne se voyait pas en développant. Le bouton des
licences était une bande vide que VoiceOver n'annonçait pas, l'écran des
licences s'ouvrait sans titre ni chapeau (donc une infraction à l'OFL
invisible), et l'encadré d'abonnement était une boîte vide.

Corrigé : **en DEBUG, une clé introuvable s'affiche telle quelle**, donc le trou
saute aux yeux là où on travaille. **En Release, la chaîne vide reste** : un
parent n'a rien à faire d'un identifiant technique. Dans les deux cas la clé est
relevée dans `missing`.

| Clé                    | Écran                                            | Texte français proposé                                                                                                                                       |
| ---------------------- | ------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `licences.menu`        | Réglages, la ligne qui mène aux licences         | Licences des polices                                                                                                                                         |
| `licences.title`       | L'écran des licences, son titre                  | Licences des polices                                                                                                                                         |
| `licences.intro`       | L'écran des licences, sous le titre              | Les polices de l'application sont publiées sous licence libre SIL Open Font License. Leur texte est reproduit ici, comme la licence l'exige.                 |
| `billing.ios.readOnly` | Abonnement, sous le statut                       | L'abonnement se gère depuis le site, sur un ordinateur ou le navigateur du téléphone. Cet écran montre où en est le vôtre.                                   |
| `staff.onWeb.title`    | Compte staff connecté dans l'application famille | Ce compte s'utilise sur le site                                                                                                                              |
| `staff.onWeb.body`     | Idem, sous le titre                              | L'administration d'Over'learn n'existe pas dans l'application. Connectez-vous sur le site avec ce compte ; l'application est faite pour les comptes parents. |

## Pourquoi ces textes-là, et ce qu'ils doivent dire

**Les trois clés de licences** répondent à une obligation, pas à un confort :
l'[ADR 0052](../adr/0052-licences-des-polices-pour-l-embarquement.md) a retenu
quatre polices sous SIL Open Font License, et cette licence demande que chaque
copie contienne son texte. Une application qui embarque les fichiers sans
l'écran est en infraction. L'intro doit donc **dire pourquoi l'écran existe**,
sans jargon juridique : un parent qui tombe dessus ne doit pas croire à une
erreur.

**`billing.ios.readOnly`** est la phrase la plus délicate des six. Elle doit
dire où l'abonnement se gère, **sans aucun lien cliquable, sans prix, et sans
inviter à acheter ailleurs** : la règle 3.1.1 de l'App Store interdit de
renvoyer vers un paiement extérieur pour un contenu utilisé dans
l'application. Dire « sur le site » est factuel et autorisé ; mettre un bouton,
une URL ou un prix ferait refuser la soumission. La phrase proposée ne nomme ni
montant ni bouton — c'est volontaire, et il faut que ça le reste. Les achats
dans l'application sont la phase I8.

**Les deux clés `staff.onWeb.*`** servent un cas rare mais sûr : Aïda ou un
membre du support se connecte un jour dans l'application famille avec son
compte staff. `account_state()` répond alors « ce compte n'est pas un parent »,
et l'écran doit le dire plutôt que d'afficher un espace parent vide. Le ton
compte : ce n'est pas une erreur de la personne.

## Ce qu'il reste à faire, et par qui

1. **Aïda** saisit les six clés dans l'admin (textes → `ui_strings`), en
   français. L'anglais peut attendre : la langue par défaut est `fr`, et une
   traduction manquante retombe sur le français.
2. Quelqu'un relance `pnpm i18n:pull`, qui régénère
   `packages/i18n/fallback.fr.json`, puis la copie iOS. Le fichier de repli est
   **généré**, jamais édité à la main.
3. Les trois écrans montrent alors leur texte, sans rien recompiler côté règles.

Aucune migration n'est nécessaire : `ui_strings` est une table de contenu, pas
de schéma. C'est exactement ce que la règle « rien qui exige un déploiement
pour corriger un texte » devait acheter.
