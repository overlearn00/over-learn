# Recettes iOS : un compte éphémère, et plus une frappe

> Proposition écrite par Claude le 2026-12-08, à la demande d'Ibrahima :
> « propose the same pattern for the iOS Recette runs (ephemeral account created
> and deleted by a script, the key never displayed), so Ibrahima no longer types
> anything ». Rien n'est implémenté par ce document.
>
> **TRANCHÉ ET LIVRÉ LE 2026-12-08 : le chemin A.** Ce document reste tel qu'il
> a été écrit, parce qu'il porte les trois chemins et la raison du choix ; ce
> qui existe aujourd'hui est `scripts/recette-ios.sh`, le type
> `RecetteAutoSignIn` (en `#if DEBUG`) et la barrière
> `scripts/check-ios-recette-debug.mjs`. La décision, les trois clous et **ce
> que chacun ne ferme pas** sont écrits dans
> [l'ADR 0066](../adr/0066-les-recettes-ios-ont-un-compte-ephemere.md), qui fait
> foi en cas de divergence avec les lignes ci-dessous.
>
> Les trois questions de la dernière section ont reçu leur réponse : **A** ;
> **le jeton n'a finalement rien à déposer** — la CLI Supabase, installée et
> connectée sur ce Mac, détient déjà celui d'Ibrahima, et le script retombe
> dessus (le point 1 ci-dessous, qui exigeait un dépôt au trousseau, est donc
> périmé : l'élément dédié reste accepté, il n'est plus exigé) ;
> **`ios.recette@test.overlearn.fr` est à supprimer**, il n'a plus d'emploi.

## Ce qui se passe aujourd'hui

`apps/ios/Config/Overlearn.xcconfig` est clair : aucun agent ne saisit
d'identifiant, et la connexion réelle s'arrête à l'écran de saisie — Ibrahima
tape lui-même. Chaque recette iOS lui coûte donc une frappe, sur un compte
durable dont le mot de passe doit exister quelque part. C'est exactement ce que
l'[ADR 0065](../adr/0065-le-compte-de-fumee-est-ephemere.md) vient de supprimer
côté web.

Le compte `ios.recette@test.overlearn.fr` existe encore dans la Recette, et son
mot de passe est à faire tourner (il a séjourné dans un fichier en clair le 8
décembre à 2:47).

## Ce qu'on propose

Un script, `scripts/recette-ios.sh`, qui fait le tour complet :

1. **lit la clé secrète**, sans l'afficher. Pas par un fichier : par le
   **trousseau macOS**, où vivent déjà les secrets du projet
   (`security find-generic-password -w -s overlearn-supabase-token`). Ibrahima y
   dépose son jeton Management **une fois**, à son clavier. Ce n'est pas un mot
   de passe de test : c'est un jeton qu'il possède déjà, et qui sert ensuite
   pour toujours sans être retapé ;
2. **crée un compte éphémère** — adresse horodatée, mot de passe
   `openssl rand -hex 24`, code de six chiffres tirés de `/dev/urandom`, jamais
   affichés, jamais écrits sur le disque ;
3. **enregistre le consentement** aux versions courantes et **pose le code**,
   par `current_legal_version`, `record_consent` et `reset_parent_pin`, avec la
   clé publiable et le jeton du compte ;
4. **lance l'application déjà connectée**, sans que personne tape quoi que ce
   soit (voir ci-dessous) ;
5. **efface le compte**, par `trap`, même si la recette est interrompue au
   milieu. `parents.id references auth.users (id) on delete cascade` fait le
   reste.

## Le point qui demande une décision : comment l'app se connecte sans frappe

Trois chemins, et ils ne se valent pas.

### A. Variables d'environnement injectées au lancement — **recommandé**

`xcrun simctl launch` transmet à l'application tout ce qui est préfixé
`SIMCTL_CHILD_`. Le script lance donc :

```
SIMCTL_CHILD_OL_RECETTE_EMAIL=… SIMCTL_CHILD_OL_RECETTE_PASSWORD=… \
  xcrun simctl launch <appareil> fr.overlearn.famille
```

et l'application, **en DEBUG uniquement**, se connecte au démarrage si les deux
variables sont là.

Pourquoi celui-là : le projet emploie déjà ce mécanisme
(`TEST_RUNNER_OL_CAPTURE=1` pour les captures), donc rien de nouveau à
comprendre. Rien n'est affiché, rien n'est tapé, rien ne touche le disque.

Ce qu'il faut accepter : **un chemin de connexion automatique existe dans le
binaire de développement.** Il doit être sous `#if DEBUG`, refuser de s'armer si
l'hôte n'est pas celui de la Recette, et une barrière de CI doit échouer si ce
code se retrouve hors d'un `#if DEBUG`. Sans ces trois clous, c'est une porte
dérobée.

Second point, mineur : les variables sont visibles dans `ps` pendant le
lancement. Sur la machine d'Ibrahima, pour un compte qui vit dix minutes et
n'existe plus ensuite, le gain d'un chemin plus compliqué est nul.

### B. Lien de connexion à usage unique (`admin/generate_link`)

L'API d'administration sait fabriquer un lien de connexion ; le script
l'ouvrirait par `xcrun simctl openurl`, et l'application serait connectée sans
mot de passe du tout.

Plus propre sur le papier, et **plus cher** : aujourd'hui l'application ne gère
aucun lien profond (aucun `onOpenURL`, aucun `CFBundleURLSchemes`, aucun
`verifyOtp` dans `apps/ios/`). Il faudrait un schéma d'URL, son enregistrement,
la vérification du jeton, et les tests qui vont avec. À reprendre quand un lien
profond deviendra utile pour autre chose — la réinitialisation de mot de passe,
par exemple.

### C. Écrire la session directement dans le trousseau

Le script poserait la session que `supabase-swift` lit au démarrage
([ADR 0048](../adr/0048-supabase-swift-comme-client.md)). Rejeté : cela
demande de reproduire exactement le format d'un composant tiers, qui peut
changer à toute mise à jour, et la recette se mettrait à mentir le jour où il
changerait.

## Ce que ça change pour Ibrahima

| Avant                                       | Après                                             |
| ------------------------------------------- | ------------------------------------------------- |
| Il tape un mot de passe à chaque recette    | Il ne tape rien                                   |
| Un compte durable, mot de passe à conserver | Aucun compte entre deux recettes                  |
| Le mot de passe existe quelque part         | Il n'existe nulle part, et personne ne le connaît |

Et une tâche qui disparaît : faire tourner le mot de passe de
`ios.recette@test.overlearn.fr`. Ce compte serait supprimé, et non renouvelé.

## Le code parental n'est pas récupérable

Le script pose un code à six chiffres tiré de `/dev/urandom` et ne l'affiche
jamais : personne ne le connaît, pas même lui. L'espace parent s'ouvre quand
même, puisque l'application arrive déjà connectée — mais le **geste 11** de
`docs/ios/i2-seconde-recette.md`, la suppression du compte, le demande
légitimement. La recette passe alors par « Code oublié » à la porte du code,
qui repose un code neuf par `reset_parent_pin`. Le texte affiché à la fin du
script le dit en toutes lettres, pour qu'on ne cherche pas un code qui n'existe
pas.

## Ce qu'il reste à trancher avant d'écrire une ligne

1. **Chemin A, B ou C** — la proposition est A, avec ses trois clous.
2. **Le jeton Management dans le trousseau** : Ibrahima le dépose-t-il, ou
   préfère-t-il que les recettes iOS restent manuelles ?
3. **`ios.recette@test.overlearn.fr`** : supprimé, ou gardé le temps de la
   phase I2 ?
