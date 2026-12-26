-- =============================================================================
-- ADMINISTRATION NATIVE, LOT A4 : IMAGES ET EXPORT
--
-- Quatre textes, pour l'iPhone et Android. Les deux premiers servent aussi au
-- site, qui coupait lui aussi les exercices trop longs sans le dire.
--
-- LE MODÈLE A QUATRE COLONNES DE PROPOSITIONS, un exercice peut en avoir six.
-- Coupé à quatre, il aurait l'air entier, et un réimport avec « mettre à jour »
-- effacerait les autres, même en ligne. Il ne va donc plus dans le fichier, et
-- la personne l'apprend avant de le recevoir.
--
-- LE TÉLÉPHONE ALLÈGE L'IMAGE LUI-MÊME : la limite de deux mégaoctets annoncée
-- sur le site ne concerne donc pas le fichier choisi. Et il a deux endroits où
-- choisir, là où le navigateur n'en a qu'un : il faut deux noms de bouton.
--
-- `on conflict do nothing` : une phrase déjà corrigée par Aïda n'est jamais
-- écrasée par une migration.
-- =============================================================================

insert into public.ui_strings (key, lang, value, context)
values
  ('admin.export.tooManyChoices', 'fr',
   '{count, plural, one {# exercice a plus de quatre propositions : il ne sera pas dans le fichier} other {# exercices ont plus de quatre propositions : ils ne seront pas dans le fichier}}. Le tableau n''a que quatre colonnes, et un réimport effacerait les propositions en trop. Ces exercices se corrigent un par un, depuis leur fiche.',
   'Export des exercices, avant de donner le fichier. Apparaît seulement s''il y a de tels exercices'),
  ('admin.export.tooManyChoices', 'en',
   '{count, plural, one {# exercise has more than four choices: it will not be in the file} other {# exercises have more than four choices: they will not be in the file}}. The table only has four columns, and importing it again would erase the extra choices. Correct these exercises one by one, from their own page.',
   'Exercise export, before the file is given. Only appears when there are such exercises'),

  ('admin.export.withoutThem', 'fr',
   'Exporter les autres exercices',
   'Bouton sous « admin.export.tooManyChoices »'),
  ('admin.export.withoutThem', 'en',
   'Export the other exercises',
   'Button below "admin.export.tooManyChoices"'),

  ('admin.media.file.hint.native', 'fr',
   'JPEG, PNG, WebP ou photo prise au téléphone. L''image est allégée sur cet appareil avant l''envoi, jusqu''à tenir dans deux mégaoctets.',
   'Applications iPhone et Android, sous les boutons qui choisissent une image. Remplace « admin.media.file.hint »'),
  ('admin.media.file.hint.native', 'en',
   'JPEG, PNG, WebP or a photo taken with a phone. The image is made lighter on this device before it is sent, until it fits in two megabytes.',
   'iPhone and Android apps, below the buttons that choose an image. Replaces "admin.media.file.hint"'),

  ('admin.media.library', 'fr',
   'Choisir une photo',
   'Applications iPhone et Android : ouvre la photothèque. L''autre bouton, « admin.media.file », ouvre les fichiers'),
  ('admin.media.library', 'en',
   'Choose a photo',
   'iPhone and Android apps: opens the photo library. The other button, "admin.media.file", opens the files')
on conflict (key, lang) do nothing;
