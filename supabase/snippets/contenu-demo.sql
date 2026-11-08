-- =============================================================================
-- CONTENU DE DÉMONSTRATION POUR UN ENVIRONNEMENT EN LIGNE
--
-- À jouer dans le SQL Editor du projet Supabase (ou avec psql), UNE FOIS, sur
-- un environnement de recette. Ce fichier n'est PAS une migration, et c'est
-- voulu :
--
--  - une migration s'applique partout, y compris sur la base d'un développeur
--    et sur celle de la CI, où le même contenu est déjà posé par `seed.sql` ;
--  - du contenu n'est pas du schéma. Le jour de l'ouverture aux vraies
--    familles, ce contenu part d'un bouton — « supprimer le contenu de
--    démonstration », dans /admin/simulation — et une migration, elle, ne se
--    retire pas d'un clic.
--
-- Tout ce qui est inséré ici porte `is_demo = true`. C'est la seule chose qui
-- rend sa suppression possible en un geste, et sûre : `delete_demo_content()`
-- ne touche à rien d'autre.
--
-- Le fichier est REJOUABLE : relancé, il n'ajoute pas de doublon.
--
-- Deux différences avec `seed.sql`, et elles sont voulues :
--
--  - l'exercice « à publication programmée » n'est pas repris. Il n'existe que
--    pour prouver, en local, qu'un contenu daté dans le futur reste invisible ;
--    sa date se calcule avec `now()`, et la logique du produit, elle, lit
--    `app_now(parent_id)`. Aïda peut programmer une publication depuis
--    l'administration, ce qui est la vraie façon de l'éprouver ;
--  - le texte et l'exercice EN BROUILLON sont gardés : ils donnent à Aïda un
--    brouillon à voir dans l'administration, et aucun client ne peut les lire.
--
-- Ce qu'il ne contient PAS : les comptes de démonstration. Un compte avec un
-- mot de passe trivial n'a rien à faire sur un site joignable depuis
-- l'internet. Les familles de test se créent depuis /admin/simulation, avec
-- une adresse d'un domaine réservé.
-- =============================================================================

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
   'draft', true)
on conflict (id) do nothing;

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
   'published', true)
on conflict (id) do nothing;

-- --------------------------------------------------------- exercices (démo)
-- Nouveau modèle : une colonne `content` par langue, validée par le schéma
-- JSON `exercise` version 1 (pg_jsonschema). Le français est obligatoire.

do $demo$
begin
  if exists (select 1 from public.exercises where is_demo) then
    raise notice 'Exercices de démonstration déjà présents : rien à insérer.';
  else
    insert into public.exercises
      (type, subject_code, level_code, text_id, content, correct_choice_id, status, is_demo)
    values
      ('reformulation', 'francais', '4e', null,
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
       'a', 'published', true),

      ('comprehension', 'francais', '4e', '11111111-1111-4111-8111-111111111111',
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
       'a', 'published', true),

      ('positioning', 'maths', '4e', null,
       '{"fr":{"prompt":"Test de positionnement : 15 % de 240, c''est combien ?",
               "choices":[{"id":"a","label":"36"},{"id":"b","label":"24"},{"id":"c","label":"45"}],
               "explanation":"10 % de 240 font 24, et 5 % en font la moitié, soit 12. Total : 36."},
         "en":{"prompt":"Placement test: what is 15% of 240?",
               "choices":[{"id":"a","label":"36"},{"id":"b","label":"24"},{"id":"c","label":"45"}],
               "explanation":"10% of 240 is 24, and 5% is half of that, 12. Total: 36."}}',
       'a', 'published', true),

      ('reformulation', 'anglais', '3e', null,
       '{"fr":{"prompt":"Brouillon : ne doit jamais apparaître côté client.",
               "choices":[{"id":"a","label":"Option A"},{"id":"b","label":"Option B"}],
               "explanation":"Exercice de démonstration en brouillon."}}',
       'a', 'draft', true);
  end if;
end;
$demo$;

-- ----------------------------------------------------------------- contrôle
select 'exercices' as objet, count(*) as lignes from public.exercises where is_demo
union all select 'textes', count(*) from public.texts where is_demo
union all select 'lecons', count(*) from public.lessons where is_demo
union all select 'badges', count(*) from public.badges where is_demo;
