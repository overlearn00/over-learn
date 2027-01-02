import Link from 'next/link';
import { redirect } from 'next/navigation';
import { FamilyTimezone } from '@/components/family-timezone';
import { Shell } from '@/components/shell';
import { FormStatus, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { listChildren, requireChildSwitchAllowed } from '@/lib/session';
import { selectChildAction } from '@/app/espace-parent/enfants/actions';

/**
 * « Qui joue ? » — l'écran de bascule entre profils.
 *
 * Il s'adresse à l'enfant : pas de bouton de déconnexion, pas de vocabulaire
 * de gestion. L'accès à l'espace parent y figure, mais il est fermé par le
 * code : un lien visible et une porte fermée valent mieux qu'un lien caché.
 *
 * Tant qu'un enfant joue, cet écran est lui aussi derrière le code : on ne
 * change pas de profil sans un adulte.
 */
export const dynamic = 'force-dynamic';

export default async function ChildPickerPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { e, ok } = await searchParams;
  const { client, state } = await requireChildSwitchAllowed();
  const { locale, t } = await getPage(client, state.locale);

  if (state.children_count === 0) redirect('/bienvenue/enfant');

  const children = await listChildren(client, locale);

  return (
    <Shell childMode client={client} locale={locale} narrow signedIn t={t}>
      <FamilyTimezone known={state.timezone} />
      <h1>{t('children.picker.title')}</h1>
      <p className="ol-prose">{t('children.picker.intro')}</p>

      <FormStatus errorKey={e} successKey={ok} t={t} />

      <ul className="ol-list">
        {children.map((child) => (
          <li key={child.id}>
            <form action={selectChildAction}>
              <input name="child_id" type="hidden" value={child.id} />
              <Submit label={`${child.first_name} · ${child.level_label}`} />
            </form>
          </li>
        ))}
      </ul>

      <nav className="ol-row">
        <Link href="/espace-parent">{t('nav.parentArea')}</Link>
      </nav>
    </Shell>
  );
}
