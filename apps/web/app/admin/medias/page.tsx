import Link from 'next/link';
import {
  deleteMediaAction,
  updateMediaAltAction,
  uploadMediaAction,
} from '@/app/admin/medias/actions';
import { PublishState, StatusActions } from '@/components/admin-nav';
import { AdminShell } from '@/components/admin-shell';
import { DataTable, EmptyRow, RowActions, RowHead, StatusPill } from '@/components/admin-table';
import { Card, ConfirmAction, Field, FormStatus, Submit } from '@/components/ui';
import { allowedTransitions, getWorkflowSettings, publishBlocker } from '@/lib/admin';
import { getPage } from '@/lib/i18n';
import { listMedia, mediaAlt, signedMediaUrls } from '@/lib/media';
import { requireStaff } from '@/lib/staff';

/**
 * LES IMAGES.
 *
 * L'aperçu passe par une adresse SIGNÉE, comme côté enfant : il n'y a pas de
 * chemin privilégié pour l'administration. Si une image n'apparaît pas ici,
 * elle n'apparaîtra pas non plus dans un texte — et c'est l'information qu'on
 * veut voir tout de suite.
 *
 * Une table avec vignette depuis la phase F : une médiathèque se parcourt du
 * regard, et une pile de cartes d'une image chacune faisait défiler pour
 * trouver celle qu'on cherche. Le texte de remplacement se corrige dans UN
 * formulaire, ouvert par `?modifier=<id>`.
 */
export const dynamic = 'force-dynamic';

const PAGE = '/admin/medias';

export default async function AdminMediaPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string; modifier?: string }>;
}) {
  const { e, ok, modifier } = await searchParams;
  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const [items, settings] = await Promise.all([listMedia(client), getWorkflowSettings(client)]);

  const [urls, blockers] = await Promise.all([
    signedMediaUrls(
      client,
      items.map((item) => item.path),
    ),
    Promise.all(items.map((item) => publishBlocker(client, 'media', item.id))),
  ]);
  const blockerOf = new Map(items.map((item, index) => [item.id, blockers[index] ?? null]));

  const editing = modifier ? (items.find((item) => item.id === modifier) ?? null) : null;

  const columns = [
    { label: t('admin.table.image') },
    { label: t('admin.media.alt') },
    { label: t('admin.table.status') },
    { label: t('admin.table.actions') },
  ];

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="media"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      role={role}
      t={t}
    >
      <h1>{t('admin.media.title')}</h1>
      <FormStatus errorKey={e} successKey={ok} t={t} />

      <p className="ol-prose">{t('admin.media.intro')}</p>
      <p className="ol-alert ol-alert--info">{t('admin.media.exif')}</p>

      <Card>
        <h2>{t('admin.media.new')}</h2>
        <form action={uploadMediaAction} className="ol-stack ol-stack--tight">
          <p className="ol-field">
            <label htmlFor="file">{t('admin.media.file')}</label>
            <input
              accept="image/jpeg,image/png,image/webp"
              aria-describedby="file-hint"
              className="ol-input"
              id="file"
              name="file"
              required
              type="file"
            />
            <span className="ol-hint" id="file-hint">
              {t('admin.media.file.hint')}
            </span>
          </p>
          <Field hint={t('admin.media.alt.hint')} label={t('admin.media.alt')} name="alt" />
          <Submit label={t('admin.media.upload')} variant="primary" />
        </form>
      </Card>

      <DataTable caption={t('admin.table.rows', { count: items.length })} columns={columns}>
        {items.length === 0 ? (
          <EmptyRow columns={columns.length}>{t('admin.media.empty')}</EmptyRow>
        ) : (
          items.map((item) => {
            const url = urls.get(item.path);
            return (
              <tr key={item.id}>
                <td>
                  {url ? (
                    // `img` et non `next/image` : l'adresse est SIGNÉE et
                    // expire, donc l'optimiseur ne peut ni la mettre en cache
                    // ni la reconstruire.
                    <img
                      alt={mediaAlt(item, locale)}
                      className="ol-thumb"
                      height={item.height ?? undefined}
                      src={url}
                      width={item.width ?? undefined}
                    />
                  ) : (
                    <span className="ol-muted">{t('admin.media.notReadable')}</span>
                  )}
                </td>
                <RowHead hint={item.path}>{mediaAlt(item, locale)}</RowHead>
                <td>
                  <StatusPill status={item.status} t={t} />
                </td>
                <td>
                  <RowActions>
                    <Link href={`${PAGE}?modifier=${item.id}`}>{t('admin.action.edit')}</Link>
                    <StatusActions
                      blocker={blockerOf.get(item.id) ?? null}
                      entity="media"
                      id={item.id}
                      next={PAGE}
                      status={item.status}
                      t={t}
                      transitions={allowedTransitions(item.status, role, settings)}
                    />
                  </RowActions>
                </td>
              </tr>
            );
          })
        )}
      </DataTable>

      {editing ? (
        <Card>
          <h2>{mediaAlt(editing, locale)}</h2>
          <p className="ol-hint">{editing.path}</p>
          <PublishState blocker={blockerOf.get(editing.id) ?? null} t={t} />

          <form action={updateMediaAltAction} className="ol-stack ol-stack--tight">
            <input name="id" type="hidden" value={editing.id} />
            <Field
              defaultValue={mediaAlt(editing, locale)}
              hint={t('admin.media.alt.hint')}
              label={t('admin.media.alt')}
              name="alt"
            />
            <Submit label={t('common.save')} />
          </form>

          {role === 'admin' ? (
            <ConfirmAction label={t('admin.media.delete')} target={mediaAlt(editing, locale)}>
              <form action={deleteMediaAction}>
                <input name="id" type="hidden" value={editing.id} />
                <Submit label={t('admin.media.delete')} variant="danger" />
              </form>
            </ConfirmAction>
          ) : null}

          <nav className="ol-row">
            <Link href={PAGE}>{t('common.back')}</Link>
          </nav>
        </Card>
      ) : null}
    </AdminShell>
  );
}
