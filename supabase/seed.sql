-- Contenu de DÉMO uniquement. Aucune donnée réelle, aucun élève réel.
-- Rejoué à chaque `supabase db reset`.

-- Langues, matières et niveaux ne sont PLUS ici : ils ont rejoint la migration
-- 20261106145000_reference_data.sql. Sans eux, une base montée à partir des
-- seules migrations n'accepte ni texte d'interface ni profil enfant — ce n'est
-- donc pas de la démonstration, c'est le socle.

-- -------------------------------------------------- textes d'interface (démo)
-- Ces clés appartiennent à la page de preuve /foundations, qui ne vit que sur la
-- base locale. Les textes de l'application, eux, sont posés par la migration
-- 20261106150700_ui_strings_phase_1.sql, pour exister aussi en production.
insert into public.ui_strings (key, lang, value, context) values
  ('app.name', 'fr', 'Over''Learn', 'Nom du produit'),
  ('app.name', 'en', 'Over''Learn', 'Product name'),
  ('foundations.title', 'fr', 'Vérification des fondations', 'Titre de la page de preuve'),
  ('foundations.title', 'en', 'Foundations check', 'Proof page title'),
  ('foundations.intro', 'fr', 'Cette page ne sert qu''à vérifier la plomberie : tokens, textes, heure applicative et cloisonnement des données.', 'Chapeau de la page de preuve'),
  ('foundations.intro', 'en', 'This page only verifies the plumbing: tokens, strings, application time and data isolation.', 'Proof page intro'),
  ('foundations.section.tokens', 'fr', 'Tokens de design', 'Titre de section'),
  ('foundations.section.tokens', 'en', 'Design tokens', 'Section title'),
  ('foundations.section.strings', 'fr', 'Textes d''interface', 'Titre de section'),
  ('foundations.section.strings', 'en', 'Interface strings', 'Section title'),
  ('foundations.section.time', 'fr', 'Heure applicative', 'Titre de section'),
  ('foundations.section.time', 'en', 'Application time', 'Section title'),
  ('foundations.section.rls', 'fr', 'Cloisonnement des données', 'Titre de section'),
  ('foundations.section.rls', 'en', 'Data isolation', 'Section title'),
  ('foundations.section.reading', 'fr', 'Confort de lecture', 'Titre de section'),
  ('foundations.section.reading', 'en', 'Reading comfort', 'Section title'),
  ('foundations.label.realTime', 'fr', 'Heure réelle', 'Libellé'),
  ('foundations.label.realTime', 'en', 'Real time', 'Label'),
  ('foundations.label.shiftedTime', 'fr', 'Heure du compte de test', 'Libellé'),
  ('foundations.label.shiftedTime', 'en', 'Test account time', 'Label'),
  ('foundations.label.childrenSeen', 'fr', 'Enfants visibles', 'Libellé'),
  ('foundations.label.childrenSeen', 'en', 'Visible children', 'Label'),
  ('foundations.label.publishedExercises', 'fr', 'Exercices publiés visibles', 'Libellé'),
  ('foundations.label.publishedExercises', 'en', 'Visible published exercises', 'Label'),
  ('foundations.label.draftExercises', 'fr', 'Brouillons visibles', 'Libellé'),
  ('foundations.label.draftExercises', 'en', 'Visible drafts', 'Label'),
  ('foundations.action.increaseText', 'fr', 'Agrandir le texte', 'Bouton'),
  ('foundations.action.increaseText', 'en', 'Increase text size', 'Button'),
  ('foundations.action.decreaseText', 'fr', 'Réduire le texte', 'Bouton'),
  ('foundations.action.decreaseText', 'en', 'Decrease text size', 'Button'),
  ('foundations.action.resetText', 'fr', 'Taille par défaut', 'Bouton'),
  ('foundations.action.resetText', 'en', 'Default size', 'Button'),
  ('foundations.missingDemo', 'fr', 'Clé absente volontairement pour montrer le repli', 'Démonstration du repli'),
  ('common.language', 'fr', 'Langue', 'Libellé du sélecteur de langue'),
  ('common.language', 'en', 'Language', 'Language switcher label'),
  ('common.direction', 'fr', 'Sens d''écriture', 'Libellé'),
  ('common.direction', 'en', 'Writing direction', 'Label'),
  ('common.yes', 'fr', 'Oui', 'Réponse'),
  ('common.yes', 'en', 'Yes', 'Answer'),
  ('common.no', 'fr', 'Non', 'Réponse'),
  ('common.no', 'en', 'No', 'Answer')
on conflict (key, lang) do nothing;

-- Les badges ne sont plus ici : les cinq badges réels, avec leur règle, sont
-- posés par migration (20261107090100_badges_rules.sql). Le seed ne part pas en
-- production, et une base distante sans badge rendrait la fonction invisible.

-- ------------------------------------------------------------- textes (démo)
insert into public.texts (id, slug, subject_code, level_code, theme_slug, title, body, status, is_demo) values
  ('11111111-1111-4111-8111-111111111111',
   'courses-budget-demo', 'francais', '4e', 'vie-quotidienne',
   '{"fr":"Les courses de la semaine","en":"The weekly shopping"}',
   '{"fr": "Samedi matin, Lina part faire les courses avec trente euros. Elle doit acheter de quoi préparer les repas de la semaine sans dépasser son budget. Au rayon fruits, elle hésite : les fraises coûtent cher, mais les pommes se gardent plus longtemps.\n\nAu rayon des pâtes, le calcul change. Le grand paquet coûte presque deux fois le prix du petit, mais il contient trois fois plus. Lina compare les prix au kilo, écrits en tout petit sous l’étiquette, et comprend que le grand paquet revient moins cher à chaque repas.\n\nÀ la caisse, il lui reste quatre euros. Elle repense aux fraises. Elle pourrait les prendre, mais il faudrait alors renoncer au fromage prévu pour mardi. Elle garde les quatre euros : la semaine n’est pas finie, et un imprévu coûte toujours quelque chose.\n\nAu rayon des conserves, une affiche annonce deux boîtes pour le prix d’une. Lina s’arrête. Elle n’avait pas prévu de haricots, et deux boîtes ne coûtent pas moins cher qu’une boîte dont elle n’a pas besoin. Elle repart sans les prendre.\n\nElle pèse ses fruits elle-même, sur la balance du rayon. L’étiquette sort avec un prix, et ce prix la surprend : elle avait pris plus de pommes qu’elle ne croyait. Elle en remet trois dans le bac, et l’étiquette repart avec le bon poids.\n\nEn rentrant, elle note sur un papier ce qu’elle a payé et ce qu’elle avait prévu. L’écart est de deux euros, en sa faveur. Ce papier, elle le gardera : la semaine prochaine, il lui dira où elle s’était trompée.\n\nLe samedi suivant, elle part avec la même somme et sa liste de la semaine passée. Elle sait déjà où regarder le prix au kilo, et quelles promotions ne sont pas des économies. Les courses lui prennent dix minutes de moins, et il lui reste six euros.", "en": "On Saturday morning, Lina goes shopping with thirty euros. She has to buy enough to cook for the week without going over budget. In the fruit aisle she hesitates: strawberries are expensive, but apples keep longer.\n\nIn the pasta aisle the sums change. The large pack costs almost twice the price of the small one, but it holds three times as much. Lina compares the price per kilo, printed very small under the label, and works out that the large pack costs less per meal.\n\nAt the till she has four euros left. She thinks about the strawberries again. She could buy them, but then she would have to give up the cheese planned for Tuesday. She keeps the four euros: the week is not over, and the unexpected always costs something.\n\nIn the tinned food aisle a sign offers two tins for the price of one. Lina stops. She had not planned on beans, and two tins are no cheaper than one tin she does not need. She walks on without them.\n\nShe weighs her fruit herself, on the scales in the aisle. The label prints a price, and the price surprises her: she had taken more apples than she thought. She puts three back, and the label prints again with the right weight.\n\nOn the way home she writes down what she paid and what she had planned. The gap is two euros, in her favour. She will keep that piece of paper: next week it will tell her where she went wrong.\n\nThe next Saturday she sets out with the same amount and last week''s list. She already knows where to look for the price per kilo, and which offers are not savings at all. The shopping takes her ten minutes less, and she has six euros left."}',
   'published', true),
  ('22222222-2222-4222-8222-222222222222',
   'draft-not-visible-demo', 'anglais', '3e', 'pop-culture',
   '{"fr":"Brouillon invisible","en":"Hidden draft"}',
   '{"fr":"Ce texte est en brouillon : aucun client ne doit pouvoir le lire.","en":"This text is a draft: no client should be able to read it."}',
   'draft', true);

-- --------------------------------------------------------- leçons (démo)
-- Trois sections, donc trois pages pour l'élève. Le découpage est celui de
-- l'autrice : c'est tout l'intérêt d'une leçon par rapport à un texte.
insert into public.lessons (id, slug, subject_code, level_code, title, content, status, is_demo) values
  ('33333333-3333-4333-8333-333333333333',
   'pourcentages-demo', 'maths', '4e',
   '{"fr":"Lire un pourcentage","en":"Reading a percentage"}',
   '{"fr":{"summary":"À quoi sert un pourcentage, et comment le lire sans se tromper.",
           "sections":[
             {"kind":"notion","heading":"Ce qu''un pourcentage raconte",
              "body":"Un pourcentage compare une partie à un tout ramené à cent. « 20 % des élèves » veut dire : sur cent élèves, vingt. Le nombre ne dit rien tant qu''on ignore de quoi il est le pourcentage.\n\nC''est pour cela qu''un pourcentage sans son tout ne veut rien dire. « Les ventes ont augmenté de 50 % » : cinquante pour cent de quoi, et sur quelle période ?"},
             {"kind":"exemple","heading":"Un exemple chiffré",
              "body":"Un pull coûte 40 euros. Il est soldé à 25 %. La remise vaut 25 sur 100 de 40 euros, soit 10 euros. Le pull coûte donc 30 euros.\n\nAttention au piège : une remise de 25 % suivie d''une remise de 10 % ne fait pas 35 %. La seconde remise s''applique au prix DÉJÀ baissé."},
             {"kind":"astuce","heading":"Le réflexe qui sauve",
              "body":"Avant de calculer, demande-toi toujours : pourcentage DE QUOI ? Écris le tout à côté du pourcentage. Les erreurs de pourcentage viennent presque toujours de là, et pas du calcul."}]},
     "en":{"summary":"What a percentage is for, and how to read one without getting it wrong.",
           "sections":[
             {"kind":"notion","heading":"What a percentage says",
              "body":"A percentage compares a part to a whole scaled to one hundred. \"20% of pupils\" means: out of one hundred pupils, twenty. The number says nothing until you know what it is a percentage of.\n\nThat is why a percentage without its whole means nothing. \"Sales rose by 50%\": fifty per cent of what, and over what period?"},
             {"kind":"exemple","heading":"A worked example",
              "body":"A jumper costs 40 euros. It is reduced by 25%. The discount is 25 out of 100 of 40 euros, so 10 euros. The jumper costs 30 euros.\n\nMind the trap: a 25% discount followed by a 10% discount is not 35%. The second discount applies to the ALREADY reduced price."},
             {"kind":"astuce","heading":"The habit that saves you",
              "body":"Before you calculate, always ask: a percentage OF WHAT? Write the whole down next to the percentage. Percentage mistakes almost always come from there, not from the arithmetic."}]}}',
   'published', true);

-- --------------------------------------------------------- exercices (démo)
-- Nouveau modèle : une colonne `content` par langue, validée par le schéma
-- JSON `exercise` version 1 (pg_jsonschema). Le français est obligatoire.
--
-- CHAQUE EXERCICE A SON INSTANT ET SON CODE, ET CE N'EST PAS DE LA COQUETTERIE.
--
-- Écrits en un seul `insert`, les cinq partageaient leur `created_at` à la
-- microseconde près (c'est l'heure de la transaction) et leur `code` était
-- tiré au hasard par le défaut de la colonne. L'ordre des questions d'une
-- série dépendait donc d'un tirage, et l'épreuve `14b-revue-phase-d` passait
-- ou échouait selon le semis — « 168 passed » un soir, « 166 passed » le
-- lendemain, sur la même arborescence (CI du 2026-12-09).
--
-- L'ordre voulu est écrit ici : la reformulation d'abord, la compréhension
-- ensuite. `practice_session_view` ordonne par `(created_at, code, id)` depuis
-- `20261209150000`.
insert into public.exercises
  (code, type, subject_code, level_code, text_id, content, correct_choice_id, status, is_demo,
   created_at)
values
  ('demo-fr-reformulation-arguments', 'reformulation', 'francais', '4e', null,
   '{"fr":{"prompt":"Consigne : « Relevez deux arguments opposés dans le texte. » Quelle reformulation est correcte ?",
           "choices":[{"id":"a","label":"Je dois trouver deux idées qui se contredisent."},
                      {"id":"b","label":"Je dois résumer le texte en deux phrases."},
                      {"id":"c","label":"Je dois recopier les deux premiers paragraphes."}],
           "explanation":"« Arguments opposés » désigne deux idées qui se contredisent. Résumer ou recopier ne répond pas à la consigne."},
     "en":{"prompt":"Instruction: \"Identify two opposing arguments in the text.\" Which rephrasing is correct?",
           "choices":[{"id":"a","label":"I must find two ideas that contradict each other."},
                      {"id":"b","label":"I must summarise the text in two sentences."},
                      {"id":"c","label":"I must copy the first two paragraphs."}],
           "explanation":"\"Opposing arguments\" means two ideas that contradict each other. Summarising or copying does not answer the instruction."}}',
   'a', 'published', true, now() - interval '5 hours'),

  ('demo-fr-comprehension-courses', 'comprehension', 'francais', '4e',
   '11111111-1111-4111-8111-111111111111',
   '{"fr":{"prompt":"Pourquoi Lina hésite-t-elle au rayon fruits ?",
           "choices":[{"id":"a","label":"Parce qu''elle doit arbitrer entre le prix et la durée de conservation."},
                      {"id":"b","label":"Parce qu''elle n''aime pas les fraises."},
                      {"id":"c","label":"Parce que le magasin est fermé."}],
           "explanation":"Le texte oppose le prix des fraises à la conservation des pommes : c''est un arbitrage, pas un goût."},
     "en":{"prompt":"Why does Lina hesitate in the fruit aisle?",
           "choices":[{"id":"a","label":"Because she must weigh price against how long the fruit keeps."},
                      {"id":"b","label":"Because she does not like strawberries."},
                      {"id":"c","label":"Because the shop is closed."}],
           "explanation":"The text contrasts the price of strawberries with how long apples keep: it is a trade-off, not a preference."}}',
   'a', 'published', true, now() - interval '4 hours'),

  ('demo-maths-positionnement-pourcentage', 'positioning', 'maths', '4e', null,
   '{"fr":{"prompt":"Test de positionnement : 15 % de 240, c''est combien ?",
           "choices":[{"id":"a","label":"36"},{"id":"b","label":"24"},{"id":"c","label":"45"}],
           "explanation":"10 % de 240 font 24, et 5 % en font la moitié, soit 12. Total : 36."},
     "en":{"prompt":"Placement test: what is 15% of 240?",
           "choices":[{"id":"a","label":"36"},{"id":"b","label":"24"},{"id":"c","label":"45"}],
           "explanation":"10% of 240 is 24, and 5% is half of that, 12. Total: 36."}}',
   'a', 'published', true, now() - interval '3 hours'),

  ('demo-en-brouillon', 'reformulation', 'anglais', '3e', null,
   '{"fr":{"prompt":"Brouillon : ne doit jamais apparaître côté client.",
           "choices":[{"id":"a","label":"Option A"},{"id":"b","label":"Option B"}],
           "explanation":"Exercice de démonstration en brouillon."}}',
   'a', 'draft', true, now() - interval '2 hours'),

  -- Publication programmée : publié, mais daté dans le futur. Aucun client ne
  -- doit le voir aujourd'hui.
  ('demo-fr-publication-differee', 'reformulation', 'francais', '3e', null,
   '{"fr":{"prompt":"Programmé : visible seulement à partir de la date de publication.",
           "choices":[{"id":"a","label":"Option A"},{"id":"b","label":"Option B"}],
           "explanation":"Exercice de démonstration à publication différée."}}',
   'a', 'published', true, now() - interval '1 hour');

update public.exercises
   set publish_at = now() + interval '30 days'
 where content -> 'fr' ->> 'prompt' like 'Programmé%';

-- =====================================================================
-- COMPTES DE DÉMONSTRATION (base locale uniquement)
-- Mots de passe volontairement triviaux : ces comptes n'existent que sur la
-- base locale, jamais en production. Ils servent à prouver le cloisonnement
-- RLS et le décalage temporel sur la page /_foundations.
-- =====================================================================

do $$
declare
  v_instance uuid := '00000000-0000-0000-0000-000000000000';
  v_parent_a uuid := 'aaaaaaaa-0000-4000-8000-000000000001';
  v_parent_b uuid := 'bbbbbbbb-0000-4000-8000-000000000002';
  v_editor   uuid := 'eeeeeeee-0000-4000-8000-000000000003';
  v_admin    uuid := 'dddddddd-0000-4000-8000-000000000004';
  v_user     record;
begin
  for v_user in
    select *
    from (values
      (v_parent_a, 'parent.a@overlearn.test', 'demo-parent-a'),
      (v_parent_b, 'parent.b@overlearn.test', 'demo-parent-b'),
      (v_editor,   'editeur@overlearn.test',  'demo-editeur'),
      (v_admin,    'admin@overlearn.test',    'demo-admin')
    ) as t(id, email, password)
  loop
    -- Les colonnes de jetons doivent valoir '' et non NULL : GoTrue les lit en
    -- chaînes non nullables et renvoie sinon « Database error querying schema »
    -- à la connexion. Erreur invisible en SQL, fatale à l'authentification.
    insert into auth.users (
      instance_id, id, aud, role, email, encrypted_password,
      email_confirmed_at, created_at, updated_at,
      raw_app_meta_data, raw_user_meta_data, is_sso_user, is_anonymous,
      confirmation_token, recovery_token, email_change,
      email_change_token_new, email_change_token_current,
      phone_change, phone_change_token, reauthentication_token
    ) values (
      v_instance, v_user.id, 'authenticated', 'authenticated', v_user.email,
      extensions.crypt(v_user.password, extensions.gen_salt('bf')),
      now(), now(), now(),
      '{"provider":"email","providers":["email"]}', '{}', false, false,
      '', '', '', '', '', '', '', ''
    );

    insert into auth.identities (
      provider_id, user_id, identity_data, provider,
      last_sign_in_at, created_at, updated_at
    ) values (
      v_user.id::text, v_user.id,
      jsonb_build_object('sub', v_user.id::text, 'email', v_user.email, 'email_verified', true),
      'email', now(), now(), now()
    );
  end loop;

  -- LES OUTILS DE SIMULATION SONT OUVERTS ICI, et nulle part ailleurs.
  --
  -- Le réglage vaut `false` dans la migration, donc en production : un
  -- environnement qui n'a jamais été configuré pour la simulation ne simule
  -- rien. Ce fichier ne tourne que sur la base locale et dans la CI
  -- (`supabase db reset`, `supabase start`), jamais sur Paris
  -- (`supabase db push --remote` n'applique pas le jeu de données).
  update public.app_settings set value = 'true'::jsonb where key = 'simulation_enabled';

  -- Le trigger on_auth_user_created a déjà créé les lignes public.parents.
  --
  -- `is_test_account` passe à true AVANT l'insertion des enfants et du
  -- consentement, et ce n'est pas un hasard : depuis l'audit de la phase 4, un
  -- compte qui a déjà des enfants ou un consentement ne peut plus devenir un
  -- compte de test. L'adresse, elle, finit par `.test`, qui est l'un des
  -- domaines réservés.
  update public.parents
     set display_name = 'Famille A (test)', locale = 'fr', is_test_account = true
   where id = v_parent_a;

  update public.parents
     set display_name = 'Famille B', locale = 'fr'
   where id = v_parent_b;

  -- Prénom + niveau, rien d'autre.
  insert into public.children (parent_id, first_name, level_code) values
    (v_parent_a, 'Lina', '4e'),
    (v_parent_a, 'Moussa', '6e'),
    (v_parent_b, 'Awa', '3e');

  insert into public.consents (parent_id, terms_version, privacy_version) values
    (v_parent_a, 'cgu-2026-01', 'confidentialite-2026-01'),
    (v_parent_b, 'cgu-2026-01', 'confidentialite-2026-01');

  insert into public.staff_members (user_id, role) values
    (v_editor, 'editor'),
    (v_admin, 'admin');

  -- Décalage de deux jours sur le compte de test : accepté parce que
  -- is_test_account vient d'être passé à true. Sur la famille B, le trigger
  -- refuserait cette même ligne.
  insert into public.app_time_offsets (parent_id, offset_seconds) values
    (v_parent_a, 172800);

  -- Code parental des comptes de démonstration. Écrit directement parce que
  -- set_parent_pin exige une session ; ici on est postgres, sans auth.uid().
  -- Codes triviaux et publics : ces comptes n'existent que sur la base locale.
  --   famille A -> 4721      famille B -> 1357
  update public.parents
     set pin_hash = extensions.crypt('4721', extensions.gen_salt('bf'))
   where id = v_parent_a;

  update public.parents
     set pin_hash = extensions.crypt('1357', extensions.gen_salt('bf'))
   where id = v_parent_b;
end
$$;

-- ---------------------------------------------------------------------------
-- INSCRIPTION PUBLIQUE OUVERTE — EN LOCAL SEULEMENT.
--
-- `public_signup_open` vaut FAUX dans sa migration : un projet neuf s'ouvre
-- fermé, et c'est la bonne valeur pour la recette comme pour la production.
-- Mais ce fichier n'est joué que par `supabase start` et `supabase db reset`,
-- donc jamais à distance — et les parcours de bout en bout créent des comptes.
-- Sans cette ligne, la moitié des tests ne pourrait plus commencer.
--
-- Autrement dit : le réglage est fermé partout où il compte, et ouvert
-- uniquement là où il n'y a rien à protéger.
update public.app_settings set value = 'true' where key = 'public_signup_open';
