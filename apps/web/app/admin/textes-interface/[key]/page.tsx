import Link from 'next/link';
import { formatDate } from '@over-learn/i18n';
import { updateUiStringAction } from '@/app/admin/textes-interface/actions';
import { AdminShell } from '@/components/admin-shell';
import { Card, FormStatus, Submit, TextArea } from '@/components/ui';
import { EDIT_LANGS, isEditLang } from '@/lib/admin';
import { getPage } from '@/lib/i18n';
import { getUiString, listUiStringRevisions } from '@/lib/pilotage';
import { requireStaff } from '@/lib/staff';

/**
 * Modification d'un texte d'interface, avec son historique.
 *
 * L'historique est la raison d'être de cet écran autant que le champ de
 * saisie : une correction maladroite sur un libellé se voit par tous les
 * enfants, et savoir ce qu'il disait avant est le seul moyen de revenir en
 * arrière. Le contenu pédagogique avait un historique depuis la phase 0 ; les
 * textes d'interface, qu'on corrige bien plus souvent, n'en avaient pas.
 *
 * Une clé absente dans la langue demandée n'est pas une erreur : c'est le cas
 * le plus courant ici. Le champ s'ouvre vide, et l'enregistrement crée la
 * ligne.
 */
export const dynamic = 'force-dynamic';

export default async function EditUiStringPage({
  params,
  searchParams,
}: {
  params: Promise<{ key: string }>;
  searchParams: Promise<{ lang?: string; q?: string; e?: string; ok?: string }>;
}) {
  const { key: rawKey } = await params;
  const key = decodeURIComponent(rawKey);
  const query = await searchParams;
  const lang = isEditLang(query.lang) ? query.lang : 'fr';
  const needle = (query.q ?? '').trim();

  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const [row, revisions, french] = await Promise.all([
    getUiString(client, key, lang),
    listUiStringRevisions(client, key, lang),
    lang === 'fr' ? Promise.resolve(null) : getUiString(client, key, 'fr'),
  ]);

  const here = `/admin/textes-interface/${encodeURIComponent(key)}`;
  const listHref = `/admin/textes-interface?lang=${lang}${
    needle ? `&q=${encodeURIComponent(needle)}` : ''
  }`;

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="strings"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      narrow
      role={role}
      t={t}
    >
      <h1>{t('admin.strings.title')}</h1>
      <FormStatus errorKey={query.e} successKey={query.ok} t={t} />

      <Card>
        <h2>{key}</h2>
        {row?.context ? <p className="ol-muted">{row.context}</p> : null}
        <nav className="ol-row">
          {EDIT_LANGS.map((code) => (
            <Link href={`${here}?lang=${code}`} key={code}>
              {t(`admin.lang.${code}`)}
            </Link>
          ))}
        </nav>
        {row ? null : <p className="ol-alert ol-alert--info">{t('admin.lang.missing')}</p>}
      </Card>

      {/* La version française sert de référence quand on traduit : sans elle à
          l'écran, il faudrait ouvrir un second onglet. */}
      {french ? (
        <Card>
          <h2>{t('admin.lang.fr')}</h2>
          <p className="ol-prose">{french.value}</p>
        </Card>
      ) : null}

      <Card>
        <p className="ol-alert ol-alert--info">{t('admin.strings.placeholders')}</p>
        <form action={updateUiStringAction} className="ol-stack ol-stack--tight">
          <input name="key" type="hidden" value={key} />
          <input name="lang" type="hidden" value={lang} />
          <input name="q" type="hidden" value={needle} />
          <TextArea
            defaultValue={row?.value ?? ''}
            label={t('admin.strings.value')}
            name="value"
            rows={3}
          />
          <Submit label={t('common.save')} variant="primary" />
        </form>
      </Card>

      <Card>
        <h2>{t('admin.strings.history')}</h2>
        {revisions.length === 0 ? (
          <p className="ol-hint">{t('admin.strings.history.none')}</p>
        ) : (
          <ul className="ol-list">
            {revisions.map((revision) => (
              <li key={revision.id}>
                <p className="ol-prose">
                  {t('admin.strings.history.was', { value: revision.previousValue ?? '' })}
                </p>
                <p className="ol-hint">
                  {t('admin.updatedAt', { date: formatDate(new Date(revision.changedAt), locale) })}
                </p>
              </li>
            ))}
          </ul>
        )}
      </Card>

      <nav className="ol-row">
        <Link href={listHref}>{t('common.back')}</Link>
      </nav>
    </AdminShell>
  );
}
