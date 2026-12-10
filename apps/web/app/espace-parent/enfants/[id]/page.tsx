import Link from 'next/link';
import { notFound } from 'next/navigation';
import { ParentShell } from '@/components/parent-shell';
import { Card, Field, FormStatus, SelectField, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { getLevelsForChild } from '@/lib/reference';
import { type DeviceChild, requireUnlockedParent, toChildProfile } from '@/lib/session';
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
  const { client, state } = await requireUnlockedParent(`/espace-parent/enfants/${id}`);
  const { locale, t } = await getPage(client, state.locale);

  // `child_for_device` rend null pour un identifiant qui n'est pas de ce
  // compte — le filtre est dans la fonction, et non recopié ici (ADR 0055).
  // La page est alors introuvable, pas « interdite » : introuvable.
  const { data } = await client.rpc('child_for_device', { p_child_id: id });
  if (!data) notFound();
  const child = toChildProfile(data as unknown as DeviceChild, locale);

  // PAS `getActiveLevels` ICI, et c'est le point délicat de ce lot.
  //
  // Fermer un niveau le retire de la liste des niveaux actifs. Si cette page
  // construisait son menu avec cette liste, l'enfant inscrit au niveau fermé
  // verrait sa fiche désigner un AUTRE niveau que celui que la base contient —
  // et « Enregistrer », après une simple correction de prénom, l'y
  // déplacerait sans que personne ne l'ait demandé.
  const { options: levels, closed } = await getLevelsForChild(client, locale, child.level_code);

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
          {...(closed ? { hint: t('children.level.closed.hint') } : {})}
        />
        <Submit label={t('common.save')} variant="primary" />
      </form>

      {/* LE CODE PARENTAL EST REDEMANDÉ ICI, bien que l'espace parent soit
          déjà déverrouillé. Le verrou d'écran est un état d'appareil (ADR 0012,
          ADR 0050) que la base ne connaît pas ; la garde qui compte est dans
          `delete_child`, et elle est la même pour le web, iOS et Android
          (ADR 0055). Le champ réemploie les libellés de la porte du code. */}
      <Card>
        <h2>{t('children.delete.title', { name: child.first_name })}</h2>
        <p>{t('children.delete.body')}</p>
        <form action={deleteChildAction} className="ol-stack ol-stack--tight">
          <input name="child_id" type="hidden" value={child.id} />
          <Field
            autoComplete="off"
            hint={t('delete.pin.hint')}
            inputMode="numeric"
            label={t('onboarding.pin.field')}
            maxLength={6}
            minLength={4}
            name="pin"
            pattern="[0-9]{4,6}"
            type="password"
          />
          <Submit label={t('children.delete.confirm')} variant="danger" />
        </form>
      </Card>

      <nav className="ol-row">
        <Link href="/espace-parent/enfants">{t('common.back')}</Link>
      </nav>
    </ParentShell>
  );
}
