-- ============================================================================
-- LE VISUEL DU BANDEAU D'ACCUEIL, CHOISI DEPUIS L'ADMINISTRATION.
--
-- Le plan de la phase F demande « hero visual from media ». Le bandeau montre
-- aujourd'hui un cadre de téléphone qui rend l'accueil RÉEL de l'élève, avec
-- les classes de l'écran réel — et c'est un choix défendu dans le code : une
-- capture d'écran vieillit le jour où l'écran change, ce balisage non.
--
-- On ne le remplace donc pas : on le rend REMPLAÇABLE. Le réglage pointe une
-- image de la médiathèque ; vide (le défaut), le bandeau garde le téléphone
-- vivant. Aïda peut poser une illustration le jour où elle en a une, et
-- revenir en arrière en vidant le champ — sans déploiement, et sans qu'un
-- visuel manquant laisse un trou : le repli est l'écran réel, pas un carré
-- gris.
--
-- Pourquoi un identifiant de média et pas une URL : les images du produit
-- vivent dans un seau privé, servies par des adresses SIGNÉES qui expirent.
-- Une URL collée dans un réglage serait morte le lendemain.
--
-- UNE NOUVELLE NATURE DE RÉGLAGE, DONC UNE NOUVELLE RÈGLE ÉCRITE. Depuis la
-- phase 3c, `app_settings_validate` ne connaît plus les clés une par une : il
-- lit la colonne `editor` et valide selon la NATURE du champ (`int`, `bool`,
-- `enum`, `text`, `roles`). Une nature inconnue est refusée — c'est la bonne
-- conception, et c'est aussi pourquoi ce fichier redéfinit la fonction : une
-- sixième nature n'est pas une clé de plus, c'est une règle de plus.
--
-- `media` accepte deux choses, et deux seulement : la chaîne VIDE (« aucune
-- image choisie ») ou l'identifiant d'un média. L'existence du média n'est PAS
-- vérifiée ici : une image archivée plus tard laisserait le réglage invalide
-- sans que personne ne puisse plus l'enregistrer. L'écran, lui, retombe sur le
-- téléphone dès que l'image n'est pas lisible — un repli vaut mieux qu'un
-- verrou.
-- ============================================================================

create or replace function public.app_settings_validate()
returns trigger
language plpgsql
set search_path = ''
as $fn$
declare
  v_editor  jsonb := new.editor;
  v_kind    text;
  v_number  numeric;
  v_text    text;
  v_role    text;
  v_options jsonb;
begin
  -- Une modification de valeur ne porte pas la description : on la relit.
  if v_editor is null then
    select s.editor into v_editor from public.app_settings as s where s.key = new.key;
  end if;

  if v_editor is null then
    raise exception 'Clé de réglage inconnue : %. Un réglage s''ajoute par migration, AVEC la description de son champ (colonne editor), pour que ses bornes soient écrites quelque part.', new.key
      using errcode = 'check_violation';
  end if;

  v_kind := v_editor ->> 'kind';
  v_options := v_editor -> 'options';

  -- ------------------------------------------------------------- entier borné
  if v_kind = 'int' then
    if jsonb_typeof(new.value) <> 'number' then
      raise exception '% doit être un nombre.', new.key using errcode = 'check_violation';
    end if;

    v_number := (new.value #>> '{}')::numeric;

    if v_number <> floor(v_number) then
      raise exception '% doit être un entier.', new.key using errcode = 'check_violation';
    end if;

    if v_editor ? 'min' and v_number < (v_editor ->> 'min')::numeric then
      raise exception '% doit valoir au moins %.', new.key, v_editor ->> 'min'
        using errcode = 'check_violation';
    end if;

    if v_editor ? 'max' and v_number > (v_editor ->> 'max')::numeric then
      raise exception '% doit valoir au plus %.', new.key, v_editor ->> 'max'
        using errcode = 'check_violation';
    end if;

    return new;
  end if;

  -- ---------------------------------------------------------------- booléen
  if v_kind = 'bool' then
    if jsonb_typeof(new.value) <> 'boolean' then
      raise exception '% doit valoir true ou false.', new.key using errcode = 'check_violation';
    end if;
    return new;
  end if;

  -- --------------------------------------------------------- choix fermé
  if v_kind = 'enum' then
    v_text := new.value #>> '{}';
    if jsonb_typeof(new.value) <> 'string'
       or v_options is null
       or not (v_options ? v_text) then
      raise exception '% doit valoir l''une des valeurs prévues (%).',
        new.key, coalesce(v_options #>> '{}', '')
        using errcode = 'check_violation';
    end if;
    return new;
  end if;

  -- ------------------------------------------------------------------ texte
  if v_kind = 'text' then
    v_text := new.value #>> '{}';
    if jsonb_typeof(new.value) <> 'string' or length(btrim(coalesce(v_text, ''))) = 0 then
      raise exception '% doit être un texte non vide.', new.key
        using errcode = 'check_violation';
    end if;
    return new;
  end if;

  -- ------------------------------------------------ image de la médiathèque
  if v_kind = 'media' then
    v_text := btrim(coalesce(new.value #>> '{}', ''));
    if jsonb_typeof(new.value) <> 'string' then
      raise exception '% doit être un identifiant d''image, ou vide.', new.key
        using errcode = 'check_violation';
    end if;
    if v_text <> ''
       and v_text !~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$' then
      raise exception '% doit désigner une image de la médiathèque, ou rester vide.', new.key
        using errcode = 'check_violation';
    end if;
    return new;
  end if;

  -- -------------------------------------------------------- liste de rôles
  if v_kind = 'roles' then
    if jsonb_typeof(new.value) <> 'array' or jsonb_array_length(new.value) = 0 then
      raise exception '% doit être un tableau de rôles non vide.', new.key
        using errcode = 'check_violation';
    end if;

    for v_role in select jsonb_array_elements_text(new.value) loop
      if v_options is null or not (v_options ? v_role) then
        raise exception 'Rôle inconnu ou non proposé dans % : %.', new.key, v_role
          using errcode = 'check_violation';
      end if;
    end loop;

    -- `admin` est obligatoire dans toute liste de droits : une liste qui
    -- l'exclurait fermerait la porte à celui qui pourrait la rouvrir.
    if not (new.value ? 'admin') then
      raise exception '% doit contenir "admin" : sinon plus personne ne peut rouvrir ce droit.', new.key
        using errcode = 'check_violation';
    end if;

    return new;
  end if;

  raise exception 'Nature de réglage inconnue pour % : %.', new.key, coalesce(v_kind, 'aucune')
    using errcode = 'check_violation';
end;
$fn$;

revoke execute on function public.app_settings_validate() from public, anon, authenticated;

insert into public.app_settings (key, value, description, editor) values
  ('site_hero_media_id', '""',
   'Image affichée dans le bandeau de la page d''accueil, choisie dans la médiathèque. Vide : le bandeau montre l''accueil réel de l''élève dans un cadre de téléphone.',
   '{"kind": "media", "group": "site"}'::jsonb)
on conflict (key) do nothing;
