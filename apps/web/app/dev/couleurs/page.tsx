import { notFound } from 'next/navigation';
import { createAnonClient } from '@over-learn/db';
import { createServerTranslator, DEFAULT_LOCALE } from '@over-learn/i18n';
import { Icon } from '@/components/icon';
import { ProgressBar } from '@/components/progress-bar';
import { colourPreviewEnabled } from '@/lib/env';
import { SUBJECT_TONES } from '@/lib/subject-tone';

/**
 * APERÇU DES COULEURS — page de chantier, pour la décision d'Aïda.
 *
 * ELLE NE FAIT PARTIE D'AUCUN PARCOURS. Aucun écran n'y renvoie, et elle est
 * fermée par défaut (`OVERLEARN_COLOUR_PREVIEW`).
 *
 * POURQUOI ELLE EXISTE. La charte v2 a quatre couleurs : indigo, corail,
 * lilas, or. Le corail est réservé au bouton qui fait avancer, sur chaque
 * écran — il en reste donc TROIS pour distinguer des matières, des bandes de
 * page et des accents. C'est assez aujourd'hui, et seulement aujourd'hui :
 * trois questions restent ouvertes, et chacune demande une couleur qui n'est
 * pas dans la charte. Une couleur ne s'invente pas dans le code.
 *
 * LES DEUX MODES SONT CÔTE À CÔTE. Chaque colonne porte `data-theme`, et
 * `tokens.css` déclare ses deux blocs forcés sans `:root` exprès pour cela :
 * on compare le clair et le sombre sans toucher au réglage de sa machine.
 *
 * Aucune couleur n'est écrite ici : les pastilles sont les composants réels,
 * avec leurs tokens. Ce qui s'affiche est donc ce qui est livré.
 */
export const dynamic = 'force-dynamic';

const MODES = ['light', 'dark'] as const;

/** Les trois questions ouvertes, dans l'ordre où elles coûtent le plus cher. */
const QUESTIONS = ['subject', 'dark', 'lilas'] as const;

export default async function ColourPreviewPage() {
  if (!colourPreviewEnabled()) notFound();

  const t = await createServerTranslator(createAnonClient(), DEFAULT_LOCALE);

  return (
    <div className="ol-container ol-section-block ol-stack">
      <h1>{t('design.preview.title')}</h1>
      <p className="ol-prose ol-measure">{t('design.preview.intro')}</p>

      <div className="ol-grid">
        {MODES.map((mode) => (
          <section className="ol-card ol-stack ol-stack--tight" data-theme={mode} key={mode}>
            <h2 className="ol-card-title">{t(`theme.${mode}`)}</h2>

            {/* Les trois teintes de matière, telles qu'elles sont livrées. */}
            <div className="ol-subject-row">
              {SUBJECT_TONES.map((tone) => (
                <span className="ol-subject-button" data-subject-tone={tone} key={tone}>
                  {t(`design.preview.tone.${tone}`)}
                </span>
              ))}
            </div>

            {SUBJECT_TONES.map((tone) => (
              <ProgressBar
                completed={false}
                key={tone}
                label={t(`design.preview.tone.${tone}`)}
                read={2}
                t={t}
                tone={tone}
                total={3}
              />
            ))}

            {/* Les deux bandes de la page de vente, et le fond de page entre
                elles : c'est l'écart entre ces trois surfaces qui décide si
                une longue page se lit comme une page ou comme un bloc. */}
            <div className="ol-section-band">
              <p className="ol-card-meta">{t('design.preview.band.plain')}</p>
            </div>
            <div className="ol-section-band ol-section-band--tint">
              <p className="ol-card-meta">{t('design.preview.band.tint')}</p>
            </div>

            {/* Les accents : disques des bénéfices, et coche de formule. */}
            <p className="ol-row">
              <span className="ol-feature-icon ol-feature-icon--tint">
                <Icon large name="courses" />
              </span>
              <span className="ol-feature-icon ol-feature-icon--celebrate">
                <Icon large name="security" />
              </span>
              <span className="ol-plan-check">
                <Icon name="done" />
              </span>
            </p>

            <div className="ol-plan-detail">
              <span>{t('design.preview.detail')}</span>
            </div>
          </section>
        ))}
      </div>

      <h2>{t('design.preview.questions')}</h2>
      <ul className="ol-list ol-measure">
        {QUESTIONS.map((question) => (
          <li className="ol-panel ol-stack ol-stack--tight" key={question}>
            <h3 className="ol-card-title">{t(`design.preview.question.${question}.title`)}</h3>
            <p className="ol-prose">{t(`design.preview.question.${question}.body`)}</p>
          </li>
        ))}
      </ul>
    </div>
  );
}
