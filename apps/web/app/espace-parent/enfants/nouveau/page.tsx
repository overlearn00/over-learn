import Link from 'next/link';
import { ParentShell } from '@/components/parent-shell';
import { Field, FormStatus, SelectField, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { getActiveLevels } from '@/lib/reference';
import { requireUnlockedParent } from '@/lib/session';
import { createChildAction } from '@/app/espace-parent/enfants/actions';

export const dynamic = 'force-dynamic';

export default async function NewChildPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string }>;
}) {
  const { e } = await searchParams;
  const { client, state } = await requireUnlockedParent('/espace-parent/enfants/nouveau');
  const { locale, t } = await getPage(client, state.locale);

  const levels = await getActiveLevels(client, locale);

  return (
    <ParentShell
      accountName={state.display_name}
      client={client}
      current="children"
      locale={locale}
      narrow
      staffRole={state.staff_role}
      t={t}
    >
      <h1>{t('children.add.title')}</h1>

      <FormStatus errorKey={e} t={t} />

      <form action={createChildAction} className="ol-stack ol-stack--tight">
        <input name="next" type="hidden" value="/espace-parent/enfants" />
        <input name="back" type="hidden" value="/espace-parent/enfants/nouveau" />
        <Field
          autoComplete="off"
          autoFocus
          label={t('common.firstName')}
          maxLength={60}
          name="first_name"
        />
        <SelectField label={t('common.level')} name="level_code" options={levels} />
        <Submit label={t('common.save')} variant="primary" />
      </form>

      <nav className="ol-row">
        <Link href="/espace-parent/enfants">{t('common.cancel')}</Link>
      </nav>
    </ParentShell>
  );
}
