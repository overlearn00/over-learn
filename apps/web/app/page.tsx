import Link from 'next/link';
import { formatPriceFromCents } from '@over-learn/i18n';
import { DemoHome } from '@/components/demo-home';
import { Icon, type IconName } from '@/components/icon';
import { SampleQuestion } from '@/components/sample-question';
import { SiteShell } from '@/components/site-shell';
import { getActiveSubjects } from '@/lib/content';
import { faqText, listPublishedFaq } from '@/lib/faq';
import { stripeIsConfigured } from '@/lib/env';
import { getPage } from '@/lib/i18n';
import { listActivePlans } from '@/lib/plans';
import { getMedia, mediaAlt, signedMediaUrl } from '@/lib/media';
import { getAppSettingInt, getAppSettingText } from '@/lib/reference';
import { getOptionalUser } from '@/lib/session';
import { getSiteSettings } from '@/lib/site';

/**
 * PAGE D'ACCUEIL PUBLIQUE.
 *
 * Elle doit répondre, dans l'ordre et avant toute inscription : à quoi ça
 * sert, comment ça marche, ce qu'on fait des données de l'enfant, combien ça
 * coûte. Tous les textes viennent de `ui_strings` — c'est la page qui change
 * le plus souvent, donc celle où une chaîne écrite dans le code coûterait le
 * plus cher.
 *
 * UN SEUL CORAIL. Le bouton d'appel de la barre de navigation le porte, et
 * lui seul : les boutons du bandeau sont au contour, les cartes n'ont pas de
 * bouton. La charte v2 dit « une seule couleur d'accent par écran », et sur
 * une page de vente c'est exactement là qu'on est tenté de désobéir.
 */
export const dynamic = 'force-dynamic';

/**
 * LES TROIS PROMESSES, chacune avec son disque.
 *
 * Les icônes étaient de la couleur du texte — trois petits traits indigo sur
 * trois cartes blanches. Elles prennent le lilas et l'or de la charte, mais
 * posés en APLAT avec un glyphe sombre dessus : en trait fin sur fond clair,
 * l'or tombe à 1,5:1 de contraste et le lilas à 4,3:1, donc aucun des deux ne
 * passe. Le même procédé que le numéro des trois étapes, juste en dessous.
 */
const PROMISES: readonly { key: string; icon: IconName; tone: 'tint' | 'celebrate' }[] = [
  { key: 'explanation', icon: 'done', tone: 'tint' },
  { key: 'privacy', icon: 'security', tone: 'celebrate' },
  { key: 'reading', icon: 'courses', tone: 'tint' },
];

const STEPS = ['1', '2', '3'] as const;

const AUDIENCES = ['schools', 'region', 'mission', 'university', 'social'] as const;

const SAMPLE_CHOICES = ['a', 'b', 'c'] as const;

export default async function WelcomePage() {
  const { client, userId } = await getOptionalUser();
  const { locale, t } = await getPage(client);
  const [settings, subjects, trialDays, maxChildren, plans, faq, heroMediaId] = await Promise.all([
    getSiteSettings(client),
    getActiveSubjects(client, locale),
    // L'essai gratuit et le nombre d'enfants couverts restent des RÈGLES
    // d'accès : on affiche la règle réelle, pas une promesse recopiée dans la
    // formule.
    //
    // `max_children_per_account` ET NON un réglage d'affichage : c'est le
    // nombre que le trigger `children_limit_guard` applique à la création.
    // La recette du 11 novembre 2026 a trouvé les deux chiffres séparés — la
    // page promettait deux enfants, la base en acceptait six (n° 3).
    getAppSettingInt(client, 'subscription_trial_days', 7),
    getAppSettingInt(client, 'max_children_per_account', 2),
    // Les prix viennent de `plans`, en vente seulement. Aucun montant n'est
    // écrit dans cette page.
    listActivePlans(client, locale),
    // Les questions fréquentes sont du CONTENU depuis la phase F : une table
    // ordonnée et publiable, et non douze clés de texte avec leurs numéros
    // écrits ici. Aïda en ajoute une septième sans développeur.
    listPublishedFaq(client),
    // Le visuel du bandeau : vide (le défaut), on garde l'accueil réel de
    // l'élève dans son cadre de téléphone.
    getAppSettingText(client, 'site_hero_media_id', ''),
  ]);

  /*
    L'IMAGE DU BANDEAU, SI ELLE EST LISIBLE — et rien de cassé sinon.

    Trois raisons de ne rien afficher : aucun réglage posé, l'image a été
    archivée depuis, ou l'adresse signée n'a pas pu être produite. Dans les
    trois cas le repli est le même et il est bon : le téléphone qui montre
    l'accueil réel. Un carré gris serait la seule mauvaise réponse.
  */
  const heroMedia = heroMediaId === '' ? null : await getMedia(client, heroMediaId);
  const heroUrl =
    heroMedia && heroMedia.status === 'published'
      ? await signedMediaUrl(client, heroMedia.path)
      : null;

  return (
    <SiteShell client={client} locale={locale} settings={settings} signedIn={userId !== null} t={t}>
      {/* ----------------------------------------------------------- bandeau */}
      <section className="ol-section-band">
        <div className="ol-container ol-split">
          <div className="ol-stack">
            {/* Pas de logotype ici : il est déjà dans la barre, à dix
                centimètres au-dessus. Deux fois le même nom ne renforce pas
                une marque, il repousse la promesse sous la ligne de
                flottaison. */}
            <h1 className="ol-hero-title">{t('welcome.tagline')}</h1>
            <p className="ol-prose">{t('welcome.intro')}</p>

            {/* LE SEUL APLAT CORAIL DE LA PAGE. La barre du haut porte le même
                appel, mais au contour : c'est ici qu'on décide. */}
            <p className="ol-row">
              {userId ? (
                <Link className="ol-button ol-button--accent ol-button--tall" href="/espace-parent">
                  {t('nav.parentArea')}
                </Link>
              ) : (
                <>
                  <Link
                    className="ol-button ol-button--accent ol-button--tall"
                    href={settings.signUpOpen ? '/inscription' : '/demo'}
                  >
                    {settings.signUpOpen ? t('welcome.cta.signUp') : t('site.cta.demo')}
                  </Link>
                  <Link className="ol-button ol-button--tall" href="/connexion">
                    {t('welcome.cta.signIn')}
                  </Link>
                </>
              )}
            </p>

            {/* L'indice appartient au bouton de démonstration : « sans compte,
                sans inscription » ne dit plus rien à quelqu'un qui en a un, et
                son bouton est devenu « Espace parent ». La note qui suit, elle,
                vaut dans les deux états. */}
            {userId ? null : <p className="ol-hint">{t('site.cta.demo.hint')}</p>}
            <p className="ol-muted">{t('site.hero.note')}</p>
          </div>

          {/* Le cadre de téléphone montre l'accueil de l'élève, avec les mêmes
              classes que l'écran réel. Pas une image : une capture vieillit le
              jour où l'écran change, ce balisage non.

              Depuis la phase F, une image de la médiathèque peut le remplacer
              (réglage `site_hero_media_id`) : le jour où Aïda a une
              illustration, elle la pose sans déploiement, et elle revient en
              arrière en vidant le champ. */}
          {heroUrl && heroMedia ? (
            <figure className="ol-phone ol-phone--image">
              {/* `img` et non `next/image` : l'adresse est SIGNÉE et expire,
                  donc l'optimiseur ne peut ni la mettre en cache ni la
                  reconstruire. */}
              <img
                alt={mediaAlt(heroMedia, locale)}
                height={heroMedia.height ?? undefined}
                src={heroUrl}
                width={heroMedia.width ?? undefined}
              />
            </figure>
          ) : (
            <figure className="ol-phone">
              <div className="ol-phone__screen">
                <DemoHome subjects={subjects} t={t} />
              </div>
              <figcaption className="ol-muted">{t('site.hero.preview')}</figcaption>
            </figure>
          )}
        </div>
      </section>

      {/* -------------------------------------------------------- trois promesses */}
      <section className="ol-container ol-section-block">
        <div className="ol-grid">
          {PROMISES.map((promise) => (
            <article className="ol-card ol-stack ol-stack--tight" key={promise.key}>
              <p>
                <span className={`ol-feature-icon ol-feature-icon--${promise.tone}`}>
                  <Icon large name={promise.icon} />
                </span>
              </p>
              <h2 className="ol-card-title">{t(`welcome.promise.${promise.key}.title`)}</h2>
              <p className="ol-prose">{t(`welcome.promise.${promise.key}.body`)}</p>
            </article>
          ))}
        </div>
      </section>

      {/* ------------------------------------------------------- comment ça marche */}
      <section className="ol-section-band ol-section-band--tint" id="comment">
        <div className="ol-container ol-stack">
          <h2>{t('site.how.title')}</h2>
          <ol className="ol-steps">
            {STEPS.map((step) => (
              <li className="ol-steps__item" key={step}>
                <span aria-hidden="true" className="ol-steps__number">
                  {step}
                </span>
                <h3 className="ol-card-title">{t(`site.how.${step}.title`)}</h3>
                <p className="ol-prose">{t(`site.how.${step}.body`)}</p>
              </li>
            ))}
          </ol>
        </div>
      </section>

      {/* ----------------------------------------------------- question jouable */}
      <section className="ol-container ol-section-block">
        <div className="ol-stack ol-measure">
          <h2>{t('site.sample.title')}</h2>
          <p className="ol-prose">{t('site.sample.intro')}</p>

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

          <p className="ol-hint">{t('site.sample.note')}</p>
        </div>
      </section>

      {/* ------------------------------------------------------------- parents */}
      <section className="ol-section-band" id="parents">
        <div className="ol-container ol-stack ol-measure">
          <h2>{t('site.parents.title')}</h2>
          <p className="ol-prose">{t('site.parents.body')}</p>
          <ul className="ol-list">
            {['1', '2', '3'].map((item) => (
              <li className="ol-bullet" key={item}>
                <Icon name="done" />
                <span className="ol-bullet__text">{t(`site.parents.${item}`)}</span>
              </li>
            ))}
          </ul>
        </div>
      </section>

      {/* ----------------------------------------- établissements et collectivités */}
      <section className="ol-container ol-section-block">
        <div className="ol-stack">
          <h2>{t('site.schools.title')}</h2>
          <p className="ol-prose ol-measure">{t('site.schools.intro')}</p>

          <div className="ol-grid">
            {AUDIENCES.map((audience) => (
              <article className="ol-card ol-stack ol-stack--tight" key={audience}>
                <h3 className="ol-card-title">{t(`site.schools.${audience}.title`)}</h3>
                <p className="ol-prose">{t(`site.schools.${audience}.body`)}</p>
              </article>
            ))}
          </div>

          <p>
            <Link className="ol-button" href="/etablissements">
              {t('site.schools.cta')}
            </Link>
          </p>
        </div>
      </section>

      {/* -------------------------------------------------------------- tarifs */}
      <section className="ol-section-band ol-section-band--tint" id="tarifs">
        <div className="ol-container ol-stack ol-measure">
          <h2>{t('site.pricing.title')}</h2>
          <p className="ol-prose">{t('site.pricing.intro')}</p>

          {/* UNE CARTE PAR FORMULE EN VENTE, dans l'ordre choisi en
              administration. Le montant passe par `Intl` avec la langue de la
              page ; une formule de démonstration (montant pas encore confirmé)
              le dit. */}
          {plans.length === 0 ? (
            <p className="ol-alert ol-alert--info">{t('site.pricing.none')}</p>
          ) : (
            <ul className="ol-plan-grid">
              {plans.map((plan) => (
                <li className="ol-card ol-plan-card ol-stack ol-stack--tight" key={plan.code}>
                  <h3>{plan.name}</h3>
                  <p className="ol-amount">
                    {t(plan.interval === 'year' ? 'site.pricing.year' : 'site.pricing.month', {
                      price: formatPriceFromCents(plan.amountCents ?? 0, locale, plan.currency, {
                        hideWholeCents: true,
                      }),
                    })}
                  </p>
                  {plan.isDemo ? <p className="ol-hint">{t('site.pricing.provisional')}</p> : null}
                  {plan.features.length > 0 ? (
                    <ul className="ol-check-list">
                      {plan.features.map((feature) => (
                        <li className="ol-bullet" key={feature}>
                          {/* La coche est un disque or avec un glyphe indigo :
                              un trait or sur une carte claire ne se verrait
                              pas (1,5:1). L'or ne porte rien seul de toute
                              façon — l'avantage est écrit à côté. */}
                          <span className="ol-plan-check">
                            <Icon name="done" />
                          </span>
                          <span className="ol-bullet__text">{feature}</span>
                        </li>
                      ))}
                    </ul>
                  ) : null}
                </li>
              ))}
            </ul>
          )}

          {/* LES MENTIONS SECONDAIRES, marquées d'un filet lilas : le nombre
              d'enfants couverts et la durée d'essai sont des précisions, pas
              l'offre. Le lilas ne pouvait pas être la COULEUR DU TEXTE — il
              plafonne à 4,3:1 sur une carte claire, sous le seuil AA pour du
              texte courant. Il n'est pas non plus le fond du panneau : celui-ci
              est posé SUR la bande lilas de la section, où un aplat de la même
              teinte disparaissait. Reste le filet, qui garde la couleur. */}
          <div className="ol-plan-detail">
            <span>{t('billing.children.covered', { count: maxChildren })}</span>
            <span>{t('site.pricing.trial', { days: trialDays })}</span>
          </div>
          {/* Tant que Stripe n'est pas branché, on le dit ici plutôt que
              d'afficher un bouton qui ne mène nulle part. */}
          {stripeIsConfigured() ? null : (
            <p className="ol-alert ol-alert--info">{t('site.pricing.soon')}</p>
          )}

          <p className="ol-hint">{t('site.pricing.note')}</p>
        </div>
      </section>

      {/* ------------------------------------------------------------- questions */}
      {faq.length === 0 ? null : (
        <section className="ol-section-band">
          <div className="ol-container ol-stack ol-measure">
            <h2>{t('site.faq.title')}</h2>
            {/* Aucune question publiée : la section ne s'affiche pas plutôt que
              d'afficher un titre seul. */}
            {faq.map((item) => (
              <details className="ol-faq" key={item.id}>
                <summary>
                  {faqText(item.question, locale)}
                  <Icon name="expand" />
                </summary>
                <p className="ol-prose">{faqText(item.answer, locale)}</p>
              </details>
            ))}
          </div>
        </section>
      )}
    </SiteShell>
  );
}
