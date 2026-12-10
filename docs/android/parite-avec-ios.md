# Android et iOS, écran par écran

Comparaison faite au lot A6, le 2026-12-09, sur l'arbre `f660437` (A5 fusionné).

**Comment elle est faite** : pas à l'œil sur des captures, mais sur les **clés
d'interface** que chaque client affiche. Une clé `ui_strings` employée d'un côté
et pas de l'autre est un écart vérifiable, et il n'y en a pas d'autre : les deux
clients lisent la même base, les mêmes fonctions et les mêmes tokens.

```
clés iOS : 134   ·   clés Android : 146   ·   présentes sur iOS seul : 30
```

Les trente écarts sont classés ci-dessous. Aucun n'est laissé sans verdict :
**défaut corrigé**, **décision écrite**, ou **manque à combler, et quand**.

## 1. Défauts corrigés dans ce lot

| écart                                       | ce qu'il faisait                                                            | corrigé par                                                 |
| ------------------------------------------- | --------------------------------------------------------------------------- | ----------------------------------------------------------- |
| les réponses de QCM se touchaient           | deux cibles collées dès qu'un libellé passe à la ligne ; mesuré à 0 dp      | des cartes espacées, comme `AnswerCards` sur iOS            |
| la barre d'état suivait le téléphone        | icônes sombres sur fond sombre quand le thème de l'app différait du système | `isAppearanceLightStatusBars` suit le thème de l'app        |
| « Reprendre » était dans l'onglet « Cours » | la même ressource s'affichait deux fois sur un écran                        | la bande est sur l'accueil, comme `ChildHomeView` et le web |
| les barres d'avancement étaient corail      | deux accents sur le même écran                                              | les tokens `track.bg` / `track.fill`, ceux du web et d'iOS  |

## 2. Décisions écrites — l'écart est voulu

| écart                                                                                                                             | décision                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| --------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| iOS dessine sa propre marque de réponse ; Android garde un `RadioButton`                                                          | le contrôle de la plateforme est annoncé par TalkBack sans qu'on le lui apprenne, et l'enfant le reconnaît du reste de son téléphone. Rien de ce qui part à la base ne change.                                                                                                                                                                                                                                                                                                                                                                                                    |
| ~~`speech.listen`, `speech.stop`, `speech.unavailable`, et le réglage `speech.rate`~~ — **écart clos par le lot A8 (2026-12-10)** | Cet écart n'en est plus un. Android avait cette ligne parce qu'il n'avait pas de voix : aucun `TextToSpeech` dans le module, `onMot` sur une lambda vide, et le réglage de vitesse masqué — régler la vitesse d'une voix qui ne parle pas fait croire à une application cassée. A8 a posé la voix du téléphone, le surlignage sur la progression du moteur, l'appui sur un mot, et le réglage de vitesse est revenu. `speech.unavailable` sert désormais à ce qu'elle nomme : un appareil sans moteur dans la langue d'affichage n'affiche ni le bouton, ni le réglage. Voir § 3. |
| `common.continue`, `common.passwordHint`, `onboarding.pin.submit`, `pin.change.submit`, `settings.password.submit`                | même geste, autre mot : Android réemploie `common.save` et `common.next` là où iOS a une clé par écran. Aucune phrase ne manque à l'écran.                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| `error.OL002`, `error.OL004`                                                                                                      | ces codes ne remontent pas aux écrans Android : le chemin qui les produit sur iOS (reprise d'un achat) n'existe pas encore ici. Ils reviendront avec l'abonnement.                                                                                                                                                                                                                                                                                                                                                                                                                |
| `nav.childMode`, `avatar.menu`, `badges.menu`                                                                                     | des entrées de menu d'iOS ; Android mène aux mêmes écrans par des cartes nommées autrement (`child.menu.progress`, `courses.title`).                                                                                                                                                                                                                                                                                                                                                                                                                                              |

## 3. Manques réels — à combler, hors du périmètre d'A6

A6 est une passe de design : **elle n'ajoute aucune fonction** (brief du lot).
Ces trois manques en sont, et chacun mérite son propre lot.

**État au 2026-12-10** : le premier est comblé (lot A8), les deux autres
attendent. Les sections closes restent écrites plutôt qu'effacées — savoir ce
qui manquait, et par quoi cela a été comblé, est ce qui permet de relire une
décision six mois plus tard.

### ~~La lecture à voix haute~~ — comblée par le lot A8, le 2026-12-10

Ce manque est fermé. Il se lisait ainsi au lot A6 : « Le web et iOS lisent un mot
quand l'enfant le touche. Android rend déjà le texte **mot à mot** — tout est
prêt côté affichage — mais `onMot` ne mène nulle part. »

Ce que A8 a posé, et où :

- `apps/android/core/.../enfant/VoixDeLecture.kt` : la part qui RAISONNE, en
  Kotlin pur — la traduction du réglage de vitesse vers l'échelle d'Android et
  son bornage à ce que le moteur sait faire, le mot à surligner d'après la
  position annoncée par le moteur, et l'état du bouton. Prouvée en JVM par
  `VoixTest`, sans appareil ;
- `apps/android/app/.../ui/enfant/VoixDuTelephone.kt` : la part qui PARLE — un
  `TextToSpeech` hors ligne, le focus audio en atténuation, et l'arrêt sur
  `ON_STOP` et à la destruction de l'écran ;
- `LecteurEcran.kt` : « Écouter » / « Arrêter » en LIEN (le corail reste au
  bouton qui fait avancer), le mot prononcé surligné avec `chipBg` — le token
  qu'iOS emploie au même endroit —, l'appui sur un mot, et `speech.unavailable`
  quand aucun moteur n'est installé.

**Ce qui n'est pas encore prouvé** : rien de ce qui s'entend. A8 a été écrit sans
appareil (l'émulateur de la machine appartenait à un autre projet), donc aucune
capture claire/sombre et aucun `connectedDebugAndroidTest` n'ont été pris. La
liste de ce qu'une session avec appareil doit écouter est dans la PR du lot.

### « Relire le texte » pendant une série

`practice.reread` : le web et iOS posent ce lien sur toute question rattachée à
un texte. Sur Android, un enfant qui ne se souvient plus du passage ne peut pas
y retourner sans abandonner sa série.

### Les réglages de l'enfant

`child.settings.*` : iOS a un écran où l'enfant choisit son thème, règle son
confort de lecture et voit **une phrase d'exemple rendue avec ses réglages**.
Sur Android, le confort n'existe que DANS un texte, et le thème seulement dans
l'espace parent — un enfant ne peut pas régler sa lecture avant de lire.

### Et quelques vides nommés

`badges.rail.none`, `parent.overview.noActivity`, `parent.overview.noChildren.title`,
`parent.overview.subject.none`, `avatar.badge.earned`, `practice.done.badges` :
des phrases qu'iOS affiche quand il n'y a rien à montrer. Android laisse ces
endroits vides. Ce n'est pas faux, mais c'est moins bon — un vide qui ne se
nomme pas laisse croire à un chargement sans fin.

## Ce que cette comparaison ne voit pas

Elle compare des **clés**, pas des **pixels** : deux écrans qui affichent les
mêmes phrases peuvent les disposer différemment. Les captures claires et sombres
des deux côtés restent le seul moyen de juger cela, et elles ne se comparent
qu'à l'œil.
