import type { Metadata } from 'next';
import Link from 'next/link';
import { Icon } from '@/components/icon';
import { SiteShell } from '@/components/site-shell';
import { getPage } from '@/lib/i18n';
import { pageMetadata } from '@/lib/metadata';
import { getOptionalUser } from '@/lib/session';
import { getSiteSettings } from '@/lib/site';

/**
 * SUPPRIMER SON COMPTE, EXPLIQUÉ À QUELQU'UN QUI N'A PLUS L'APPLICATION.
 *
 * Google Play demande une adresse web publique pour toute application où l'on
 * crée un compte. Cette page EXPLIQUE et amène au bon endroit ; elle ne
 * supprime rien. Le geste reste dans les réglages de l'espace parent, derrière
 * les gardes de `delete_account` : une seconde porte publique serait une
 * seconde porte à garder.
 *
 * LE BOUTON PASSE TOUJOURS PAR LA CONNEXION, même pour un parent déjà
 * connecté. La base refuse une connexion de plus de cinq minutes (OL004) :
 * l'envoyer droit aux réglages le ferait remplir le formulaire pour rien. La
 * connexion ouvre aussi le verrou parental, donc on arrive sans étape de plus.
 *
 * La destination est un chemin SANS fragment : `internalPath` jette les
 * fragments. L'étape 2 dit donc où regarder dans la page.
 */
export const dynamic = 'force-dynamic';

const SETTINGS = '/espace-parent/reglages';
const SIGN_IN = `/connexion?next=${encodeURIComponent(SETTINGS)}`;

const STEPS = ['1', '2', '3', '4'] as const;
const ERASED = ['1', '2', '3'] as const;
const KEPT = ['1', '2', '3', '4'] as const;

export async function generateMetadata(): Promise<Metadata> {
  return pageMetadata('deletion.page.link');
}

export default async function AccountDeletionPage() {
  const { client, userId } = await getOptionalUser();
  const { locale, t } = await getPage(client);
  const settings = await getSiteSettings(client);

  // Les libellés de l'écran des réglages, repris et non recopiés : si Aïda en
  // corrige un, les étapes nomment encore le bon bouton.
  const app = t('app.name');
  const labels = {
    section: t('settings.delete.title'),
    word: t('settings.delete.keyword'),
    button: t('settings.delete.submit'),
  };

  return (
    <SiteShell client={client} locale={locale} settings={settings} signedIn={userId !== null} t={t}>
      <section className="ol-section-band">
        <div className="ol-container">
          <div className="ol-stack ol-measure">
            <h1>{t('deletion.page.title', { app })}</h1>
            <p className="ol-prose">{t('deletion.page.intro', { app })}</p>
          </div>
        </div>
      </section>

      <section className="ol-container ol-section-block">
        <div className="ol-stack ol-measure">
          <h2>{t('deletion.page.steps.title')}</h2>
          <ol className="ol-list">
            {STEPS.map((step) => (
              <li className="ol-steps__item" key={step}>
                <span aria-hidden="true" className="ol-steps__number">
                  {step}
                </span>
                <h3 className="ol-card-title">{t(`deletion.page.step.${step}.title`, labels)}</h3>
                <p className="ol-prose">{t(`deletion.page.step.${step}.body`, labels)}</p>
              </li>
            ))}
          </ol>
          {/* AVANT le bouton : c'est la seule chose à faire avant de supprimer.
              `delete_account` efface notre ligne, il n'appelle pas Stripe. */}
          <p className="ol-alert ol-alert--info">{t('deletion.page.billing.body')}</p>
          <p>
            <Link className="ol-button ol-button--accent ol-button--tall" href={SIGN_IN}>
              {t('deletion.page.cta')}
            </Link>
          </p>
        </div>
      </section>

      <section className="ol-section-band">
        <div className="ol-container">
          <div className="ol-stack ol-measure">
            <h2>{t('deletion.page.erased.title')}</h2>
            <p className="ol-prose">{t('deletion.page.erased.intro')}</p>
            <ul className="ol-list">
              {ERASED.map((item) => (
                <li className="ol-bullet" key={item}>
                  <Icon name="done" />
                  <span className="ol-bullet__text">{t(`deletion.page.erased.${item}`)}</span>
                </li>
              ))}
            </ul>

            <h2>{t('deletion.page.kept.title')}</h2>
            <ul className="ol-list">
              {KEPT.map((item) => (
                <li key={item}>
                  <p className="ol-prose">{t(`deletion.page.kept.${item}`)}</p>
                </li>
              ))}
            </ul>
            <p>
              <Link href="/mentions/confidentialite">{t('legal.privacy.link')}</Link>
            </p>
          </div>
        </div>
      </section>

      <section className="ol-container ol-section-block">
        <div className="ol-stack ol-measure">
          <h2>{t('deletion.page.help.title')}</h2>
          <p className="ol-prose">{t('deletion.page.help.password')}</p>
          <p>
            <Link href="/mot-de-passe-oublie">{t('auth.signIn.forgotPassword')}</Link>
          </p>
          <p className="ol-prose">{t('deletion.page.help.pin')}</p>
          {/* L'adresse est ÉCRITE, pas seulement liée : sans logiciel de
              courriel réglé sur l'appareil, un lien `mailto:` ne fait rien. */}
          {settings.supportEmail === '' ? null : (
            <>
              <p className="ol-prose">{t('deletion.page.help.contact')}</p>
              <p className="ol-address">
                <a href={`mailto:${settings.supportEmail}`}>{settings.supportEmail}</a>
              </p>
            </>
          )}
        </div>
      </section>
    </SiteShell>
  );
}
