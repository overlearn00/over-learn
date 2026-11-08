import Link from 'next/link';
import { notFound } from 'next/navigation';
import { createAnonClient } from '@over-learn/db';
import {
  createServerTranslator,
  DEFAULT_LOCALE,
  formatDate,
  formatPriceFromCents,
  type Locale,
} from '@over-learn/i18n';
import {
  TutorCheckList,
  TutorDayPicker,
  TutorHeader,
  TutorNextLessonCard,
  TutorPreviewNotice,
  TutorRequestCard,
  TutorRevenueCard,
  TutorSection,
  TutorSlotRow,
  TutorTabBar,
  TutorToggleRow,
  TutorUrgentCard,
  type SlotState,
} from '@/components/tutor';
import { getActiveSubjects } from '@/lib/content';
import { tutorPreviewEnabled } from '@/lib/env';
import { getAppSettingInt } from '@/lib/reference';

/**
 * APERÇU DE L'ESPACE PROFESSEUR — pages 3 et 4 des maquettes d'Aïda.
 *
 * PAGE DE CHANTIER. Elle ne fait partie d'aucun parcours, aucun écran n'y
 * renvoie, et elle est fermée par défaut (`OVERLEARN_TUTOR_PREVIEW`). Son seul
 * rôle : montrer que les briques de l'espace professeur existent dans la
 * bibliothèque commune et tiennent sur un téléphone.
 *
 * RIEN N'EST BRANCHÉ. Le tutorat — réservation, visioconférence, Stripe
 * Connect, vérification des profils — est une fonction de la V2. Les données
 * affichées sont INVENTÉES, et les boutons ne font rien : un bouton qui semble
 * agir sans agir est pire qu'un bouton absent.
 *
 * UN ÉCRAN À LA FOIS, choisi par l'adresse. Les deux maquettes portent chacune
 * une barre d'onglets fixée au bas de l'écran : côte à côte sur une même page,
 * elles se superposeraient, et la capture ne ressemblerait à aucune des deux.
 *
 * CE QUI VIENT DES RÉGLAGES ET NON DU CODE : ce que perçoit un professeur par
 * heure. Ce sont des décisions d'affaires NON CONFIRMÉES — les écrire ici
 * reviendrait à les cacher dans du JSX le jour où elles changent.
 */
export const dynamic = 'force-dynamic';

type Screen = 'accueil' | 'disponibilites';

/**
 * Décor inventé, repris des maquettes.
 *
 * Les heures sont des Date et non des chaînes : l'affichage passe par `Intl`
 * avec la locale, comme partout ailleurs. « 17 h » s'écrit « 5 PM » en
 * anglais, et un format écrit à la main casserait à la première traduction.
 */
const DEMO = {
  firstName: 'Awa',
  lessonsThisWeek: 7,
  monthlyEarningsCents: 42_000,
  hoursTaught: 24,
  next: { hour: 17, subject: 'Anglais', level: 'Quatrième', kind: 'Individuel', pupil: 'Lina' },
  requests: [
    { key: 'r1', subject: 'Maths', level: 'Sixième', kind: 'Collectif', day: 3, hour: 18 },
    { key: 'r2', subject: 'Français', level: 'Cinquième', kind: 'Individuel', day: 4, hour: 16 },
  ],
  urgent: { subject: 'Français', inDays: 1, hour: 16 },
  selectedDay: 3,
  slots: [
    { key: 's1', start: 14, state: 'available' as SlotState },
    { key: 's2', start: 15, state: 'available' as SlotState },
    { key: 's3', start: 16, state: 'unavailable' as SlotState },
    { key: 's4', start: 17, state: 'booked' as SlotState },
  ],
  // Les libellés viennent de la base comme partout : un professeur enseigne
  // les matières du produit, pas une liste écrite dans cet écran.
  subjectState: { francais: true, anglais: true, maths: false } as Record<string, boolean>,
};

/** Heure seule, dans la locale : « 17 h » en français, « 5 PM » en anglais. */
function hourLabel(hour: number, locale: Locale): string {
  const date = new Date(Date.UTC(2026, 0, 1, hour));
  return new Intl.DateTimeFormat(locale, { hour: 'numeric', timeZone: 'UTC' }).format(date);
}

/**
 * Les sept jours, nommés par `Intl` et non par sept clés de traduction : un
 * nom de jour est une donnée de locale, pas un texte de produit.
 *
 * La première lettre passe en capitale — c'est l'usage dans une étiquette
 * française — avec la casse de la locale, jamais celle du serveur. Le point
 * d'abréviation que rend `Intl` en français est retiré : sept étiquettes de
 * 44 px ne tiennent pas dans 390 px avec lui, et rapetisser les boutons
 * casserait la règle de taille tactile de la charte.
 */
function weekdays(locale: Locale): { key: string; label: string }[] {
  const format = new Intl.DateTimeFormat(locale, { weekday: 'short', timeZone: 'UTC' });
  // 2026-01-05 est un lundi : la semaine commence donc au bon jour.
  return Array.from({ length: 7 }, (_, index) => {
    const date = new Date(Date.UTC(2026, 0, 5 + index));
    const label = format.format(date).replace(/\.$/u, '');
    return {
      key: String(index + 1),
      label: label.charAt(0).toLocaleUpperCase(locale) + label.slice(1),
    };
  });
}

function dayName(index: number, locale: Locale): string {
  const date = new Date(Date.UTC(2026, 0, 4 + index));
  const label = new Intl.DateTimeFormat(locale, { weekday: 'long', timeZone: 'UTC' }).format(date);
  return label.charAt(0).toLocaleUpperCase(locale) + label.slice(1);
}

export default async function TutorPreviewPage({
  searchParams,
}: {
  searchParams: Promise<{ ecran?: string }>;
}) {
  if (!tutorPreviewEnabled()) notFound();

  const { ecran } = await searchParams;
  const screen: Screen | null =
    ecran === 'accueil' ? 'accueil' : ecran === 'disponibilites' ? 'disponibilites' : null;

  // Client anonyme : cette page ne lit que des textes et des réglages, qui sont
  // publics par construction. Elle n'a besoin d'aucune session.
  const client = createAnonClient();
  const locale: Locale = DEFAULT_LOCALE;
  const t = await createServerTranslator(client, locale);

  // ------------------------------------------------- l'index des maquettes
  if (!screen) {
    return (
      <main className="ol-page ol-page--narrow">
        <h1>{t('tutor.preview.title')}</h1>
        <TutorPreviewNotice t={t} />
        <nav className="ol-row">
          <Link className="ol-button" href="/dev/espace-professeur?ecran=accueil">
            {t('tutor.space')}
          </Link>
          <Link className="ol-button" href="/dev/espace-professeur?ecran=disponibilites">
            {t('tutor.availability.title')}
          </Link>
        </nav>
      </main>
    );
  }

  const tabs = [
    { key: 'home', label: t('tutor.tab.home') },
    { key: 'agenda', label: t('tutor.tab.agenda') },
    { key: 'students', label: t('tutor.tab.students') },
    { key: 'revenue', label: t('tutor.tab.revenue') },
  ];

  // ------------------------------------------------- maquette 3 : l'accueil
  if (screen === 'accueil') {
    const today = new Date();
    const tomorrow = new Date(today.getTime() + 86_400_000);

    return (
      <div className="ol-child">
        <main className="ol-child__main" id="contenu">
          <TutorHeader
            chip={
              DEMO.lessonsThisWeek === 1
                ? t('tutor.week.lessons.one')
                : t('tutor.week.lessons', { count: DEMO.lessonsThisWeek })
            }
            eyebrow={t('tutor.space')}
            greeting={t('tutor.hello', { name: DEMO.firstName })}
          />

          <TutorRevenueCard
            amount={formatPriceFromCents(DEMO.monthlyEarningsCents, locale, 'EUR', {
              hideWholeCents: true,
            })}
            meta={
              DEMO.hoursTaught === 1
                ? t('tutor.revenue.meta.one')
                : t('tutor.revenue.meta', { hours: DEMO.hoursTaught })
            }
            title={t('tutor.revenue.title')}
          />

          <TutorNextLessonCard
            eyebrow={t('tutor.next.eyebrow', {
              when: `${formatDate(today, locale, { weekday: 'long' })}, ${hourLabel(DEMO.next.hour, locale)}`,
            })}
            meta={t('tutor.next.with', { name: DEMO.next.pupil })}
            primaryLabel={t('tutor.next.join')}
            secondaryLabel={t('tutor.next.student')}
            title={t('tutor.next.title', {
              subject: DEMO.next.subject,
              level: DEMO.next.level,
              kind: DEMO.next.kind,
            })}
          />

          <TutorSection title={t('tutor.requests.title', { count: DEMO.requests.length })}>
            <ul className="ol-list">
              {DEMO.requests.map((request) => (
                <TutorRequestCard
                  acceptLabel={t('tutor.request.accept')}
                  key={request.key}
                  refuseLabel={t('tutor.request.refuse')}
                  title={t('tutor.next.title', {
                    subject: request.subject,
                    level: request.level,
                    kind: request.kind,
                  })}
                  when={`${dayName(request.day, locale)}, ${hourLabel(request.hour, locale)}`}
                />
              ))}
            </ul>
          </TutorSection>

          <TutorUrgentCard
            actionLabel={t('tutor.urgent.available')}
            meta={`${DEMO.urgent.subject} · ${formatDate(tomorrow, locale, { weekday: 'long' })}, ${hourLabel(DEMO.urgent.hour, locale)}`}
            title={t('tutor.urgent.title')}
          />
        </main>

        <TutorTabBar active="home" label={t('tutor.tabs.label')} tabs={tabs} />
      </div>
    );
  }

  // ------------------------------------------- maquette 4 : les disponibilités
  const [individualCents, groupCents] = await Promise.all([
    getAppSettingInt(client, 'tutor_rate_individual_cents', 1500),
    getAppSettingInt(client, 'tutor_rate_group2_cents', 2100),
  ]);

  const days = weekdays(locale);
  const selected = String(DEMO.selectedDay);
  const subjects = await getActiveSubjects(client, locale);

  return (
    <div className="ol-child">
      <main className="ol-child__main" id="contenu">
        <div className="ol-reading-head">
          <Link className="ol-toolbar__button" href="/dev/espace-professeur">
            {t('common.back')}
          </Link>
          <p className="ol-page-count">
            {t('tutor.availability.week', {
              date: formatDate(new Date(), locale, { day: 'numeric', month: 'long' }),
            })}
          </p>
        </div>

        <h1 className="ol-screen-title">{t('tutor.availability.title')}</h1>

        <TutorDayPicker days={days} label={t('tutor.availability.days')} selected={selected} />

        <TutorSection
          title={t('tutor.availability.slots', {
            day: dayName(DEMO.selectedDay, locale),
          })}
        >
          <ul className="ol-list">
            {DEMO.slots.map((slot) => (
              <TutorSlotRow
                key={slot.key}
                labels={{
                  available: t('tutor.slot.available'),
                  unavailable: t('tutor.slot.unavailable'),
                  booked: t('tutor.slot.booked'),
                }}
                state={slot.state}
                time={t('tutor.slot.range', {
                  start: hourLabel(slot.start, locale),
                  end: hourLabel(slot.start + 1, locale),
                })}
              />
            ))}
          </ul>
        </TutorSection>

        <TutorSection title={t('tutor.kinds.title')}>
          <TutorCheckList
            items={[
              {
                key: 'tutor-kind-individual',
                checked: true,
                label: t('tutor.kind.individual', {
                  rate: formatPriceFromCents(individualCents, locale, 'EUR', {
                    hideWholeCents: true,
                  }),
                }),
              },
              {
                key: 'tutor-kind-group2',
                checked: true,
                label: t('tutor.kind.group2', {
                  rate: formatPriceFromCents(groupCents, locale, 'EUR', {
                    hideWholeCents: true,
                  }),
                }),
              },
            ]}
          />
        </TutorSection>

        <TutorSection title={t('tutor.subjects.title')}>
          <TutorToggleRow
            grid
            label={t('tutor.subjects.title')}
            options={subjects.map((subject) => ({
              key: subject.code,
              label: subject.shortLabel,
              on: DEMO.subjectState[subject.code] === true,
            }))}
          />
        </TutorSection>

        <button
          className="ol-button ol-button--accent ol-button--block ol-button--tall"
          type="button"
        >
          {t('tutor.save')}
        </button>
      </main>
    </div>
  );
}
