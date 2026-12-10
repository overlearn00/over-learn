-- TROIS RESSOURCES DE DÉMONSTRATION ILLUSTRÉES — provisoires, et marquées.
--
-- POURQUOI ELLES EXISTENT. La base de Recette ne portait aucune ressource
-- illustrée. L'écran de lecture Android sait afficher une illustration depuis
-- le lot L, mais une capture prise aujourd'hui montrerait l'ABSENCE de
-- l'illustration, pas l'illustration : le parcours de recette l'a constaté
-- lui-même en lisant la base. Ibrahima a tranché le 2026-12-10 : on pose une
-- donnée de démonstration maintenant, elle sera remplacée par du contenu réel
-- d'Aïda. Le brief est recopié dans `docs/brief-d1-demo-illustree.md`.
--
-- POURQUOI PAR UNE MIGRATION, ET PAS AUTREMENT. L'ADR 0064 est sans exception :
-- la SEULE voie d'écriture vers la Recette est le workflow de déploiement,
-- après fusion dans `main`. Pas d'éditeur SQL, pas de `db push` depuis une
-- session, pas d'écriture REST ou MCP. Ce fichier attend donc sa pull request
-- comme tout le reste.
--
-- COMMENT ON LA RETIRE — écrit MAINTENANT, parce que « provisoire » sans porte
-- de sortie veut dire « définitif ».
--   1. Depuis l'administration : le bouton « supprimer le contenu de
--      démonstration » appelle `delete_demo_content()`, étendue ci-dessous aux
--      fiches d'image. Un administrateur suffit, aucune migration n'est
--      nécessaire.
--   2. Par migration : `docs/retrait/retrait-demo-illustree.sql` est prêt à
--      l'emploi — à copier dans `supabase/migrations/` avec un horodatage neuf.
--   3. Les FICHIERS du seau ne partent avec aucun des deux : les retirer tient
--      à supprimer `supabase/demo-media/demo/` et à effacer les trois objets du
--      seau depuis le tableau de bord. Sans fiche publiée, ils sont déjà
--      illisibles (la politique de lecture du seau exige une fiche `published`),
--      mais ils occupent la place.
--
-- POURQUOI `is_demo` SUR `media`. La colonne existait sur les exercices, les
-- textes, les leçons, les badges et les formules — pas sur les images, parce
-- qu'aucune image de démonstration n'avait jamais été posée. Sans elle,
-- `delete_demo_content()` laisserait trois fiches d'image derrière elle, et
-- une fonction qui porte ce nom ne doit rien laisser : c'est la leçon de la
-- migration `20261108140000`, qui avait oublié les leçons.
--
-- POURQUOI LE TITRE PORTE « Démo ». `is_demo` est une colonne : elle ne se voit
-- pas depuis l'application. Une ressource publiée est lisible par TOUTE famille
-- qui ouvre la Recette, et personne ne doit prendre ces trois-là pour du
-- contenu d'Aïda — ni une famille ce soir, ni nous dans six mois. Le marqueur
-- est donc dans le titre, en français comme en anglais.
--
-- D'OÙ VIENNENT LES IMAGES. De nulle part : elles sont DESSINÉES par
-- `scripts/illustrations-demo.mjs`, en disques et rectangles arrondis, dans les
-- couleurs de la charte v2 résolues depuis `tokens.json`. Rien n'a été
-- téléchargé, d'aucune banque d'images, d'aucun modèle génératif tiers : une
-- illustration dont la licence n'est pas écrite dans le dépôt n'entre pas dans
-- une application destinée à des enfants. Les sources SVG lisibles sont dans
-- `docs/design/illustrations-demo/`.
--
-- LES TROIS PROPORTIONS SONT DIFFÉRENTES EXPRÈS (16/9, 1/1, 3/4) : une seule
-- image ne dirait pas si la mise en page de l'écran de lecture tient avec une
-- image haute comme avec une image large.

-- ==================================================== la marque sur les images
alter table public.media
  add column is_demo boolean not null default false;

comment on column public.media.is_demo is
  'Image de démonstration, posée pour qu''un écran puisse être vu avant qu''Aïda ait du contenu. Emportée par delete_demo_content().';

-- ======================================== le ménage emporte aussi les images
create or replace function public.delete_demo_content()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_exercises integer;
  v_texts integer;
  v_lessons integer;
  v_badges integer;
  v_media integer;
begin
  if not public.is_staff(array['admin']::public.staff_role[]) then
    raise exception 'Seul un administrateur peut supprimer le contenu de démonstration.'
      using errcode = 'insufficient_privilege';
  end if;

  -- Les exercices d'abord : supprimer un texte emporterait ses exercices en
  -- cascade, et le compte rendu serait faux.
  delete from public.exercises where is_demo;
  get diagnostics v_exercises = row_count;

  delete from public.texts where is_demo;
  get diagnostics v_texts = row_count;

  delete from public.lessons where is_demo;
  get diagnostics v_lessons = row_count;

  delete from public.badges where is_demo;
  get diagnostics v_badges = row_count;

  -- Les fiches d'image EN DERNIER : une ressource de démonstration qui
  -- survivrait à son image perdrait son illustration au lieu de disparaître,
  -- et `texts.media_id` est `on delete set null` — l'oubli serait silencieux.
  -- Le FICHIER du seau, lui, reste : Postgres ne le voit pas. Sans fiche
  -- publiée il n'est plus lisible, la politique de lecture du seau l'exige.
  delete from public.media where is_demo;
  get diagnostics v_media = row_count;

  return jsonb_build_object(
    'exercises', v_exercises,
    'texts', v_texts,
    'lessons', v_lessons,
    'badges', v_badges,
    'media', v_media
  );
end;
$fn$;

comment on function public.delete_demo_content is
  'Supprime tout le contenu marqué is_demo (exercices, textes, leçons, badges, fiches d''image). Réservé aux administrateurs. Rend le compte par table.';

revoke execute on function public.delete_demo_content() from public, anon, authenticated;
-- Et REMISE à `authenticated` : `create or replace` conserve les droits, mais
-- le `revoke` ci-dessus les retire. Sans cette ligne, le bouton « supprimer le
-- contenu de démonstration » de l'administration rendrait un 42501 — la garde
-- de rôle vit DANS la fonction (`is_staff(admin)`), pas dans le droit d'appel.
grant execute on function public.delete_demo_content() to authenticated;

-- ============================================================= les trois images
--
-- `byte_size`, `width` et `height` sont ceux des fichiers versionnés dans
-- `supabase/demo-media/demo/`. Les dimensions sont exactes et le resteront :
-- elles sont écrites dans le générateur. Le POIDS, lui, dépend de la version de
-- `zlib` qui a compressé — il est indicatif, et la seule contrainte de la base
-- est qu'il tienne sous deux mébioctets, ce qui est vrai avec une marge de
-- cinquante.
--
-- Le texte de remplacement DÉCRIT le dessin, il ne le nomme pas : « une
-- illustration » n'apprend rien à un enfant qui emploie un lecteur d'écran.
insert into public.media (id, path, mime_type, byte_size, width, height, alt, status, is_demo)
values
  ('00000000-0000-4000-8000-00000000d101'::uuid,
   'demo/budget-courses.png', 'image/png', 20565, 1600, 900,
   '{"fr":"Dessin géométrique : six barres arrondies de longueurs inégales, comme des étiquettes de rayon, et trois disques dorés de tailles décroissantes.",
     "en":"Geometric drawing: six rounded bars of uneven length, like shelf labels, and three golden discs of decreasing size."}',
   'published', true),
  ('00000000-0000-4000-8000-00000000d102'::uuid,
   'demo/pourcentages.png', 'image/png', 40576, 1200, 1200,
   '{"fr":"Dessin géométrique : cent disques en grille de dix sur dix. Les vingt-cinq premiers sont grands et bleu indigo, les soixante-quinze autres petits et lilas pâle.",
     "en":"Geometric drawing: one hundred discs in a ten by ten grid. The first twenty-five are large and indigo, the other seventy-five small and pale lilac."}',
   'published', true),
  ('00000000-0000-4000-8000-00000000d103'::uuid,
   'demo/climat-moyennes.png', 'image/png', 25967, 1200, 1600,
   '{"fr":"Dessin géométrique : sept barres arrondies de hauteurs inégales, traversées par un trait horizontal foncé à mi-hauteur, et un disque doré en haut à droite.",
     "en":"Geometric drawing: seven rounded bars of uneven height, crossed by a dark horizontal line halfway up, and a golden disc at the top right."}',
   'published', true);

-- =========================================================== les deux textes
--
-- Fictifs, écrits pour cette démonstration, niveau Quatrième — le seul niveau
-- qui porte déjà un texte publié en Recette, donc celui où un enfant de
-- recette tombera dessus.
insert into public.texts
  (id, slug, subject_code, level_code, theme_slug, title, body, status, is_demo, media_id)
values
  ('00000000-0000-4000-8000-00000000d201'::uuid,
   'demo-prix-au-kilo', 'francais', '4e', 'vie-quotidienne',
   '{"fr":"Démo — Le prix au kilo","en":"Demo — The price per kilo"}',
   '{"fr":"Devant le rayon, deux paquets de riz se ressemblent. Le premier coûte deux euros, le second trois euros vingt. Le moins cher semble évident, et il ne l''est pas : le premier pèse cinq cents grammes, le second un kilo.\n\nSous chaque étiquette, en tout petit, une autre ligne donne le prix au kilo. Quatre euros pour le premier, trois euros vingt pour le second. C''est cette ligne-là qui compare, parce qu''elle ramène les deux paquets à la même quantité.\n\nLe réflexe tient en une question : combien coûte la même quantité dans chaque paquet ? Tant qu''on compare des prix affichés sur des quantités différentes, on ne compare rien du tout.\n\nCe texte est une démonstration. Il a été écrit pour vérifier qu''une illustration s''affiche dans l''écran de lecture, et il disparaîtra quand les vraies ressources seront prêtes.",
     "en":"On the shelf, two packets of rice look alike. The first costs two euros, the second three euros twenty. The cheaper one seems obvious, and it is not: the first weighs five hundred grams, the second a kilo.\n\nUnder each label, in very small print, another line gives the price per kilo. Four euros for the first, three euros twenty for the second. That line is the one that compares, because it brings both packets back to the same quantity.\n\nThe habit fits in one question: how much does the same quantity cost in each packet? As long as you compare prices printed on different quantities, you are comparing nothing at all.\n\nThis text is a demonstration. It was written to check that an illustration appears in the reading screen, and it will go when the real resources are ready."}',
   'published', true, '00000000-0000-4000-8000-00000000d101'::uuid),
  ('00000000-0000-4000-8000-00000000d202'::uuid,
   'demo-lire-une-moyenne', 'francais', '4e', 'nature-et-environnement',
   '{"fr":"Démo — Lire une moyenne","en":"Demo — Reading an average"}',
   '{"fr":"Pendant une semaine, une classe relève la température à midi : onze degrés, dix-huit, quatorze, vingt-trois, seize, vingt, treize. Sept nombres, et une question : quel temps a-t-il fait cette semaine-là ?\n\nLa moyenne répond en un nombre. On additionne les sept relevés, on divise par sept, et l''on obtient un peu plus de seize degrés. C''est le niveau auquel la semaine se serait tenue si chaque jour avait été pareil.\n\nMais la moyenne cache ce qu''elle résume. Entre onze et vingt-trois degrés, l''écart est de douze : un pull le lundi, des manches courtes le jeudi. Deux semaines de moyennes identiques peuvent ne rien avoir en commun.\n\nCe texte est une démonstration. Il a été écrit pour vérifier qu''une illustration haute s''affiche aussi bien qu''une illustration large, et il disparaîtra quand les vraies ressources seront prêtes.",
     "en":"For a week, a class records the temperature at midday: eleven degrees, eighteen, fourteen, twenty-three, sixteen, twenty, thirteen. Seven numbers, and one question: what was the weather like that week?\n\nThe average answers in a single number. Add the seven readings, divide by seven, and you get a little over sixteen degrees. That is the level the week would have held at if every day had been the same.\n\nBut the average hides what it sums up. Between eleven and twenty-three degrees the gap is twelve: a jumper on Monday, short sleeves on Thursday. Two weeks with identical averages may have nothing in common.\n\nThis text is a demonstration. It was written to check that a tall illustration displays as well as a wide one, and it will go when the real resources are ready."}',
   'published', true, '00000000-0000-4000-8000-00000000d103'::uuid);

-- =============================================================== la leçon
insert into public.lessons
  (id, slug, subject_code, level_code, title, content, status, is_demo, media_id)
values
  ('00000000-0000-4000-8000-00000000d301'::uuid,
   'demo-vingt-cinq-sur-cent', 'maths', '4e',
   '{"fr":"Démo — Vingt-cinq sur cent","en":"Demo — Twenty-five out of a hundred"}',
   '{"fr":{"summary":"Ressource de démonstration : voir un pourcentage comme une part de cent, avant de le calculer.",
           "sections":[
             {"kind":"notion","heading":"Cent cases, et pas une de plus",
              "body":"Un pourcentage compare une part à un tout ramené à cent. Vingt-cinq pour cent, c''est vingt-cinq cases sur cent — l''illustration de cette leçon ne montre rien d''autre.\n\nRamener à cent sert à comparer : vingt-cinq sur cent et trois sur dix ne se comparent pas de tête, trente sur cent et vingt-cinq sur cent se comparent d''un coup d''œil."},
             {"kind":"exemple","heading":"Un exemple chiffré",
              "body":"Une classe de vingt-huit élèves ; sept font de la musique. Sept sur vingt-huit, c''est un quart, donc vingt-cinq pour cent.\n\nDans une classe de trente-deux élèves, sept musiciens feraient moins de vingt-deux pour cent. Le même sept ne vaut pas le même pourcentage : le tout a changé."},
             {"kind":"astuce","heading":"La question à se poser",
              "body":"Avant tout calcul : un pourcentage de quoi ? Écris le tout à côté du pourcentage, et la moitié des erreurs disparaît.\n\nCette leçon est une démonstration. Elle a été posée pour vérifier qu''une illustration carrée s''affiche dans l''écran de lecture, et elle disparaîtra quand les vraies ressources seront prêtes."}]},
     "en":{"summary":"Demonstration resource: seeing a percentage as a share of one hundred, before working it out.",
           "sections":[
             {"kind":"notion","heading":"A hundred squares, and not one more",
              "body":"A percentage compares a part to a whole scaled to one hundred. Twenty-five per cent is twenty-five squares out of a hundred — the illustration of this lesson shows nothing else.\n\nScaling to one hundred is what makes comparison possible: twenty-five out of a hundred and three out of ten are not comparable in your head, thirty out of a hundred and twenty-five out of a hundred are, at a glance."},
             {"kind":"exemple","heading":"A worked example",
              "body":"A class of twenty-eight pupils; seven play music. Seven out of twenty-eight is a quarter, so twenty-five per cent.\n\nIn a class of thirty-two pupils, seven musicians would be under twenty-two per cent. The same seven is not the same percentage: the whole has changed."},
             {"kind":"astuce","heading":"The question to ask",
              "body":"Before any calculation: a percentage of what? Write the whole down next to the percentage, and half the mistakes disappear.\n\nThis lesson is a demonstration. It was added to check that a square illustration displays in the reading screen, and it will go when the real resources are ready."}]}}',
   'published', true, '00000000-0000-4000-8000-00000000d102'::uuid);
