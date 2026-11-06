-- Dernier trou de la même famille : PUBLIC.
--
-- La migration précédente a retiré les privilèges par défaut d'anon et
-- authenticated, mais PostgreSQL accorde aussi EXECUTE à PUBLIC sur toute
-- fonction nouvellement créée — et anon est membre de PUBLIC. Une fonction
-- écrite après le durcissement repartait donc ouverte :
--   prevent_last_admin_removal | =X/postgres  <- PUBLIC
--
-- On coupe donc aussi par défaut pour PUBLIC. Une fonction créée demain naîtra
-- exécutable par personne, et il faudra un grant explicite — ce qui est le but.

alter default privileges in schema public revoke all on functions from public;
revoke execute on all functions in schema public from public;
