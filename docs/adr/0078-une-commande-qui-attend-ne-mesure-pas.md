# ADR 0078 — Un état d'appareil se lit avec une commande qui rend la main, jamais avec une commande d'attente

**Date :** 2026-12-09 · **Statut :** accepté · **Phase :** A6 (Android) et K (iOS)

## Le problème

Les marches de recette doivent **lire** l'état d'un appareil avant d'agir :
est-il démarré ? a-t-il fini de démarrer ? ce réglage était-il déjà posé ?
Chaque plateforme offre une commande qui semble faite pour ça, et qui ne
l'est pas : elle **attend** l'état au lieu de le **mesurer**.

Les deux cas ont été rencontrés le même soir, le 2026-12-09, par deux sessions
qui ne se parlaient pas du même outil.

| plateforme | ce qui a été employé             | ce que ça fait vraiment                                                                                                                                                                    | ce qu'il fallait                                      |
| ---------- | -------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ----------------------------------------------------- |
| Android    | `adb wait-for-device`            | rend la main dès que le **démon adb** répond — bien avant la fin du démarrage du système                                                                                                   | `adb shell getprop sys.boot_completed`                |
| iOS        | `xcrun simctl bootstatus <udid>` | sur un appareil éteint, **n'échoue pas : il attend**. Cinq minutes de tour de parole mangées. Et son `-b` démarre l'appareil lui-même, donc il ne peut pas dire s'il était démarré _avant_ | `xcrun simctl list devices booted \| grep -q "$udid"` |

Les deux erreurs ont la même forme et des symptômes opposés. Côté Android, la
commande rend la main **trop tôt** : la lecture qui suit porte sur un système
qui démarre encore, et elle est fausse sans rien signaler. Côté iOS, elle ne
rend pas la main du tout : la marche a l'air de travailler.

Un corollaire, rencontré le même soir : **tenter une action n'est pas lire un
état**. `xcrun simctl shutdown <udid>` sur un appareil déjà éteint répond
`Unable to shutdown device in current state: Shutdown` — un échec qui veut dire
« c'était déjà fait ». Lire ça comme une erreur, ou comme une preuve
d'extinction, revient à deviner.

## La décision

**Pour établir l'état d'un appareil, employer une commande qui rend la main
immédiatement et dont la sortie décrit cet état.** Jamais une commande
d'attente, jamais le code de retour d'une action.

Et la règle générale dessous, qui vaut au-delà de ces deux outils :

> Une commande d'attente dit que **quelque chose** est prêt, pas que **ce dont
> vous avez besoin** l'est. La mesure doit porter sur l'état que vous allez
> lire ensuite.

Avant d'écrire un relevé d'état dans un script, se poser une seule question :
**que fait cette commande quand l'état est faux ?** Si la réponse est « elle
attend », ce n'est pas un relevé.

## Pourquoi ça compte au-delà du confort

Un nettoyage correct **ne rend que ce qu'il a lui-même changé** : il ne touche
pas un appareil qu'une autre session utilisait, ni un réglage qu'il n'a pas
posé. Cette retenue repose entièrement sur un relevé pris _avant_ d'agir. Si
le relevé est faux, le nettoyage l'est aussi — et il détruit l'état d'autrui
en croyant ranger le sien. C'est exactement ce que faisait la première version
de `geler_la_barre_du_systeme` sur Android : elle supprimait
`sysui_demo_allowed` à chaque sortie précoce, y compris avant d'avoir rien
posé.

Sur une machine à 16 Go partagée par plusieurs sessions, c'est la différence
entre deux marches qui cohabitent et deux marches qui se saccagent.

## Un relevé de machine périme en minutes

La règle ci-dessus porte sur la commande employée. Il y a une seconde erreur,
qui porte sur **l'âge** du relevé, et qui a été commise deux fois dans la
soirée même où cet ADR s'écrivait.

- « Disque à 31 Go » répété une heure après la mesure : il était à **20 Go**,
  quatre sessions d'un autre projet ayant compilé entre-temps. La phrase aurait
  pu décider quelqu'un à lancer un émulateur avec une marge inexistante.
- « Aucun appareil démarré » : vrai à la seconde du relevé, faux une minute
  plus tard, un autre **projet** partageant la machine ayant démarré un
  émulateur sans fenêtre.

Et le propriétaire d'un processus se lit, il ne se déduit pas. Un émulateur
apparu pendant qu'on travaille n'appartient pas forcément à une session qu'on
connaît : sur cette machine, celui du 2026-12-09 à 23:20 venait d'un **autre
projet**, pas des lots en cours. `lsof -a -p <pid> -d cwd` donne son répertoire
de travail, donc son propriétaire. Le déduire du contexte menait à écrire au
mauvais destinataire — et, pour qui aurait été moins prudent, à tuer l'appareil
de quelqu'un d'autre.

**Sur une machine partagée par plusieurs sessions, un relevé vaut pour
l'instant où il a été pris, et pour lui seul.** Le mesurer de nouveau coûte une
commande ; le supposer coûte un gel. Un chiffre rapporté se donne donc avec son
instant, ou se reprend avant d'être écrit.

Corollaire mesuré le même soir : **`du` n'annonce pas ce qu'une suppression
rendra.** Vider `~/.gradle/caches` a été annoncé à 5,5 Go par `du` et a rendu
**2 Go** au disque — APFS compte deux fois des blocs partagés. `du` dit ce
qu'un répertoire occupe ; seul `df` avant et après dit ce qui a été libéré.

Et la retenue de l'ADR vaut aussi pour les répertoires : un cache recréé depuis
par une autre session n'est pas « du cache mort », c'est le travail de
quelqu'un d'autre.

## Ce que cet ADR ne couvre pas

- **Les attentes à l'intérieur de l'application.** Un test instrumenté
  n'interroge pas l'appareil : il avance l'horloge de composition et attend que
  la recomposition soit stable. Rien ici ne s'y applique.
- **Les attentes légitimes.** `adb wait-for-device` et `bootstatus` restent les
  bons outils pour _attendre_. Ce qui est interdit, c'est de les employer pour
  _savoir_.
- **Les durées employées comme mesures**, déjà traitées ailleurs : un `uptime`
  soustrait d'une heure supposée n'est pas une observation. Même famille, autre
  piège.
- **Les relevés côté serveur** (CI, API d'administration), qui ont leurs propres
  sondes.

## Les traces

- Android, le gel et la libération de la barre d'état : `scripts/recette-android.sh`.
- iOS, le relevé « déjà démarré ? » pris avant le démarrage : `scripts/ios-captures.sh`.
