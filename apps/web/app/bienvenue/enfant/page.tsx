import { redirect } from 'next/navigation';
import { Shell } from '@/components/shell';
import { Field, FormStatus, SelectField, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { getActiveLevels } from '@/lib/reference';
import { requireParent } from '@/lib/session';
import { createChildAction } from '@/app/espace-parent/enfants/actions';

/**
 * Premier profil enfant. Deux champs, et seulement deux : prénom et niveau.
 * C'est la règle de minimisation du projet, et elle est visible ici — un
 * formulaire court est aussi la meilleure preuve qu'on ne collecte rien
 * d'autre.
 */
export const dynamic = 'force-dynamic';

export default async function FirstChildPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string }>;
}) {
  const { e } = await searchParams;
  const { client, state } = await requireParent();
  const { locale, t } = await getPage(client, state.locale);

  if (state.needs_consent) redirect('/bienvenue');
  if (state.needs_pin) redirect('/bienvenue/code');
  if (state.children_count > 0) redirect('/qui-joue');

  const levels = await getActiveLevels(client, locale);

  return (
    <Shell client={client} locale={locale} narrow signedIn t={t}>
      <h1>{t('onboarding.firstChild.title')}</h1>
      <p className="ol-prose">{t('onboarding.firstChild.intro')}</p>

      <FormStatus errorKey={e} t={t} />

      <form action={createChildAction} className="ol-stack ol-stack--tight">
        <input name="next" type="hidden" value="/qui-joue" />
        <input name="back" type="hidden" value="/bienvenue/enfant" />
        <Field
          autoComplete="off"
          autoFocus
          label={t('common.firstName')}
          maxLength={60}
          name="first_name"
        />
        <SelectField label={t('common.level')} name="level_code" options={levels} />
        <Submit label={t('common.continue')} variant="primary" />
      </form>
    </Shell>
  );
}
