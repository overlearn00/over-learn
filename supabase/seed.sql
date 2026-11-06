-- Contenu de DÉMO uniquement. Aucune donnée réelle, aucun élève réel.
-- Rejoué à chaque `supabase db reset`.

-- ------------------------------------------------------------------- langues
insert into public.languages (code, label, is_rtl, is_active, sort_order) values
  ('fr', '{"fr":"Français","en":"French"}', false, true, 1),
  ('en', '{"fr":"Anglais","en":"English"}', false, true, 2),
  -- Prévu, pas encore proposé : sert à vérifier que le RTL ne casse pas la mise en page.
  ('ar', '{"fr":"Arabe","en":"Arabic"}', true, false, 3);

-- ------------------------------------------------------------------ matières
insert into public.subjects (code, label, is_active, sort_order) values
  ('francais', '{"fr":"Français","en":"French"}', true, 1),
  ('anglais', '{"fr":"Anglais","en":"English"}', true, 2),
  ('maths', '{"fr":"Mathématiques","en":"Mathematics"}', true, 3);

-- ------------------------------------------------------------------- niveaux
-- CP -> Terminale présents ; seuls 6e à 3e sont ACTIFS, conformément au doc MVP
-- (4e/3e d'abord, puis 6e/5e). Ouvrir un niveau = passer is_active à true.
insert into public.school_levels (code, label, cycle, sort_order, is_active) values
  ('cp',  '{"fr":"CP","en":"Year 2"}',            'primaire', 1,  false),
  ('ce1', '{"fr":"CE1","en":"Year 3"}',           'primaire', 2,  false),
  ('ce2', '{"fr":"CE2","en":"Year 4"}',           'primaire', 3,  false),
  ('cm1', '{"fr":"CM1","en":"Year 5"}',           'primaire', 4,  false),
  ('cm2', '{"fr":"CM2","en":"Year 6"}',           'primaire', 5,  false),
  ('6e',  '{"fr":"Sixième","en":"Year 7"}',       'college',  6,  true),
  ('5e',  '{"fr":"Cinquième","en":"Year 8"}',     'college',  7,  true),
  ('4e',  '{"fr":"Quatrième","en":"Year 9"}',     'college',  8,  true),
  ('3e',  '{"fr":"Troisième","en":"Year 10"}',    'college',  9,  true),
  ('2nde','{"fr":"Seconde","en":"Year 11"}',      'lycee',    10, false),
  ('1ere','{"fr":"Première","en":"Year 12"}',     'lycee',    11, false),
  ('tle', '{"fr":"Terminale","en":"Year 13"}',    'lycee',    12, false);

-- -------------------------------------------------- textes d'interface (démo)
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
  ('common.no', 'en', 'No', 'Answer');

-- ------------------------------------------------------------- badges (démo)
insert into public.badges (code, label, description, icon_name, status, sort_order) values
  ('first_exercise',
   '{"fr":"Premier pas","en":"First step"}',
   '{"fr":"Premier exercice terminé.","en":"First exercise completed."}',
   'sprout', 'published', 1),
  ('streak_3',
   '{"fr":"Trois jours de suite","en":"Three days in a row"}',
   '{"fr":"Trois jours d''affilée avec au moins un exercice.","en":"Three days in a row with at least one exercise."}',
   'flame', 'published', 2);

-- ------------------------------------------------------------- textes (démo)
insert into public.texts (id, slug, subject_code, level_code, theme, title, body, status) values
  ('11111111-1111-4111-8111-111111111111',
   'courses-budget-demo', 'francais', '4e', 'vie quotidienne',
   '{"fr":"Les courses de la semaine","en":"The weekly shopping"}',
   '{"fr":"Samedi matin, Lina part faire les courses avec trente euros. Elle doit acheter de quoi préparer les repas de la semaine sans dépasser son budget. Au rayon fruits, elle hésite : les fraises coûtent cher, mais les pommes se gardent plus longtemps.","en":"On Saturday morning, Lina goes shopping with thirty euros. She has to buy enough to cook for the week without going over budget. In the fruit aisle she hesitates: strawberries are expensive, but apples keep longer."}',
   'published'),
  ('22222222-2222-4222-8222-222222222222',
   'draft-not-visible-demo', 'anglais', '3e', 'pop culture',
   '{"fr":"Brouillon invisible","en":"Hidden draft"}',
   '{"fr":"Ce texte est en brouillon : aucun client ne doit pouvoir le lire.","en":"This text is a draft: no client should be able to read it."}',
   'draft');

-- --------------------------------------------------------- exercices (démo)
insert into public.exercises
  (type, subject_code, level_code, text_id, prompt, choices, correct_choice_id, explanation, status)
values
  ('reformulation', 'francais', '4e', null,
   '{"fr":"Consigne : « Relevez deux arguments opposés dans le texte. » Quelle reformulation est correcte ?","en":"Instruction: \"Identify two opposing arguments in the text.\" Which rephrasing is correct?"}',
   '[{"id":"a","label":{"fr":"Je dois trouver deux idées qui se contredisent.","en":"I must find two ideas that contradict each other."}},
     {"id":"b","label":{"fr":"Je dois résumer le texte en deux phrases.","en":"I must summarise the text in two sentences."}},
     {"id":"c","label":{"fr":"Je dois recopier les deux premiers paragraphes.","en":"I must copy the first two paragraphs."}}]',
   'a',
   '{"fr":"« Arguments opposés » désigne deux idées qui se contredisent. Résumer ou recopier ne répond pas à la consigne.","en":"\"Opposing arguments\" means two ideas that contradict each other. Summarising or copying does not answer the instruction."}',
   'published'),
  ('comprehension', 'francais', '4e', '11111111-1111-4111-8111-111111111111',
   '{"fr":"Pourquoi Lina hésite-t-elle au rayon fruits ?","en":"Why does Lina hesitate in the fruit aisle?"}',
   '[{"id":"a","label":{"fr":"Parce qu''elle doit arbitrer entre le prix et la durée de conservation.","en":"Because she must weigh price against how long the fruit keeps."}},
     {"id":"b","label":{"fr":"Parce qu''elle n''aime pas les fraises.","en":"Because she does not like strawberries."}},
     {"id":"c","label":{"fr":"Parce que le magasin est fermé.","en":"Because the shop is closed."}}]',
   'a',
   '{"fr":"Le texte oppose le prix des fraises à la conservation des pommes : c''est un arbitrage, pas un goût.","en":"The text contrasts the price of strawberries with how long apples keep: it is a trade-off, not a preference."}',
   'published'),
  ('positioning', 'maths', '4e', null,
   '{"fr":"Test de positionnement : 15 % de 240, c''est combien ?","en":"Placement test: what is 15% of 240?"}',
   '[{"id":"a","label":{"fr":"36","en":"36"}},
     {"id":"b","label":{"fr":"24","en":"24"}},
     {"id":"c","label":{"fr":"45","en":"45"}}]',
   'a',
   '{"fr":"10 % de 240 font 24, et 5 % en font la moitié, soit 12. Total : 36.","en":"10% of 240 is 24, and 5% is half of that, 12. Total: 36."}',
   'published'),
  ('reformulation', 'anglais', '3e', null,
   '{"fr":"Brouillon : ne doit jamais apparaître côté client.","en":"Draft: must never appear on a client."}',
   '[{"id":"a","label":{"fr":"Option A","en":"Option A"}},{"id":"b","label":{"fr":"Option B","en":"Option B"}}]',
   'a',
   '{"fr":"Exercice de démonstration en brouillon.","en":"Demo exercise kept as draft."}',
   'draft');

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

  -- Le trigger on_auth_user_created a déjà créé les lignes public.parents.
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
end
$$;
