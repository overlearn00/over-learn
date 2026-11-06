-- Le haché du code parental ne doit être lisible par PERSONNE côté client.
--
-- Défaut corrigé : `grant select on public.parents to authenticated` portait
-- sur TOUTE la table, donc sur pin_hash. La RLS limitait bien la lecture à sa
-- propre ligne, mais c'est insuffisant : un code à quatre chiffres n'a que
-- 10 000 combinaisons. Avec le haché en main, on le retrouve hors ligne en
-- quelques secondes, et le verrou de l'espace parent ne vaut plus rien.
--
-- Les privilèges de colonne s'appliquent au RÔLE : exclure pin_hash ici le
-- ferme aussi pour le personnel, qui n'a aucune raison de le lire non plus.

revoke select on public.parents from authenticated;

grant select (id, display_name, locale, is_test_account, created_at)
  on public.parents to authenticated;

comment on column public.parents.pin_hash is
  'Code d''accès à l''espace parent, haché (bcrypt). Aucun rôle client n''a le privilège de le lire : seules les fonctions set_parent_pin et verify_parent_pin y touchent.';
