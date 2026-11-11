import Link from 'next/link';
import { deleteFaqItemAction, moveFaqItemAction, saveFaqItemAction } from '@/app/admin/faq/actions';
import { DeleteAction, StatusActions } from '@/components/admin-nav';
import { AdminShell } from '@/components/admin-shell';
import { DataTable, EmptyRow, RowActions, RowHead, StatusPill } from '@/components/admin-table';
import { Card, Field, FormStatus, Submit, TextArea } from '@/components/ui';
import { allowedTransitions, deleteBlocker, getWorkflowSettings } from '@/lib/admin';
import { listFaqItems, type FaqItem } from '@/lib/faq';
import { getPage } from '@/lib/i18n';
import { requireStaff } from '@/lib/staff';

/**
 * LES QUESTIONS FRÉQUENTES — administration.
 *
 * À la phase C, les six questions de l'accueil étaient douze clés
 * `ui_strings` et une liste de numéros écrite dans la page. Aïda ne pouvait ni
 * en ajouter une septième, ni les réordonner, ni en retirer une sans laisser
 * une ligne muette. C'est le point que la phase C a laissé ouvert, et il
 * appartenait à cette phase.
 *
 * UNE TABLE ORDONNÉE, et l'ordre se change par deux boutons. Pas de
 * glisser-déposer : il faudrait du JavaScript, il ne marcherait pas au clavier
 * sans un travail considérable, et personne ne réordonne six questions dix
 * fois par jour.
 *
 * UN SEUL FORMULAIRE D'ÉDITION À LA FOIS, ouvert par `?modifier=<id>` ou
 * `?nouvelle=1`. Avec un formulaire par ligne, les mêmes champs porteraient le
 * même identifiant plusieurs fois dans la page : chaque étiquette désignerait
 * le premier, et le clavier n'atteindrait jamais les autres. C'est le défaut
 * que les écrans de thèmes, de matières et de badges portaient encore.
 */
export const dynamic = 'force-dynamic';

const PAGE = '/admin/faq';

export default async function AdminFaqPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string; modifier?: string; nouvelle?: string }>;
}) {
  const { e, ok, modifier, nouvelle } = await searchParams;
  const { client, state, role } = await requireStaff(['admin', 'editor'], PAGE);
  const { locale, t } = await getPage(client, state.locale);

  const [items, settings] = await Promise.all([listFaqItems(client), getWorkflowSettings(client)]);

  /*
    Le motif de non-suppression, une question par ligne. La liste est courte
    par nature — une page de questions fréquentes qui en compte cinquante
    n'est plus une page de questions fréquentes — donc ces appels ne sont pas
    un coût. Sur les listes de contenu, qui montent à deux cents lignes, le
    bouton reste sur la fiche.
  */
  const removable = new Map(
    await Promise.all(
      items.map(async (item): Promise<[string, string | null]> => [
        item.id,
        await deleteBlocker(client, 'faq_item', item.id),
      ]),
    ),
  );

  const editing: FaqItem | null = modifier
    ? (items.find((item) => item.id === modifier) ?? null)
    : null;
  const creating = nouvelle === '1';
  const published = items.filter((item) => item.status === 'published').length;

  const columns = [
    { label: t('admin.table.question') },
    { label: t('admin.table.languages') },
    { label: t('admin.table.status') },
    { label: t('admin.table.order') },
    { label: t('admin.table.actions') },
  ];

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="faq"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      role={role}
      t={t}
    >
      <header className="ol-page-head">
        <div>
          <h1>{t('admin.faq.title')}</h1>
          <p className="ol-prose">{t('admin.faq.intro')}</p>
        </div>
        <Link className="ol-button ol-button--primary" href={`${PAGE}?nouvelle=1`}>
          {t('admin.faq.new')}
        </Link>
      </header>

      <FormStatus errorKey={e} successKey={ok} t={t} />

      <p className="ol-muted">{t('admin.site.faq.count', { count: published })}</p>

      <DataTable caption={t('admin.table.rows', { count: items.length })} columns={columns}>
        {items.length === 0 ? (
          <EmptyRow columns={columns.length}>{t('admin.faq.empty')}</EmptyRow>
        ) : (
          items.map((item) => (
            <tr key={item.id}>
              <RowHead hint={item.answer.fr}>{item.question.fr}</RowHead>
              <td>
                {/* Les langues réellement remplies : une question sans anglais
                    s'affichera en français à un visiteur anglophone, et c'est
                    une information, pas une erreur. */}
                {Object.keys(item.question)
                  .map((lang) => t(`admin.lang.${lang}`))
                  .join(' · ')}
              </td>
              <td>
                <StatusPill status={item.status} t={t} />
              </td>
              <td className="ol-table__num">{item.sortOrder}</td>
              <td>
                <RowActions>
                  <Link href={`${PAGE}?modifier=${item.id}`}>{t('admin.action.edit')}</Link>

                  <form action={moveFaqItemAction}>
                    <input name="id" type="hidden" value={item.id} />
                    <input name="direction" type="hidden" value="up" />
                    <Submit label={t('admin.faq.up')} />
                  </form>

                  <form action={moveFaqItemAction}>
                    <input name="id" type="hidden" value={item.id} />
                    <input name="direction" type="hidden" value="down" />
                    <Submit label={t('admin.faq.down')} />
                  </form>

                  <StatusActions
                    entity="faq_item"
                    id={item.id}
                    next={PAGE}
                    status={item.status}
                    t={t}
                    transitions={allowedTransitions(item.status, role, settings)}
                  />

                  <DeleteAction
                    blocker={removable.get(item.id) ?? null}
                    entity="faq_item"
                    id={item.id}
                    next={PAGE}
                    t={t}
                  />
                </RowActions>
              </td>
            </tr>
          ))
        )}
      </DataTable>

      {/* ------------------------------------------------- un seul formulaire */}
      {editing || creating ? (
        <Card>
          <h2>{creating ? t('admin.faq.new') : t('admin.action.edit')}</h2>
          <p className="ol-hint">{t('admin.faq.lang.hint')}</p>

          <form action={saveFaqItemAction} className="ol-stack ol-stack--tight">
            <input name="id" type="hidden" value={editing?.id ?? ''} />

            <Field
              defaultValue={editing?.question.fr ?? ''}
              label={`${t('admin.faq.question')} · ${t('admin.lang.fr')}`}
              name="question_fr"
            />
            <TextArea
              defaultValue={editing?.answer.fr ?? ''}
              label={`${t('admin.faq.answer')} · ${t('admin.lang.fr')}`}
              name="answer_fr"
              rows={4}
            />
            <Field
              defaultValue={editing?.question.en ?? ''}
              label={`${t('admin.faq.question')} · ${t('admin.lang.en')}`}
              name="question_en"
              required={false}
            />
            <TextArea
              defaultValue={editing?.answer.en ?? ''}
              label={`${t('admin.faq.answer')} · ${t('admin.lang.en')}`}
              name="answer_en"
              required={false}
              rows={4}
            />

            <Submit label={t('common.save')} variant="primary" />
          </form>

          {editing ? (
            <>
              <p className="ol-alert ol-alert--error">{t('admin.faq.delete.warning')}</p>
              <form action={deleteFaqItemAction}>
                <input name="id" type="hidden" value={editing.id} />
                <Submit label={t('admin.faq.delete')} variant="danger" />
              </form>
            </>
          ) : null}

          <nav className="ol-row">
            <Link href={PAGE}>{t('common.back')}</Link>
          </nav>
        </Card>
      ) : null}
    </AdminShell>
  );
}
