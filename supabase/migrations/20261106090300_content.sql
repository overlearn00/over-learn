-- Contenu pédagogique. Les champs traduisibles sont du JSONB par langue, avec
-- le français obligatoire. Le statut gouverne la visibilité côté clients :
-- seul `published` sort de la base (voir les politiques RLS).

create table public.texts (
  id uuid primary key default extensions.gen_random_uuid(),
  slug text not null unique,
  subject_code text not null references public.subjects (code) on update cascade,
  level_code text not null references public.school_levels (code) on update cascade,
  theme text not null,
  title jsonb not null,
  body jsonb not null,
  status public.content_status not null default 'draft',
  created_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint texts_title_has_fr check (public.has_fr(title)),
  constraint texts_body_has_fr check (public.has_fr(body))
);

comment on column public.texts.theme is
  'Thème d''intérêt (pop culture, sport, cuisine…) : c''est le levier de motivation du produit.';

create table public.exercises (
  id uuid primary key default extensions.gen_random_uuid(),
  type public.exercise_type not null,
  subject_code text not null references public.subjects (code) on update cascade,
  level_code text not null references public.school_levels (code) on update cascade,
  -- Un exercice de compréhension est rattaché à son texte.
  text_id uuid references public.texts (id) on delete cascade,
  prompt jsonb not null,
  choices jsonb not null,
  correct_choice_id text not null,
  -- L'explication est OBLIGATOIRE : le produit vérifie la compréhension, une
  -- bonne réponse sans explication n'apprend rien.
  explanation jsonb not null,
  status public.content_status not null default 'draft',
  created_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint exercises_prompt_has_fr check (public.has_fr(prompt)),
  constraint exercises_explanation_has_fr check (public.has_fr(explanation)),
  constraint exercises_choices_is_array
    check (jsonb_typeof(choices) = 'array' and jsonb_array_length(choices) >= 2),
  constraint exercises_correct_choice_exists
    check (public.choices_contain_id(choices, correct_choice_id)),
  constraint exercises_comprehension_needs_text
    check (type <> 'comprehension' or text_id is not null)
);

create index exercises_lookup_idx
  on public.exercises (status, subject_code, level_code);

create table public.badges (
  code text primary key,
  label jsonb not null,
  description jsonb not null,
  icon_name text not null,
  status public.content_status not null default 'draft',
  sort_order integer not null default 0,
  constraint badges_label_has_fr check (public.has_fr(label)),
  constraint badges_description_has_fr check (public.has_fr(description))
);

comment on column public.badges.icon_name is
  'Nom symbolique d''icône, résolu par chaque client. Jamais une URL ni un emoji en dur.';

create trigger texts_set_updated_at
  before update on public.texts
  for each row execute function public.set_updated_at();

create trigger exercises_set_updated_at
  before update on public.exercises
  for each row execute function public.set_updated_at();
