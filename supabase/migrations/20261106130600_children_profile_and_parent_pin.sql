-- Profil de l'élève et code parental.
--
-- MINIMISATION : `avatar` et `reading_preferences` décrivent des PRÉFÉRENCES,
-- pas la personne. Aucune donnée nouvelle sur l'enfant n'est collectée : ni
-- nom, ni date de naissance, ni établissement. La règle reste prénom + niveau.

alter table public.children
  add column avatar jsonb not null default '{}'::jsonb,
  add column reading_preferences jsonb not null default '{}'::jsonb,
  add constraint children_avatar_is_object
    check (jsonb_typeof(avatar) = 'object'),
  add constraint children_reading_preferences_is_object
    check (jsonb_typeof(reading_preferences) = 'object');

comment on column public.children.avatar is
  'Choix d''apparence par axes (teint, cheveux, tenue, accessoires). Préférences, pas identité.';
comment on column public.children.reading_preferences is
  'Confort de lecture : taille de texte, interligne, police adaptée dys, lecture à voix haute.';

-- --------------------------------------------------------- code parental
-- Le code protège l'espace parent (suivi, abonnement) d'un enfant qui a le
-- téléphone en main. Il est HACHÉ : même en lisant la table, on ne le retrouve
-- pas. Ce n'est pas un mot de passe de compte, c'est un verrou d'écran.

alter table public.parents
  add column pin_hash text;

comment on column public.parents.pin_hash is
  'Code d''accès à l''espace parent, haché (bcrypt). Jamais stocké en clair, jamais renvoyé au client.';

create or replace function public.set_parent_pin(p_pin text)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if auth.uid() is null then
    raise exception 'Connexion requise.' using errcode = 'insufficient_privilege';
  end if;

  if p_pin !~ '^[0-9]{4,6}$' then
    raise exception 'Le code parental doit comporter de 4 à 6 chiffres.'
      using errcode = 'check_violation';
  end if;

  update public.parents
     set pin_hash = extensions.crypt(p_pin, extensions.gen_salt('bf'))
   where id = auth.uid();
end;
$fn$;

create or replace function public.verify_parent_pin(p_pin text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_hash text;
begin
  select pin_hash into v_hash from public.parents where id = auth.uid();

  -- Aucun code défini : l'espace parent n'est pas verrouillé.
  if v_hash is null then
    return true;
  end if;

  return v_hash = extensions.crypt(p_pin, v_hash);
end;
$fn$;

comment on function public.verify_parent_pin is
  'Vrai si le code correspond, ou si aucun code n''est défini. Ne révèle jamais le haché.';

revoke execute on function public.set_parent_pin(text) from public, anon, authenticated;
revoke execute on function public.verify_parent_pin(text) from public, anon, authenticated;
grant execute on function public.set_parent_pin(text) to authenticated;
grant execute on function public.verify_parent_pin(text) to authenticated;

-- Le parent met à jour son nom et sa langue ; le haché du code ne s'écrit que
-- par la fonction ci-dessus, jamais par un UPDATE direct.
revoke update on public.parents from authenticated;
grant update (display_name, locale) on public.parents to authenticated;
