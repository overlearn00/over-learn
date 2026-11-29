import type { Metadata } from 'next';
import Link from 'next/link';
import { DemoHome } from '@/components/demo-home';
import { SampleQuestion } from '@/components/sample-question';
import { SiteShell } from '@/components/site-shell';
import { getActiveSubjects } from '@/lib/content';
import { getPage } from '@/lib/i18n';
import { getOptionalUser } from '@/lib/session';
import { getSiteSettings } from '@/lib/site';
import { pageMetadata } from '@/lib/metadata';

/**
 * LA DÉMONSTRATION, SANS COMPTE.
 *
 * Tant que l'inscription publique est fermée, c'est la porte d'entrée du
 * produit : un visiteur voit l'accueil d'un élève, essaie un exercice, lit une
 * ressource — et repart sans qu'on lui ait demandé une adresse.
 *
 * TROIS RÈGLES, et elles tiennent toutes les trois dans ce fichier :
 *
 *  1. AUCUNE AUTHENTIFICATION. La page s'ouvre à `anon`. Elle ne lit que des
 *     référentiels (les matières) et des textes d'interface.
 *  2. AUCUNE ÉCRITURE. Pas de tentative enregistrée, pas de cookie posé, pas
 *     de compte créé. La question jouable vit entièrement dans le navigateur.
 *  3. AUCUN CONTENU DE LA BIBLIOTHÈQUE. Le texte et l'exercice sont des
 *     FIGURANTS, écrits dans `ui_strings`. Si Aïda supprime le contenu de
 *     démonstration depuis l'administration, cette page continue de marcher —
 *     c'est précisément ce qu'on veut d'une vitrine.
 *
 * Et la mention « Démo » reste à l'écran du début à la fin : un visiteur ne
 * doit jamais se demander s'il regarde le vrai produit avec de vraies données.
 */
export const dynamic = 'force-dynamic';

/** Le titre du document, depuis `ui_strings` (phase G). */
export async function generateMetadata(): Promise<Metadata> {
  return pageMetadata('demo.title');
}

const SAMPLE_CHOICES = ['a', 'b', 'c'] as const;

export default async function DemoPage() {
  const { client, userId } = await getOptionalUser();
  const { locale, t } = await getPage(client);
  const [settings, subjects] = await Promise.all([
    getSiteSettings(client),
    getActiveSubjects(client, locale),
  ]);

  if (!settings.demoOpen) {
    return (
      <SiteShell
        client={client}
        locale={locale}
        settings={settings}
        signedIn={userId !== null}
        t={t}
      >
        <section className="ol-container ol-section-block">
          <div className="ol-stack ol-measure">
            <h1>{t('demo.title')}</h1>
            <p className="ol-alert ol-alert--info">{t('demo.closed')}</p>
          </div>
        </section>
      </SiteShell>
    );
  }

  return (
    <SiteShell client={client} locale={locale} settings={settings} signedIn={userId !== null} t={t}>
      <section className="ol-section-band">
        <div className="ol-container ol-stack ol-measure">
          <p>
            <span className="ol-chip">{t('demo.badge')}</span>
          </p>
          <h1>{t('demo.title')}</h1>
          <p className="ol-prose">{t('demo.intro')}</p>
          <p className="ol-hint">{t('demo.note')}</p>
        </div>
      </section>

      {/* --------------------------------------------------- 1. l'accueil */}
      <section className="ol-container ol-section-block">
        <div className="ol-split">
          <div className="ol-stack ol-measure">
            <h2>{t('demo.home')}</h2>
            <p className="ol-prose">{t('site.how.1.body')}</p>
          </div>
          <figure className="ol-phone">
            <div className="ol-phone__screen">
              <DemoHome subjects={subjects} t={t} />
            </div>
            <figcaption className="ol-muted">{t('site.hero.preview')}</figcaption>
          </figure>
        </div>
      </section>

      {/* --------------------------------------------------- 2. un exercice */}
      <section className="ol-section-band">
        <div className="ol-container ol-stack ol-measure">
          <h2>{t('demo.exercise')}</h2>
          <p className="ol-prose">{t('site.how.3.body')}</p>

          <div className="ol-card ol-stack ol-stack--tight">
            <SampleQuestion
              choices={SAMPLE_CHOICES.map((id) => ({ id, label: t(`site.sample.choice.${id}`) }))}
              correctId="a"
              labels={{
                legend: t('practice.choose.answer'),
                submit: t('practice.answer'),
                correct: t('practice.correct'),
                wrong: t('practice.wrong'),
                explanationTitle: t('practice.explanation'),
                explanation: t('site.sample.explanation'),
                again: t('site.sample.again'),
              }}
              prompt={t('site.sample.prompt')}
            />
          </div>

          <p className="ol-hint">{t('demo.note')}</p>
        </div>
      </section>

      {/* --------------------------------------------------- 3. une lecture */}
      <section className="ol-container ol-section-block">
        <div className="ol-stack ol-measure">
          <h2>{t('demo.reading')}</h2>
          <article className="ol-reading-pane ol-stack ol-stack--tight">
            <h3 className="ol-card-title">{t('demo.reading.title')}</h3>
            <p className="ol-prose">{t('demo.reading.body')}</p>
          </article>
        </div>
      </section>

      <section className="ol-container ol-section-block">
        <p className="ol-row">
          <Link className="ol-button" href="/">
            {t('demo.exit')}
          </Link>
          {settings.signUpOpen ? (
            <Link className="ol-button ol-button--accent ol-button--tall" href="/inscription">
              {t('welcome.cta.signUp')}
            </Link>
          ) : null}
        </p>
      </section>
    </SiteShell>
  );
}
