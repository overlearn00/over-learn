# Recette I4 — la lecture sur iOS, 9 décembre 2026

Les écrans de lecture joués **sur la base de Recette**, avec des **comptes
éphémères** créés et effacés par `scripts/recette-ios.sh`, sur une compilation
signée « Sign to Run Locally ».

- Appareil : simulateur `iPhone 17 Pro` (`C09D4DD3-9536-4DC8-9912-9FBFD9766E96`).
- Aucune écriture hors du compte éphémère : pas de migration, pas de `db push`,
  pas d'éditeur SQL, aucune écriture REST ou MCP (ADR 0064).
- Aucun identifiant vu, tapé, fabriqué ni conservé par la session : le mot de
  passe et le code parental sont tirés par le script et meurent avec le compte
  (ADR 0065).

| Compte | Identifiant                            | Enfant          | Ce qu'il a servi                                                          | Fin de vie                       |
| ------ | -------------------------------------- | --------------- | ------------------------------------------------------------------------- | -------------------------------- |
| A      | `571dba5f-bc0f-405c-9333-377b33303719` | Lina, CP        | la bibliothèque **vide**, et le mode enfant qui survit à la mort de l'app | effacé par le script, en cascade |
| B      | `6dcdad9f-f74a-4c9a-bc68-adca99eab2df` | Lina, Quatrième | la bibliothèque pleine, le lecteur, le progrès, le confort                | effacé par le script, en cascade |

**Pourquoi deux comptes.** Le contenu de lecture de démonstration de la Recette
est publié en **Quatrième** (un texte, une leçon) ; il n'y a rien en CP. Le
niveau d'un enfant ne se change que depuis l'espace parent, dont le code est
tiré au hasard et n'est connu de personne : il faut donc un second compte, et
non un second profil. Un troisième compte a été créé puis effacé sans servir
(`0ddebcaf-…`) : la génération du projet Xcode a échoué au premier lancement,
et le script a effacé le compte avant de rendre la main — ce qu'il doit faire.

## Lot (a) — le mode enfant survit-il à la mort de l'application ?

| Geste                                                                | Attendu                                                                   | Observé                                                                             |
| -------------------------------------------------------------------- | ------------------------------------------------------------------------- | ----------------------------------------------------------------------------------- |
| Entrer en mode enfant, puis `simctl terminate` + relancer            | l'app revient en **mode enfant**, chez le même enfant, sans espace parent | conforme : « Salut Lina / Niveau : CP » directement, aucune porte de code traversée |
| Demander « Sortir du mode enfant » après cette relance               | la porte du code parental, et elle seule                                  | conforme : « Code parental — cette partie est réservée à l'adulte. »                |
| Réinstaller l'application (nouveau binaire), sans vider le trousseau | le marqueur tient : l'enfant retrouve son écran                           | conforme                                                                            |

C'est le trou qu'Android avait trouvé pour lui-même (ADR 0072, amendement du
2026-12-09) ; sur iOS il était plus étroit — l'espace parent restait verrouillé
— mais réel. Il est fermé, et la décision est écrite dans
`docs/adr/0076-mode-enfant-survit-a-la-mort-de-l-app-ios.md`.

## Lot (b) — la lecture

| Geste                                      | Attendu                                                                 | Observé                                                                                                                                                                                  |
| ------------------------------------------ | ----------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| « Cours » pour un niveau sans contenu (CP) | une phrase, pas une page vide                                           | conforme : « Rien pour ton niveau, pour l'instant. Ça arrive. », les deux rangées de filtres restant visibles                                                                            |
| « Cours » en Quatrième                     | le texte et la leçon publiés, **et pas le brouillon**                   | conforme : « Les courses de la semaine » (Français · Texte thématique) et « Lire un pourcentage » (Mathématiques · Leçon) ; le texte en brouillon du jeu de démonstration n'apparaît pas |
| Ouvrir le texte                            | page 1 sur 3, découpée par la base                                      | conforme : « Page 1 sur 3 », les étiquettes, le titre, la barre d'outils                                                                                                                 |
| Revenir à la bibliothèque                  | le progrès est **écrit en base**, pas gardé en mémoire                  | conforme : la carte passe de « Pas encore commencé » à « **1 page lue sur 3** » après un aller-retour                                                                                    |
| « Page suivante »                          | page 2, et le texte de la page 2                                        | conforme : « Page 2 sur 3 », « Au rayon des conserves… »                                                                                                                                 |
| A+ puis « Police dys »                     | la taille et la police changent, et sont **enregistrées sur le profil** | conforme : après `terminate` + relance, le lecteur rouvre **en page 2**, agrandi, en police dys                                                                                          |

### Le défaut trouvé, et corrigé dans ce lot

Les paragraphes d'un texte d'Aïda sont séparés par `\n\n`. La rangée qui passe
à la ligne ne sait pas lire un retour chariot : posé comme un blanc ordinaire,
le saut s'étalait sur la fin de la ligne et les deux paragraphes se touchaient
(« longtemps.Au rayon des pâtes »), avec un vide d'une ligne et demie au milieu
de la page. Le montage d'écran ne le montrait pas : son texte de démonstration
n'avait qu'un paragraphe.

Corrigé : un blanc qui contient un retour chariot est désormais une **coupure**
(`ReadingWord.isBreak`), et `WrappingRow` ferme la ligne dessus. Vérifié sur le
texte de la Recette, trois paragraphes nets, puis remis dans le montage pour
que les captures le montrent.

### Ce qui n'est pas prouvé ici, et pourquoi

- **La voix.** `AVSpeechSynthesizer` parle dans le simulateur, mais une session
  pilotée ne l'entend pas : le bouton « Écouter » a été vu disponible (la voix
  française existe sur cette machine), pas écouté. Le surlignage du mot
  prononcé n'est donc pas prouvé non plus.
- **L'arabe (droite à gauche).** Il n'est pas une langue du produit : aucun
  écran ne permet de le constater. Seul est tenu qu'aucune constante physique
  n'est écrite dans la mise en page.
- **L'illustration d'une ressource.** Elle n'est pas affichée : elle demande la
  jointure `media` que le web pose en TypeScript, et la poser en Swift serait
  une quatrième règle écrite deux fois. Proposée en « PR H »
  (`docs/ios/logique-a-deplacer.md`).
- **« Passer aux questions » depuis la fin d'un texte.** Pas livré : ouvrir une
  série depuis le lecteur est le sujet d'I5.

### Une réserve, qui n'est pas un défaut de code

En police dys, les mots sont visiblement plus espacés qu'en Lexend. Ce n'est
pas la mise en page : le fichier `opendyslexic-400-latin.woff2` embarqué donne
à l'espace une chasse de **0,847 em**, contre **0,28 em** pour Lexend (mesuré
par Core Text sur les deux fichiers du dépôt). Le web emploie les mêmes
fichiers et affiche donc le même écart. À voir avec Aïda si une autre fonte dys
est préférée ; rien à corriger côté iOS.
