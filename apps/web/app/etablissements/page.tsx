import type { Metadata } from 'next';
import Link from 'next/link';
import { SchoolsIllustration } from '@/components/schools-illustration';
import { SiteShell } from '@/components/site-shell';
import { getPage } from '@/lib/i18n';
import { getOptionalUser } from '@/lib/session';
import { getSiteSettings } from '@/lib/site';
import { pageMetadata } from '@/lib/metadata';

/**
 * LA PAGE DES ÉTABLISSEMENTS ET DES COLLECTIVITÉS.
 *
 * Elle existe séparément de l'accueil parce qu'elle ne s'adresse pas à la même
 * personne : un chef d'établissement, un chargé de mission d'une région, un
 * responsable de mission locale. Ceux-là ne cherchent pas « un abonnement pour
 * mon enfant », ils cherchent à savoir si l'outil tient dans leur cadre.
 *
 * Elle reprend donc les cinq publics de l'accueil, mais au complet, et ajoute
 * deux choses que la page d'accueil ne peut pas porter : le constat de départ,
 * et les formes possibles de collaboration.
 *
 * Toute la matière vient du pitch d'Aïda (`docs/sources/Pitch.docx`). Rien n'y
 * est inventé : ce qui n'est pas encore vrai — les tuteurs humains — est
 * annoncé comme prévu, jamais comme disponible.
 */
export const dynamic = 'force-dynamic';

/** Le titre du document, depuis `ui_strings` (phase G). */
export async function generateMetadata(): Promise<Metadata> {
  return pageMetadata('site.nav.schools');
}

const AUDIENCES = ['schools', 'region', 'mission', 'university', 'social'] as const;

export default async function SchoolsPage() {
  const { client, userId } = await getOptionalUser();
  const { locale, t } = await getPage(client);
  const settings = await getSiteSettings(client);

  return (
    <SiteShell client={client} locale={locale} settings={settings} signedIn={userId !== null} t={t}>
      {/* Bandeau en deux colonnes : le constat à gauche, une illustration
          ORIGINALE à droite. Pas une photo de banque d'images — un chef
          d'établissement reconnaît une photo achetée, et elle dit le contraire
          de ce que la page raconte. */}
      <section className="ol-section-band">
        <div className="ol-container ol-split">
          <div className="ol-stack ol-measure">
            <h1 className="ol-hero-title">{t('schools.page.title')}</h1>
            <p className="ol-prose">{t('schools.page.intro')}</p>
          </div>
          <SchoolsIllustration />
        </div>
      </section>

      <section className="ol-container ol-section-block">
        <div className="ol-stack">
          <h2>{t('site.schools.title')}</h2>
          <div className="ol-grid ol-grid--roomy">
            {AUDIENCES.map((audience) => (
              <article className="ol-card ol-stack ol-stack--tight" key={audience}>
                <h3 className="ol-card-title">{t(`site.schools.${audience}.title`)}</h3>
                <p className="ol-prose">{t(`site.schools.${audience}.body`)}</p>
              </article>
            ))}
          </div>
        </div>
      </section>

      <section className="ol-section-band">
        <div className="ol-container ol-stack ol-measure">
          <h2>{t('schools.page.how.title')}</h2>
          <p className="ol-prose">{t('schools.page.how.body')}</p>
        </div>
      </section>

      <section className="ol-container ol-section-block">
        <div className="ol-stack ol-measure">
          <h2>{t('schools.page.contact.title')}</h2>
          <p className="ol-prose">{t('schools.page.contact.body')}</p>
          <p>
            <Link className="ol-button ol-button--accent ol-button--tall" href="/demo">
              {t('site.cta.demo')}
            </Link>
          </p>
        </div>
      </section>
    </SiteShell>
  );
}
