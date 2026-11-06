-- CGU et politique de confidentialité : des documents VERSIONNÉS en base.
--
-- Pourquoi pas un fichier Markdown dans le dépôt : corriger une virgule dans
-- les CGU demanderait alors un déploiement, et surtout le consentement déjà
-- recueilli ne pourrait plus être rattaché au texte exact qui a été accepté.
-- Devant la CNIL, c'est cette correspondance qui compte : « ce parent a accepté
-- CETTE version, ce jour-là ».
--
-- Conséquence : une nouvelle version publiée fait repasser tout le monde par
-- l'écran de consentement. C'est voulu, et c'est aussi pourquoi `published_at`
-- est nul par défaut : l'administration prépare un texte sans le déclencher.

create type public.legal_document_type as enum ('terms', 'privacy');

create table public.legal_documents (
  id uuid primary key default extensions.gen_random_uuid(),
  doc_type public.legal_document_type not null,
  version text not null,
  title jsonb not null,
  body jsonb not null,
  -- Nul = brouillon. Daté = publié à cette date (horloge réelle, voir plus bas).
  published_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint legal_documents_version_not_blank check (length(btrim(version)) > 0),
  constraint legal_documents_title_has_fr check (public.has_fr(title)),
  constraint legal_documents_body_has_fr check (public.has_fr(body)),
  constraint legal_documents_type_version_key unique (doc_type, version)
);

comment on table public.legal_documents is
  'CGU et politique de confidentialité, une ligne par version. Le consentement référence la version exacte.';
comment on column public.legal_documents.body is
  'Texte intégral par langue ({"fr": "...", "en": "..."}). Le français est obligatoire.';
comment on column public.legal_documents.published_at is
  'Nul tant que le texte n''est pas publié. Horloge RÉELLE et non app_now : une publication juridique est globale.';

create index legal_documents_published_idx
  on public.legal_documents (doc_type, published_at desc nulls last);

create trigger legal_documents_set_updated_at
  before update on public.legal_documents
  for each row execute function public.set_updated_at();

-- ------------------------------------------------------------------- accès
alter table public.legal_documents enable row level security;

grant select on public.legal_documents to anon, authenticated;
grant insert, update, delete on public.legal_documents to authenticated;

-- Lisible sans compte : les CGU doivent être consultables AVANT l'inscription.
-- Même raisonnement que publish_at sur les exercices : la porte temporelle
-- utilise now() et non app_now(), parce qu'un compte de test décalé ne doit pas
-- lire un texte juridique non encore publié.
create policy legal_documents_read_published on public.legal_documents
  for select to anon, authenticated
  using (published_at is not null and published_at <= now());

-- Écriture réservée aux administrateurs : un éditeur de contenu pédagogique n'a
-- pas à toucher aux CGU.
create policy legal_documents_write_admin on public.legal_documents
  for all to authenticated
  using (public.is_staff(array['admin']::public.staff_role[]))
  with check (public.is_staff(array['admin']::public.staff_role[]));

-- ------------------------------------------------- version courante par type
-- SECURITY DEFINER : la version courante doit être connue même par un parent
-- dont le consentement n'est pas à jour, donc avant toute lecture filtrée.
create or replace function public.current_legal_version(p_type public.legal_document_type)
returns text
language sql
stable
security definer
set search_path = ''
as $fn$
  select version
    from public.legal_documents
   where doc_type = p_type
     and published_at is not null
     and published_at <= now()
   order by published_at desc, created_at desc
   limit 1
$fn$;

comment on function public.current_legal_version is
  'Dernière version publiée pour ce type de document. Nul si aucune publication.';

-- Pas de grant à anon : la liste blanche des fonctions appelables sans compte
-- reste VIDE (test 50_privileges). Un visiteur qui veut lire les CGU lit la
-- table : la politique ci-dessus ne lui montre que les versions publiées.
revoke execute on function public.current_legal_version(public.legal_document_type)
  from public, anon, authenticated;
grant execute on function public.current_legal_version(public.legal_document_type)
  to authenticated;
