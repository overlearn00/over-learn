import Link from 'next/link';
import { redirect } from 'next/navigation';
import { Shell } from '@/components/shell';
import { Card, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { getActiveChild, isParentUnlocked, requireOnboardedParent } from '@/lib/session';
import { leaveChildModeAction } from '@/app/auth/actions';

/**
 * MODE ENFANT — la coquille. Les exercices arrivent en phase 2 ; ce qui est
 * livré ici, c'est le cadre : le bon prénom, le bon niveau, et une sortie qui
 * demande le code parental.
 *
 * Le prénom affiché ne vient PAS du cookie (qui ne contient qu'un
 * identifiant), mais d'une lecture en base soumise à la RLS. Conséquence utile :
 * un identifiant d'enfant d'une autre famille écrit à la main dans le cookie ne
 * rend rien du tout, et on retombe sur « qui joue ? ».
 */
export const dynamic = 'force-dynamic';

export default async function ChildHomePage() {
  const { client, userId, state } = await requireOnboardedParent();
  const { locale, t } = await getPage(client, state.locale);

  // Le mode enfant et l'espace parent ne sont jamais ouverts en même temps.
  // Une page ne peut pas écrire de cookie pendant son rendu : elle constate, et
  // délègue la fermeture au gestionnaire de route, qui revient ici.
  if (await isParentUnlocked(userId)) redirect('/enfant/entrer');

  const child = await getActiveChild(client, userId, locale);
  if (!child) redirect('/qui-joue');

  return (
    <Shell childMode client={client} locale={locale} signedIn t={t}>
      <h1>{t('child.home.greeting', { name: child.first_name })}</h1>
      <p className="ol-muted">{t('child.home.level', { level: child.level_label })}</p>

      <Card>
        <p className="ol-prose">{t('child.home.placeholder')}</p>
      </Card>

      <div className="ol-row">
        <Link className="ol-button" href="/qui-joue">
          {t('child.switch')}
        </Link>
        {/* La sortie referme le verrou et redemande le code : c'est la seule
            façon de garantir que l'adulte est bien revenu devant l'écran. */}
        <form action={leaveChildModeAction}>
          <Submit label={t('child.home.exit')} />
        </form>
      </div>
    </Shell>
  );
}
