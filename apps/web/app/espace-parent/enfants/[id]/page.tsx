import Link from 'next/link';
import { notFound } from 'next/navigation';
import { ParentShell } from '@/components/parent-shell';
import { Card, Field, FormStatus, SelectField, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { getActiveLevels } from '@/lib/reference';
import { listChildren, requireUnlockedParent } from '@/lib/session';
import { deleteChildAction, updateChildAction } from '@/app/espace-parent/enfants/actions';

/**
 * Modifier ou supprimer un profil.
 *
 * La suppression est sur sa propre page, avec son propre formulaire, et son
 * bouton dit ce qu'il fait (« Oui, supprimer ce profil »). Pas de fenêtre
 * `confirm()` : elle n'est pas traduisible, pas stylable, et saute sans
 * JavaScript.
 */
export const dynamic = 'force-dynamic';

export default async function EditChildPage({
  params,
  searchParams,
}: {
  params: Promise<{ id: string }>;
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { id } = await params;
  const { e, ok } = await searchParams;
  const { client, userId, state } = await requireUnlockedParent(`/espace-parent/enfants/${id}`);
  const { locale, t } = await getPage(client, state.locale);

  // On passe par la liste, filtrée sur ce compte (`listChildren` porte la
  // clause `parent_id` : la RLS seule laisserait passer un membre d'équipe).
  // Un identifiant étranger ne s'y trouve pas, donc la page est introuvable —
  // pas « interdite », introuvable.
  const children = await listChildren(client, userId, locale);
  const child = children.find((candidate) => candidate.id === id);
  if (!child) notFound();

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
      <h1>{t('children.edit.title')}</h1>

      <FormStatus errorKey={e} successKey={ok} t={t} />

      <form action={updateChildAction} className="ol-stack ol-stack--tight">
        <input name="child_id" type="hidden" value={child.id} />
        <Field
          autoComplete="off"
          defaultValue={child.first_name}
          label={t('common.firstName')}
          maxLength={60}
          name="first_name"
        />
        <SelectField
          defaultValue={child.level_code}
          label={t('common.level')}
          name="level_code"
          options={levels}
        />
        <Submit label={t('common.save')} variant="primary" />
      </form>

      <Card>
        <h2>{t('children.delete.title', { name: child.first_name })}</h2>
        <p>{t('children.delete.body')}</p>
        <form action={deleteChildAction}>
          <input name="child_id" type="hidden" value={child.id} />
          <Submit label={t('children.delete.confirm')} variant="danger" />
        </form>
      </Card>

      <nav className="ol-row">
        <Link href="/espace-parent/enfants">{t('common.back')}</Link>
      </nav>
    </ParentShell>
  );
}
