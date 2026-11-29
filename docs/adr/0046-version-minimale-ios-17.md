# ADR 0046 — Cible minimale : iOS et iPadOS 17

**Date :** 2026-11-29 · **Statut :** accepté · **Phase :** I0

## Contexte

Une cible minimale décide deux choses à la fois : quelles API on peut écrire
sans détour, et quelles familles sont exclues. Le produit s'adresse à des
familles françaises avec enfants scolarisés, dont une partie travaille sur un
**iPad partagé souvent ancien** — c'est l'appareil typique du devoir du soir, et
c'est rarement le dernier modèle.

Trois options :

1. **iOS 16.** Ouvre le parc le plus large, mais ferme le framework
   `Observation` : toute la gestion d'état repasserait par `ObservableObject` et
   Combine ([ADR 0049](0049-observable-et-swift-concurrency.md)), c'est-à-dire
   une architecture qu'Apple ne fait plus évoluer, pour chaque écran de
   l'application.
2. **iOS 17.** `@Observable`, `ContentUnavailableView` (l'état vide, que nos
   écrans emploient partout), `.scrollTargetBehavior`, et la concurrence Swift
   mûre.
3. **iOS 18 ou plus récent.** Rien dont nous ayons besoin, et des appareils
   perdus.

## Décision

**iOS 17.0 et iPadOS 17.0.**

### Ce que la version achète

- **`@Observable`** (framework `Observation`, iOS 17) : c'est l'API dont
  l'[ADR 0049](0049-observable-et-swift-concurrency.md) fait le socle. En iOS 16
  elle n'existe pas.
- **`ContentUnavailableView`** (iOS 17) : nos écrans ont des états vides partout
  (aucun enfant, aucun badge, aucune ressource, aucune notification) et le web
  leur consacre un composant dédié (`components/empty-state.tsx`). L'avoir dans
  le système évite de le redessiner.
- **Swift Concurrency** fonctionne dès iOS 13 par rétro-déploiement, mais les
  API asynchrones de `Foundation` et les vérifications de `@MainActor` sont bien
  plus confortables à partir de 17 — et `supabase-swift`
  ([ADR 0048](0048-supabase-swift-comme-client.md)) demande de toute façon une
  cible récente.

### Ce qu'elle coûte, et pourquoi pas 18

Les listes d'appareils d'Apple donnent l'argument décisif, et il est du côté de
l'iPad : **iPadOS 17 accepte encore l'iPad de 6ᵉ génération (2018)**, qu'iPadOS
18 laisse derrière. Côté iPhone, 17 et 18 couvrent sensiblement le même parc
(iPhone XS / XR et plus récents) ; la différence se joue donc uniquement sur les
tablettes — exactement l'appareil de l'usage familial partagé.

Par ailleurs, une version minimale basse ne coûte rien à l'inverse : exclure un
appareil n'accélère pas le développement, cela retire seulement des familles.

**Deux chiffres que ce document n'avance pas.** La part réelle du parc français
sous iOS 17 et plus, et la liste d'appareils d'iPadOS 18 au mot près, ne sont pas
vérifiables depuis ce dépôt. Elles se lisent dans App Store Connect (statistiques
d'adoption) et dans Xcode (sélecteur de cible de déploiement). **À confirmer au
début de I1** ; si la lecture contredit l'argument de l'iPad 6ᵉ génération, cette
ADR est à réviser, pas à contourner.

## Conséquences

- Une API plus récente que 17 ne s'emploie que derrière
  `if #available(iOS 18, *)`, avec un repli écrit. Pas de « on verra ».
- Le Dynamic Type, VoiceOver et le contraste — nos exigences
  d'accessibilité — sont tous disponibles en 17 : la cible ne limite rien de ce
  côté.
- La révision de la cible est une décision à part, pas un effet de bord d'une
  mise à jour de Xcode. Le jour où une API de 18 ou plus devient nécessaire,
  elle se discute ici.
- Android aura la même discussion avec son propre `minSdk`, et pour les mêmes
  raisons : l'appareil partagé de la famille est souvent le plus vieux.
