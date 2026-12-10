-- ============================================================================
-- LES SIX DERNIÈRES CLÉS SANS ANGLAIS.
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
   'Text under that title — the tone matters, this is not the person''s mistake')

on conflict (key, lang) do nothing;
