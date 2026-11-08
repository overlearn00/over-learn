import {
  deleteMediaAction,
  updateMediaAltAction,
  uploadMediaAction,
} from '@/app/admin/medias/actions';
import { PublishState, StatusActions, StatusTag } from '@/components/admin-nav';
import { AdminShell } from '@/components/admin-shell';
import { Card, Field, FormStatus, Submit } from '@/components/ui';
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
 */
export const dynamic = 'force-dynamic';

export default async function AdminMediaPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { e, ok } = await searchParams;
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

      <p className="ol-muted">{t('admin.media.intro')}</p>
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

      {items.length === 0 ? <p className="ol-muted">{t('admin.media.empty')}</p> : null}

      {items.map((item, index) => {
        const url = urls.get(item.path);
        return (
          <Card key={item.id}>
            <h2>{mediaAlt(item, locale)}</h2>
            <p className="ol-hint">{item.path}</p>
            <StatusTag status={item.status} t={t} />
            <PublishState blocker={blockers[index] ?? null} t={t} />

            {url ? (
              // `img` et non `next/image` : l'adresse est SIGNÉE et expire,
              // donc l'optimiseur ne peut ni la mettre en cache ni la
              // reconstruire. Il faudrait en plus déclarer le domaine du
              // stockage dans la configuration, et il change avec le projet.
              <img
                alt={mediaAlt(item, locale)}
                height={item.height ?? undefined}
                src={url}
                width={item.width ?? undefined}
              />
            ) : (
              <p className="ol-muted">{t('admin.media.notReadable')}</p>
            )}

            <form action={updateMediaAltAction} className="ol-stack ol-stack--tight">
              <input name="id" type="hidden" value={item.id} />
              <Field
                defaultValue={mediaAlt(item, locale)}
                hint={t('admin.media.alt.hint')}
                label={t('admin.media.alt')}
                name="alt"
              />
              <Submit label={t('common.save')} />
            </form>

            <StatusActions
              entity="media"
              id={item.id}
              next="/admin/medias"
              status={item.status}
              t={t}
              transitions={allowedTransitions(item.status, role, settings)}
            />

            {role === 'admin' ? (
              <form action={deleteMediaAction}>
                <input name="id" type="hidden" value={item.id} />
                <Submit label={t('admin.media.delete')} variant="danger" />
              </form>
            ) : null}
          </Card>
        );
      })}
    </AdminShell>
  );
}
