import { AdminShell } from '@/components/admin-shell';
import { Card, Checkbox, Field, FormStatus, Submit } from '@/components/ui';
import { updateSubjectAction } from '@/app/admin/matieres/actions';
import { getPage } from '@/lib/i18n';
import { requireStaff } from '@/lib/staff';

/**
 * LES MATIÈRES : les deux libellés, l'ordre, et si elles sont proposées.
 *
 * Pas d'écran de détail séparé : il y en a trois, et tout l'intérêt est de les
 * voir ensemble pour en régler l'ordre — ce qu'une succession de pages
 * interdirait. Même parti pris que pour les thèmes.
 *
 * Le LIBELLÉ COURT est la raison d'être de cet écran. « Mathématiques » ne
 * tient pas dans un bouton de 110 px sur un téléphone, et la réponse n'est pas
 * une abréviation inventée par le code : c'est une donnée, qu'Aïda choisit.
 */
export const dynamic = 'force-dynamic';

function lineFor(value: unknown): string {
  const byLang = value as Record<string, string> | null;
  return byLang?.fr ?? '';
}

export default async function AdminSubjectsPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { e, ok } = await searchParams;
  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  // Toutes les matières, actives ou non : on vient ici justement pour en
  // rouvrir une.
  const { data: subjects } = await client
    .from('subjects')
    .select('code, label, short_label, sort_order, is_active')
    .order('sort_order');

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
      <h1>{t('admin.subjects.title')}</h1>
      <FormStatus errorKey={e} successKey={ok} t={t} />

      <p className="ol-muted">{t('admin.subjects.intro')}</p>

      {(subjects ?? []).map((subject) => (
        <Card key={subject.code}>
          <h2>{lineFor(subject.label)}</h2>
          <p className="ol-hint">{subject.code}</p>

          <form action={updateSubjectAction} className="ol-stack ol-stack--tight">
            <input name="code" type="hidden" value={subject.code} />
            <Field
              defaultValue={lineFor(subject.label)}
              label={t('admin.subject.label')}
              name="label"
            />
            <Field
              defaultValue={lineFor(subject.short_label)}
              hint={t('admin.subject.shortLabel.hint')}
              label={t('admin.subject.shortLabel')}
              name="short_label"
              required={false}
            />
            <Field
              defaultValue={String(subject.sort_order)}
              inputMode="numeric"
              label={t('admin.subject.order')}
              name="sort_order"
            />
            <Checkbox
              defaultChecked={subject.is_active}
              label={t('admin.subject.active')}
              name="is_active"
            />
            <Submit label={t('common.save')} />
          </form>
        </Card>
      ))}
    </AdminShell>
  );
}
