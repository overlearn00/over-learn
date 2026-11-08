import Link from 'next/link';
import { Logo } from '@/components/logo';
import { Shell } from '@/components/shell';
import { Card } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { getOptionalUser } from '@/lib/session';

/**
 * Page d'accueil publique. Elle doit répondre à trois questions avant toute
 * inscription : à quoi ça sert, ce qu'on fait des données de l'enfant, et
 * comment c'est lisible. Les textes viennent tous de `ui_strings`.
 */
// Rendu à chaque requête : les textes vivent en base, un prérendu les figerait.
export const dynamic = 'force-dynamic';

const PROMISES = ['explanation', 'privacy', 'reading'] as const;

export default async function WelcomePage() {
  const { client, userId } = await getOptionalUser();
  const { locale, t } = await getPage(client);

  return (
    <Shell client={client} locale={locale} signedIn={Boolean(userId)} t={t}>
      {/* Le bandeau de marque : le logotype en grand, la promesse en Fraunces,
          et UN seul bouton corail — celui qui fait avancer. */}
      <section className="ol-hero ol-stack ol-stack--tight">
        <p>
          <Logo display name={t('app.name')} />
        </p>
        <h1>{t('welcome.tagline')}</h1>
        <p className="ol-prose">{t('welcome.intro')}</p>
      </section>

      <div className="ol-row">
        {userId ? (
          <>
            <Link className="ol-button ol-button--accent" href="/espace-parent">
              {t('nav.parentArea')}
            </Link>
            <Link className="ol-button" href="/qui-joue">
              {t('children.picker.title')}
            </Link>
          </>
        ) : (
          <>
            <Link className="ol-button ol-button--accent" href="/inscription">
              {t('welcome.cta.signUp')}
            </Link>
            <Link className="ol-button" href="/connexion">
              {t('welcome.cta.signIn')}
            </Link>
          </>
        )}
      </div>

      <div className="ol-grid">
        {PROMISES.map((promise) => (
          <Card key={promise}>
            <h2>{t(`welcome.promise.${promise}.title`)}</h2>
            <p>{t(`welcome.promise.${promise}.body`)}</p>
          </Card>
        ))}
      </div>

      <nav className="ol-row">
        <Link href="/mentions/cgu">{t('legal.terms.link')}</Link>
        <Link href="/mentions/confidentialite">{t('legal.privacy.link')}</Link>
      </nav>
    </Shell>
  );
}
