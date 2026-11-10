import Link from 'next/link';
import { AdminShell } from '@/components/admin-shell';
import { DataTable, EmptyRow, Pill, RowActions, RowHead } from '@/components/admin-table';
import { Card, Checkbox, Field, FormStatus, Submit } from '@/components/ui';
import { updateSubjectAction } from '@/app/admin/matieres/actions';
import { getPage } from '@/lib/i18n';
import { requireStaff } from '@/lib/staff';

/**
 * LES MATIÈRES : les deux libellés, l'ordre, et si elles sont proposées.
 *
 * Le LIBELLÉ COURT est la raison d'être de cet écran. « Mathématiques » ne
 * tient pas dans un bouton de 110 px sur un téléphone, et la réponse n'est pas
 * une abréviation inventée par le code : c'est une donnée, qu'Aïda choisit.
 *
 * Une table, et UN formulaire ouvert par `?modifier=<code>` (phase F). Il y en
 * a trois, et on vient ici pour les voir ENSEMBLE — c'est ce que la table
 * fait, et c'est ce qu'une suite de formulaires empilés faisait mal : les
 * trois portaient les mêmes identifiants de champs, donc chaque étiquette
 * désignait le premier et le clavier n'atteignait jamais les autres.
 */
export const dynamic = 'force-dynamic';

const PAGE = '/admin/matieres';

function lineFor(value: unknown): string {
  const byLang = value as Record<string, string> | null;
  return byLang?.fr ?? '';
}

export default async function AdminSubjectsPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string; modifier?: string }>;
}) {
  const { e, ok, modifier } = await searchParams;
  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  // Toutes les matières, actives ou non : on vient ici justement pour en
  // rouvrir une.
  const { data } = await client
    .from('subjects')
    .select('code, label, short_label, sort_order, is_active')
    .order('sort_order');

  const subjects = data ?? [];
  const editing = modifier ? (subjects.find((subject) => subject.code === modifier) ?? null) : null;

  const columns = [
    { label: t('admin.subject.label') },
    { label: t('admin.subject.shortLabel') },
    { label: t('admin.table.order'), numeric: true },
    { label: t('admin.table.status') },
    { label: t('admin.table.actions') },
  ];

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="subjects"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      role={role}
      t={t}
    >
      <header className="ol-page-head">
        <div>
          <h1>{t('admin.subjects.title')}</h1>
          <p className="ol-prose">{t('admin.subjects.intro')}</p>
        </div>
      </header>

      <FormStatus errorKey={e} successKey={ok} t={t} />

      <DataTable caption={t('admin.table.rows', { count: subjects.length })} columns={columns}>
        {subjects.length === 0 ? (
          <EmptyRow columns={columns.length}>{t('admin.subjects.intro')}</EmptyRow>
        ) : (
          subjects.map((subject) => (
            <tr key={subject.code}>
              <RowHead hint={subject.code}>{lineFor(subject.label)}</RowHead>
              <td>{lineFor(subject.short_label)}</td>
              <td className="ol-table__num">{subject.sort_order}</td>
              <td>
                {subject.is_active ? (
                  <Pill tone="ok">{t('admin.subject.active')}</Pill>
                ) : (
                  <Pill tone="off">{t('admin.table.inactive')}</Pill>
                )}
              </td>
              <td>
                <RowActions>
                  <Link href={`${PAGE}?modifier=${encodeURIComponent(subject.code)}`}>
                    {t('admin.action.edit')}
                  </Link>
                </RowActions>
              </td>
            </tr>
          ))
        )}
      </DataTable>

      {editing ? (
        <Card>
          <h2>{lineFor(editing.label)}</h2>
          <p className="ol-hint">{editing.code}</p>

          <form action={updateSubjectAction} className="ol-stack ol-stack--tight">
            <input name="code" type="hidden" value={editing.code} />
            <Field
              defaultValue={lineFor(editing.label)}
              label={t('admin.subject.label')}
              name="label"
            />
            <Field
              defaultValue={lineFor(editing.short_label)}
              hint={t('admin.subject.shortLabel.hint')}
              label={t('admin.subject.shortLabel')}
              name="short_label"
              required={false}
            />
            <Field
              defaultValue={String(editing.sort_order)}
              inputMode="numeric"
              label={t('admin.subject.order')}
              name="sort_order"
            />
            <Checkbox
              defaultChecked={editing.is_active}
              label={t('admin.subject.active')}
              name="is_active"
            />
            <Submit label={t('common.save')} />
          </form>

          <nav className="ol-row">
            <Link href={PAGE}>{t('common.back')}</Link>
          </nav>
        </Card>
      ) : null}
    </AdminShell>
  );
}
