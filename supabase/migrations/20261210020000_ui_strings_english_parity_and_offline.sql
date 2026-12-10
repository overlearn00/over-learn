-- ============================================================================
-- DEUX PROBLÈMES DIFFÉRENTS : SIX CLÉS SANS ANGLAIS, ET UNE CLÉ ABSENTE.
--
-- Ne pas les confondre. Les six premières EXISTENT et n'ont pas de ligne `en` :
-- un écran anglais s'affiche en français, ce qui est conforme à la règle de
-- repli mais n'est pas de l'anglais. La septième, `error.offline`, N'EXISTE
-- DANS AUCUNE LANGUE : l'écran qui la demande affiche un autre texte à sa
-- place. Le premier défaut est une traduction qui manque, le second est une
-- phrase qui n'a jamais été écrite.
--
-- ------------------------------------------------------- 1. LES SIX SANS ANGLAIS
--
-- Au 2026-12-10, le corpus `ui_strings` posé par les migrations compte
-- 1 099 clés distinctes, dont 1 093 en deux langues. Six n'existaient qu'en
-- français : les six posées par `20261208000000_ui_strings_i2_parent_app_replayable.sql`
-- (et avant lui par `20261207200000_…`, en une instruction non rejouable).
-- Ces deux migrations disaient explicitement « PAS DE LIGNE `en` » : la langue
-- par défaut est `fr`, une traduction manquante retombe sur le français, et
-- inventer un anglais que personne n'a relu aurait été une seconde source de
-- vérité pour rien. L'anglais est ici relu, et le corpus redevient complet.
--
-- CE QUE CETTE MIGRATION NE FAIT PAS : elle ne touche à AUCUNE ligne `fr`.
-- Pas un UPDATE, pas un DELETE. Les six français restent ceux qu'Aïda
-- reformulera, et ces six anglais sont des BROUILLONS au même titre : ils
-- s'éditent depuis /admin/textes-interface, sans migration et sans
-- déploiement. C'est tout l'intérêt de `ui_strings`.
--
-- `on conflict (key, lang) do nothing` : convention de la maison (24 des 34
-- migrations qui écrivent dans `ui_strings` l'emploient), pour deux raisons qui
-- comptent ici. La première, un texte déjà saisi par Aïda n'est jamais réécrit
-- par une migration. La seconde, le fichier est rejouable sur une base qui
-- porterait déjà une de ces lignes sans porter l'historique — c'est exactement
-- le défaut que `20261208000000_…` a été écrite pour corriger.
--
-- DEUX CONTRAINTES SURVIVENT À N'IMPORTE QUELLE REFORMULATION, en anglais
-- comme en français, et c'est pour cela qu'elles sont redites ici :
--
--   1. `billing.ios.readOnly` NE PORTE NI LIEN, NI PRIX, NI BOUTON. La règle
--      3.1.1 de l'App Store interdit de renvoyer vers un paiement extérieur
--      pour un contenu utilisé dans l'application. Dire que l'abonnement se
--      gère sur le site est factuel et autorisé ; une URL, un montant ou un
--      bouton ferait refuser la soumission. L'anglais ci-dessous ne dit donc
--      ni plus ni moins que le français : il énonce où l'abonnement se gère,
--      et que l'écran ne fait que le montrer.
--
--   2. LES TROIS CLÉS `licences.*` SONT UNE OBLIGATION, pas un confort.
--      L'ADR 0052 a retenu quatre polices sous SIL Open Font License, et cette
--      licence demande que son texte voyage avec les fichiers. Le nom propre
--      « SIL Open Font License » n'est PAS traduit, ni corrigé en orthographe
--      britannique : c'est le titre d'une licence, pas un mot de la phrase.
--      Le reste du corpus anglais, lui, est britannique (« colours »,
--      « cancelled ») — d'où « Font licences » et « as the licence requires ».
--
-- ------------------------------------------------------- 2. LA CLÉ ABSENTE
--
-- `error.offline` n'est dans aucune migration, dans aucune langue. L'écran
-- iOS la demande DÉJÀ — `OverlearnErrorKeys.offline`, posée par la phase I9 —
-- avec un repli explicite sur `error.generic` tant qu'elle manque : « Quelque
-- chose n'a pas fonctionné. Réessayez. » C'est vrai, et c'est à côté. Un
-- appareil en mode avion, un Wi-Fi d'hôtel qui ne répond plus, un train qui
-- entre en tunnel : la demande n'est jamais arrivée, le serveur n'a rien
-- refusé, l'application n'a rien cassé, et l'enfant encore moins. Inviter à
-- refaire ce qui vient d'échouer, sans dire que le problème est ailleurs, fait
-- recommencer pour rien.
--
-- La valeur posée ici est une VALEUR INITIALE, pas une décision de produit :
-- `docs/ios/depot-app-store.md` § 5 et `docs/brief-i9-ios.md` disaient tous
-- deux que cette clé revient à Aïda. Elle tranchera le texte final depuis
-- /admin/textes-interface, sans migration et sans déploiement. Ce qui change,
-- c'est qu'en attendant l'écran ne mentira plus.
--
-- POURQUOI CE TEXTE N'ADRESSE PERSONNE. Le corpus TUTOIE l'enfant (« tout est
-- prêt pour toi ») et VOUVOIE le parent (« reconnectez-vous »). Cette clé
-- paraît dans les DEUX modes, sur le même écran de statut : tout « vous » y
-- serait froid pour un enfant de huit ans, tout « tu » déplacé pour un parent.
-- Le texte énonce donc l'état, et rien d'autre — pas de « vérifiez votre
-- connexion », pas de délai promis, pas de code, pas de nom de table, pas de
-- « Supabase ». Une consigne adressée demanderait DEUX clés, une par mode :
-- c'est une décision de produit, elle revient à Aïda, et elle n'est pas prise
-- ici.
--
-- CE QUE CETTE LIGNE NE FAIT PAS : elle ne câble aucun écran. Côté iOS il n'y
-- a rien à câbler, la phase I9 l'a fait. Côté web, PERSONNE ne lit encore
-- l'indicateur `degraded` de `packages/i18n/src/load.ts` : le site sert le
-- français embarqué quand la base ne répond pas, et ne le dit pas. Poser la
-- clé ne suffit donc pas à afficher le message sur le site — c'est un lot à
-- part, nommé dans la pull request.
--
-- ------------------------------------------------------- AMBIGUÏTÉS CONSERVÉES
--
-- DEUX AMBIGUÏTÉS DU FRANÇAIS SONT CONSERVÉES TELLES QUELLES dans l'anglais,
-- plutôt que tranchées sans Aïda. Elles sont signalées dans la PR :
--   * « Leur texte est reproduit ici » — « leur » s'accorde avec « les
--     polices », alors que ce qui est reproduit est le texte de LA LICENCE
--     (singulier). L'anglais garde « Their text », avec la même imprécision.
--   * « licence libre » — rendu par « free », qui en anglais peut se lire
--     « gratuite » autant que « libre ». « Open-source » aurait tranché.
-- ============================================================================

insert into public.ui_strings (key, lang, value, context) values

  ('licences.menu', 'en', 'Font licences',
   'Settings, the row that leads to the licences screen'),

  ('licences.title', 'en', 'Font licences',
   'Title of the licences screen'),

  ('licences.intro', 'en',
   'The app''s fonts are published under the free SIL Open Font License. Their text is reproduced here, as the licence requires.',
   'Intro of the licences screen, under the title'),

  ('billing.ios.readOnly', 'en',
   'Subscriptions are managed from the website, on a computer or in the phone''s browser. This screen shows where yours stands.',
   'Subscription on iOS, under the status — no link, no price, no button'),

  ('staff.onWeb.title', 'en', 'This account is used on the website',
   'Title shown when a team account signs in to the family app'),

  ('staff.onWeb.body', 'en',
   'The Over''Learn administration does not exist in the app. Sign in on the website with this account; the app is made for parent accounts.',
   'Text under that title — the tone matters, this is not the person''s mistake'),

  -- La clé absente, dans ses deux langues. `fr` est obligatoire ; `en` est posé
  -- dans la même instruction pour que la clé n'arrive pas en créant le défaut
  -- que cette migration referme.
  ('error.offline', 'fr', 'Pas de connexion pour l''instant.',
   'Panne de réseau — paraît en mode parent ET en mode enfant, donc aucun « vous » ni « tu »'),

  ('error.offline', 'en', 'No connection right now.',
   'Network failure — shown in parent AND child mode, so it addresses neither')

on conflict (key, lang) do nothing;
