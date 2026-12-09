# Recette I2 — app iOS contre Supabase Recette (2026-12-08)

Parcours complet du brief I2, point 1 : **vrai backend d'abord**. Rien ici ne
vient d'un faux client (`-OLFakeBackend`) ni d'un test unitaire : chaque ligne
est un écran vu dans le simulateur, branché sur le projet Supabase de Recette
`rpqlcqtzoeqyaajoxlrz`.

- **Appareil** : iPhone 17 Pro, simulateur `C09D4DD3-9536-4DC8-9912-9FBFD9766E96`.
- **Compte de test** : `ios.recette@test.overlearn.fr`, créé par Ibrahima, qui a
  saisi le mot de passe lui-même (règle de `apps/ios/Config/Local.xcconfig`).
- **Code parental de test** : 4916 (valeur jetable, générée pour cette recette).
- **Enfant de test** : « QA Lina ».
- **Captures** : `docs/screens/recette-i2-ios/`.

---

## 0. Le défaut qui bloquait la recette depuis le 2026-12-07

La recette était impossible : toute action parent échouait **juste après une
connexion qui, elle, avait réussi**. Cause mesurée, pas déduite :

```
securityd: Overlearn[24369] copy_matching Error Code=-34018
"Client has neither application-identifier nor keychain-access-groups entitlements"
```

La cible `Overlearn` n'avait **aucun droit** (`adhoc, linker-signed`,
`TeamIdentifier=not set`). `securityd` refusait donc tout accès au trousseau ;
`supabase-swift` ne pouvait ni écrire ni relire la session ; `client.session`
levait ; `accessToken()` rendait `nil` ; `ParentGateway.authorised()` refusait
avec la clé générique. Deux comptes, deux lancements, la même ligne unique à
chaque fois (03:26:52 et 04:00:46).

Ce n'était **jamais** la ligne `parents` ni le déclencheur `on_auth_user_created`,
les deux pistes suivies jusque-là.

**Dégât collatéral à retenir** : les trois drapeaux d'appareil de l'ADR 0050
(`activeChild`, `parentUnlocked`, `childLock`) vivent eux aussi dans le trousseau.
Ils étaient donc silencieusement morts. **Toute recette du verrou parental menée
sur une build antérieure ne prouvait rien.**

Correctif (commit `f2dc6bf`) : `apps/ios/Overlearn/Overlearn.entitlements` +
`CODE_SIGN_ENTITLEMENTS` dans `project.yml`, `.xcodeproj` régénéré. Après
correction : **0** erreur `-34018`, **0** refus au journal de diagnostic.

> J'ai cassé l'app installée en chemin, en la resignant à la main avant d'aller
> au `project.yml`. Il n'y avait pas de copie dans DerivedData pour revenir en
> arrière : j'ai reconstruit depuis les sources. Le bricolage du binaire était
> une erreur de méthode, pas un raccourci.

---

## 1. Le parcours, étape par étape

| #   | Étape                                                                          | Verdict                             | Capture          |
| --- | ------------------------------------------------------------------------------ | ----------------------------------- | ---------------- |
| 1   | Connexion (mot de passe saisi par Ibrahima)                                    | ✅                                  | —                |
| 2   | Consentement CGU + confidentialité (`cgu-2026-01` / `confidentialite-2026-01`) | ✅                                  | `01`             |
| 3   | Création du code parental                                                      | ✅ masqué, 4 points                 | `02`             |
| 4   | Création de l'enfant « QA Lina », niveau CP                                    | ✅                                  | `03`             |
| 5   | « Qui joue ? »                                                                 | ✅                                  | `04`             |
| 6   | Modification du profil : CP → CM1 → CM2                                        | ✅                                  | —                |
| 7   | Passage en mode enfant, verrou engagé                                          | ✅                                  | —                |
| 8   | Retour « Espace parent » : **le code est redemandé**                           | ✅                                  | `06`             |
| 9   | Suppression d'enfant, mauvais code `1111` → « Code incorrect. »                | ✅ garde-fou serveur                | `07`             |
| 10  | Suppression d'enfant, bon code                                                 | ⚠️ réussie **au deuxième essai**    | —                |
| 11  | Suppression du compte jetable                                                  | ⛔ **non menée à terme** — voir § 3 | `09`, `10`, `11` |
| 12  | Relance de l'app, session survivante                                           | ✅ le correctif trousseau tient     | —                |
| 13  | « Me reconnecter maintenant »                                                  | ⛔ **sans effet visible** — voir C0 | —                |

**Le point 8 est le résultat important de cette recette.** C'est la première
fois que le verrou parental de l'ADR 0050 est vérifié de bout en bout sur un
vrai backend, avec la phrase exacte de l'ADR à l'écran :

> « Le code est redemandé régulièrement, pour qu'un appareil posé sur la table
> redevienne fermé. »

L'écran de suppression de compte est, par ailleurs, bien conçu : **trois
garde-fous** (interrupteur « Je comprends que la suppression est définitive » +
mot SUPPRIMER tapé + code parental) puis une **quatrième** confirmation système.

---

## 2. Les douze constats

### Grave

**C0 — « Me reconnecter maintenant » ferme la session sans que l'écran bouge.**
Le bouton est la seule sortie offerte au parent quand la base exige une
connexion fraîche (C6). Touché : **rien ne change à l'écran**. Ni message, ni
écran de connexion, ni retour. L'espace parent reste affiché comme si de rien
n'était.

La session, elle, **est bel et bien fermée** : relancer l'app ouvre sur
« Se connecter ». L'app était donc **déconnectée côté serveur et connectée côté
écran** — et toute action suivante échouerait sans que le parent comprenne.

_Cause exacte_, `ParentStore.swift:577` :

```swift
public func signOutForFreshLogin() async {
    try? await auth.signOut()
    flags.clearAll()
}
```

L'appel va **directement à la passerelle**, en contournant `AccountSession`.
Or c'est `AccountSession.signOut()` (`AccountSession.swift:64`) qui pose
`state = .signedOut`, et c'est cet état que l'app observe pour afficher l'écran
de connexion. Le `try?` avale en plus l'échec éventuel.

Conséquence pratique : **le parcours de suppression de compte n'a aucune
sortie praticable**. La base refuse (OL004), le message est hors de vue (C6),
et le seul bouton qui pourrait débloquer ne montre rien (C0). Relancer l'app
est la seule issue — et personne n'a appris ce geste.

Les deux boutons concernés sont `SettingsViews.swift:290` et
`PinGateView.swift:189`.

**C1 — Le clavier numérique n'arrive jamais sur les champs de code.**
Les quatre champs de code parental (création, déverrouillage, suppression
d'enfant, suppression de compte) ouvrent le clavier **alphabétique AZERTY**,
alors que l'écran annonce « Quatre à six chiffres ».

_Cause exacte_, `apps/ios/Overlearn/Components.swift:85-93` : dans `TokenField`,
`.keyboardType(keyboard)` n'est posé que sur la branche `TextField`. Les champs
de code sont `isSecure: true`, donc branche `SecureField` — le paramètre
`keyboard: .numberPad` écrit au site d'appel est **silencieusement jeté**.
`.autocorrectionDisabled()` subit le même sort.

**C2 — iOS propose d'enregistrer le code parental dans le trousseau.**
Le système offre « Enregistrer le mot de passe ? » sur le champ de code. S'il
est enregistré, le remplissage automatique le propose : **l'enfant touche le
champ, accepte la suggestion, et le verrou n'existe plus.**

_Cause exacte_ : `textContentType` n'apparaît **nulle part** dans l'app iOS
(0 occurrence). Un `SecureField` sans `textContentType` est traité par iOS
comme un champ de mot de passe ordinaire. Capture `08`.

**C3 — Un parent sans enfant ne peut plus rien faire, pas même supprimer son
compte.** Après suppression du dernier enfant, l'app route vers « Ajouter un
premier enfant » : pas de retour, pas de Réglages, pas de déconnexion, pas de
suppression de compte. Pour effacer les données de son enfant **puis** son
compte, un parent doit d'abord **recréer un enfant fictif**. C'est contraire à
l'esprit du droit à l'effacement. Capture `12`.

_Cause exacte_, `ParentRoute.init` (`ParentRoute.swift:38-50`) : la règle est
`children_count == 0 → firstChild`. Elle ne distingue pas « n'a jamais eu
d'enfant » de « en a supprimé tous ». **C'est une rupture de parité, pas une
règle partagée** : sur le web, `/bienvenue/enfant` est rendu dans `Shell` avec
`signedIn`, et la barre du haut (`top-bar.tsx:59`) pointe vers `/espace-parent`.
Le web laisse sortir ; iOS non.

### Gênant

**C4 — L'anneau Maths est plein indigo alors que les trois matières affichent
« Pas encore commencé ».** Capture `05`. Le défaut est dans
`packages/design-tokens/tokens.json:571` :
`subject.c.track-bg` pointe sur `{semantic.color.surface.inverse}` — **une
surface, pas une piste**, là où `subject.a` et `subject.b` pointent sur
`track.bg` et `track.bg-alt`.
➜ Il manque une **troisième teinte de piste**, qui n'existe pas dans la charte
v2. **Décision d'Aïda** : je n'invente pas de couleur (règle du `CLAUDE.md`).

#### Corrigé le 2026-12-08, et sans inventer de couleur

Ce qui a été **mesuré** avant de choisir, parce que la sortie dépendait des
chiffres. L'or `#F4C95D` était le remplissage de la troisième matière ; pour
rester le remplissage sur une piste CLAIRE, il devait atteindre 3:1, le seuil
d'un graphique non textuel (WCAG 1.4.11) :

| Remplissage envisagé              | Sur la piste             | Contraste  | Verdict          |
| --------------------------------- | ------------------------ | ---------- | ---------------- |
| or `#F4C95D`                      | `track.bg` `#D9D2C4`     | **1,05:1** | très insuffisant |
| or `#F4C95D`                      | `track.bg-alt` `#E6DDEC` | **1,19:1** | très insuffisant |
| indigo `#2E3457` (= `track.fill`) | `track.bg` `#D9D2C4`     | **8,00:1** | conforme         |
| lilas `#8B6F9E`                   | `track.bg` `#D9D2C4`     | **2,87:1** | insuffisant      |
| indigo `#2E3457`                  | `track.bg-alt` `#E6DDEC` | **9,12:1** | conforme         |

La palette ne contient que **deux** pistes claires. L'or n'en habille aucune :
il ne peut donc pas rester le remplissage de la troisième matière. La paire
`track.bg-alt` + `track.fill` (9,12:1) donnerait bien une troisième combinaison
distincte, mais elle croise deux paires qu'Aïda n'a jamais dessinées ensemble —
et comme **le nom de la matière est écrit sous chaque anneau**, la teinte ne
porte aucune information. Elle ne vaut donc pas une décision de charte prise
sans Aïda.

`subject.c` reprend donc la paire de `subject.a` : les anneaux tournent sur
**deux** teintes et non trois. Une troisième teinte claire reste une décision
d'Aïda.

**Le thème sombre avait le même défaut de nature, et il se voyait moins.**
`subject.c.track-bg` y valait `surface.inverse` = `#1D2140`, soit **1,02:1 sur
la carte `#232049`** : une piste rigoureusement invisible. Un sujet jamais
commencé ne montrait donc rien du tout en sombre — pas un anneau plein, un
anneau absent. Les deux thèmes sont corrigés par le même changement de jeton
(sombre : `track.fill` `#B9C0E0` sur `track.bg` `#3A3660` = **6,22:1**).

#### « 0 % » et « pas encore commencé » se distinguent-ils ?

**Non, et les deux plateformes se comportent exactement pareil** — ce qui est
la bonne nouvelle de la mesure.

|                    | web (`progress-ring.tsx`)               | iOS (`ChildCards.swift`)                            |
| ------------------ | --------------------------------------- | --------------------------------------------------- |
| rien commencé      | `ratio = total > 0 ? … : 0` → aucun arc | `guard attempted > 0 else { return 0 }` → aucun arc |
| commencé, 0 trouvé | `ratio = 0` → aucun arc                 | `ratio = 0` → aucun arc                             |

Les deux états donnent **le même dessin** : piste nue, aucun arc. C'est
défendable, et c'est même la règle que les deux composants écrivent noir sur
blanc : « l'anneau ne porte jamais l'information seul » — la phrase sous
l'anneau (« 3 bonnes réponses sur 5 » ou « Pas encore commencé ») est ce qui
distingue, et elle est lue par les lecteurs d'écran comme par les yeux.

**Une divergence subsiste, et elle est dans la PHRASE, pas dans l'anneau.**
Quand `child_metrics` rend une ligne dont `attempted` vaut 0 — cas atteignable :
un enfant qui ouvre un exercice et abandonne chaque question, `attempted =
count(*) filter (where q.answered)` —, iOS écrit « Pas encore commencé » (`guard
let row, row.attempted > 0`) et le web écrit « 0 bonne réponse sur 0 » (`row ?
t('progress.ratio', …)`). Le web est le moins juste des deux. **Rien n'a été
changé ici** : c'est hors de C4, le brief demandait de mesurer et de dire, et
toucher au texte du web dans une PR iOS mélangerait deux sujets. À reprendre
côté web en alignant la condition sur celle d'iOS.

**C5 — La bannière verte ne s'efface jamais.** « Profil enregistré. » est resté
affiché à travers 4 écrans et plusieurs minutes — on la voit encore sur la
capture `11`, prise ~12 minutes après l'enregistrement.

_Cause exacte_, `ParentStore.swift` : `noticeKey` est **assigné** en 6 endroits
(lignes 304, 359, 383, 400, 431, 488, 505) et **jamais remis à `nil`**.
`errorKey`, lui, est bien nettoyé à chaque appel (ligne 607).

**C6 — Le refus serveur s'affiche hors du champ de vision.** Au bout du parcours
de suppression de compte, la base a refusé avec OL004 :

```
2026-12-08 04:26:44.446 E Overlearn[33029] [fr.overlearn.diagnostic:requetes]
ÉCHEC rpcValue(_:_:as:) code=OL004
message=Reconnexion requise : cette action demande une connexion de moins de 300 secondes.
```

À l'écran : **rien**. La bannière existe pourtant — « Par sécurité,
reconnectez-vous pour faire cette action. » — mais `StatusMessage` est posée en
**haut** de `SettingsView` (`SettingsViews.swift:42`), tandis que le bouton de
suppression est **tout en bas** : deux écrans de défilement plus loin. Captures
`10` puis `11`.

> Correction d'une lecture que j'ai d'abord faite : le message **n'est pas
> avalé**, il est hors de vue. Il manque un défilement vers l'erreur (ou une
> bannière locale à la carte), pas un message.

**C7 — Une suppression d'enfant a échoué en silence.** Mêmes gestes, même code,
aucun message, aucune mise à jour de la liste ; seul le deuxième essai a
fonctionné. Les vues enfants posent leur `StatusMessage` au même endroit
(`ChildrenViews.swift:30`), donc **C6 est l'explication la plus probable** — mais
je ne l'ai pas prouvé, et je ne le présente pas comme établi.

**C8 — « Prénom » ne met pas la majuscule.** J'ai dû taper la capitale moi-même.
_Cause exacte_ : `.textInputAutocapitalization(.never)` est posé dans
`TokenField` (`Components.swift:91`) pour **tous** les `TextField`, sans
possibilité de surcharge au site d'appel. Capture `03`.

### À trancher

**C9 — « Pour confirmer, saisissez SUPPRIMER » demande d'écrire un mot en
capitales**, contre les règles dys de la charte. Le texte vit dans `ui_strings`,
donc la barrière CI `lisibilite-dys` ne le voit pas. **Décision d'Aïda.**

**C10 — Apostrophe droite dans l'alerte système.** La carte écrit « C'est
définitif. » (U+2019), l'alerte « C'est définitif. » (U+0027) — captures `09` et
`10`. Deux clés, deux conventions. Cosmétique, mais c'est la même phrase.

**C11 — Constat retiré.** J'avais noté une entrée dans l'Espace parent sans code.
C'était légitime : déverrouillage frais consécutif à la création du code. Prouvé
par le cycle mode enfant → code redemandé qui a suivi.

---

## 3. Ce que je n'ai pas livré, et pourquoi

**La suppression du compte jetable n'a pas abouti.** Les quatre garde-fous ont
été franchis ; la base a refusé avec **OL004 : connexion de moins de 300
secondes exigée**. Reprendre demande de toucher « Me reconnecter maintenant »
puis de **saisir le mot de passe**.

Deuxième essai, après relance de l'app : le bouton « Me reconnecter
maintenant » **a bien fermé la session, sans rien montrer** (C0). L'app a été
relancée, et elle a ouvert sur « Se connecter ».

**Troisième essai, 2026-12-08 à 5:18, après qu'Ibrahima a saisi son mot de
passe lui-même : la suppression n'est toujours pas partie**, pour une raison
nouvelle et non élucidée. Voici la trace, sans interprétation :

```
05:18:50  SecItemAdd      ← connexion réussie, session écrite au trousseau
05:19:39  Delete/Add ×2, Delete   ← validation du code parental, drapeaux posés
05:21:43  SecItemDelete ×4, AUCUN Add   ← quelque chose efface le trousseau
05:22:11  REFUS authorised() raison=aucun jeton d'accès (session absente)
```

Relance de l'app : elle ouvre sur « Se connecter ». **La session avait donc
réellement disparu**, trois minutes après avoir été écrite, sans qu'aucun
geste de déconnexion ait été fait entre-temps — je saisissais le code parental.

**Ce qui est établi** : aucune erreur `-34018` sur toute la séquence. Le
correctif du trousseau (`f2dc6bf`) tient ; ce n'est pas une rechute.

**Ce que je ne sais pas, et que je n'invente pas** : ce qui a provoqué les
quatre `SecItemDelete` de 5:21:43. L'instrumentation `DiagnosticLog` ne couvre
que `ParentGateway` et `ParentStore` — donc l'APRÈS-connexion. Elle ne voit ni
`AccountSession`, ni `AuthGateway`, ni l'écriture de session de
`supabase-swift`. **Tant qu'elle ne les couvre pas, toute cause avancée ici
serait une hypothèse déguisée en mesure.**

Le prochain pas utile est donc un lot en soi : étendre `DiagnosticLog` à
`AccountSession.signIn()`, `AuthGateway` et au cycle de vie de la session,
puis rejouer cette séquence. Ce n'est pas un bricolage de fin de nuit.

Je m'arrête là. Règle écrite d'Ibrahima, dans `apps/ios/Config/Local.xcconfig` :

> « Aucun agent ne tape de mot de passe : la connexion réelle s'arrête à l'écran
> de saisie, et Ibrahima tape lui-même. »

Ce qui est donc **vérifié** : les quatre garde-fous du client, et le refus
OL004 de la base (le garde-fou serveur fonctionne).
Ce qui **reste à vérifier** : que `delete_account` efface bien tout en cascade.
Il faut une reconnexion d'Ibrahima, puis trente secondes de parcours.

**Le compte `ios.recette@test.overlearn.fr` existe donc toujours sur Recette**,
avec un enfant « QA » de niveau CP créé pour sortir du piège décrit en C3.

---

## 4. Ce que ces constats ont en commun

C1, C2 et C8 ont **un seul fichier** pour cause : `TokenField`, dans
`apps/ios/Overlearn/Components.swift`. Trois défauts visibles à l'écran, une
quarantaine de lignes. C6 et probablement C7 ont une seule cause : la bannière
d'état est en haut d'une page longue. C5 et C0 sont, chacun, **une ligne
manquante** — un `noticeKey = nil`, un `state = .signedOut`.

Autrement dit : beaucoup de ce qui se voit se corrige à peu d'endroits.

Un dernier point, moins visible et plus important : **C0, C6 et C7 se
renforcent l'un l'autre.** Pris séparément, chacun est une gêne. Ensemble, ils
ferment le parcours que la règle 5.1.1(v) de l'App Store exige d'offrir — la
base refuse, le refus est hors de vue, et le bouton de secours ne montre rien.
Aucun des trois tests existants ne pouvait l'attraper : chacun vérifie une
pièce, et le défaut n'est que dans leur assemblage.

---

## 5. Nettoyage

- Simulateur `C09D4DD3-…` : **arrêté**.
- `DerivedData` du scratchpad (395 Mo) : **supprimé**.
- Mot de passe de test en clair
  (`…/scratchpad/mot-de-passe-compte-test.txt`, chmod 600) : **supprimé**.
- Vignettes et planches-contacts du scratchpad : supprimées.
- Conservé volontairement : les 12 captures de `docs/screens/recette-i2-ios/`,
  citées comme preuves ci-dessus.
