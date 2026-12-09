-- ===========================================================================
-- LA CARTE D'UN ENFANT PORTE SON AVATAR, ET C'EST LA BASE QUI LE DIT
--
-- Lot J, proposé par I5 et consigné dans `docs/ios/logique-a-deplacer.md`
-- (§ « PR J »), relevé comme écart assumé dans `docs/ios/parite.md`
-- (§ « Écarts assumés, qui restent », point 2).
--
-- CE QUI MANQUAIT. `children_for_device()` rend `id`, `first_name`,
-- `level_code`, `level_label` et `reading_preferences` — pas `children.avatar`.
-- Les cartes de l'espace parent et de « Qui joue ? » portent donc, sur iOS,
-- un rond tokenisé (`ChildAvatarPlaceholder`), alors qu'I5 sait dessiner
-- l'avatar depuis `AvatarArt.swift`. Android est dans le même cas. Un enfant
-- qui a composé son avatar ne le retrouve pas là où son parent le regarde.
--
-- CE QUE LES CLIENTS DESSINENT, EXACTEMENT. Les trois dessinent un avatar à
-- partir de DEUX choses, et pas d'une seule :
--
--   1. le CHOIX : `children.avatar`, un objet `{catégorie: clé de pièce}`
--      (`{"skin": "teint-4", "hair": "cheveux-longs-brun", ...}`) ;
--   2. la TABLE DES FORMES : `avatar_items.key -> avatar_items.shape_key`
--      (`{"teint-4": "skin-4", "cheveux-longs-brun": "hair-long-t2", ...}`).
--
-- La géométrie, elle, est dessinée par chaque client à partir de la clé de
-- forme (`apps/web/components/avatar.tsx`, `AvatarShapes.swift`,
-- `FormesDAvatar.kt`), et l'ADR 0051 la rendra un jour commune
-- (`packages/avatar/shapes.json`). La base ne rend donc NI couleur NI adresse
-- d'image : des clés, et rien d'autre.
--
-- D'OÙ LA FORME RENDUE : LES DEUX, EN UN SEUL APPEL. Chaque profil gagne
--
--   * `avatar`        : le choix tel qu'il est stocké, ou `null` ;
--   * `avatar_shapes` : la table des formes RESTREINTE AUX PIÈCES PORTÉES par
--                       cet enfant, publiées, ou `null`.
--
-- C'est, caractère pour caractère, le couple que les deux dessinateurs
-- existants prennent déjà en paramètre : `<Avatar choice shapes />` sur le web,
-- `AvatarPortrait(choice:shapes:)` sur iOS. Aucun client ne recalcule rien, et
-- aucun n'a de second appel à faire — c'est le critère du brief.
--
-- POURQUOI PAS RENDRE SEULEMENT LES CLÉS DE FORME, déjà résolues par
-- catégorie (`{"skin": "skin-4"}`) ? Ce serait une troisième forme, qu'aucun
-- client ne sait lire aujourd'hui : il faudrait réécrire les trois
-- dessinateurs et l'éditeur d'avatar dans le même lot. La proposition d'I5
-- s'arrêtait, elle, à `avatar` seul — mais alors chaque écran doit lire
-- `avatar_items` lui-même, donc faire DEUX appels pour une carte. Le couple
-- rendu ici est la seule des trois formes qui ne coûte ni un appel de plus ni
-- une réécriture de client.
--
-- POURQUOI ENRICHIR CES DEUX FONCTIONS, ET NON EN ÉCRIRE UNE NOUVELLE. Le
-- critère du lot H s'applique à l'envers ici :
--
--   * `resource_pages` ne pouvait pas être enrichie parce qu'il aurait fallu
--     CHANGER sa forme (un tableau devenu objet) : trois clients cassés.
--   * `children_for_device` et `child_for_device` rendent un objet par profil,
--     et on y AJOUTE deux clés. Rien ne change pour qui ne les lit pas : les
--     décodeurs des trois clients ignorent les clés inconnues (Swift
--     `Decodable` avec `CodingKeys` explicites, kotlinx `ignoreUnknownKeys`,
--     TypeScript qui lit par nom de champ). Vérifié avant d'écrire, sur
--     `ParentModels.swift`, `ParentModels.kt` et `apps/web/lib/session.ts`.
--   * `packages/db/src/database.types.ts` déclare ces deux fonctions comme
--     rendant `Json` : la signature générée ne bouge pas.
--
-- Les deux sont enrichies ENSEMBLE parce qu'elles ont le même contrat depuis
-- l'ADR 0055, et qu'un seul des deux écrans aurait l'avatar sinon.
--
-- LA RESTRICTION AUX PIÈCES PUBLIÉES EST LA RÈGLE, PAS UNE PRÉCAUTION.
-- `set_child_avatar` ne vérifie qu'À L'ÉCRITURE qu'une pièce est publiée et
-- débloquée. Rien n'empêche Aïda de RETIRER ensuite une pièce que des enfants
-- portent déjà — et la migration `20261108090400_avatar_charte_v2.sql` l'a
-- fait elle-même, en repassant en brouillon les formes de la design v0. Une
-- pièce retirée ne doit plus se dessiner : elle sort de `avatar_shapes`, la
-- catégorie reste vide, et le reste de l'avatar s'affiche. C'est exactement ce
-- que les clients font déjà d'une clé absente — « une pièce mal saisie laisse
-- un trou, elle ne casse pas l'écran ».
--
-- `avatar` garde en revanche la clé de pièce retirée : c'est ce que l'enfant a
-- choisi, et l'éditeur d'avatar le lui redemandera à la prochaine
-- modification. Effacer son choix ici serait décider à sa place.
--
-- LE FILTRE `status = 'published'` EST ÉCRIT, BIEN QUE LA RLS LE PORTE. Ces
-- deux fonctions sont `security invoker`, donc la RLS d'`avatar_items`
-- s'applique : `avatar_items_read_published` ne laisse voir que le publié. Mais
-- `avatar_items_write_staff` est `for all` : un compte à la fois famille et
-- ÉQUIPE — celui d'Ibrahima, celui d'Aïda — verrait par sa RLS d'écriture les
-- pièces en brouillon, et sa carte dessinerait une pièce que personne d'autre
-- ne voit. Le même raisonnement que la fenêtre de publication de
-- `resource_detail` : ce qui est montré ne doit pas dépendre de qui tient
-- l'appareil.
--
-- CE QUE CETTE MIGRATION NE COLLECTE PAS : rien. `children.avatar` existe
-- depuis `20261106130600`, il est déjà lisible par le parent sous RLS, et
-- aucune jointure nouvelle ne sort de la famille. Les fonctions restent
-- `security invoker`, avec le filtre `parent_id = auth.uid()` DANS LE CORPS —
-- c'est lui qui protège d'un compte d'équipe, et il n'a pas bougé (ADR 0055).
--
-- Aucun `now()` : il n'y a aucune date dans ce que ces fonctions rendent.
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 1. LES PROFILS DE LA FAMILLE
--
-- `left join lateral` et non une sous-requête corrélée dans le
-- `jsonb_build_object` : la table des formes est agrégée UNE FOIS par enfant,
-- et `jsonb_object_agg` rend `null` quand aucune pièce portée n'est publiée —
-- la nullité vient de l'agrégat, elle n'est pas écrite à la main.
-- ---------------------------------------------------------------------------

create or replace function public.children_for_device()
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $fn$
  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', c.id,
        'first_name', c.first_name,
        'level_code', c.level_code,
        'level_label', l.label,
        'reading_preferences', c.reading_preferences,
        -- LE CHOIX, tel qu'il est stocké. `{}` devient `null` : un enfant sans
        -- avatar est le cas le plus fréquent au premier lancement, et une carte
        -- doit pouvoir l'afficher sans rien interpréter. `nullif` et non un
        -- `case` : la colonne est `not null` et contrainte à un objet.
        'avatar', nullif(c.avatar, '{}'::jsonb),
        -- LA TABLE DES FORMES des pièces portées. `null` quand il n'y a rien à
        -- dessiner — jamais `{}`, pour que les deux clés se lisent de la même
        -- façon.
        'avatar_shapes', worn.shapes
      )
      order by c.created_at
    ),
    '[]'::jsonb
  )
    from public.children as c
    left join public.school_levels as l on l.code = c.level_code
    left join lateral (
      select jsonb_object_agg(ai.key, ai.shape_key) as shapes
        from public.avatar_items as ai
       where ai.status = 'published'
         and ai.key in (select worn_key.value from jsonb_each_text(c.avatar) as worn_key)
    ) as worn on true
   where c.parent_id = auth.uid();
$fn$;

comment on function public.children_for_device is
  'Les profils enfants DE CE COMPTE, dans l''ordre de création, avatar compris. Le filtre parent_id = auth.uid() est dans le corps : la RLS seule laisse un compte d''équipe lire tous les enfants (children_select_staff). `avatar` est le choix stocké (null si aucun), `avatar_shapes` la table clé de pièce -> clé de forme des pièces PORTÉES et PUBLIÉES (null si aucune) : le couple exact que les trois clients dessinent, en un seul appel. Rend [] sans session.';

revoke execute on function public.children_for_device() from public, anon;
grant execute on function public.children_for_device() to authenticated;

-- ---------------------------------------------------------------------------
-- 2. UN PROFIL, LE MÊME CONTRAT
--
-- Même couple, même nullité, même filtre explicite. Deux formes différentes
-- pour la même carte seraient deux dessinateurs à écrire.
-- ---------------------------------------------------------------------------

create or replace function public.child_for_device(p_child_id uuid)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $fn$
  select jsonb_build_object(
           'id', c.id,
           'first_name', c.first_name,
           'level_code', c.level_code,
           'level_label', l.label,
           'reading_preferences', c.reading_preferences,
           'avatar', nullif(c.avatar, '{}'::jsonb),
           'avatar_shapes', worn.shapes
         )
    from public.children as c
    left join public.school_levels as l on l.code = c.level_code
    left join lateral (
      select jsonb_object_agg(ai.key, ai.shape_key) as shapes
        from public.avatar_items as ai
       where ai.status = 'published'
         and ai.key in (select worn_key.value from jsonb_each_text(c.avatar) as worn_key)
    ) as worn on true
   where c.id = p_child_id
     and c.parent_id = auth.uid();
$fn$;

comment on function public.child_for_device is
  'Un profil enfant, avatar compris, ou null si ce profil n''appartient pas au compte appelant. Même filtre explicite et même couple avatar / avatar_shapes que children_for_device : c''est ce filtre qui a manqué à selectChildAction (audit de la PR 18, point 3).';

revoke execute on function public.child_for_device(uuid) from public, anon;
grant execute on function public.child_for_device(uuid) to authenticated;
