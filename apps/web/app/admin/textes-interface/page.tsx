import Link from 'next/link';
import { AdminShell } from '@/components/admin-shell';
import { DataTable, EmptyRow, RowHead, Toolbar } from '@/components/admin-table';
import { Card, Field, FormStatus, SelectField, Submit } from '@/components/ui';
import { EDIT_LANGS, isEditLang } from '@/lib/admin';
import { getPage } from '@/lib/i18n';
import { listMissingTranslations, searchUiStrings } from '@/lib/pilotage';
import { requireStaff } from '@/lib/staff';

/**
 * Les textes de l'interface.
 *
 * C'est l'écran qui tient la promesse du projet : « rien qui exige une
 * migration ou un déploiement pour corriger un texte ». Aïda cherche le mot
 * qu'elle a vu à l'écran, pas la clé qui le porte — la recherche couvre donc
 * les deux.
 *
 * La liste est bornée à soixante lignes. Il y en a plusieurs centaines :
 * toutes les afficher ferait une page qu'on ne lit pas, et l'écran de
 * recherche serait décoratif.
 */
export const dynamic = 'force-dynamic';

/** La liste est bornée : il y a plusieurs centaines de clés. */
const LIMIT = 60;

export default async function AdminUiStringsPage({
  searchParams,
}: {
  searchParams: Promise<{ q?: string; lang?: string; e?: string; ok?: string }>;
}) {
  const params = await searchParams;
  const lang = isEditLang(params.lang) ? params.lang : 'fr';
  const needle = (params.q ?? '').trim();

  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const [rows, missing] = await Promise.all([
    searchUiStrings(client, lang, needle, LIMIT),
    // Les manquants n'existent que pour une autre langue que le français :
    // le français EST la référence, il ne peut rien lui manquer.
    lang === 'fr' ? Promise.resolve([]) : listMissingTranslations(client, lang),
  ]);

  const here = '/admin/textes-interface';

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="strings"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      role={role}
      t={t}
    >
      <h1>{t('admin.strings.title')}</h1>
      <FormStatus errorKey={params.e} successKey={params.ok} t={t} />

      <p className="ol-prose">{t('admin.strings.intro')}</p>
      <p className="ol-alert ol-alert--info">{t('admin.strings.placeholders')}</p>
      {/* La syntaxe est maintenant VÉRIFIÉE à l'enregistrement (OL061 à
          OL063) : on le dit avant la saisie, pas seulement au refus. */}
      <p className="ol-alert ol-alert--info">{t('admin.strings.icu')}</p>

      <Toolbar action={here} legend={t('admin.filter.legend')}>
        <SelectField
          defaultValue={lang}
          label={t('admin.lang.legend')}
          name="lang"
          options={EDIT_LANGS.map((code) => ({ value: code, label: t(`admin.lang.${code}`) }))}
        />
        <Field
          autoComplete="off"
          defaultValue={needle}
          hint={t('admin.strings.search.hint')}
          label={t('admin.strings.search')}
          name="q"
          required={false}
        />
        <Submit label={t('admin.filter.submit')} />
      </Toolbar>

      {lang === 'fr' ? null : (
        <Card>
          <h2>{t('admin.strings.missing.title')}</h2>
          <p className="ol-prose">{t('admin.strings.missing.intro')}</p>
          {missing.length === 0 ? (
            <p className="ol-hint">{t('admin.strings.missing.none')}</p>
          ) : (
            <ul className="ol-list">
              {missing.slice(0, 40).map((row) => (
                <li key={row.key}>
                  <Link href={`${here}/${encodeURIComponent(row.key)}?lang=${lang}`}>
                    {row.key}
                  </Link>
                </li>
              ))}
            </ul>
          )}
        </Card>
      )}

      <DataTable
        caption={
          rows.length >= LIMIT
            ? t('admin.table.truncated', { shown: LIMIT })
            : t('admin.table.rows', { count: rows.length })
        }
        columns={[
          { label: t('admin.table.value') },
          { label: t('admin.table.key') },
          { label: t('admin.table.actions') },
        ]}
      >
        {rows.length === 0 ? (
          <EmptyRow columns={3}>{t('admin.strings.empty')}</EmptyRow>
        ) : (
          rows.map((row) => (
            <tr key={row.key}>
              <RowHead hint={row.context ?? undefined}>{row.value}</RowHead>
              <td>{row.key}</td>
              <td>
                <Link
                  href={`${here}/${encodeURIComponent(row.key)}?lang=${lang}${
                    needle ? `&q=${encodeURIComponent(needle)}` : ''
                  }`}
                >
                  {t('admin.action.edit')}
                </Link>
              </td>
            </tr>
          ))
        )}
      </DataTable>
    </AdminShell>
  );
}
