-- ============================================================================
-- LES EN-TÊTES DE L'EXPORT EN CLASSEUR (lot N1).
--
-- Jusqu'ici l'export ne produisait qu'un CSV, et l'en-tête d'un CSV est une
-- clé technique : `section_heading_fr`. C'est l'IMPORT qui la relit, donc elle
-- doit rester telle quelle.
--
-- Le classeur `.xlsx`, lui, est lu par Aïda, qui n'est pas développeuse. Un
-- en-tête de classeur est donc un TEXTE D'INTERFACE, et il n'a pas plus sa
-- place dans le code TypeScript qu'un titre de page : il vit ici, et elle peut
-- le corriger sans déploiement. Le raisonnement et le prix de l'autre choix :
-- `docs/adr/0082-un-export-lisible-et-un-export-relisible.md`.
--
-- UNE CLÉ PAR COLONNE DU MODÈLE D'IMPORT (`content_import_columns`), au nom de
-- la colonne. Les quatre propositions d'un exercice partagent une seule clé à
-- numéro — `{n}` — comme le formulaire d'exercice le fait déjà pour ses champs.
--
-- `on conflict (key, lang) do nothing` : la convention de la maison. Aucun
-- texte déjà saisi n'est réécrit, et le fichier reste rejouable sur une base
-- qui porterait déjà une de ces clés.
--
-- HORODATAGE : postérieur à la migration `ui_strings` du lot parallèle du
-- 2026-12-10, comme le brief le demandait. Aucune clé commune avec elle, donc
-- l'ordre des deux fichiers ne change rien.
-- ============================================================================

insert into public.ui_strings (key, lang, value, context) values

  -- Colonnes communes
  ('admin.export.column.slug', 'fr', 'Identifiant',
   'Export en classeur, en-tête de colonne'),
  ('admin.export.column.slug', 'en', 'Identifier',
   'Workbook export, column header'),

  ('admin.export.column.code', 'fr', 'Code',
   'Export en classeur, en-tête de colonne'),
  ('admin.export.column.code', 'en', 'Code',
   'Workbook export, column header'),

  ('admin.export.column.subject_code', 'fr', 'Matière',
   'Export en classeur, en-tête de colonne'),
  ('admin.export.column.subject_code', 'en', 'Subject',
   'Workbook export, column header'),

  ('admin.export.column.level_code', 'fr', 'Niveau',
   'Export en classeur, en-tête de colonne'),
  ('admin.export.column.level_code', 'en', 'Level',
   'Workbook export, column header'),

  ('admin.export.column.theme_slug', 'fr', 'Thème',
   'Export en classeur, en-tête de colonne'),
  ('admin.export.column.theme_slug', 'en', 'Theme',
   'Workbook export, column header'),

  ('admin.export.column.title_fr', 'fr', 'Titre (français)',
   'Export en classeur, en-tête de colonne'),
  ('admin.export.column.title_fr', 'en', 'Title (French)',
   'Workbook export, column header'),

  -- Textes
  ('admin.export.column.body_fr', 'fr', 'Texte (français)',
   'Export en classeur, en-tête de colonne'),
  ('admin.export.column.body_fr', 'en', 'Body (French)',
   'Workbook export, column header'),

  -- Exercices
  ('admin.export.column.type', 'fr', 'Type d''exercice',
   'Export en classeur, en-tête de colonne'),
  ('admin.export.column.type', 'en', 'Exercise type',
   'Workbook export, column header'),

  ('admin.export.column.text_slug', 'fr', 'Texte rattaché',
   'Export en classeur, en-tête de colonne'),
  ('admin.export.column.text_slug', 'en', 'Attached text',
   'Workbook export, column header'),

  ('admin.export.column.prompt_fr', 'fr', 'Consigne (français)',
   'Export en classeur, en-tête de colonne'),
  ('admin.export.column.prompt_fr', 'en', 'Prompt (French)',
   'Workbook export, column header'),

  ('admin.export.column.choice', 'fr', 'Proposition {n}',
   'Export en classeur, en-tête des quatre colonnes de propositions'),
  ('admin.export.column.choice', 'en', 'Option {n}',
   'Workbook export, header of the four option columns'),

  ('admin.export.column.correct', 'fr', 'Bonne réponse (numéro)',
   'Export en classeur, en-tête de colonne'),
  ('admin.export.column.correct', 'en', 'Correct answer (number)',
   'Workbook export, column header'),

  ('admin.export.column.explanation_fr', 'fr', 'Explication (français)',
   'Export en classeur, en-tête de colonne'),
  ('admin.export.column.explanation_fr', 'en', 'Explanation (French)',
   'Workbook export, column header'),

  -- Leçons
  ('admin.export.column.summary_fr', 'fr', 'Résumé (français)',
   'Export en classeur, en-tête de colonne'),
  ('admin.export.column.summary_fr', 'en', 'Summary (French)',
   'Workbook export, column header'),

  ('admin.export.column.section_heading_fr', 'fr', 'Titre de la section (français)',
   'Export en classeur, en-tête de colonne'),
  ('admin.export.column.section_heading_fr', 'en', 'Section heading (French)',
   'Workbook export, column header'),

  ('admin.export.column.section_body_fr', 'fr', 'Contenu de la section (français)',
   'Export en classeur, en-tête de colonne'),
  ('admin.export.column.section_body_fr', 'en', 'Section body (French)',
   'Workbook export, column header'),

  ('admin.export.column.section_kind', 'fr', 'Nature de la section',
   'Export en classeur, en-tête de colonne'),
  ('admin.export.column.section_kind', 'en', 'Section kind',
   'Workbook export, column header'),

  -- Les boutons et l'explication du choix de format
  ('admin.export.formats', 'fr',
   'Le classeur s''ouvre directement dans Excel ou Numbers : rien à choisir, les accents sont justes, et une colonne de nombres reste une colonne de nombres. Le CSV, lui, est celui qui se réimporte ici.',
   'Import et export, la phrase qui explique les deux formats'),
  ('admin.export.formats', 'en',
   'The workbook opens straight in Excel or Numbers: nothing to pick, accents are right, and a column of numbers stays a column of numbers. The CSV is the one you can import back here.',
   'Import and export, the sentence explaining the two formats'),

  ('admin.export.xlsx.text', 'fr', 'Textes en classeur (.xlsx)', 'Lien'),
  ('admin.export.xlsx.text', 'en', 'Texts as a workbook (.xlsx)', 'Link'),

  ('admin.export.xlsx.exercise', 'fr', 'Exercices en classeur (.xlsx)', 'Lien'),
  ('admin.export.xlsx.exercise', 'en', 'Exercises as a workbook (.xlsx)', 'Link'),

  ('admin.export.xlsx.lesson', 'fr', 'Leçons en classeur (.xlsx)', 'Lien'),
  ('admin.export.xlsx.lesson', 'en', 'Lessons as a workbook (.xlsx)', 'Link')

on conflict (key, lang) do nothing;
