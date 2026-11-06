-- Visibilité : publié ET date de publication atteinte.
--
-- Choix important : la porte temporelle utilise now(), PAS app_now().
-- La simulation du temps appartient à un compte de test (séries de jours,
-- badges, abonnement). La publication éditoriale est GLOBALE : si elle suivait
-- l'heure d'un compte, un compte de test décalé de deux jours lirait un contenu
-- non encore publié. Ce serait une fuite, pas une facilité de test.

drop policy exercises_read_published on public.exercises;
drop policy texts_read_published on public.texts;

create policy exercises_read_published on public.exercises
  for select to anon, authenticated
  using (status = 'published' and (publish_at is null or publish_at <= now()));

create policy texts_read_published on public.texts
  for select to anon, authenticated
  using (status = 'published' and (publish_at is null or publish_at <= now()));
