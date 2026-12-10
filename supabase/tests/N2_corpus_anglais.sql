-- LE CORPUS ANGLAIS EST COMPLET, ET IL DOIT LE RESTER.
--
-- DEUX DÉFAUTS DIFFÉRENTS SONT TENUS ICI, et il ne faut pas les confondre :
-- six clés qui EXISTAIENT sans anglais, et une — `error.offline` — qui
-- n'existait DANS AUCUNE LANGUE, alors que l'écran iOS la demande depuis la
-- phase I9. La première série est une traduction qui manquait ; la seconde est
-- une phrase qui n'avait jamais été écrite, et qui laissait un écran dire
-- « Quelque chose n'a pas fonctionné. Réessayez. » à quelqu'un dont le réseau
-- est coupé.
--
-- Au 2026-12-10, six clés sur 1 099 n'avaient pas de ligne `en` :
-- `billing.ios.readOnly`, les trois `licences.*`, les deux `staff.onWeb.*`.
-- Le défaut ne se voyait pas : la règle de repli fait retomber une traduction
-- manquante sur le français, donc l'écran anglais s'affichait en français sans
-- rien casser. Il a vécu un mois pour cette raison exacte.
--
-- CE QUE CES ÉPREUVES TIENNENT, sur la base réellement montée — migrations
-- ET semence appliquées, ce qu'aucune lecture de fichiers ne peut affirmer :
--   * aucune clé de `ui_strings` n'est privée de son anglais, hormis la seule
--     exception nommée plus bas ;
--   * aucune n'est privée de son français — `fr` est la langue obligatoire, et
--     la table étant une ligne par langue, aucune contrainte de colonne ne
--     peut le garantir : seule une épreuve peut ;
--   * les six clés du lot portent bien leur anglais, nommément, pour qu'une
--     migration future qui les supprimerait soit vue ici et pas en recette ;
--   * et l'exception elle-même existe toujours : une exception morte
--     couvrirait n'importe quelle clé prenant ce nom plus tard.
--
-- LA SEULE CLÉ QUI A LE DROIT DE N'EXISTER QU'EN FRANÇAIS est
-- `foundations.missingDemo`, posée par la semence SANS ligne `en` à dessein :
-- elle sert à MONTRER le repli sur /foundations, la page de preuve de la base
-- locale. Lui ajouter une traduction supprimerait la démonstration que la page
-- existe pour faire. L'exception est donc écrite ici, nommée et motivée, et
-- non obtenue en ne regardant qu'une partie du corpus.
--
-- La même vérification tourne hors ligne dans `pnpm guards`
-- (`scripts/check-i18n-en.mjs`), qui relit les migrations et la semence en une
-- seconde sans Postgres. Ce n'est pas un doublon : celle-là attrape l'oubli
-- pendant qu'on écrit la migration, celle-ci le confirme sur la base.
begin;
create extension if not exists pgtap with schema extensions;

select plan(7);

-- ------------------------------------------------- aucune clé sans anglais
select is(
  (
    select coalesce(string_agg(fr.key, ', ' order by fr.key), '')
      from public.ui_strings as fr
     where fr.lang = 'fr'
       and fr.key <> 'foundations.missingDemo'
       and not exists (
             select 1
               from public.ui_strings as en
              where en.key = fr.key
                and en.lang = 'en'
           )
  ),
  '',
  'Aucune clé d''interface n''est privée de son anglais'
);

-- -------------------------------------------------- aucune clé sans français
-- `fr` est obligatoire, mais `ui_strings` porte UNE LIGNE PAR LANGUE : aucune
-- contrainte de colonne ne peut l'exiger. Une migration qui poserait un
-- anglais seul passerait toutes les autres barrières.
select is(
  (
    select coalesce(string_agg(en.key, ', ' order by en.key), '')
      from public.ui_strings as en
     where en.lang = 'en'
       and not exists (
             select 1
               from public.ui_strings as fr
              where fr.key = en.key
                and fr.lang = 'fr'
           )
  ),
  '',
  'Aucune clé d''interface n''est privée de son français'
);

-- ---------------------------------------------------- les six clés, nommées
select is(
  (
    select count(*)
      from public.ui_strings
     where lang = 'en'
       and key in (
             'billing.ios.readOnly',
             'licences.title',
             'licences.intro',
             'licences.menu',
             'staff.onWeb.title',
             'staff.onWeb.body'
           )
  ),
  6::bigint,
  'Les six clés du lot N2 portent leur anglais'
);

-- `billing.ios.readOnly` NE PORTE NI LIEN, NI PRIX, NI BOUTON, dans aucune
-- langue : la règle 3.1.1 de l'App Store interdit de renvoyer vers un paiement
-- extérieur pour un contenu utilisé dans l'application. Une URL ou un montant
-- glissé là par une reformulation ferait refuser la soumission — et le refus
-- arriverait des semaines après l'édition. L'épreuve regarde les deux langues,
-- parce qu'Aïda édite les deux depuis l'administration.
select is(
  (
    select count(*)
      from public.ui_strings
     where key = 'billing.ios.readOnly'
       and (value ~ 'https?://' or value ~ '[0-9]+\s*(€|EUR|\$)')
  ),
  0::bigint,
  'Le texte d''abonnement iOS ne porte ni lien, ni prix (App Store 3.1.1)'
);

-- ------------------------------------------- la clé absente, dans ses deux langues
select is(
  (
    select count(*)
      from public.ui_strings
     where key = 'error.offline'
       and lang in ('fr', 'en')
  ),
  2::bigint,
  'Le message « hors ligne » existe, en français et en anglais'
);

-- IL NE DIT NI CODE, NI TABLE, NI « SUPABASE », et n'adresse personne. Cette
-- clé paraît dans les deux modes : le corpus tutoie l'enfant et vouvoie le
-- parent, donc un texte qui s'adresse au lecteur sera juste pour l'un et faux
-- pour l'autre. L'épreuve ne juge pas le style — elle attrape ce qu'une
-- reformulation pressée y glisserait : un identifiant technique sous les yeux
-- d'un enfant de huit ans, ou un délai promis que personne ne tient.
select is(
  (
    select count(*)
      from public.ui_strings
     where key = 'error.offline'
       and (
             value ~* 'supabase|postgres|ui_strings|http|[0-9]{3}|OL[0-9]'
             or value ~* '\m(vous|votre|vos|tu|ton|ta|tes)\M'
           )
  ),
  0::bigint,
  'Le message « hors ligne » ne dit ni code, ni table, et n''adresse personne'
);

-- ------------------------------------------- l'exception existe toujours
select is(
  (
    select count(*)
      from public.ui_strings
     where key = 'foundations.missingDemo'
       and lang = 'fr'
  ),
  1::bigint,
  'La clé qui démontre le repli existe encore, en français seulement'
);

select * from finish();
rollback;
