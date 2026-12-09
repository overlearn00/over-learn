-- ===========================================================================
-- LA FICHE D'UNE RESSOURCE DE LECTURE, ILLUSTRATION COMPRISE, RENDUE PAR LA BASE
--
-- Lot H, proposé par I4 et consigné dans `docs/ios/logique-a-deplacer.md`.
--
-- CE QUI VIVAIT AU MAUVAIS ENDROIT. `apps/web/lib/resources.ts` lisait `texts`
-- et `lessons` directement et posait lui-même, en TypeScript, deux règles de
-- produit :
--
--   1. la fenêtre de publication (`status = 'published'` et `publish_at` nul ou
--      passé), recopiée à chaque lecture ;
--   2. la jointure sur `media`, qui ne doit rendre l'image que si la FICHE de
--      l'image est publiée — un texte publié dont l'illustration est encore en
--      brouillon s'affiche sans image, jamais avec une image qu'Aïda n'a pas
--      validée.
--
-- Conséquence mesurée : l'onglet « Cours » d'Android a été livré SANS
-- illustration (lot A4), parce que réécrire ces deux filtres en Kotlin aurait
-- été la troisième copie de la même règle. Une illustration affichée selon un
-- filtre recopié est pire qu'une illustration absente : elle peut montrer à un
-- enfant une image dont la fiche n'est pas publiée.
--
-- OÙ ÇA VA, ET POURQUOI PAS AILLEURS. Le critère est qu'un client ne fasse pas
-- deux appels pour afficher un écran.
--
--   * PAS `child_library` : l'illustration n'apparaît QUE sur l'écran de
--     lecture, jamais sur les cartes de la bibliothèque (vérifié dans
--     `apps/web/app/enfant/cours` et dans l'écran iOS). Lui ajouter deux
--     colonnes chargerait chaque ligne d'une liste d'une donnée que personne
--     n'affiche.
--   * PAS `resource_pages` : elle rend un TABLEAU de pages, et trois clients
--     l'appellent déjà. En changer la forme pour y glisser une fiche casserait
--     iOS et Android aujourd'hui, pour un besoin qui est celui du web.
--   * DONC une fonction nouvelle, `resource_detail`, qui rend la fiche ET les
--     pages en une seule réponse. L'écran de lecture du web passe ainsi de deux
--     appels à un, et iOS aura la même porte quand il affichera l'illustration
--     — sans que rien ne change pour lui d'ici là.
--
-- La pagination n'est pas recopiée : `resource_detail` appelle
-- `public.resource_pages`, qui reste l'unique endroit où un texte est découpé.
--
-- CE QUE LE FILTRE SUR `media` PROTÈGE EXACTEMENT, puisque le lecteur suivant
-- se posera la question.
--
-- On ne peut pas PUBLIER un texte dont l'illustration est en brouillon : le flux
-- de publication le refuse (`content_publish_blocker`, « l'image d'illustration
-- n'est pas publiée », OL031). Dans ce sens-là, l'état est impossible.
--
-- Mais il est ATTEIGNABLE dans l'autre : le garde-fou ne contrôle qu'au moment
-- de publier (`if new.status = 'published'`), et rien n'empêche de DÉPUBLIER une
-- image que des textes publiés portent déjà. C'est un vrai geste d'Aïda — une
-- image fausse, mal créditée ou inadaptée se retire sans dépublier les textes
-- avec elle. Le filtre n'est donc pas une défense en profondeur : il est la
-- règle active qui rend ce geste possible sans trou à l'écran. Le test
-- `H1_resource_detail.sql` construit l'état par ce chemin, et vérifie son semis
-- avant de s'appuyer dessus.
--
-- CE QUE LA BASE NE FAIT PAS, ET C'EST VOULU : signer l'adresse de l'image.
-- Une adresse signée est une opération du stockage, valable quelques minutes,
-- demandée avec la session de celui qui regarde. La base rend le CHEMIN et le
-- TEXTE DE REMPLACEMENT — la règle —, chaque client demande l'adresse — la
-- plomberie. Le texte de remplacement voyage avec le chemin parce qu'une
-- illustration sans description n'existe pas pour un enfant qui emploie un
-- lecteur d'écran.
-- ===========================================================================

create or replace function public.resource_detail(
  p_resource_type text,
  p_slug text,
  p_lang text default 'fr'
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_lang text := coalesce(p_lang, 'fr');
  v_id uuid;
  v_slug text;
  v_title jsonb;
  v_subject text;
  v_level text;
  v_media_path text;
  v_media_alt jsonb;
begin
  -- LA FENÊTRE DE PUBLICATION EST POSÉE ICI, UNE FOIS.
  --
  -- `security definer` passe au-dessus de la RLS : le filtre doit donc être
  -- écrit, il ne peut pas être hérité. C'est exactement ce qui le rend utile —
  -- un compte de l'équipe qui ouvre le mode enfant verrait sinon les brouillons
  -- par sa RLS d'écriture, et un enfant ne doit pas lire une leçon selon qui
  -- tient l'appareil.
  --
  -- LA JOINTURE SUR `media` EST UNE JOINTURE EXTERNE, ET SON FILTRE EST DANS LA
  -- CONDITION DE JOINTURE, pas dans le `where` : écrit dans le `where`, le
  -- `m.status = 'published'` ferait disparaître la RESSOURCE ENTIÈRE dès que
  -- son image est en brouillon. C'est la faute classique de cette jointure, et
  -- le test pgTAP la tente.
  if p_resource_type = 'text' then
    select t.id, t.slug, t.title, t.subject_code, t.level_code, m.path, m.alt
      into v_id, v_slug, v_title, v_subject, v_level, v_media_path, v_media_alt
      from public.texts as t
      left join public.media as m
        on m.id = t.media_id
       and m.status = 'published'
     where t.slug = p_slug
       and t.status = 'published'
       and (t.publish_at is null or t.publish_at <= now());
  elsif p_resource_type = 'lesson' then
    select l.id, l.slug, l.title, l.subject_code, l.level_code, m.path, m.alt
      into v_id, v_slug, v_title, v_subject, v_level, v_media_path, v_media_alt
      from public.lessons as l
      left join public.media as m
        on m.id = l.media_id
       and m.status = 'published'
     where l.slug = p_slug
       and l.status = 'published'
       and (l.publish_at is null or l.publish_at <= now());
  else
    -- UN TYPE INCONNU EST UNE FAUTE D'APPEL, PAS UN REFUS MONTRÉ À L'ENFANT.
    --
    -- D'où un SQLSTATE standard (22023, « invalid_parameter_value ») et NON un
    -- code `OLxxx` : les codes du projet ont chacun une clé `error.OLxxx` dans
    -- `ui_strings`, parce qu'ils finissent sous les yeux d'un parent. Ici il
    -- n'y a rien à montrer — aucun écran ne demande un type qui n'existe pas,
    -- et s'il le fait, c'est le code qu'il faut corriger. Le client rend son
    -- message générique, ce qui est le comportement juste pour un cas qui ne
    -- devrait jamais arriver.
    raise exception 'Type de ressource inconnu : %', p_resource_type
      using errcode = '22023';
  end if;

  -- RIEN TROUVÉ RESTE UN `null`, PAS UNE ERREUR. Une ressource dépubliée
  -- pendant qu'un enfant la lit doit rendre « introuvable » et non « échec » :
  -- l'écran dit alors quelque chose de vrai, et propose la sortie.
  if v_id is null then
    return null;
  end if;

  return jsonb_build_object(
    'resource_type', p_resource_type,
    'resource_id', v_id,
    'slug', v_slug,
    'title', v_title,
    'subject_code', v_subject,
    'level_code', v_level,
    -- `null` quand il n'y a pas d'image, ou quand sa fiche n'est pas publiée.
    -- Les deux cas sont NORMAUX et se rendent de la même façon : l'écran
    -- n'affiche pas d'illustration, et ne montre pas d'image cassée.
    'media_path', v_media_path,
    -- Le texte de remplacement reste un JSONB par langue, comme tout champ
    -- traduisible : l'appelant applique la même cascade (langue demandée, puis
    -- repli français) que partout ailleurs. Pas d'image, pas de texte.
    'media_alt', v_media_alt,
    'pages', public.resource_pages(p_resource_type, v_id, v_lang)
  );
end;
$fn$;

comment on function public.resource_detail is
  'Fiche d''une ressource publiée (texte ou leçon) par son adresse : titre, matière, niveau, illustration publiée et pages, en un seul appel.';

revoke execute on function public.resource_detail(text, text, text) from public, anon;
grant execute on function public.resource_detail(text, text, text) to authenticated;
