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
-- SECURITY INVOKER, ET C'EST UN CHOIX. La politique `children_owner_all`
-- vérifie déjà la filiation en écriture (`using` et `with check` sur
-- `parent_id = auth.uid()`) : une écriture sur l'enfant d'un autre compte ne
-- touche aucune ligne, donc la fonction n'a rien à vérifier elle-même. Pas de
-- `SECURITY DEFINER`, donc aucun `search_path` à surveiller et aucune
-- élévation de privilège à auditer. `children_select_staff` n'ouvre que le
-- SELECT : un compte à la fois famille et équipe peut LIRE un autre enfant,
-- il ne peut pas l'écrire, et cette fonction ne rend que ce que l'UPDATE a
-- écrit. ADR 0059.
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
security invoker
-- Pas obligatoire sur une fonction INVOKER — aucun privilège n'est emprunté —
-- mais tous les noms sont qualifiés de toute façon, donc autant que la
-- résolution soit déterministe.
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
    sont pas la demande de l'appelant, et seule cette fonction écrit désormais
    cette colonne — rien ne peut plus y déposer un nombre hors bornes.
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
   where c.id = p_child_id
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
