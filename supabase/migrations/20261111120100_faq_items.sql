-- ============================================================================
-- LES QUESTIONS FRÉQUENTES DEVIENNENT UNE TABLE ORDONNÉE.
--
-- Point laissé de côté à la phase C, réservé à la phase F.
--
-- Jusqu'ici, les six questions de la page d'accueil étaient DOUZE clés
-- `ui_strings` (`site.faq.1.q`, `site.faq.1.a`, …) et une liste de numéros
-- écrite dans le code de la page. Conséquences, toutes vérifiées :
--   * Aïda ne pouvait pas en AJOUTER une septième — il aurait fallu un
--     déploiement pour allonger la liste `FAQ = ['1', …, '6']` ;
--   * elle ne pouvait pas les RÉORDONNER autrement qu'en réécrivant six
--     réponses l'une par-dessus l'autre ;
--   * une question retirée laissait un trou (`site.faq.4.*` vide) qui
--     s'affichait comme une ligne muette.
--
-- Une question fréquente n'est donc pas un libellé d'interface : c'est du
-- CONTENU, avec un ordre et un cycle de publication. Elle prend la même forme
-- que le reste du contenu du produit — champs traduisibles en JSONB par langue
-- (`fr` obligatoire), `status` à quatre états, RLS deny par défaut, lecture
-- publique du seul `published`.
--
-- LA MIGRATION DÉPLACE LE CONTENU EXISTANT, elle ne le réécrit pas : les six
-- questions sont reprises mot pour mot depuis `ui_strings`, en français et en
-- anglais, avec leur ordre actuel. Les clés devenues inutiles sont supprimées,
-- sinon elles resteraient dans la recherche d'Aïda comme des textes qui ne
-- s'affichent nulle part.
-- ============================================================================

create table public.faq_items (
  id uuid primary key default extensions.gen_random_uuid(),
  -- La question et la réponse, par langue. `fr` est la référence du produit.
  question jsonb not null,
  answer jsonb not null,
  sort_order integer not null default 0,
  status public.content_status not null default 'draft',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint faq_items_question_fr check (
    jsonb_typeof(question) = 'object' and length(btrim(coalesce(question ->> 'fr', ''))) > 0
  ),
  constraint faq_items_answer_fr check (
    jsonb_typeof(answer) = 'object' and length(btrim(coalesce(answer ->> 'fr', ''))) > 0
  )
);

comment on table public.faq_items is
  'Questions fréquentes du site public : contenu ordonné et publiable, piloté depuis l''administration.';
comment on column public.faq_items.sort_order is
  'Ordre d''affichage. Réglé par move_faq_item, qui échange deux rangs voisins.';

create trigger faq_items_set_updated_at
  before update on public.faq_items
  for each row execute function public.set_updated_at();

create index faq_items_published_order on public.faq_items (status, sort_order);

-- --------------------------------------------------------------------- accès
alter table public.faq_items enable row level security;

revoke all on public.faq_items from public, anon, authenticated;
grant select on public.faq_items to anon, authenticated;
grant insert, update, delete on public.faq_items to authenticated;

-- Un visiteur ne voit que les questions publiées — même par l'API REST. Une
-- question en brouillon est une phrase qu'Aïda n'a pas finie d'écrire.
create policy faq_items_read_published on public.faq_items
  for select to anon, authenticated
  using (status = 'published');

create policy faq_items_read_staff on public.faq_items
  for select to authenticated
  using (public.is_staff(array['admin', 'editor']::public.staff_role[]));

create policy faq_items_write_staff on public.faq_items
  for all to authenticated
  using (public.is_staff(array['admin', 'editor']::public.staff_role[]))
  with check (public.is_staff(array['admin', 'editor']::public.staff_role[]));

-- ----------------------------------------------------------------- l'ordre
-- L'ÉCHANGE DE DEUX RANGS VIT EN BASE, pas dans l'écran.
--
-- Côté formules, le même geste est écrit en TypeScript : deux lectures, deux
-- écritures, et un classement reconstitué dans l'application. Cela marche, et
-- cela ne tient que sur le web. Ici la règle est dans Postgres : iOS et
-- Android réordonneront la FAQ avec le même appel, et deux éditeurs qui
-- cliquent en même temps ne peuvent pas inverser la même paire deux fois —
-- la fonction verrouille les deux lignes.
create or replace function public.move_faq_item(p_id uuid, p_direction text)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_self record;
  v_other record;
begin
  if not public.is_staff(array['admin', 'editor']::public.staff_role[]) then
    raise exception 'Réordonner la FAQ demande un rôle éditorial.' using errcode = 'OL033';
  end if;

  if p_direction not in ('up', 'down') then
    raise exception 'Direction inconnue : %.', p_direction using errcode = 'OL064';
  end if;

  select f.id, f.sort_order into v_self
    from public.faq_items as f
   where f.id = p_id
     for update;

  if v_self.id is null then
    raise exception 'Question fréquente introuvable.' using errcode = 'OL034';
  end if;

  -- La voisine : le rang le plus proche du bon côté. `id` départage les rangs
  -- égaux, pour que l'ordre affiché et l'ordre échangé soient le même.
  if p_direction = 'up' then
    select f.id, f.sort_order into v_other
      from public.faq_items as f
     where (f.sort_order, f.id) < (v_self.sort_order, v_self.id)
     order by f.sort_order desc, f.id desc
     limit 1
       for update;
  else
    select f.id, f.sort_order into v_other
      from public.faq_items as f
     where (f.sort_order, f.id) > (v_self.sort_order, v_self.id)
     order by f.sort_order, f.id
     limit 1
       for update;
  end if;

  -- Déjà en haut, ou déjà en bas : rien à faire, et ce n'est pas une erreur.
  if v_other.id is null then
    return;
  end if;

  -- Rangs égaux (deux questions créées avec le même ordre) : les échanger ne
  -- changerait rien. On les départage.
  if v_self.sort_order = v_other.sort_order then
    update public.faq_items
       set sort_order = v_self.sort_order + case when p_direction = 'up' then 1 else -1 end
     where id = v_self.id;
    return;
  end if;

  update public.faq_items set sort_order = v_other.sort_order where id = v_self.id;
  update public.faq_items set sort_order = v_self.sort_order where id = v_other.id;
end;
$fn$;

comment on function public.move_faq_item is
  'Échange le rang d''une question fréquente avec sa voisine. Rôle éditorial exigé.';

revoke execute on function public.move_faq_item(uuid, text) from public, anon;
grant execute on function public.move_faq_item(uuid, text) to authenticated;

-- ---------------------------------------------------------------------- audit
create or replace function public.audit_faq_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  -- Par `to_jsonb` et jamais par `new.x` : sur un DELETE, PL/pgSQL n'assigne
  -- pas NEW, et lire un de ses champs lèverait une erreur dans un trigger qui
  -- sert les trois opérations.
  v_row jsonb := case tg_op when 'DELETE' then to_jsonb(old) else to_jsonb(new) end;
begin
  perform public.record_audit(
    case tg_op when 'INSERT' then 'faq_created'
               when 'UPDATE' then 'faq_updated'
               else 'faq_deleted' end,
    'faq_item',
    v_row ->> 'id',
    -- Du statut et les premiers mots de la question : du contenu public, jamais
    -- une donnée personnelle.
    jsonb_build_object('status', v_row ->> 'status', 'question', left(v_row -> 'question' ->> 'fr', 80))
  );
  return null;
end;
$fn$;

revoke execute on function public.audit_faq_change() from public, anon, authenticated;

create trigger faq_items_audit
  after insert or update or delete on public.faq_items
  for each row execute function public.audit_faq_change();

-- -------------------------------------------- le contenu existant, déplacé
-- Les six questions de la page d'accueil, reprises telles qu'elles sont
-- écrites aujourd'hui dans `ui_strings`. Aucun texte n'est réécrit ici : une
-- question réécrite à la migration serait une question qu'Aïda n'a pas validée.
insert into public.faq_items (question, answer, sort_order, status)
select
  jsonb_strip_nulls(jsonb_build_object(
    'fr', (select s.value from public.ui_strings as s
            where s.key = format('site.faq.%s.q', n) and s.lang = 'fr'),
    'en', (select s.value from public.ui_strings as s
            where s.key = format('site.faq.%s.q', n) and s.lang = 'en')
  )),
  jsonb_strip_nulls(jsonb_build_object(
    'fr', (select s.value from public.ui_strings as s
            where s.key = format('site.faq.%s.a', n) and s.lang = 'fr'),
    'en', (select s.value from public.ui_strings as s
            where s.key = format('site.faq.%s.a', n) and s.lang = 'en')
  )),
  n * 10,
  'published'
  from generate_series(1, 6) as n
 where exists (
   select 1 from public.ui_strings as s
    where s.key = format('site.faq.%s.q', n) and s.lang = 'fr'
 );

-- Les clés déplacées n'ont plus de lecteur. Les laisser, c'est laisser Aïda
-- corriger un texte qui ne s'affiche plus nulle part.
delete from public.ui_strings
 where key ~ '^site\.faq\.[0-9]+\.(q|a)$';
