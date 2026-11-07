-- CATALOGUE DE L'AVATAR.
--
-- `children.avatar` stocke déjà les choix. Ce qui manquait : la liste de ce
-- qu'on peut choisir.
--
-- Pas de fichier image. Une pièce d'avatar est une CLÉ (`shape_key`) que le
-- client sait dessiner en SVG à partir des design tokens. Trois raisons :
--   1. la charte graphique n'existe pas, et inventer un style maintenant
--      coûterait son remplacement complet plus tard ;
--   2. une app pour enfants ne doit pas afficher de visages générés ;
--   3. le jour où un illustrateur livre, les dessins se branchent par `media`
--      sur les mêmes clés — un changement de données, pas de code.
--
-- Le déblocage est une DONNÉE, pas une condition écrite dans l'écran : une
-- pièce est libre, ou attachée à un badge.

create table public.avatar_items (
  key text primary key,
  category text not null,
  label jsonb not null,
  shape_key text not null,
  -- NULL = pièce libre. Sinon le code du badge qui la débloque.
  unlock_badge_code text references public.badges (code) on update cascade on delete set null,
  sort_order integer not null default 0,
  status public.content_status not null default 'draft',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint avatar_items_key_format check (key ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  constraint avatar_items_category_known
    check (category in ('skin', 'hair', 'outfit', 'accessory', 'background')),
  constraint avatar_items_label_has_fr check (public.has_fr(label))
);

comment on table public.avatar_items is
  'Pièces d''avatar. Des clés de forme dessinées avec les tokens, jamais des fichiers image.';
comment on column public.avatar_items.unlock_badge_code is
  'Badge qui débloque la pièce. NULL = libre dès le départ.';

create trigger avatar_items_set_updated_at
  before update on public.avatar_items
  for each row execute function public.set_updated_at();

alter table public.avatar_items enable row level security;

revoke all on public.avatar_items from public, anon, authenticated;
grant select on public.avatar_items to authenticated;
grant insert, update, delete on public.avatar_items to authenticated;

-- Les pièces verrouillées restent VISIBLES : une pièce cachée n'est pas un
-- objectif, c'est une absence. L'enfant doit voir ce qu'il peut gagner.
create policy avatar_items_read_published on public.avatar_items
  for select to authenticated
  using (status = 'published');

create policy avatar_items_write_staff on public.avatar_items
  for all to authenticated
  using (public.is_staff(array['admin', 'editor']::public.staff_role[]))
  with check (public.is_staff(array['admin', 'editor']::public.staff_role[]));

-- ------------------------------------------- ce qui est réellement débloqué
-- Le mode de déblocage est un réglage : `badge` par défaut, `free` ouvre tout.
-- La vérification vit en base, parce qu'un enfant qui modifie son navigateur
-- ne doit pas porter une pièce qu'il n'a pas gagnée — non pour la sécurité,
-- mais parce qu'un badge qui s'obtient en trichant ne vaut plus rien.
create or replace function public.avatar_item_is_unlocked(p_child_id uuid, p_item_key text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_badge text;
  v_mode text := public.app_setting_text('avatar_unlock_mode', 'badge');
begin
  select unlock_badge_code into v_badge
    from public.avatar_items
   where key = p_item_key and status = 'published';

  if not found then
    return false;
  end if;

  if v_mode = 'free' or v_badge is null then
    return true;
  end if;

  return exists (
    select 1 from public.student_badges
     where child_id = p_child_id and badge_code = v_badge
  );
end;
$fn$;

comment on function public.avatar_item_is_unlocked is
  'Dit si une pièce est portable par cet enfant. Suit le réglage avatar_unlock_mode.';

-- ------------------------------------------------- enregistrer l'avatar
-- Une fonction plutôt qu'un UPDATE direct : les pièces verrouillées doivent
-- être refusées, et cette règle ne peut pas vivre dans l'écran.
create or replace function public.set_child_avatar(p_child_id uuid, p_avatar jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_category text;
  v_item_key text;
  v_item_category text;
begin
  select parent_id into v_parent_id from public.children where id = p_child_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Profil enfant inconnu ou hors de ce compte.' using errcode = 'OL010';
  end if;

  if jsonb_typeof(coalesce(p_avatar, '{}'::jsonb)) <> 'object' then
    raise exception 'L''avatar doit être un objet.' using errcode = 'OL015';
  end if;

  -- Chaque valeur doit être une pièce publiée, de la bonne catégorie, et
  -- débloquée pour cet enfant.
  for v_category, v_item_key, v_item_category in
    select kv.key, ai.key, ai.category
      from jsonb_each_text(p_avatar) as kv
      left join public.avatar_items as ai
        on ai.key = kv.value and ai.status = 'published'
  loop
    if v_item_key is null then
      raise exception 'Pièce d''avatar inconnue pour la catégorie %.', v_category
        using errcode = 'OL016';
    end if;

    if v_item_category is distinct from v_category then
      raise exception 'La pièce % n''appartient pas à la catégorie %.', v_item_key, v_category
        using errcode = 'OL016';
    end if;

    if not public.avatar_item_is_unlocked(p_child_id, v_item_key) then
      raise exception 'Cette pièce n''est pas encore débloquée.' using errcode = 'OL017';
    end if;
  end loop;

  update public.children set avatar = coalesce(p_avatar, '{}'::jsonb) where id = p_child_id;
end;
$fn$;

comment on function public.set_child_avatar is
  'Enregistre l''avatar après avoir vérifié que chaque pièce existe, est de la bonne catégorie et est débloquée.';

revoke execute on function public.avatar_item_is_unlocked(uuid, text) from public, anon, authenticated;
revoke execute on function public.set_child_avatar(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.avatar_item_is_unlocked(uuid, text) to authenticated;
grant execute on function public.set_child_avatar(uuid, jsonb) to authenticated;

-- --------------------------------------------------------- catalogue semé
-- Formes géométriques, dessinées avec les tokens. Volontairement sobres : le
-- thème est un gris neutre de remplacement, et la charte arrivera plus tard.
insert into public.avatar_items (key, category, label, shape_key, unlock_badge_code, sort_order, status) values
  ('teint-clair',   'skin',       '{"fr":"Teint clair","en":"Light skin"}',   'skin-1',  null, 10, 'published'),
  ('teint-moyen',   'skin',       '{"fr":"Teint moyen","en":"Medium skin"}',  'skin-2',  null, 20, 'published'),
  ('teint-fonce',   'skin',       '{"fr":"Teint foncé","en":"Dark skin"}',    'skin-3',  null, 30, 'published'),

  ('cheveux-courts','hair',       '{"fr":"Cheveux courts","en":"Short hair"}','hair-1',  null, 10, 'published'),
  ('cheveux-longs', 'hair',       '{"fr":"Cheveux longs","en":"Long hair"}',  'hair-2',  null, 20, 'published'),
  ('cheveux-boucles','hair',      '{"fr":"Cheveux bouclés","en":"Curly hair"}','hair-3', null, 30, 'published'),
  ('cheveux-tresses','hair',      '{"fr":"Tresses","en":"Braids"}',           'hair-4',  'premier-exercice', 40, 'published'),

  ('tenue-simple',  'outfit',     '{"fr":"Tenue simple","en":"Simple outfit"}','outfit-1', null, 10, 'published'),
  ('tenue-rayee',   'outfit',     '{"fr":"Tenue rayée","en":"Striped outfit"}','outfit-2', 'dix-bonnes-reponses', 20, 'published'),
  ('tenue-cape',    'outfit',     '{"fr":"Cape","en":"Cape"}',                'outfit-3', 'trois-jours', 30, 'published'),

  ('lunettes',      'accessory',  '{"fr":"Lunettes","en":"Glasses"}',         'acc-1',   null, 10, 'published'),
  ('casquette',     'accessory',  '{"fr":"Casquette","en":"Cap"}',            'acc-2',   'dix-sans-aide', 20, 'published'),
  ('etoile',        'accessory',  '{"fr":"Étoile","en":"Star"}',              'acc-3',   'francais-solide', 30, 'published'),

  ('fond-uni',      'background', '{"fr":"Fond uni","en":"Plain background"}','bg-1',    null, 10, 'published'),
  ('fond-cercles',  'background', '{"fr":"Fond à cercles","en":"Circles"}',   'bg-2',    null, 20, 'published')
on conflict (key) do nothing;
