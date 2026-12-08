# Les six clés `ui_strings` que I2 demandait — semées depuis

**Phase :** I2 · **Écrit le :** 2026-12-03 · **Mis à jour le :** 2026-12-08 ·
**Pour :** Aïda (admin → textes)

> **ÉTAT : les six clés EXISTENT.** Elles ont été semées par la migration du
> 2026-12-07 et tirées dans les deux exemplaires du repli français ; les six
> écrans parlent. Ce qui reste à Aïda n'est plus de les créer mais de les
> **reformuler** dans l'admin si les textes proposés ci-dessous ne lui vont
> pas, et d'ajouter les icônes à `licences.intro`, qui ne parle que des
> polices.
>
> Le reste du document est conservé tel quel : il dit pourquoi ces textes-là, et
> c'est ce qu'il faut relire avant de les changer. Mais **rien ici ne manque
> plus** — un document périmé coûte plus cher qu'un document absent, parce
> qu'on le croit.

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
| `staff.onWeb.body`     | Idem, sous le titre                              | L'administration d'Over'Learn n'existe pas dans l'application. Connectez-vous sur le site avec ce compte ; l'application est faite pour les comptes parents. |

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

**Les six clés sont semées en brouillon** par la migration
`20261207200000_ui_strings_i2_parent_app.sql` (décision d'Ibrahima du
2026-12-07 : un écran muet ne pouvait pas attendre, l'un des trous étant une
infraction à l'OFL). Un `insert` simple, sans `on conflict` : si une clé existe
déjà, la migration échoue, et c'est voulu — cela signifierait qu'Aïda l'a
saisie, et c'est son texte qui compte.

1. **Aïda** relit et reformule les six textes depuis l'admin
   (textes → `ui_strings`), **sans migration et sans déploiement**. Deux
   contraintes survivent à toute reformulation, et elles sont écrites dans les
   commentaires de la migration : `billing.ios.readOnly` reste sans lien, sans
   prix et sans bouton (règle 3.1.1 de l'App Store), et les trois `licences.*`
   sont dues au titre de l'OFL (ADR 0052).
2. L'anglais peut attendre : la langue par défaut est `fr`, et une traduction
   manquante retombe sur le français. La migration ne pose aucune ligne `en`.
3. Après l'application de la migration en base, `pnpm i18n:pull` régénère
   `packages/i18n/fallback.fr.json` et la copie iOS. Le fichier de repli est
   **généré**, jamais édité à la main — et il ne peut pas être régénéré tant que
   la migration n'est pas appliquée au projet Supabase, puisque le script lit la
   base.

`ui_strings` reste une table de contenu : cette migration sème un brouillon, ce
n'est pas un déploiement qui corrige un texte. La règle « rien qui exige un
déploiement pour corriger un texte » vaut pour les corrections d'Aïda, et elles
passent toujours par l'admin.

---

## Une SEPTIÈME clé manque, trouvée le 2026-12-08 devant la Recette

**Ce n'est pas une clé absente de la base : c'est un écran écrit sans titre.** La
nuance décide du remède, donc elle est mesurée avant d'être écrite.

### L'écran, identifié et non deviné

Ibrahima s'est connecté à la Recette le 2026-12-08 à 03:12. L'authentification
a réussi ; l'écran SUIVANT a montré « Quelque chose n'a pas fonctionné »
(`error.generic`) surmontant un bouton « Continuer » **flottant sur une page
vide**.

C'est `RouteFailureView` (`apps/ios/Overlearn/Parent/ParentFlowView.swift`), et
l'identification tient à une mesure : `common.continue` n'est appelé qu'à **un
seul endroit de toute l'application**, le bouton « réessayer » de cette vue.

### Pourquoi la page est vide

| Ce qu'on pouvait croire                   | Ce que le code dit                      |
| ----------------------------------------- | --------------------------------------- |
| une clé `ui_strings` manque à l'exécution | non : aucune clé de titre n'est appelée |
| l'écran a échoué à charger son titre      | non : il n'y a rien à charger           |
| l'écran a été écrit **sans titre**        | **oui**                                 |

`RouteFailureView` est un `VStack` de trois éléments : le message d'erreur, le
bouton, et le diagnostic DEBUG. Pas de `PageScaffold`, donc **aucun titre**.
Les treize autres écrans du parcours parent passent tous par
`PageScaffold(titleKey:)`. Cette vue et `LoadingView` sont les deux exceptions,
et pour `LoadingView` c'est voulu — on ne titre pas une attente.

### Ce qui manque, et ce qui n'a PAS été fait

| Clé proposée          | Écran                                   | Texte                 |
| --------------------- | --------------------------------------- | --------------------- |
| `route.failure.title` | L'écran d'échec d'aiguillage, son titre | **à écrire par Aïda** |

**Le nom de la clé est une proposition, pas une décision** : il suit la
convention des clés existantes (`licences.title`, `staff.onWeb.title`), mais
nommer une clé engage l'admin et c'est à arbitrer.

**Rien n'a été branché, et c'est un écart assumé par rapport à la règle écrite
plus haut** (« livrer l'écran avec la clé branchée »). Raison : une clé absente
rend une **chaîne vide en Release**. Brancher `route.failure.title` aujourd'hui
laisserait donc l'écran exactement aussi vide qu'il l'est, tout en donnant
l'impression que le défaut est traité. Le brief d'Ibrahima dit qu'un build
Release ne doit **jamais** montrer un titre vide : brancher avant que le texte
existe irait contre ce qu'on vient de constater de nos yeux.

Ordre à tenir, donc : **Aïda écrit le texte, puis on branche la clé.** Pas
l'inverse.
