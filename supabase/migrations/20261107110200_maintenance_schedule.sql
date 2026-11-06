-- L'ENTRETIEN EST PROGRAMMÉ, PAS SEULEMENT ÉCRIT.
--
-- Défaut relevé à l'audit : `close_abandoned_sessions()` et
-- `purge_attempt_details()` existaient, testées, et n'étaient appelées par
-- personne. Conséquence concrète :
--   - aucune série n'était jamais marquée abandonnée, donc l'indicateur
--     d'abandon du suivi parental serait resté à zéro pour toujours ;
--   - surtout, les réponses brutes des enfants ne seraient JAMAIS purgées.
--     Une durée de conservation qu'aucune tâche n'applique n'est pas une
--     politique de conservation, c'est une intention.
--
-- pg_cron tourne dans la base, donc rien à déployer ni à surveiller ailleurs.
-- Les deux fonctions sont SECURITY DEFINER et sans privilège client : le
-- planificateur s'exécute comme `postgres`, l'appel est donc légitime, et
-- aucun client ne gagne le droit de les déclencher.

create extension if not exists pg_cron;

-- `cron.schedule` est idempotent par NOM : relancer la migration remplace la
-- planification au lieu d'en créer une deuxième.
select cron.schedule(
  'overlearn-close-abandoned-sessions',
  -- Toutes les quinze minutes : le réglage d'abandon est en minutes (dix par
  -- défaut), et passer toutes les heures laisserait une série « en cours »
  -- bien après que l'enfant a fermé l'écran.
  '*/15 * * * *',
  $cron$select public.close_abandoned_sessions()$cron$
);

select cron.schedule(
  'overlearn-purge-attempt-details',
  -- Une fois par nuit, à 3 h 17. L'heure est décalée volontairement : à 3 h 00
  -- pile, toute l'infrastructure du monde se réveille en même temps.
  '17 3 * * *',
  $cron$select public.purge_attempt_details()$cron$
);

-- Lecture de l'état des tâches pour les tests et l'administration. La table
-- `cron.job` n'est pas lisible par un client, et elle n'a pas à l'être :
-- cette fonction ne rend que les noms et les planifications.
create or replace function public.maintenance_jobs()
returns table (jobname text, schedule text, active boolean)
language sql
stable
security definer
set search_path = ''
as $fn$
  select j.jobname::text, j.schedule::text, j.active
    from cron.job as j
   where j.jobname like 'overlearn-%'
$fn$;

comment on function public.maintenance_jobs is
  'Tâches d''entretien programmées. Sert aux tests : une fonction d''entretien que personne n''appelle n''existe pas.';

revoke execute on function public.maintenance_jobs() from public, anon, authenticated;
