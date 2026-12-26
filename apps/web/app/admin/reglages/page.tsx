import Link from 'next/link';
import { updateSettingAction } from '@/app/admin/reglages/actions';
import { AdminShell } from '@/components/admin-shell';
import { Card, Checkbox, Field, FormStatus, SelectField, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { groupSettings, listSettings, type SettingRow } from '@/lib/pilotage';
import { requireStaff } from '@/lib/staff';

/**
 * Les réglages du produit.
 *
 * L'écran ne connaît aucune borne : il lit la nature de chaque réglage dans
 * `app_settings.editor` et dessine le champ qui convient. Conséquence voulue —
 * un réglage ajouté par migration apparaît ici, avec ses bornes, sans qu'on
 * redéploie le web.
 *
 * Réservé à l'administration. Un éditeur corrige des textes ; il ne décide pas
 * de la durée de conservation des réponses d'un enfant.
 */
export const dynamic = 'force-dynamic';

function SettingField({
  setting,
  t,
}: {
  setting: SettingRow;
  t: (key: string, vars?: Record<string, string | number>) => string;
}) {
  const editor = setting.editor;
  if (!editor) return null;

  const name = `value_${setting.key}`;
  const current = setting.value;

  if (editor.readonly) {
    return (
      <>
        <p className="ol-prose">{String(current)}</p>
        <p className="ol-hint">{t('admin.settings.readonly')}</p>
      </>
    );
  }

  if (editor.kind === 'bool') {
    return (
      <Checkbox
        defaultChecked={current === true}
        label={current === true ? t('admin.settings.bool.on') : t('admin.settings.bool.off')}
        name={name}
      />
    );
  }

  /*
    UN RÉGLAGE D'IMAGE NE SE TAPE PAS À LA MAIN.

    `site_hero_media_id` porte l'identifiant d'une image de la médiathèque. Un
    champ texte afficherait ici un identifiant de trente-six caractères et
    laisserait en saisir un autre, au hasard. Le choix se fait donc là où les
    images sont visibles — « Contenu du site » — et cet écran dit seulement ce
    qui est posé.
  */
  if (editor.kind === 'media') {
    return (
      <>
        <p className="ol-muted">
          {String(current) === '' ? t('admin.site.hero.none') : String(current)}
        </p>
        <p className="ol-hint">
          <Link href="/admin/site">{t('admin.nav.site')}</Link>
        </p>
      </>
    );
  }

  if (editor.kind === 'enum') {
    return (
      <SelectField
        defaultValue={String(current)}
        label={t('admin.strings.value')}
        name={name}
        options={(editor.options ?? []).map((option) => ({ value: option, label: option }))}
      />
    );
  }

  if (editor.kind === 'roles') {
    const chosen = Array.isArray(current) ? (current as string[]) : [];
    return (
      <>
        {/* `admin` n'est pas une case : la base l'exige dans chaque liste de
            rôles, et l'afficher décochable serait mentir. */}
        <p className="ol-hint">{t('admin.settings.role.adminLocked')}</p>
        {(editor.options ?? [])
          .filter((role) => role !== 'admin')
          .map((role) => (
            <span className="ol-check" key={role}>
              <input
                defaultChecked={chosen.includes(role)}
                id={`${name}-${role}`}
                name={name}
                type="checkbox"
                value={role}
              />
              <label htmlFor={`${name}-${role}`}>{t(`admin.settings.role.${role}`)}</label>
            </span>
          ))}
      </>
    );
  }

  if (editor.kind === 'email') {
    return (
      <Field
        autoComplete="off"
        defaultValue={String(current)}
        hint={t('admin.settings.email.hint')}
        inputMode="email"
        label={t('common.email')}
        name={name}
        required={false}
        type="email"
      />
    );
  }

  return (
    <Field
      autoComplete="off"
      defaultValue={String(current)}
      label={t('admin.strings.value')}
      name={name}
      {...(editor.kind === 'int' ? { inputMode: 'numeric' as const } : {})}
      {...(editor.min !== undefined && editor.max !== undefined
        ? { hint: t('admin.settings.bounds', { min: editor.min, max: editor.max }) }
        : {})}
    />
  );
}

export default async function AdminSettingsPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { e, ok } = await searchParams;
  const { client, state, role } = await requireStaff(['admin']);
  const { locale, t } = await getPage(client, state.locale);

  const groups = groupSettings(await listSettings(client));

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="settings"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      role={role}
      t={t}
    >
      <h1>{t('admin.settings.title')}</h1>
      <FormStatus errorKey={e} successKey={ok} t={t} />

      <p className="ol-muted">{t('admin.settings.intro')}</p>

      {groups.map((group) => (
        <Card key={group.group}>
          <h2>{t(`admin.settings.group.${group.group}`)}</h2>

          {group.rows.map((setting) => (
            <form
              action={updateSettingAction}
              className="ol-stack ol-stack--tight"
              key={setting.key}
            >
              <input name="key" type="hidden" value={setting.key} />
              <h3>{setting.key}</h3>
              {setting.description ? <p className="ol-muted">{setting.description}</p> : null}
              <SettingField setting={setting} t={t} />
              {setting.editor?.readonly || setting.editor?.kind === 'media' ? null : (
                <Submit label={t('common.save')} />
              )}
            </form>
          ))}
        </Card>
      ))}
    </AdminShell>
  );
}
