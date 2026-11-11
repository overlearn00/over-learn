-- UN GESTE, UNE LIGNE DE JOURNAL.
--
-- Constaté en supprimant la formule `[QA]` de la recette, le 11 novembre 2026,
-- c'est-à-dire à la première utilisation réelle de la suppression. Le journal
-- a écrit DEUX lignes pour un seul clic :
--
--   « Formule supprimée · qa-recette-manuelle »
--   « Contenu supprimé · [QA] Formule de recette »
--
-- Les deux sont vraies, et c'est bien le problème. `plans` a son propre
-- déclencheur d'audit depuis la phase F — il trace création, modification et
-- suppression, quel que soit le chemin — et `delete_content` ajoutait la
-- sienne. Un journal qui compte deux fois est un journal dont on se méfie, et
-- on ne s'en méfie jamais à moitié.
--
-- CELLE QUI RESTE EST CELLE DU DÉCLENCHEUR, et pas l'inverse : elle couvre
-- TOUS les chemins, y compris une suppression qui ne passerait pas par
-- `delete_content`. Une ligne écrite par la fonction qui supprime ne dit rien
-- de ce que fait le voisin ; une ligne écrite par la table dit tout.
--
-- CE QUI LUI MANQUAIT, et qu'on lui donne ici : le NOM de la formule. Elle
-- n'inscrivait que le code (`qa-recette-manuelle`), et c'est le défaut n° 10
-- de la recette qui revenait par la petite porte — une ligne de journal doit
-- dire de quoi elle parle, en mots.

create or replace function public.audit_plan_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_old jsonb := case when tg_op = 'INSERT' then '{}'::jsonb else to_jsonb(old) end;
  v_new jsonb := case when tg_op = 'DELETE' then '{}'::jsonb else to_jsonb(new) end;
  v_changes jsonb := '{}'::jsonb;
  v_key text;
begin
  for v_key in
    select k from jsonb_object_keys(v_old || v_new) as k
     where k not in ('updated_at', 'created_at')
  loop
    if (v_old -> v_key) is distinct from (v_new -> v_key) then
      v_changes := v_changes
        || jsonb_build_object(v_key, jsonb_build_object('from', v_old -> v_key, 'to', v_new -> v_key));
    end if;
  end loop;

  perform public.record_audit(
    case tg_op when 'INSERT' then 'plan_created'
               when 'UPDATE' then 'plan_updated'
               else 'plan_deleted' end,
    'plan',
    coalesce(v_new ->> 'code', v_old ->> 'code'),
    -- La photo du nom, à côté du détail des colonnes. `content_title_snapshot`
    -- connaît déjà les cinq façons dont ces tables nomment leur titre : une
    -- formule par son `name`, en français.
    v_changes || jsonb_build_object(
      'title',
      public.content_title_snapshot(case when tg_op = 'DELETE' then v_old else v_new end)
    )
  );

  return null;
end;
$fn$;

revoke execute on function public.audit_plan_change() from public, anon, authenticated;

-- --------------------------------------------------------------------------
-- `delete_content` se tait sur les formules : la table parle déjà pour elles.
create or replace function public.delete_content(p_entity text, p_id uuid)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_reason text;
  v_title text;
  v_row jsonb;
begin
  -- `content_delete_check` vérifie le rôle et lève OL033 : on ne le refait pas.
  v_reason := public.content_delete_check(p_entity, p_id);

  if v_reason is not null then
    raise exception 'Suppression impossible : %.', v_reason using errcode = 'OL065';
  end if;

  -- Le titre est lu AVANT la suppression : après, il n'y a plus rien à lire,
  -- et le journal porterait une ligne muette (recette du 11 novembre 2026,
  -- n° 10).
  if p_entity = 'exercise' then
    select to_jsonb(e) into v_row from public.exercises as e where e.id = p_id;
  elsif p_entity = 'text' then
    select to_jsonb(t) into v_row from public.texts as t where t.id = p_id;
  elsif p_entity = 'lesson' then
    select to_jsonb(l) into v_row from public.lessons as l where l.id = p_id;
  elsif p_entity = 'faq_item' then
    select to_jsonb(f) into v_row from public.faq_items as f where f.id = p_id;
  end if;

  -- `content_title_snapshot` connaît les cinq façons dont ces tables nomment
  -- leur titre : un exercice par sa consigne, une question fréquente par sa
  -- question, une formule par son nom.
  v_title := public.content_title_snapshot(coalesce(v_row, '{}'::jsonb));

  if p_entity = 'exercise' then
    delete from public.exercises where id = p_id;
  elsif p_entity = 'text' then
    delete from public.texts where id = p_id;
  elsif p_entity = 'lesson' then
    delete from public.lessons where id = p_id;
  elsif p_entity = 'faq_item' then
    delete from public.faq_items where id = p_id;
  elsif p_entity = 'plan' then
    delete from public.plans where id = p_id;
  end if;

  -- PAS DE LIGNE POUR UNE FORMULE : `plans_audit` en écrit déjà une, et elle
  -- la verrait passer même si cette fonction n'existait pas.
  if p_entity <> 'plan' then
    perform public.record_audit(
      'content_deleted',
      p_entity,
      p_id::text,
      jsonb_build_object('title', v_title)
    );
  end if;
end;
$fn$;

comment on function public.delete_content is
  'Supprime un élément qui n''a servi à personne : brouillon jamais publié, jamais répondu — ou formule sans tarif Stripe. Lève OL065 avec le motif sinon. Le geste est inscrit au journal UNE fois : par cette fonction, ou par le déclencheur de la table quand elle en a un.';

revoke execute on function public.delete_content(text, uuid) from public, anon;
grant execute on function public.delete_content(text, uuid) to authenticated;
