-- ============================================================================
-- LE CONFORT DE LECTURE S'ÉCRIT PAR LA BASE.
--
-- Déplacement S1 de `docs/ios/logique-a-deplacer.md`. Jusqu'ici, deux endroits
-- de `apps/web` tenaient la règle :
--
--   * `saveReadingPreferencesAction` bornait cinq valeurs avec des `clamp`
--     écrits en TypeScript et validait la police contre une liste ;
--   * `setThemeAction` RELISAIT `children.reading_preferences`, fusionnait le
--     thème dedans, puis réécrivait l'objet entier.
--
-- DEUX DÉFAUTS, ET LE SECOND EST LE PLUS GRAVE.
--
-- 1. DEUX CLIENTS, DEUX JEUX DE BORNES. Les bornes vivaient dans le code web.
--    Le jour où une version iOS envoie une taille de `2.0`, elle est écrite
--    telle quelle, et l'écran de lecture devient inutilisable jusqu'à ce qu'un
--    adulte comprenne pourquoi. Une règle qui protège l'enfant ne peut pas
--    vivre dans un client sur trois.
--
-- 2. LA FUSION ÉTAIT UNE COURSE. « Lire, modifier, réécrire » depuis le client
--    veut dire que deux appareils qui écrivent en même temps se perdent l'un
--    l'autre : un enfant qui règle son interligne sur la tablette pendant que
--    son frère change de thème sur le téléphone perd l'un des deux réglages.
--    Ici, un argument à `null` veut dire « ne touche pas à cette clé », la
--    fusion est faite par Postgres dans UNE seule instruction, et la course
--    n'existe plus.
--
-- 3. ET LA FONCTION NE SUFFISAIT PAS À TENIR SA PROPRE PROMESSE. Première
--    version de ce fichier : `security invoker`, en s'appuyant sur la
--    politique `children_owner_all` pour la filiation. Le raisonnement était
--    juste sur la filiation et FAUX sur l'essentiel. `20261106090500_rls.sql`
--    accorde `update` sur TOUTE la table `public.children` au rôle
--    `authenticated` : n'importe quel client un peu modifié écrivait
--    directement dans `reading_preferences` et passait à côté des bornes, de
--    la liste des polices et de la liste des thèmes. Le commentaire disait
--    « seule cette fonction écrit cette colonne » ; c'était un souhait.
--
-- SECURITY DEFINER, ET LE PRIVILÈGE RETIRÉ À L'APPELANT. La promesse est
-- maintenant TENUE, et par la seule méthode qui la tienne : le rôle
-- `authenticated` perd `update` sur la colonne `reading_preferences` (révocation
-- par COLONNE, plus bas dans ce fichier), donc le chemin direct est fermé ; et
-- comme un appelant qui n'a plus le privilège ne pourrait plus passer par la
-- fonction non plus, celle-ci devient `security definer` pour écrire sous le
-- rôle du propriétaire.
--
-- Ce que `DEFINER` coûte, et comment c'est payé :
--
--   * la RLS ne garde plus l'écriture, donc la filiation est vérifiée À LA MAIN
--     par `and c.parent_id = auth.uid()` dans le `where` de l'UPDATE. Dans le
--     `where`, et non dans un `if` séparé : c'est ce qui fait qu'un enfant d'un
--     autre compte ne touche AUCUNE ligne et rend `null`, exactement comme
--     avant, au lieu de lever une exception qui apprendrait que la ligne existe ;
--   * `set search_path = ''` n'est plus une précaution de confort mais une
--     obligation, et tous les noms sont qualifiés (`public.`, `auth.`) ;
--   * la fonction reste refusée à `anon` et à `public` : `DEFINER` élève le
--     privilège de ceux qui peuvent l'appeler, donc qui peut l'appeler est la
--     vraie frontière.
--
-- `children_select_staff` n'ouvre que le SELECT : un compte à la fois famille et
-- équipe peut LIRE un autre enfant, et le `parent_id = auth.uid()` ci-dessus
-- l'empêche de l'écrire — y compris maintenant que la RLS ne s'en mêle plus.
-- ADR 0059.
--
-- LES DÉFAUTS SONT RECOPIÉS ICI UNE FOIS depuis `apps/web/lib/reading.ts`
-- (`DEFAULT_READING_PREFERENCES`) et `apps/web/lib/theme.ts` (`DEFAULT_THEME`).
-- À partir de maintenant, c'est cette fonction qui fait référence ; le web n'en
-- garde qu'une copie de PRÉSENTATION, pour afficher une ligne déjà écrite.
-- ============================================================================

create function public.set_reading_preferences(
  p_child_id uuid,
  -- `default null` partout, et ce n'est pas du confort d'appel : c'est le
  -- contrat. Un argument absent est une clé qu'on ne touche pas.
  p_size numeric default null,
  p_line numeric default null,
  p_letter numeric default null,
  p_rate numeric default null,
  p_font text default null,
  p_theme text default null
)
returns jsonb
language plpgsql
-- DEFINER : l'appelant n'a plus `update` sur `reading_preferences` (révocation
-- par colonne en fin de fichier), donc c'est le propriétaire de la fonction qui
-- écrit. La contrepartie est vérifiée à la main dans le `where` de l'UPDATE.
security definer
-- Obligatoire ici, et non plus une précaution : sur une fonction DEFINER, un
-- `search_path` laissé libre laisserait un appelant détourner un nom non
-- qualifié vers une table à lui. Tous les noms de ce corps sont qualifiés.
set search_path = ''
as $fn$
declare
  v_fonts constant text[] := array['lexend', 'atkinson', 'opendyslexic'];
  v_themes constant text[] := array['auto', 'light', 'dark'];

  -- Recopiés une fois depuis `lib/reading.ts` et `lib/theme.ts`.
  v_defaults constant jsonb := jsonb_build_object(
    'size', 1,
    'line', 1.8,
    'letter', 0,
    'rate', 1,
    'font', 'lexend',
    'theme', 'auto'
  );

  -- La chaîne vide n'est pas un choix de police ni de thème : elle vaut
  -- l'absence d'argument, comme ailleurs dans ce schéma.
  v_font text := nullif(btrim(coalesce(p_font, '')), '');
  v_theme text := nullif(btrim(coalesce(p_theme, '')), '');

  /*
    UNE VALEUR QUI N'EST PAS UN NOMBRE RÉEL N'EST PAS UN CHOIX.

    `NaN` et les infinis ne sont pas « hors bornes », ils ne disent rien : on
    les traite donc comme un argument absent, et la clé reste où elle est.
    Côté navigateur, `JSON.stringify(NaN)` donne déjà `null` — les deux chemins
    racontent la même histoire, et aucun ne remet un réglage à zéro par
    accident.

    Sans cette ligne, `least(greatest(x, min), max)` ramènerait `NaN` au
    MAXIMUM : dans l'ordre des `numeric`, `NaN` est plus grand que tout.
  */
  v_size numeric := case when p_size::text in ('NaN', 'Infinity', '-Infinity') then null else p_size end;
  v_line numeric := case when p_line::text in ('NaN', 'Infinity', '-Infinity') then null else p_line end;
  v_letter numeric := case when p_letter::text in ('NaN', 'Infinity', '-Infinity') then null else p_letter end;
  v_rate numeric := case when p_rate::text in ('NaN', 'Infinity', '-Infinity') then null else p_rate end;

  v_patch jsonb := '{}'::jsonb;
  v_written jsonb;
begin
  /*
    UN NOMBRE HORS BORNES EST RAMENÉ, UNE POLICE INCONNUE EST REFUSÉE.

    La différence est voulue. Un curseur qui glisse trop loin est un geste
    maladroit : le ramener donne à l'enfant le réglage le plus proche de ce
    qu'il voulait, et refuser lui rendrait un écran inchangé sans explication.
    Une police ou un thème hors liste, en revanche, ne peut venir d'aucun geste
    — les deux listes sont fermées et l'interface n'offre que leurs valeurs.
    C'est donc un client modifié ou un défaut de programmation, et le silence
    serait pire : la préférence retomberait sur le défaut sans que personne ne
    sache pourquoi.
  */
  if v_font is not null and not (v_font = any (v_fonts)) then
    raise exception 'Police de lecture inconnue : %.', v_font
      using errcode = 'OL070';
  end if;

  if v_theme is not null and not (v_theme = any (v_themes)) then
    raise exception 'Thème inconnu : %.', v_theme
      using errcode = 'OL071';
  end if;

  -- Les validations passent AVANT l'écriture, et donc avant de savoir si la
  -- ligne existe : un refus de police ne dit rien sur l'enfant visé.
  if v_size is not null then
    v_patch := v_patch || jsonb_build_object('size', least(greatest(v_size, 1), 1.6));
  end if;
  if v_line is not null then
    v_patch := v_patch || jsonb_build_object('line', least(greatest(v_line, 1.4), 2.6));
  end if;
  if v_letter is not null then
    v_patch := v_patch || jsonb_build_object('letter', least(greatest(v_letter, 0), 0.12));
  end if;
  if v_rate is not null then
    v_patch := v_patch || jsonb_build_object('rate', least(greatest(v_rate, 0.5), 1.4));
  end if;
  if v_font is not null then
    v_patch := v_patch || jsonb_build_object('font', v_font);
  end if;
  if v_theme is not null then
    v_patch := v_patch || jsonb_build_object('theme', v_theme);
  end if;

  /*
    UNE SEULE INSTRUCTION, DONC AUCUNE COURSE.

    Trois couches de `||`, dans cet ordre :

      1. ce qui est stocké reste stocké — une clé que cette fonction ne connaît
         pas (un client plus récent, une expérience) n'est pas détruite au
         passage ;
      2. les six clés connues sont remises en forme : une clé absente ou d'un
         ancien type retombe sur son défaut, exactement comme le fait
         `readPreferences` côté web aujourd'hui, et une ligne à `{}` ressort
         complète ;
      3. le correctif demandé par l'appelant passe en dernier.

    Les valeurs DÉJÀ stockées ne sont pas ramenées dans les bornes : elles ne
    sont pas la demande de l'appelant. Et cette fois la phrase « seule cette
    fonction écrit cette colonne » est vraie, parce que le privilège a été
    retiré à l'appelant : plus rien ne peut y déposer un nombre hors bornes.
    Restent les lignes écrites AVANT cette migration, que personne ne ramène —
    elles ressortent remises en forme clé par clé, pas bornées.
  */
  update public.children as c
     set reading_preferences =
           c.reading_preferences
        || jsonb_build_object(
             'size',
             case when jsonb_typeof(c.reading_preferences -> 'size') = 'number'
                  then c.reading_preferences -> 'size' else v_defaults -> 'size' end,
             'line',
             case when jsonb_typeof(c.reading_preferences -> 'line') = 'number'
                  then c.reading_preferences -> 'line' else v_defaults -> 'line' end,
             'letter',
             case when jsonb_typeof(c.reading_preferences -> 'letter') = 'number'
                  then c.reading_preferences -> 'letter' else v_defaults -> 'letter' end,
             'rate',
             case when jsonb_typeof(c.reading_preferences -> 'rate') = 'number'
                  then c.reading_preferences -> 'rate' else v_defaults -> 'rate' end,
             'font',
             case when c.reading_preferences ->> 'font' = any (v_fonts)
                  then c.reading_preferences -> 'font' else v_defaults -> 'font' end,
             'theme',
             case when c.reading_preferences ->> 'theme' = any (v_themes)
                  then c.reading_preferences -> 'theme' else v_defaults -> 'theme' end
           )
        || v_patch
   -- LA FILIATION, VÉRIFIÉE ICI ET NULLE PART AILLEURS. La fonction est
   -- `DEFINER` : la politique `children_owner_all` ne s'applique plus, donc ce
   -- prédicat EST toute la garde. Il est dans le `where` pour que « pas à toi »
   -- et « n'existe pas » restent indistinguables : zéro ligne touchée, `null`
   -- rendu, aucune exception qui révélerait qu'un identifiant existe.
   where c.id = p_child_id
     and c.parent_id = auth.uid()
  returning c.reading_preferences into v_written;

  /*
    AUCUNE LIGNE TOUCHÉE : ON REND `null`, ET RIEN D'AUTRE.

    L'enfant d'un autre compte et un identifiant inventé donnent le MÊME
    résultat. C'est volontaire : lever une exception « enfant introuvable »
    apprendrait à un appelant curieux quels identifiants existent, et la
    filiation est précisément ce qu'on ne veut pas lui laisser deviner. Le
    client, lui, n'a rien à faire d'autre — il n'avait aucun réglage à
    afficher.
  */
  return v_written;
end;
$fn$;

comment on function public.set_reading_preferences is
  'Écrit les préférences de lecture d''un enfant et rend l''objet complet après écriture, ou null si aucune ligne n''a été touchée. Un argument à null laisse la clé inchangée, ce qui ferme la course entre deux appareils. Les nombres hors bornes sont ramenés ; une police (OL070) ou un thème (OL071) hors liste est refusé.';

revoke execute on function public.set_reading_preferences(
  uuid, numeric, numeric, numeric, numeric, text, text
) from public, anon;

grant execute on function public.set_reading_preferences(
  uuid, numeric, numeric, numeric, numeric, text, text
) to authenticated;

-- ============================================================================
-- LE CHEMIN DIRECT EST FERMÉ : PLUS D'UPDATE SUR LA COLONNE.
--
-- C'est la moitié qui manquait. `20261106090500_rls.sql` fait
-- `grant select, insert, update, delete on public.children to authenticated`,
-- donc jusqu'ici un client modifié écrivait `reading_preferences` à la main et
-- la fonction ci-dessus n'était qu'une politesse.
--
-- On révoque l'UPDATE de table, puis on ne rend QUE les trois colonnes qu'un
-- parent modifie vraiment : `first_name` et `level_code` (l'écran des profils
-- enfants) et `avatar` (l'écran avatar). Révoquer l'UPDATE sans rendre ces
-- trois-là aurait empêché un parent de renommer son enfant ou de corriger son
-- niveau : ce n'est pas une sécurité, c'est une panne.
--
-- `reading_preferences` n'est pas rendue : elle s'écrit par la fonction
-- ci-dessus, et par elle seule. C'est tout l'objet de ce fichier.
--
-- `id`, `parent_id` et `created_at` ne sont pas rendues non plus. Aucun écran
-- ne les écrit, et un privilège que personne n'emploie n'est pas un détail de
-- périmètre : c'est une porte laissée ouverte dans une table d'enfants
-- mineurs. Le trigger `children_parent_is_immutable` garde toujours le
-- déplacement d'un profil avec son code parlant OL007 — pour les rôles qui,
-- eux, ont le privilège : `service_role`, les semences, l'admin. Côté client,
-- le refus arrive désormais plus tôt, au privilège, et il est nu : 42501.
-- Les deux refus sont vérifiés en pgTAP, et la liste exacte des colonnes
-- rendues est épinglée par `has_column_privilege`, pour qu'une migration
-- future qui réaccorderait `parent_id` fasse échouer la CI.
--
-- `service_role` n'est pas concerné : il contourne ces privilèges, et c'est
-- lui qui sert les semences et l'admin.
-- ============================================================================

revoke update on public.children from authenticated;

grant update (first_name, level_code, avatar)
  on public.children to authenticated;

comment on column public.children.reading_preferences is
  'Confort de lecture de l''enfant. ÉCRIT UNIQUEMENT par public.set_reading_preferences : le rôle authenticated n''a pas le privilège UPDATE sur cette colonne, pour que les bornes et les deux listes fermées ne puissent pas être contournées par un client modifié (ADR 0059).';

-- ============================================================================
-- LES DEUX PHRASES DE REFUS, ÉCRITES POUR LE CLIENT QUI LES MONTRERA.
--
-- Soyons exacts sur qui les lit : AUJOURD'HUI, PERSONNE. Les deux actions
-- serveur du web avalent l'échec dans `console.error` et rendent `void` ; elles
-- n'appellent jamais `dbErrorKey`, donc aucune de ces deux phrases ne peut
-- atteindre un écran. C'est volontaire — un changement de couleurs ou un
-- curseur de confort ne vaut pas un écran d'erreur au milieu d'une lecture.
--
-- Elles sont écrites maintenant parce que iOS mappera le code en I4, et que le
-- jour où un client décide de montrer le refus, la phrase doit déjà exister et
-- être relue par Aïda. Sans ligne `ui_strings`, le traducteur rendrait une
-- chaîne VIDE (sa règle : jamais la clé brute à l'écran), et le client qui
-- voudrait parler n'aurait rien à dire.
--
-- Et puisque ces deux phrases sont des LIGNES et non du code, Aïda les
-- reformule depuis l'admin, sans migration ni déploiement — c'est tout l'objet
-- de l'ADR 0004, et il vaut aussi pour un texte que personne ne lit encore.
--
-- Le ton suit la charte : on dit ce qui empêche, et jamais « erreur ».
-- ============================================================================

insert into public.ui_strings (key, lang, value, context) values
  ('error.OL070', 'fr',
   'Cette police de lecture n''existe pas. Rechargez la page et choisissez-en une dans la liste.',
   'Refus de la base : police hors liste'),
  ('error.OL070', 'en',
   'That reading font does not exist. Reload the page and pick one from the list.',
   'Database refusal: font outside the list'),

  ('error.OL071', 'fr',
   'Ce réglage de couleurs n''existe pas. Rechargez la page et choisissez Automatique, Clair ou Sombre.',
   'Refus de la base : thème hors liste'),
  ('error.OL071', 'en',
   'That colour setting does not exist. Reload the page and pick Automatic, Light or Dark.',
   'Database refusal: theme outside the list');
