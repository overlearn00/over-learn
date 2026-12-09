# Brief A9 — Android : « Relire le texte » pendant une série

> **Ce brief est rédigé par Claude**, pas par Ibrahima. Il découle du relevé de
> parité `docs/android/parite-avec-ios.md` § 3, écrit par le lot A6. Aucune
> phrase de ce fichier n'est une consigne recopiée d'Ibrahima.

## Le manque, et pourquoi il compte

Le web et iOS posent le lien `practice.reread` partout où une question de
compréhension porte un texte. Sur Android, **un enfant qui ne se souvient plus
du passage ne peut pas y retourner sans abandonner sa série**.

La raison pour laquelle ce lien existe est écrite dans `PracticeView.swift`, et
elle vaut d'être relue avant de coder :

> L'exercice du jour peut poser la question d'un texte que l'enfant n'a pas
> ouvert, et répondre sans l'avoir lu n'est pas un exercice, c'est une
> devinette.

Ce n'est donc pas un confort. C'est ce qui sépare un exercice d'un tirage au
sort.

## Le périmètre

**Ce que tu possèdes** : `apps/android/app/src/main/kotlin/fr/overlearn/app/ui/enfant/`,
surtout `SerieEcran.kt`, `SerieViewModel.kt` et la navigation de `ModeEnfant.kt`.

**Ce que tu ne touches pas** : la base (aucune migration), le web, iOS, le lot
A8 s'il tourne en même temps (il possède `LecteurEcran.kt` et
`LectureViewModel.kt` — si vous devez tous deux y toucher, écris-lui
directement et garde ton changement minimal).

## La règle de comportement, qui est la partie difficile

iOS l'a résolue ainsi, et c'est la bonne forme :

- **Le lecteur se pose DEVANT la série, qui ne bouge pas.** L'état de la série
  vit dans son dépôt ; ouvrir le texte ne l'abandonne pas, ne la relance pas, ne
  perd pas la réponse en cours.
- **L'action principale du lecteur devient « Revenir aux questions »**, pas
  « Fermer ». L'enfant doit savoir où il revient.
- **Le lien n'apparaît que si la question porte un texte** (`textSlug` non vide
  côté iOS). Une question de reformulation n'en a pas : afficher un lien mort
  serait pire que rien.
- **Il apparaît aux deux endroits** : sur la question, et sur le retour qui la
  règle — parce qu'on relit aussi bien avant de répondre qu'après s'être trompé.
- **Il est désactivé pendant un envoi en cours**, comme les autres actions.

Cas à traiter explicitement, qu'iOS a déjà rencontré : **un texte dépublié
depuis que la série a commencé**. L'écran doit alors dire pourquoi, avec le
chemin de retour — pas une page blanche, pas une erreur générique.

## Ce qui doit marcher à la fin

- Depuis une question de compréhension rattachée à un texte, « Relire le
  texte » ouvre le texte paginé.
- Revenir ramène à **la même question, avec la même réponse cochée**.
- Aucune question supplémentaire n'a été consommée, aucun compteur n'a bougé.
- Une question sans texte n'affiche pas le lien.

La clé `practice.reread` (« Relire le texte ») **existe en base**. Aucune
migration, aucun texte nouveau.

## Les règles du projet qui s'appliquent ici

- **Aucun texte d'interface dans le code** : tout vient de `ui_strings`.
- **Aucune couleur en dur, aucun `px` arbitraire.** Le lien de relecture est une
  action **secondaire** : le corail habille le bouton qui fait avancer — ici,
  « Valider » — et lui seul. Un second aplat d'accent sur cet écran serait une
  régression de la passe A6.
- **Aucune logique métier côté client.** Tu ne recalcules ni l'avancement, ni le
  droit d'accès, ni ce qui compte comme réponse.
- **Cibles tactiles ≥ 44 px**, portées par les tokens.

## La preuve attendue

Captures **en clair et en sombre** de : la question avec le lien, le texte
ouvert depuis la série, le retour sur la même question avec la réponse
conservée, et une question sans texte (donc sans lien).

Un test instrumenté qui **prouve la conservation** : répondre à moitié, ouvrir
le texte, revenir, et vérifier que la réponse cochée est toujours là. C'est le
seul moyen de montrer que le lecteur se pose devant la série au lieu de la
remplacer.

Le parcours de recette refuse déjà deux captures identiques à l'octet et
compare le poids des jumelles clair/sombre. Si ton écran revient au même état
visuel, c'est que le parcours n'a pas fait ce qu'il croit : **une capture
beaucoup plus légère que sa jumelle est une capture prise trop tôt**, et deux
captures identiques sont presque toujours un geste qui n'a rien déplacé.

## Trois leçons de la soirée du 2026-12-09

1. **Une commande qui attend n'est pas une commande qui mesure** — ADR 0078.
2. **Un relevé de machine périme en minutes** quand la machine est partagée.
3. **Une barrière qui ne peut pas échouer ne prouve rien** : fais échouer
   exprès tout contrôle que tu ajoutes, avant de l'annoncer.

## La machine

Mac de 16 Go partagé avec un autre projet qui compile du natif. **Sous 30 Go
libres (`df -h /System/Volumes/Data`), ne démarre pas** : dis-le. Un seul
émulateur à la fois ; si un appareil tourne, **lis son propriétaire**
(`lsof -a -p <pid> -d cwd`) plutôt que de le deviner, et ne tue jamais celui
d'un autre projet. À la fin : émulateur éteint, `./gradlew --stop`.

## Comment finir

Une PR, titre en anglais, portée courte. Le corps dit **ce qui est livré et ce
qui ne l'est pas, avec la raison**.
