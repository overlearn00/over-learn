-- Référentiels. Volontairement en TABLES et non en enums ou en constantes de
-- code : Aïda doit pouvoir ouvrir un niveau ou une matière sans migration ni
-- déploiement. Document de référence : le Pitch, CP -> Terminale ; ouvrir ou
-- fermer un niveau reste une écriture sur is_active, pas une migration.

create table public.languages (
  code text primary key,
  label jsonb not null,
  is_rtl boolean not null default false,
  is_active boolean not null default false,
  sort_order integer not null default 0,
  constraint languages_label_has_fr check (public.has_fr(label))
);

comment on column public.languages.is_rtl is
  'Sens d''écriture : l''arabe est prévu, le code doit déjà lire cette colonne.';

create table public.school_levels (
  code text primary key,
  label jsonb not null,
  cycle public.school_cycle not null,
  sort_order integer not null,
  is_active boolean not null default false,
  constraint school_levels_label_has_fr check (public.has_fr(label))
);

create unique index school_levels_sort_order_key on public.school_levels (sort_order);

create table public.subjects (
  code text primary key,
  label jsonb not null,
  is_active boolean not null default false,
  sort_order integer not null default 0,
  constraint subjects_label_has_fr check (public.has_fr(label))
);

-- Textes d'interface. Une correction de libellé = un UPDATE, pas un déploiement.
create table public.ui_strings (
  key text not null,
  lang text not null references public.languages (code) on update cascade,
  value text not null,
  context text,
  updated_at timestamptz not null default now(),
  primary key (key, lang),
  constraint ui_strings_value_not_blank check (length(btrim(value)) > 0)
);

comment on column public.ui_strings.context is
  'À quoi sert cette clé, pour la personne qui traduit. Jamais affiché.';

create trigger ui_strings_set_updated_at
  before update on public.ui_strings
  for each row execute function public.set_updated_at();
