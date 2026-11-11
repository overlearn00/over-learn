import { formatDateTime } from '@over-learn/i18n';
import { AdminShell } from '@/components/admin-shell';
import { DataTable, EmptyRow, RowHead } from '@/components/admin-table';
import { FormStatus } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { auditSubject, listAuditLog, listStaff } from '@/lib/pilotage';
import { requireStaff } from '@/lib/staff';

/**
 * Le journal des actions.
 *
 * Il n'existe pas pour surveiller Aïda. Il existe parce que, dès qu'elles
 * seront deux, « qui a dépublié cet exercice ? » deviendra une question sans
 * réponse — et la seule façon d'y répondre après coup, c'est d'avoir commencé
 * à écrire avant.
 *
 * Il ne contient AUCUNE donnée personnelle : des statuts, des clés de réglage,
 * des rôles, des titres de contenu. La seule exception est la consultation
 * d'un dossier famille, où l'identifiant du compte consulté est gardé — parce
 * que savoir qui a regardé quel dossier est précisément ce qu'on veut pouvoir
 * vérifier. L'adresse CHERCHÉE, elle, n'est jamais écrite : une recherche sans
 * résultat laisse une trace sans son objet.
 *
 * CHAQUE LIGNE DIT DE QUOI ELLE PARLE (recette du 11 novembre 2026, n° 10).
 * Elle portait un `uuid` et rien d'autre : il fallait ouvrir un autre onglet
 * pour savoir de quel exercice il s'agissait, et plus rien du tout si
 * l'élément avait été supprimé depuis. La base garde donc une photo du titre
 * au moment du geste.
 *
 * ET L'HEURE, pas seulement le jour. « 11 novembre » sur douze lignes du même
 * jour ne range rien ; « 11 novembre à 14:32 » dit l'ordre des gestes, qui est
 * toute la question quand on relit un journal.
 */
export const dynamic = 'force-dynamic';

function detail(
  details: unknown,
  t: (key: string, vars?: Record<string, string | number>) => string,
): string {
  const parsed = details as Record<string, unknown> | null;
  if (!parsed) return '';

  if ('from' in parsed && 'to' in parsed) {
    return t('admin.journal.change', {
      from: String(parsed.from ?? ''),
      to: String(parsed.to ?? ''),
    });
  }

  if ('role' in parsed) return String(parsed.role ?? '');
  if ('version' in parsed) return String(parsed.version ?? '');
  if ('revision' in parsed) return t('admin.journal.revision', { n: Number(parsed.revision ?? 0) });

  // `title` est volontairement absent d'ici : il est déjà la légende de la
  // première colonne, et le répéter ferait deux fois la même chose.
  return '';
}

export default async function AdminJournalPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { e, ok } = await searchParams;
  const { client, state, role } = await requireStaff(['admin']);
  const { locale, t } = await getPage(client, state.locale);

  const [entries, members] = await Promise.all([listAuditLog(client), listStaff(client)]);

  // L'auteur est un identifiant en base. On le remplace par l'adresse quand
  // c'est un membre de l'équipe — c'est-à-dire presque toujours.
  const who = new Map(members.map((member) => [member.userId, member.email]));

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="journal"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      role={role}
      t={t}
    >
      <h1>{t('admin.journal.title')}</h1>
      <FormStatus errorKey={e} successKey={ok} t={t} />

      <p className="ol-prose">{t('admin.journal.intro')}</p>

      <DataTable
        caption={t('admin.table.rows', { count: entries.length })}
        columns={[
          { label: t('admin.table.what') },
          { label: t('admin.table.detail') },
          { label: t('admin.table.who') },
          { label: t('admin.table.when') },
        ]}
      >
        {entries.length === 0 ? (
          <EmptyRow columns={4}>{t('admin.journal.empty')}</EmptyRow>
        ) : (
          entries.map((entry) => (
            <tr key={entry.id}>
              <RowHead hint={auditSubject(entry)}>
                {t(`admin.journal.action.${entry.action}`)}
              </RowHead>
              <td>{detail(entry.details, t)}</td>
              <td>
                {entry.actorId
                  ? (who.get(entry.actorId) ?? entry.actorId)
                  : t('admin.journal.system')}
              </td>
              <td>{formatDateTime(new Date(entry.occurredAt), locale)}</td>
            </tr>
          ))
        )}
      </DataTable>
    </AdminShell>
  );
}
