-- L'ÉQUIPE LIT UNE FAMILLE PAR `find_family`, ET PAR RIEN D'AUTRE (ADR 0097).
--
-- Cette fonction vérifie le rôle et le second facteur, ne rend que l'état du compte, et
-- inscrit au journal qui a regardé quel dossier. Aucune ligne n'est modifiée ni
-- supprimée par cette migration.
--
-- Un membre de l'équipe qui est aussi parent garde sa famille : les politiques
-- `*_self` et `*_owner_*` ne regardent que le compte connecté.

drop policy if exists parents_select_staff on public.parents;
drop policy if exists children_select_staff on public.children;
drop policy if exists consents_select_staff on public.consents;

-- Même règle pour l'heure simulée : `test_families` la rend déjà à l'administration.
drop policy if exists app_time_offsets_admin_read on public.app_time_offsets;

-- Le compteur d'essais du code parental ne sert qu'aux fonctions du code. Aucun client
-- ne le lit : la table se ferme entièrement.
drop policy if exists parent_pin_attempts_admin_read on public.parent_pin_attempts;
revoke select on public.parent_pin_attempts from authenticated;

comment on function public.find_family(text) is
  'État d''un compte famille, par adresse exacte, pour l''assistance et l''administration. Seule lecture d''une famille réelle par l''équipe ; chaque appel est inscrit au journal (ADR 0097).';
