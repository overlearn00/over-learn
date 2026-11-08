import Link from 'next/link';
import { redirect } from 'next/navigation';
import { ChildShell } from '@/components/child-shell';
import { Card } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { childEntryPath, isParentUnlocked, requireOnboardedParent } from '@/lib/session';

/**
 * LA CARTE D'AIDE.
 *
 * Atteignable à tout moment depuis le mode enfant, sans condition. Elle ne
 * déclenche rien, n'alerte personne et ne journalise pas qui l'ouvre : aucune
 * tentative n'est enregistrée, aucune notification n'est créée.
 *
 * C'est le pendant assumé d'une décision écrite dans l'ADR : l'application ne
 * détecte pas la détresse d'un enfant, parce que détecter sans personne pour
 * lire serait une promesse qu'on ne tient pas. Alors on ne promet rien, et on
 * donne les numéros de ceux dont c'est le métier.
 */
export const dynamic = 'force-dynamic';

export default async function HelpPage() {
  const { client, userId, state } = await requireOnboardedParent();
  const { t } = await getPage(client, state.locale);

  if (await isParentUnlocked(userId)) redirect(childEntryPath('/enfant/aide'));

  return (
    <ChildShell t={t} tab="home">
      <h1 className="ol-screen-title">{t('help.title')}</h1>

      <Card>
        <p className="ol-prose">{t('help.intro')}</p>
        <ul className="ol-list">
          <li>{t('help.line.119')}</li>
          <li>{t('help.line.3114')}</li>
          <li>{t('help.line.15')}</li>
        </ul>
      </Card>

      <p className="ol-muted ol-prose">{t('help.note')}</p>

      <nav className="ol-row">
        <Link className="ol-button" href="/enfant">
          {t('common.back')}
        </Link>
      </nav>
    </ChildShell>
  );
}
