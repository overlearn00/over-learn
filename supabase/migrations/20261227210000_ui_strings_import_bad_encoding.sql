-- =============================================================================
-- IMPORT : UN CSV QUI N'EST PAS EN UTF-8 EST REFUSÉ, ET LA PHRASE DIT QUOI FAIRE
--
-- Excel propose deux CSV. Celui qu'il appelle « CSV » tout court écrit les
-- accents dans l'ancien jeu de caractères de la machine : lu comme de l'UTF-8,
-- « élève » perdait ses accents, et l'import l'écrivait ainsi, jusque dans un
-- contenu publié quand « mettre à jour » est coché.
--
-- Le fichier est maintenant refusé avant d'être lu. La clé servira aussi aux
-- applications (lot A4).
--
-- `on conflict do nothing` : une phrase déjà corrigée par Aïda n'est jamais
-- écrasée par une migration.
-- =============================================================================

insert into public.ui_strings (key, lang, value, context)
values
  ('admin.import.badEncoding', 'fr',
   'Les accents de ce fichier ne sont pas lisibles. Dans votre tableur, enregistrez-le au format « CSV UTF-8 », puis choisissez-le à nouveau.',
   'Import en masse, refus d''un fichier CSV qui n''est pas encodé en UTF-8. Rien n''a été lu ni écrit'),
  ('admin.import.badEncoding', 'en',
   'The accents in this file cannot be read. In your spreadsheet, save it as "CSV UTF-8", then choose it again.',
   'Bulk import, refusal of a CSV file that is not encoded in UTF-8. Nothing was read or written')
on conflict (key, lang) do nothing;
