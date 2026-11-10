import Link from 'next/link';
import { updateHeroMediaAction } from '@/app/admin/site/actions';
import { AdminShell } from '@/components/admin-shell';
import { DataTable, EmptyRow, RowHead } from '@/components/admin-table';
import { Card, FormStatus, SelectField, Submit } from '@/components/ui';
import { EDIT_LANGS, isEditLang } from '@/lib/admin';
import { listPublishedFaq } from '@/lib/faq';
import { getPage } from '@/lib/i18n';
import { listMedia, mediaAlt } from '@/lib/media';
import { getAppSettingText } from '@/lib/reference';
import { listSiteStrings } from '@/lib/site-content';
import { requireStaff } from '@/lib/staff';

/**
 * LE CONTENU DU SITE PUBLIC.
 *
 * « Done when Aïda can change any text, content or setting without a
 * developer » — c'est la condition de fin de la phase F, et cet écran est
 * l'endroit où elle se vérifie. Tout était déjà modifiable ; rien ne disait OÙ.
 *
 * `/admin/textes-interface` est une recherche sur sept cents clés : elle
 * répond à « où est le mot que j'ai vu à l'écran ». Elle ne répond pas à
 * « qu'est-ce qui s'écrit sur la page d'accueil », qui est la question de
 * quelqu'un qui relit le site avant de le montrer. Cet écran-là répond à la
 * seconde : les textes RASSEMBLÉS PAR PAGE, chacun à un clic de sa correction.
 *
 * Trois choses ne sont pas des textes, et sont ici quand même, parce qu'elles
 * s'affichent sur le site :
 *   * le VISUEL du bandeau, choisi dans la médiathèque (réservé aux
 *     administrateurs : c'est un réglage) ;
 *   * les QUESTIONS FRÉQUENTES, qui ont leur propre écran ;
 *   * les TARIFS, qui viennent des formules et jamais d'une phrase — un prix
 *     recopié dans un texte finirait par mentir.
 */
export const dynamic = 'force-dynamic';

const PAGE = '/admin/site';
const HERO_SETTING = 'site_hero_media_id';

export default async function AdminSiteContentPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string; lang?: string }>;
}) {
  const params = await searchParams;
  const lang = isEditLang(params.lang) ? params.lang : 'fr';

  const { client, state, role } = await requireStaff(['admin', 'editor'], PAGE);
  const { locale, t } = await getPage(client, state.locale);

  const [groups, faq, media, heroId] = await Promise.all([
    listSiteStrings(client, lang),
    listPublishedFaq(client),
    listMedia(client),
    getAppSettingText(client, HERO_SETTING, ''),
  ]);

  const publishedMedia = media.filter((item) => item.status === 'published');

  const heroMedia = publishedMedia.find((item) => item.id === heroId);
  const heroLabel =
    heroId === ''
      ? t('admin.site.hero.none')
      : heroMedia
        ? mediaAlt(heroMedia, locale) || heroMedia.path
        : heroId;

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="site"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      role={role}
      t={t}
    >
      <header className="ol-page-head">
        <div>
          <h1>{t('admin.site.title')}</h1>
          <p className="ol-prose">{t('admin.site.intro')}</p>
        </div>
        <Link className="ol-button" href="/">
          {t('admin.site.view')}
        </Link>
      </header>

      <FormStatus errorKey={params.e} successKey={params.ok} t={t} />

      {/* ------------------------------------------------ la langue affichée */}
      <form action={PAGE} className="ol-toolbar" method="get">
        <fieldset className="ol-toolbar__fields">
          {/* La légende dit ce que la barre fait ; l'étiquette du champ dit
              ce qu'il porte. Les deux étaient « Langue d'édition ». */}
          <legend className="ol-hint">{t('admin.filter.legend')}</legend>
          <SelectField
            defaultValue={lang}
            label={t('admin.lang.legend')}
            name="lang"
            options={EDIT_LANGS.map((code) => ({ value: code, label: t(`admin.lang.${code}`) }))}
          />
          <Submit label={t('admin.filter.submit')} />
        </fieldset>
      </form>

      {/* ------------------------------------------------- visuel du bandeau */}
      <Card>
        <h2>{t('admin.site.hero.title')}</h2>
        <p className="ol-prose">{t('admin.site.hero.intro')}</p>
        <p className="ol-hint">{t('admin.site.hero.needsPublished')}</p>

        {role === 'admin' ? (
          <form action={updateHeroMediaAction} className="ol-stack ol-stack--tight">
            <SelectField
              defaultValue={heroId}
              label={t('admin.site.hero.title')}
              name="media_id"
              options={[
                { value: '', label: t('admin.site.hero.none') },
                ...publishedMedia.map((item) => ({
                  value: item.id,
                  label: mediaAlt(item, locale) || item.path,
                })),
              ]}
              required={false}
            />
            <Submit label={t('common.save')} />
          </form>
        ) : (
          // Un éditeur voit ce qui est posé, sans pouvoir le changer : le
          // réglage est réservé aux administrateurs, et un bouton qui refuse
          // est pire que pas de bouton.
          <p className="ol-muted">{heroLabel}</p>
        )}
      </Card>

      {/* ------------------------------------------- questions et tarifs */}
      <div className="ol-grid">
        <Card>
          <h2>{t('admin.site.faq.title')}</h2>
          <p className="ol-muted">{t('admin.site.faq.count', { count: faq.length })}</p>
          <p>
            <Link href="/admin/faq">{t('admin.site.open')}</Link>
          </p>
        </Card>

        <Card>
          <h2>{t('admin.site.plans.title')}</h2>
          <p className="ol-prose">{t('admin.site.plans.intro')}</p>
          {role === 'admin' ? (
            <p>
              <Link href="/admin/formules">{t('admin.site.open')}</Link>
            </p>
          ) : null}
        </Card>
      </div>

      {/* --------------------------------------------- les textes, par page

           CHAQUE GROUPE EST REPLIÉ. Sept groupes dépliés font une page de vingt
           mille pixels de haut sur un téléphone : on ne trouve plus rien, et le
           groupe qu'on cherchait est à six écrans du doigt. Un `<details>` est
           la seule façon de replier sans JavaScript, et il s'ouvre au clavier
           comme à la souris. */}
      {groups.map((group) => (
        <details className="ol-disclosure" key={group.id}>
          <summary>
            {t(`admin.site.group.${group.id}`)}
            <span className="ol-hint">
              {t('admin.site.strings', { count: group.strings.length })}
            </span>
          </summary>

          <DataTable
            caption={t('admin.table.rows', { count: group.strings.length })}
            columns={[
              { label: t('admin.table.value') },
              { label: t('admin.table.key') },
              { label: t('admin.table.actions') },
            ]}
          >
            {group.strings.length === 0 ? (
              <EmptyRow columns={3}>{t('admin.strings.empty')}</EmptyRow>
            ) : (
              group.strings.map((row) => (
                <tr key={row.key}>
                  <RowHead>{row.value}</RowHead>
                  <td>{row.key}</td>
                  <td>
                    <Link
                      href={`/admin/textes-interface/${encodeURIComponent(row.key)}?lang=${lang}`}
                    >
                      {t('admin.action.edit')}
                    </Link>
                  </td>
                </tr>
              ))
            )}
          </DataTable>
        </details>
      ))}
    </AdminShell>
  );
}
