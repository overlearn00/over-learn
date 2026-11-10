-- FINITIONS DE LA PHASE D : les pluriels, et trois textes.
--
-- 1. LES PLURIELS. « Tu as réussi 1 questions sur 2 », « 1 badges gagnés sur
--    6 » : les textes écrivaient le nombre et le nom côte à côte, sans accord.
--    Le traducteur sait maintenant lire la forme ICU
--
--        {count, plural, one {# question} other {# questions}}
--
--    et choisit la branche avec `Intl.PluralRules` : en français 0 et 1 sont
--    singuliers, en anglais seul 1 l'est. Chaque texte qui porte un nombre
--    suivi d'un nom accordé passe à cette forme, en français ET en anglais.
--    Les « (s) » d'administration (« 3 exercice(s) ») disparaissent avec.
--
-- 2. LA FIN DE SÉRIE disait « Série terminée » deux fois : dans le titre et
--    dans la bulle de l'avatar. La bulle dit autre chose.
--
-- 3. LE MESSAGE NEUTRE de l'avatar, rendu par `avatar_message_today` quand
--    aucun message n'est du jour.
--
-- 4. LE VERROU COURT de l'éditeur d'avatar (« Badge : Dix sur dix ») : la
--    phrase entière se cassait un mot par ligne dans une pastille étroite.
--
-- CE QUI N'EST PAS ÉCRASÉ. Chaque mise à jour ne vise que la valeur d'ORIGINE
-- (`and value = '…'`). Un texte qu'Aïda a déjà corrigé depuis l'administration
-- reste tel qu'elle l'a laissé : une migration ne réécrit pas le travail de
-- quelqu'un sans le voir. Elle n'aura qu'à reprendre la forme plurielle si elle
-- le souhaite — la colonne `context` l'explique.
--
-- Les clés `.one` (`child.home.streak.one`, `child.home.daily.meta.one`,
-- `courses.progress.one`) ne sont plus lues par aucun écran : la forme plurielle
-- de la clé principale les remplace. Elles restent en base, inoffensives ; les
-- supprimer est une décision d'Aïda, pas d'une migration.

-- ------------------------------------------------------- les valeurs plurielles
with nouvelles (key, lang, ancienne, nouvelle) as (
  values
  -- élève
  ('practice.done.score', 'fr',
   'Tu as réussi {correct} questions sur {total}.',
   'Tu as réussi {correct, plural, one {# question} other {# questions}} sur {total}.'),
  ('practice.done.score', 'en',
   'You got {correct} questions out of {total}.',
   'You got {correct, plural, one {# question} other {# questions}} out of {total}.'),
  ('practice.done.summary', 'fr',
   '{correct} bonnes réponses sur {total}.',
   '{correct, plural, one {# bonne réponse} other {# bonnes réponses}} sur {total}.'),
  ('practice.done.summary', 'en',
   '{correct} correct answers out of {total}.',
   '{correct, plural, one {# correct answer} other {# correct answers}} out of {total}.'),
  ('practice.try.again', 'fr',
   'Il te reste {count} essai. Relis la question, tu y es presque.',
   'Il te reste {count, plural, one {# essai} other {# essais}}. Relis la question, tu y es presque.'),
  ('practice.try.again', 'en',
   'You have {count} try left. Read the question again, you are close.',
   'You have {count, plural, one {# try} other {# tries}} left. Read the question again, you are close.'),
  ('progress.ratio', 'fr',
   '{correct} bonnes réponses sur {total}',
   '{correct, plural, one {# bonne réponse} other {# bonnes réponses}} sur {total}'),
  ('badges.count', 'fr',
   '{earned} badges gagnés sur {total}',
   '{earned, plural, one {# badge gagné} other {# badges gagnés}} sur {total}'),
  ('child.home.streak', 'fr',
   'Série : {days} jours',
   'Série : {days, plural, one {# jour} other {# jours}}'),
  ('child.home.streak', 'en',
   'Streak: {days} days',
   'Streak: {days, plural, one {# day} other {# days}}'),
  ('child.home.daily.meta', 'fr',
   '{count} questions · environ {minutes} min',
   '{count, plural, one {# question} other {# questions}} · environ {minutes} min'),
  ('child.home.daily.meta', 'en',
   '{count} questions · about {minutes} min',
   '{count, plural, one {# question} other {# questions}} · about {minutes} min'),
  ('courses.progress', 'fr',
   '{read} pages lues sur {total}',
   '{read, plural, one {# page lue} other {# pages lues}} sur {total}'),
  ('badge.rule.correct', 'fr',
   '{count} bonnes réponses',
   '{count, plural, one {# bonne réponse} other {# bonnes réponses}}'),
  ('badge.rule.correct', 'en',
   '{count} correct answers',
   '{count, plural, one {# correct answer} other {# correct answers}}'),
  ('badge.rule.correctNoHints', 'fr',
   '{count} bonnes réponses trouvées sans indice',
   '{count, plural, one {# bonne réponse trouvée} other {# bonnes réponses trouvées}} sans indice'),
  ('badge.rule.correctNoHints', 'en',
   '{count} correct answers found without a hint',
   '{count, plural, one {# correct answer} other {# correct answers}} found without a hint'),
  ('badge.rule.streak', 'fr',
   '{count} jours d''affilée',
   '{count, plural, one {# jour} other {# jours}} d''affilée'),
  ('badge.rule.streak', 'en',
   '{count} days in a row',
   '{count, plural, one {# day} other {# days}} in a row'),
  -- familles et site public
  ('billing.children.covered', 'fr',
   'Jusqu''à {count} enfants par compte.',
   'Jusqu''à {count, plural, one {# enfant} other {# enfants}} par compte.'),
  ('billing.children.covered', 'en',
   'Up to {count} children per account.',
   'Up to {count, plural, one {# child} other {# children}} per account.'),
  ('children.count', 'fr',
   '{count} profil(s) sur {max} possibles',
   '{count, plural, one {# profil} other {# profils}} sur {max} possibles'),
  ('site.pricing.trial', 'fr',
   '{days} jours d''essai, sans carte bancaire.',
   '{days, plural, one {# jour} other {# jours}} d''essai, sans carte bancaire.'),
  ('site.pricing.trial', 'en',
   '{days} days'' trial, no card needed.',
   '{days, plural, one {# day''s} other {# days''}} trial, no card needed.'),
  ('tutor.revenue.meta', 'fr',
   '{hours} heures données · versement via Stripe',
   '{hours, plural, one {# heure donnée} other {# heures données}} · versement via Stripe'),
  ('tutor.week.lessons', 'en',
   '{count} lessons this week',
   '{count, plural, one {# lesson} other {# lessons}} this week'),
  ('tutor.revenue.meta', 'en',
   '{hours} hours taught · paid out via Stripe',
   '{hours, plural, one {# hour taught} other {# hours taught}} · paid out via Stripe'),
  -- administration
  ('admin.import.confirm', 'fr',
   'Importer {count} lignes en brouillon',
   'Importer {count, plural, one {# ligne} other {# lignes}} en brouillon'),
  ('admin.import.confirm', 'en',
   'Import {count} rows as drafts',
   'Import {count, plural, one {# row} other {# rows}} as drafts'),
  ('admin.import.done', 'fr',
   '{imported} éléments créés en brouillon, {rejected} lignes refusées.',
   '{imported, plural, one {# élément créé} other {# éléments créés}} en brouillon, {rejected, plural, one {# ligne refusée} other {# lignes refusées}}.'),
  ('admin.import.done', 'en',
   '{imported} items created as drafts, {rejected} rows refused.',
   '{imported, plural, one {# item} other {# items}} created as drafts, {rejected, plural, one {# row} other {# rows}} refused.'),
  ('admin.import.report', 'fr',
   '{total} lignes lues : {valid} prêtes, {rejected} à corriger.',
   '{total, plural, one {# ligne lue} other {# lignes lues}} : {valid, plural, one {# prête} other {# prêtes}}, {rejected} à corriger.'),
  ('admin.import.report', 'en',
   '{total} rows read: {valid} ready, {rejected} to fix.',
   '{total, plural, one {# row} other {# rows}} read: {valid} ready, {rejected} to fix.'),
  ('admin.lesson.section.count', 'fr',
   '{count} sections, donc {count} pages pour l''élève.',
   '{count, plural, one {# section, donc # page} other {# sections, donc # pages}} pour l''élève.'),
  ('admin.lesson.section.count', 'en',
   '{count} sections, so {count} pages for the pupil.',
   '{count, plural, one {# section, so # page} other {# sections, so # pages}} for the pupil.'),
  ('admin.simulation.demo.deleted', 'fr',
   'Contenu de démonstration supprimé : {exercises} exercice(s), {texts} texte(s), {lessons} leçon(s), {badges} badge(s).',
   'Contenu de démonstration supprimé : {exercises, plural, one {# exercice} other {# exercices}}, {texts, plural, one {# texte} other {# textes}}, {lessons, plural, one {# leçon} other {# leçons}}, {badges, plural, one {# badge} other {# badges}}.'),
  ('admin.simulation.demo.deleted', 'en',
   'Demonstration content deleted: {exercises} exercise(s), {texts} text(s), {lessons} lesson(s), {badges} badge(s).',
   'Demonstration content deleted: {exercises, plural, one {# exercise} other {# exercises}}, {texts, plural, one {# text} other {# texts}}, {lessons, plural, one {# lesson} other {# lessons}}, {badges, plural, one {# badge} other {# badges}}.'),
  ('admin.simulation.offset.days', 'fr',
   '{n} jour(s)',
   '{n, plural, one {# jour} other {# jours}}'),
  ('admin.simulation.offset.days', 'en',
   '{n} day(s)',
   '{n, plural, one {# day} other {# days}}'),
  -- fin de série : la bulle ne répète plus le titre
  ('practice.done.praise', 'fr',
   'Série terminée. Tu as travaillé, ça compte.',
   'Tu as travaillé jusqu''au bout, et ça compte.'),
  ('practice.done.praise', 'en',
   'Series finished. You put in the work, and that counts.',
   'You worked through to the end, and that counts.')
)
update public.ui_strings as u
   set value = n.nouvelle,
       context = coalesce(u.context, '')
                 || case when n.nouvelle like '%, plural,%'
                         then ' — Pluriel : {nombre, plural, one {…} other {…}}, # devient le nombre.'
                         else '' end
  from nouvelles as n
 where u.key = n.key
   and u.lang = n.lang
   and u.value = n.ancienne;

-- Les textes anglais de `progress.ratio`, `badges.count` et `courses.progress`
-- n'ont pas d'accord à faire (« 3 of 5 pages read », « correct out of ») : ils
-- restent tels quels.

-- --------------------------------------------------------- nouveaux textes
insert into public.ui_strings (key, lang, value, context) values
  ('avatar.message.neutral', 'fr', 'Content de te revoir. On continue ?',
   'Bulle de l''avatar quand aucun message n''est du jour'),
  ('avatar.message.neutral', 'en', 'Good to see you again. Shall we carry on?',
   'Avatar bubble when no message is from today'),
  ('avatar.locked.short', 'fr', 'Badge : {badge}',
   'Éditeur d''avatar : le badge qui ouvre une pièce verrouillée, en court'),
  ('avatar.locked.short', 'en', 'Badge: {badge}',
   'Avatar editor: the badge that unlocks a piece, short form')
on conflict (key, lang) do nothing;
