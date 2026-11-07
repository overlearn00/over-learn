# Faire tester Over'Learn par cinq familles

Ce document décrit comment organiser une session de test avec de vraies
familles : ce qu'il faut préparer, ce qu'il faut regarder, et ce qu'il faut leur
demander.

> **Rien n'est déployé.** Aucun environnement de test n'a été mis en ligne pour
> écrire ce document : les deux options ci-dessous sont décrites, le choix et la
> mise en ligne appartiennent à Ibrahima.

## 1. Où faire tourner l'application

### Option A — sur le Mac, en local (recommandée pour la première session)

Avantages : rien à déployer, rien à payer, aucune donnée d'enfant qui sort de la
machine. Inconvénient : les familles doivent être physiquement là, ou sur le
même réseau.

```bash
supabase start && pnpm build && pnpm --filter @over-learn/web start
```

L'application répond sur `http://127.0.0.1:3000`. Pour que les téléphones du
salon y accèdent, remplacer l'adresse par celle du Mac sur le réseau local
(`ipconfig getifaddr en0`) et lancer le serveur sur cette interface.

**Ce qu'il faut savoir :** la pile locale envoie les courriels dans Mailpit
(`http://127.0.0.1:54324`) et non à la vraie adresse. Pour une session avec de
vraies familles, créer les comptes À L'AVANCE depuis `/admin/simulation` : le
compte est confirmé d'emblée, et personne n'a de courriel à relever.

### Option B — un déploiement de préversion

Avantages : les familles testent depuis chez elles, sur leur propre téléphone,
dans leurs conditions réelles. C'est la seule façon de voir ce qui se passe sur
un réseau lent et un écran de cinq pouces.

Ce que cela demande, et qui n'est pas fait :

- un **projet Supabase distinct** pour la préversion. Partager la base de
  production serait mélanger des données de test avec des familles réelles ;
- les migrations appliquées sur ce projet (`supabase db push`), **TOTP activé**
  dans ses réglages d'authentification — sans quoi l'administration est fermée à
  tout le monde — et le seau `media` vérifié privé ;
- les adresses de redirection d'authentification réglées sur le domaine de la
  préversion.

C'est noté dans `TACHES.md`, et cela ne se fait pas sans accord.

## 2. Préparer les cinq familles

Depuis `/admin/simulation`, en administrateur (second facteur compris). Pour
chaque famille : un nom, une adresse, un mot de passe choisi par vous, un code
parental, et de un à trois enfants avec leur niveau.

Le compte créé est **marqué compte de test** : son heure sera déplaçable, son
travail effaçable, et son contenu relisible depuis l'administration. Un compte
de famille réelle n'a aucune de ces propriétés.

### Une répartition qui sert à quelque chose

Cinq familles identiques ne mesurent qu'une seule chose. Viser :

| Famille | Enfants                                                     | Ce qu'on cherche à voir                         |
| ------- | ----------------------------------------------------------- | ----------------------------------------------- |
| 1       | un enfant en CP ou CE1                                      | la lecture par un enfant qui déchiffre encore   |
| 2       | un enfant en 4e ou 3e                                       | le niveau où le contenu de démonstration existe |
| 3       | deux enfants d'âges écartés                                 | le passage d'un profil à l'autre, le partage    |
| 4       | un enfant avec un besoin de lecture (dys, fatigue visuelle) | les réglages de confort                         |
| 5       | un enfant en 2nde ou plus                                   | ce qui manque en haut du catalogue              |

### Transmettre les accès

Le mot de passe que vous choisissez n'est **jamais réaffiché** par
l'administration. Le noter au moment de la création et le transmettre par votre
moyen habituel. Le code parental, lui, sert au parent pour entrer dans son
espace : le lui dire explicitement, sinon il le cherchera.

## 3. Ce qu'il faut regarder — et ne pas regarder

### Pendant la session

**Regarder faire, sans expliquer.** L'information utile est là où quelqu'un
hésite, pas là où il réussit. Noter chaque hésitation de plus de trois secondes
et ce que la personne faisait à ce moment.

Points à observer en particulier :

1. **L'inscription.** Le parent comprend-il qu'il consent pour son enfant ? La
   case des CGU et celle des données de l'enfant sont distinctes : le remarque-t-il ?
2. **Le code parental.** Le choisit-il au hasard ou le note-t-il ? Le retrouve-t-il
   dix minutes plus tard ?
3. **Le choix du joueur.** Avec deux enfants, le parent arrive-t-il à passer de
   l'un à l'autre sans repasser par le code ?
4. **Le premier exercice.** L'enfant comprend-il qu'il a deux essais ? Lit-il
   l'explication, ou clique-t-il « suivant » aussitôt ?
5. **Les réglages de lecture.** L'enfant ou le parent les trouve-t-il seul ? Le
   réglage « très grand » est-il utilisable, ou les boutons passent-ils sous
   l'écran ?
6. **L'avatar.** Une pièce verrouillée est-elle comprise comme un objectif, ou
   comme une panne ?
7. **Les textes.** La longueur est-elle tenable sur un téléphone ? C'est ce que
   l'aperçu de l'administration est censé prévenir.
8. **Le paywall.** Si vous avancez l'heure du compte pendant la session, le
   message est-il compris ? Le parent voit-il que la progression est conservée ?

### Ne pas regarder

**Les réponses de l'enfant, une par une.** L'écran de progression du parent
montre volontairement des agrégats, et l'administration ne rend pas le travail
d'un enfant — sauf sur une famille de test, précisément pour ces sessions.
Prendre l'habitude de lire le détail des réponses d'un enfant est l'habitude
qu'il ne faut pas prendre.

### Avancer l'heure pendant la session

Utile pour montrer une série, un badge, ou la fin d'un essai sans attendre.
Depuis `/admin/simulation`, champ « Décalage, en jours » : la valeur est
ABSOLUE (« 7 » = sept jours après aujourd'hui, pas sept de plus qu'avant).

**L'écran affiche les deux dates.** Les lire avant de conclure quoi que ce soit :
un compte oublié trois semaines dans le futur explique beaucoup de faux bogues.

Remettre à zéro entre deux familles si vous réutilisez un compte : « Remettre la
famille à zéro » efface le travail et garde les profils.

## 4. Le questionnaire de retour

À remplir **par vous, pendant ou juste après**, pas par la famille toute seule :
un questionnaire envoyé par courriel revient avec « c'était bien ».

### Pour le parent

1. En une phrase, à quoi sert cette application, selon vous ?
   _(On cherche l'écart avec ce qu'on croit avoir dit.)_
2. Y a-t-il eu un moment où vous ne saviez pas quoi faire ? Lequel ?
3. Avez-vous eu l'impression de donner trop d'informations sur votre enfant ?
4. Qu'avez-vous compris de ce que l'application enregistre sur votre enfant ?
5. Laisseriez-vous votre enfant l'utiliser seul ? Pourquoi ?
6. À quel prix par mois trouveriez-vous cela normal ? À quel prix est-ce trop
   cher ? _(Deux questions, pas une : l'écart entre les deux est l'information.)_
7. Qu'est-ce qui manque pour que vous l'utilisiez une semaine entière ?

### Pour l'enfant (questions courtes, en le regardant)

1. Qu'est-ce que tu viens de faire ?
2. Est-ce qu'il y a eu un moment où tu n'as pas compris ?
3. Est-ce que tu as lu l'explication après la question ? Elle t'a servi ?
4. Est-ce que c'était facile, trop facile, ou trop dur ?
5. Est-ce que tu as envie d'y revenir demain ? Pourquoi ?
6. Est-ce que tu as vu comment changer ton avatar ?

### Pour vous, après chaque famille

- Les trois hésitations les plus longues, et à quel écran.
- Ce que la famille a fait et qu'on n'avait pas prévu.
- Ce que vous avez eu envie d'expliquer à voix haute : chaque explication orale
  est un écran à corriger.
- Un défaut technique observé, avec l'heure — les journaux du serveur et le
  journal d'audit sont lisibles ensuite.

## 5. Après la session

1. **Les textes d'interface se corrigent sans déploiement** :
   `/admin/textes-interface`. Une formulation qui a fait hésiter trois familles
   sur cinq se change le soir même.
2. **Les réglages aussi** : `/admin/reglages` — nombre d'essais, durée de
   l'essai gratuit, nombre d'enfants. Rien de tout cela ne demande une
   migration.
3. **Ce qui demande du code** va dans `TACHES.md`, avec le nombre de familles
   concernées. Deux familles sur cinq bloquées au même endroit vaut plus que dix
   idées d'améliorations.
4. **Supprimer les comptes de test** quand la série est finie, ou les remettre à
   zéro si une autre session suit.
