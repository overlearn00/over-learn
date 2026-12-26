-- ============================================================================
-- L'ADRESSE DE CONTACT PUBLIQUE, RÉGLABLE DEPUIS L'ADMINISTRATION.
--
-- Elle sert au pied de page du site et à `/suppression-compte`, pour la
-- personne qui n'a plus accès à la boîte de réception de son compte : sans
-- elle, cette personne n'a aucun recours. Adresse donnée par Ibrahima le
-- 2026-12-26. VIDE, le site n'affiche ni lien ni phrase.
--
-- UNE SEPTIÈME NATURE DE RÉGLAGE, `email`, donc la fonction de validation est
-- redéfinie : le même geste que pour `media` (20261111120300), dont ce corps
-- est la copie augmentée d'une branche. `text` ne convenait pas : il refuse le
-- vide, et il aurait laissé passer n'importe quelle phrase.
--
-- LA FORME ACCEPTÉE EST VOLONTAIREMENT ÉTROITE : ni espace, ni `?`, ni `&`, ni
-- `%`. L'adresse est posée derrière `mailto:`, où ces signes ajouteraient des
-- destinataires ou un corps de message. Trois clients liront ce réglage : la
-- règle vit donc ici, et non dans la page.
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

  -- ---------------------------------------------------- adresse électronique
  if v_kind = 'email' then
    v_text := coalesce(new.value #>> '{}', '');
    if jsonb_typeof(new.value) <> 'string' then
      raise exception '% doit être une adresse électronique, ou vide.', new.key
        using errcode = 'check_violation';
    end if;
    if v_text <> ''
       and (length(v_text) > 254
            or v_text !~ '^[A-Za-z0-9._+-]+@([A-Za-z0-9-]+[.])+[A-Za-z]{2,}$') then
      raise exception '% doit être une adresse électronique valide, ou rester vide.', new.key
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
  ('support_email', '"overlearn00@gmail.com"',
   'Adresse de contact affichée au public : pied de page du site et page de suppression de compte. Vide : aucun lien de contact n''apparaît.',
   '{"kind": "email", "group": "site"}'::jsonb)
on conflict (key) do nothing;

insert into public.ui_strings (key, lang, value, context) values

  ('admin.settings.email.hint', 'fr',
   'Laisser vide pour ne rien afficher sur le site.',
   'Aide sous un réglage de nature adresse électronique'),
  ('admin.settings.email.hint', 'en',
   'Leave empty to show nothing on the website.',
   'Hint under an email address setting'),

  ('site.footer.contact', 'fr',
   'Nous écrire',
   'Lien du pied de page public, ouvre un courriel'),
  ('site.footer.contact', 'en',
   'Contact us',
   'Public footer link, opens an email'),

  ('deletion.page.help.contact', 'fr',
   'Si vous n''avez plus accès à la boîte de réception du compte, écrivez-nous. Nous pouvons vous demander de quoi confirmer que le compte est à vous, mais jamais votre mot de passe.',
   'Aide, boîte de réception perdue ; l''adresse support_email suit'),
  ('deletion.page.help.contact', 'en',
   'If you no longer have access to the mailbox of the account, write to us. We may ask for something to confirm that the account is yours, but never for your password.',
   'Help, lost mailbox; the support_email address follows')

on conflict (key, lang) do nothing;
