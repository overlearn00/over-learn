# ADR 0063 — Le code parental ne va pas au trousseau, et ne se remplit pas

- **Date** : 2026-12-08
- **État** : accepté
- **Portée** : iOS (`TokenField`), et la même règle à écrire pour Android

## Le constat

Recette I2 du 2026-12-08, constats C1 et C2 d'Ibrahima.

`TokenField` posait `.keyboardType`, `.textInputAutocapitalization` et
`.autocorrectionDisabled()` **sur la seule branche `TextField`** de son `if
isSecure`. Les **dix** champs de code parental de l'application sont
`isSecure: true` :

| écran               | champ                                                                |
| ------------------- | -------------------------------------------------------------------- |
| `PinGateView`       | `champ-code`                                                         |
| `ForgotPinView`     | `champ-nouveau-code`, `champ-code-confirmation`                      |
| `CreatePinView`     | `champ-code`, `champ-code-confirmation`                              |
| `ChangePinView`     | `champ-code-actuel`, `champ-nouveau-code`, `champ-code-confirmation` |
| `DeleteAccountCard` | `champ-code-suppression-compte`                                      |
| `ChildFormView`     | `champ-code-suppression`                                             |

Le `keyboard: .numberPad` écrit à chacun de ces dix sites d'appel était donc
**silencieusement jeté** : un clavier de lettres pour saisir quatre chiffres.

Et `textContentType` n'apparaissait **nulle part** dans l'application. Pour
iOS, un champ sécurisé sans type de contenu est un champ de mot de passe : le
système propose de l'**enregistrer** dans le trousseau, puis de le **remplir**
d'un seul geste la fois suivante. Appliqué au code parental, cela annule le
verrou — l'enfant qui tient le téléphone de son parent n'a plus qu'à toucher la
suggestion au-dessus du clavier. Le code n'est plus « ce que l'enfant n'a
pas » (ADR 0050).

## La décision

1. Les quatre réglages de saisie sont posés **sur le `Group`**, donc sur les
   deux branches. Il n'y a plus de branche à oublier.

2. `TokenField` porte un paramètre `remplissage: TokenFieldFill`, dont le
   **défaut est `aucun`** : un champ ajouté sans y penser ne proposera rien.
   Les trois autres valeurs sont des opt-in, écrits au site d'appel.

3. `TokenFieldFill.aucun` rend un **type de contenu vide**,
   `UITextContentType(rawValue: "")`.

## Pourquoi un type vide, et pas une valeur nommée

iOS n'a pas de valeur « ce champ n'est rien ». Ce qu'il a, c'est une règle : le
remplissage de mot de passe n'est proposé que sur un champ sécurisé dont le
type de contenu est **absent ou lié au mot de passe**. Un type **présent mais
vide** sort donc le champ de cette famille sans l'inscrire dans une autre.

Les autres valeurs ont été écartées, et il faut écrire pourquoi — parce que
quelqu'un essaiera de « corriger » ceci un jour :

- **`.oneTimeCode`** enlève bien la proposition d'enregistrement, mais la
  **remplace par un autre remplissage** : iOS allume la barre « Depuis
  Messages » au-dessus du clavier et tente de recopier dans le champ le dernier
  code arrivé par SMS. Le code parental n'arrive par aucun SMS. Le parent se
  verrait proposer un code étranger à portée de doigt, et la consigne « aucun
  remplissage automatique » serait tenue à moitié. **C'est le piège de ce
  sujet** : la valeur qui a l'air faite pour un code à chiffres est celle qui
  rouvre la porte.
- **`.password` / `.newPassword`** aggravent : elles déclarent explicitement un
  mot de passe, donc l'enregistrement ET la suggestion de mot de passe fort.
- **Un type sans rapport** (`.name`, `.nickname`) déclenche les suggestions de
  contacts, soit un remplissage de plus.
- **Changer de composant** (un champ par chiffre, à la manière des codes à
  usage unique) aurait coûté un écran neuf pour les dix champs, et n'était pas
  nécessaire : le type vide obtient les trois effets demandés.

## Ce que la décision ne fait pas

Elle **ne retire pas** le remplissage là où il sert. Les trois champs de mot de
passe du compte (`SignInView`, et les deux de `SettingsView`) sont déclarés
`motDePasseExistant` / `nouveauMotDePasse`, et l'adresse `adresse` : un parent
qui laisse son gestionnaire travailler en choisit un plus solide. La
distinction est entre **le mot de passe du parent**, que le trousseau a le
droit de tenir, et **le code parental**, dont l'enfant est à côté.

## Conséquences

- Chaque nouveau champ hérite du défaut sûr sans qu'on y pense.
- Le choix de capitalisation descend au site d'appel (`capitalisation`), ce qui
  règle aussi le constat C8 : « Prénom » met la majuscule, l'adresse et les
  codes non.
- À porter tel quel sur Android : `inputType` et `autofillHints` posent le même
  piège, et `AUTOFILL_HINT_SMS_OTP` est l'équivalent exact de `.oneTimeCode`.

## La preuve, et ce qu'elle ne couvre pas encore

La consigne était une **observation**, pas un raisonnement. Elle n'est tenue
qu'à moitié, et il faut l'écrire plutôt que de laisser croire le contraire.

Ce que les captures montrent (`docs/screens/ios/i2-lot2/`) : l'écran du code
parental tel qu'il est rendu, sans bannière d'enregistrement.

Ce qu'elles ne montrent **pas** : le pavé numérique lui-même, ni l'absence de
rangée de remplissage au-dessus. Sur cette machine, le simulateur piloté par
`xcodebuild` croit qu'un clavier matériel est branché, donc iOS ne dessine
aucun clavier logiciel. Le débrancher demandait `Simulator.app`, qui n'existe
plus dans Xcode 27 — l'application du simulateur y est remplacée par
`DeviceHub`, qui ne lit pas `ConnectHardwareKeyboard`. Le relevé
`c1-c2-releve-du-clavier.txt` le dit en toutes lettres et porte « OBSERVATION
NON FAITE », pour qu'un résultat vide ne passe jamais pour un résultat propre.

Deux choses tiennent la place en attendant :

- **Le geste 3 de `docs/ios/i2-seconde-recette.md`**, fait par Ibrahima sur un
  simulateur qu'il pilote ou sur son téléphone. C'est là que l'observation se
  fera.
- **Une barrière dans le test**, posée pour durer :
  `testCaptureC1C2ClavierDuCodeSansRemplissage` relève les touches du clavier
  et **échoue** si l'une d'elles s'appelle « Mots de passe », « Passwords »,
  « Depuis Messages », « From Messages » ou « AutoFill ». Aujourd'hui la liste
  est vide, donc l'assertion ne prouve rien ; le jour où ce test tourne là où
  un pavé se dessine, elle devient la preuve, sans relecture humaine.
