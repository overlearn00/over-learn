# ADR 0068 — `minSdk 26` (Android 8.0), et pourquoi ni plus bas ni plus haut

**Date :** 2026-12-09 · **Statut :** accepté · **Phase :** A0

## Contexte

Une version minimale décide deux choses à la fois : quelles API s'écrivent sans
détour, et **quelles familles sont exclues**. Le raisonnement d'
[ADR 0046](0046-version-minimale-ios-17.md) s'applique mot pour mot, et sa
dernière phrase annonçait celle-ci : « Android aura la même discussion avec son
propre `minSdk`, et pour les mêmes raisons : l'appareil partagé de la famille
est souvent le plus vieux. »

Sur Android, « le plus vieux » veut dire autre chose que sur iOS. Un iPad de 2018
tourne encore sous iPadOS 17 parce qu'Apple l'a mis à jour pendant six ans. Une
tablette Android de 2018 vendue à 120 € **n'a jamais été mise à jour** : elle est
restée sous Android 8.0 ou 9, et elle y restera. C'est exactement l'appareil du
devoir du soir dans une famille qui n'achète pas un iPad.

Quatre options :

1. **API 21 ou 24 (Android 5 / 7).** Ouvre le parc le plus large sur le papier.
   Coûte le « core library desugaring » pour `java.time`, et pose une question de
   confiance TLS (voir ci-dessous) pour atteindre notre propre backend.
2. **API 26 (Android 8.0, 2017).**
3. **API 29 ou 31 (Android 10 / 12).** Rien dont nous ayons besoin, et la
   tablette partagée disparaît.
4. **Suivre `targetSdk`.** Confusion de deux décisions distinctes ; voir plus
   bas.

## Décision

**`minSdk = 26`. `targetSdk` = la version la plus récente exigée par Play, et
c'est une autre décision.**

### Ce que la part d'appareils dit, et ce qu'elle ne dit pas

Deux relevés publics, lus le 2026-12-09, **et aucun des deux n'est notre parc** :

- **Distribution d'Android Studio (Google), relevé d'octobre 2026** : Android 16
  25,4 %, Android 14 15,3 %, Android 15 14,7 %, Android 11 10,5 % ; **Android 11
  et plus récent ≈ 88,2 %**. Android 9 y pèse encore 3,1 % et Android 8.1 1,5 %.
- **StatCounter, avril 2026**, en portée cumulée : API 30 → 86,9 %, API 29 →
  91,1 %, **API 28 → 93,5 %**.

Les deux sources ne s'accordent pas sur les versions récentes (leurs méthodes
diffèrent : parc Play d'un côté, trafic web de l'autre). Elles s'accordent en
revanche sur la **queue** : entre API 26 et API 28 il reste **quelques points de
pourcentage**, c'est-à-dire que `minSdk 26` couvre de l'ordre de **95 à 97 %** du
parc, contre environ 93,5 % en API 28 et 87 % en API 30.

**Le chiffre qui compte n'est dans aucune des deux.** Notre parc n'est pas le
parc mondial : il est **français**, **familial**, et pèse d'un côté des
téléphones de parents (plutôt récents) et de l'autre des **tablettes partagées
anciennes**. La vraie mesure se lit dans la **Play Console**, onglet
« Statistiques » → répartition par version d'Android et catalogue d'appareils,
et elle n'existera qu'une fois l'application en test fermé (phase A7).
**À confirmer à ce moment-là** ; si la lecture contredit l'argument de la
tablette ancienne, cette ADR se révise, elle ne se contourne pas. C'est la même
réserve, écrite dans les mêmes termes, qu'[ADR 0046](0046-version-minimale-ios-17.md).

Et le même argument de symétrie : **une version minimale basse ne coûte rien à
l'inverse.** Exclure un appareil n'accélère pas le développement ; cela retire
seulement des familles.

### Ce que l'API 26 achète, nommément

- **`java.time` nativement.** En dessous de 26, il faut activer le _core library
  desugaring_ (`coreLibraryDesugaring`) pour l'avoir. Or les dates et les durées
  sont partout dans ce produit — séries, badges, fin de période d'abonnement — et
  la règle du projet est « `Intl` avec la locale, jamais de format écrit à la
  main » (`CLAUDE.md`). Le pendant Kotlin est `java.time` + `android.icu`
  (disponible, lui, depuis l'API 24). À 26, les deux sont là sans artifice de
  compilation.
- **Le cadre d'autofill (API 26), donc le moyen de dire non.**
  `android:importantForAutofill="no"` et `setImportantForAutofill()` n'existent
  qu'à partir de 26. C'est **exactement** le pendant Android du problème réglé
  par [ADR 0063](0063-le-code-parental-ne-va-pas-au-trousseau.md) : sans ce
  réglage, le gestionnaire de mots de passe du système propose d'**enregistrer**
  le code parental, puis de le **remplir** d'un geste — et le verrou parental ne
  protège plus rien, puisque l'enfant qui tient le téléphone n'a plus qu'à
  toucher la suggestion. En dessous de 26, il n'y a pas d'attribut pour refuser.
  Ce point à lui seul justifierait la cible.
- **Les canaux de notification (API 26)** et les **icônes adaptatives (API 26)** :
  le premier est la plomberie obligatoire de toute notification système, le
  second évite une icône rognée en rond sur un lanceur moderne.
- **Le `Keystore` et AES-GCM** sont disponibles depuis l'API 23 : la cible 26 ne
  limite rien du côté d'[ADR 0071](0071-stockage-de-session-android.md).
- **Compose** demande l'API 21 et **`supabase-kt`** (Ktor) l'API 21 : aucune des
  deux ne pousse la cible vers le haut. C'est donc bien `java.time` et l'autofill
  qui décident.

### Ce qu'elle coûte, et pourquoi pas 24

Android 7 (API 24-25) pèse aujourd'hui une fraction de point. Deux raisons de ne
pas descendre là, dans cet ordre :

1. **Le desugaring pour une fraction de point.** Activer la rétro-compatibilité
   de `java.time` sur toute l'application, et la garder pour la vie du produit,
   pour quelques appareils : le rapport est mauvais.
2. **Un doute à lever sur TLS, et il se lève avant d'écrire une ligne.** Le
   magasin de certificats de confiance du système est **figé à la dernière mise à
   jour de l'appareil**. Les appareils restés sous Android 7.1 et antérieur ne
   connaissent pas les autorités racines ajoutées depuis 2016 — le cas célèbre
   est `ISRG Root X1` (Let's Encrypt). Si la chaîne de certificats de notre
   projet Supabase remonte à une racine de cette génération, une application sur
   Android 7 **ne peut pas joindre son propre backend**, et la parade est
   d'embarquer un magasin de confiance : du code de sécurité en plus, pour 1 % du
   parc. **Ce point est une question, pas un fait** : la chaîne réelle du
   domaine Supabase se lit en une commande (`openssl s_client -showcerts`), et
   elle n'a pas été lue ici parce que la décision ne dépend pas de la réponse —
   à 26, le problème n'existe dans aucun des deux cas.

### Et pourquoi pas 29 ou 31

Parce qu'on perdrait la tablette partagée, c'est-à-dire l'appareil le plus
probable pour l'usage le plus long de l'application : **un enfant qui lit trois
pages et écoute la synthèse vocale**. C'est le raisonnement d'
[ADR 0047](0047-iphone-et-ipad-des-la-v1.md) (« l'appareil du devoir du soir, du
canapé, de la table de cuisine »), et il est plus fort sur Android que sur iOS,
puisque ces tablettes ne reçoivent pas de mise à jour.

### `minSdk` et `targetSdk` sont deux décisions, et une seule est ici

- **`minSdk 26`** : « quels appareils peuvent installer l'application ». C'est
  l'objet de cette ADR.
- **`targetSdk`** : « quelles règles de comportement du système l'application
  accepte ». Google Play **exige** un `targetSdk` récent (la fenêtre glissante est
  d'environ un an) pour toute mise à jour publiée. Ce n'est donc pas un choix de
  produit mais une contrainte de la boutique : `targetSdk` prend la valeur
  qu'exige Play au moment de la soumission, et sa montée est une PR à part, qui
  **relit les changements de comportement** de la version visée.
- `compileSdk` suit `targetSdk`.

Confondre les deux conduit à l'erreur la plus courante du portage Android :
monter `minSdk` « pour simplifier » quand c'est `targetSdk` que Play réclame.

## Conséquences

- Une API plus récente que 26 ne s'emploie que derrière une garde explicite
  (`if (Build.VERSION.SDK_INT >= …)`) avec un repli écrit. Pas de « on verra ».
- Le **jeu d'API dépréciées change avec `targetSdk`, pas avec `minSdk`** : un
  avertissement de dépréciation à la compilation ne se règle jamais en touchant
  `minSdk`.
- L'accessibilité ne limite rien de ce côté : TalkBack, la taille de police du
  système et le contraste existent largement avant 26. La cible n'achète ni ne
  retire rien sur ce terrain.
- **Un appareil réel sous Android 8 ou 9 est à essayer en A6**, et c'est déjà au
  plan (« essai sur un appareil ancien »). Un `minSdk` qu'on ne vérifie jamais
  sur un vrai appareil est une déclaration, pas une compatibilité.
- La révision de la cible est une décision à part, prise ici, pas un effet de
  bord d'une mise à jour d'Android Studio ou du plugin Gradle.

## Sources des chiffres

- [Android version distribution in October 2026 (heise)](https://www.heise.de/en/news/Android-version-distribution-in-October-2026-Android-16-leads-11504842.html)
- [Android Version Distribution 2026, relevé StatCounter (commandlinux)](https://commandlinux.com/statistics/android-version-distribution/)

Ces deux pages sont des **relevés tiers**. La source qui fera foi pour ce produit
est la Play Console, et elle n'existera qu'en A7.
