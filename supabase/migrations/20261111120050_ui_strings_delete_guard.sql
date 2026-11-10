-- ============================================================================
-- UN TEXTE D'INTERFACE NE POUVAIT PAS ÊTRE SUPPRIMÉ. EN SILENCE.
--
-- Trouvé en écrivant la phase F, en voulant retirer douze clés devenues
-- inutiles (les questions fréquentes, passées dans leur propre table).
--
-- `ui_strings_role_guard` garde les trois opérations — INSERT, UPDATE et
-- DELETE — et finit par `return new`. Sur un DELETE, PL/pgSQL n'assigne pas
-- NEW : la fonction rend donc NULL, et un trigger BEFORE qui rend NULL
-- ANNULE la ligne. Conséquence exacte : `delete from ui_strings …` répond
-- « DELETE 0 » et ne supprime rien. Aucune erreur, aucun refus, aucune trace.
--
-- Ce n'était pas théorique : `TACHES.md` note depuis la PR 19 que les clés
-- `.one`, devenues inutiles, sont « à supprimer depuis l'administration si
-- Aïda le souhaite ». Elle aurait cliqué, l'écran aurait confirmé, et la clé
-- serait restée.
--
-- La garde de rôle, elle, est juste et reste : seuls les rôles de
-- `ui_strings_edit_roles` touchent aux textes, et les migrations (sans
-- `auth.uid()`) passent. On corrige seulement ce que le trigger REND.
-- ============================================================================

create or replace function public.ui_strings_role_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  -- Les migrations et le seed écrivent sans `auth.uid()` : c'est ainsi que les
  -- textes de référence sont livrés.
  if auth.uid() is not null
     and not public.is_staff(
           public.app_setting_roles(
             'ui_strings_edit_roles',
             array['admin', 'editor']::public.staff_role[]
           )
         ) then
    raise exception 'Votre rôle ne permet pas de modifier les textes de l''interface.'
      using errcode = 'OL036';
  end if;

  -- Sur un DELETE, NEW n'est pas assigné : rendre NEW rendrait NULL, et un
  -- trigger BEFORE qui rend NULL annule l'opération sans rien dire.
  return coalesce(new, old);
end;
$fn$;

comment on function public.ui_strings_role_guard is
  'Garde de rôle sur les textes d''interface. Rend coalesce(new, old) : un DELETE doit passer, pas être annulé en silence.';

revoke execute on function public.ui_strings_role_guard() from public, anon, authenticated;
