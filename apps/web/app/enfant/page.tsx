import Link from 'next/link';
import { redirect } from 'next/navigation';
import { Shell } from '@/components/shell';
import { Card, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { getActiveChild, isParentUnlocked, requireOnboardedParent } from '@/lib/session';
import { leaveChildModeAction } from '@/app/auth/actions';

/**
 * MODE ENFANT — l'accueil. Le bon prénom, le bon niveau, les trois portes de
 * la phase 2a (s'entraîner, lire, progrès), et une sortie qui demande le code
 * parental.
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

      <div className="ol-grid">
        <Card>
          <h2>{t('child.menu.practice')}</h2>
          <Link className="ol-button ol-button--primary" href="/enfant/entrainement">
            {t('practice.start')}
          </Link>
        </Card>
        <Card>
          <h2>{t('child.menu.read')}</h2>
          <Link className="ol-button" href="/enfant/lire">
            {t('read.open')}
          </Link>
        </Card>
        <Card>
          <h2>{t('child.menu.progress')}</h2>
          <Link className="ol-button" href="/enfant/progres">
            {t('progress.title')}
          </Link>
        </Card>
        <Card>
          <h2>{t('avatar.menu')}</h2>
          <Link className="ol-button" href="/enfant/avatar">
            {t('avatar.title')}
          </Link>
        </Card>
        <Card>
          <h2>{t('badges.menu')}</h2>
          <Link className="ol-button" href="/enfant/badges">
            {t('badges.title')}
          </Link>
        </Card>
      </div>

      <div className="ol-row">
        {/* L'aide est atteignable depuis l'accueil, sans condition et sans
            détour : une carte qu'il faut chercher ne sert à personne. */}
        <Link className="ol-button" href="/enfant/aide">
          {t('help.menu')}
        </Link>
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
