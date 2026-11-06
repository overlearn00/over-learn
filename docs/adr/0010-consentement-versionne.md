# ADR 0010 — Consentement parental attaché à une version de texte

**Date :** 2026-11-06 · **Statut :** accepté · **Phase :** 1

## Contexte

L'application collecte des données d'enfants mineurs. Le parent doit accepter
les conditions générales d'utilisation et la politique de confidentialité, et
cet accord doit pouvoir être prouvé plus tard : devant la CNIL, « il a accepté »
ne vaut rien si on ne peut pas dire **quel texte** il a accepté, ni **quand**.

Trois options étaient possibles :

1. **Textes dans le dépôt** (Markdown), consentement = une date.
   Simple, mais corriger une virgule demande un déploiement, et surtout la
   preuve se dissout : le fichier change, l'historique Git existe, mais la ligne
   de consentement ne pointe sur rien de stable.
2. **Textes en base, une seule ligne par type**, écrasée à chaque correction.
   Même défaut : le texte accepté n'existe plus.
3. **Textes en base, une ligne par VERSION**, consentement référençant la
   version exacte.

## Décision

Option 3. Table `legal_documents` : `doc_type` (`terms` | `privacy`), `version`,
`title` et `body` en JSONB par langue, `published_at`.

- `published_at` nul = brouillon. L'administration prépare un texte sans le
  déclencher.
- La politique RLS ne montre que les versions publiées, **y compris aux
  visiteurs anonymes** : on ne peut pas demander d'accepter un texte qu'il
  faudrait un compte pour lire.
- Écriture réservée au rôle `admin` : un éditeur de contenu pédagogique n'a pas
  à toucher aux CGU.
- La porte temporelle utilise `now()` et non `app_now()`. Même raisonnement que
  pour `publish_at` sur les exercices : une publication juridique est globale,
  et un compte de test décalé ne doit pas lire — ni accepter — un texte non
  encore publié.
- `consents` garde `terms_version` et `privacy_version`. Une nouvelle
  publication rend donc `consent_is_current()` faux pour tout le monde, et
  chacun repasse par l'écran. **C'est le comportement voulu**, pas un effet de
  bord.
- `record_consent()` re-vérifie les versions transmises. Une page restée ouverte
  pendant une publication est refusée (OL005) au lieu d'enregistrer un accord
  sur un texte que personne n'a lu.
- La première version part dans une **migration**, pas dans le seed : sans texte
  publié, la porte se referme sur elle-même (aucun profil enfant possible), et
  le seed ne va jamais en production.

La règle est appliquée par un **trigger** sur `children` : sans consentement à
jour, l'insertion est refusée (OL003). Le web, iOS et Android obéissent donc à
la même barrière, et l'API REST publique de Supabase aussi.

## Conséquences

- Publier une nouvelle version fait repasser **tous** les parents par l'écran de
  consentement. Il faudra y penser avant de corriger une faute d'orthographe :
  ce n'est pas gratuit, c'est le prix d'un consentement qui vaut quelque chose.
  Une correction purement typographique peut rester une mise à jour du corps de
  la version en cours, sans nouvelle version.
- La trace grossit : chaque re-consentement ajoute une ligne, rien n'est écrasé.
  C'est voulu — l'historique est la preuve.
- Un texte juridique vit maintenant en base. Sa sauvegarde dépend donc de celle
  de la base, pas du dépôt Git.

## Alternatives écartées

- **Un hachage du texte accepté au lieu d'un numéro de version** : plus exact,
  mais illisible pour un humain, et impossible à citer dans une réponse à une
  réclamation.
- **Accepter les deux textes d'une seule case** : un consentement groupé n'est
  pas un consentement éclairé. Deux cases, deux accords.
