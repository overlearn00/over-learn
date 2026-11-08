import { notFound, redirect } from 'next/navigation';
import { startSessionAction } from '@/app/enfant/entrainement/actions';
import {
  recordReadingProgressAction,
  saveReadingPreferencesAction,
} from '@/app/enfant/lire/actions';
import { Avatar } from '@/components/avatar';
import { ChildShell } from '@/components/child-shell';
import { ReadingScreen } from '@/components/reading-screen';
import { Submit } from '@/components/ui';
import { getActiveSubjects, listExercises } from '@/lib/content';
import { getPage } from '@/lib/i18n';
import { readPreferences } from '@/lib/reading';
import { signedMediaUrl } from '@/lib/media';
import { getAppSettingBool } from '@/lib/reference';
import {
  getAvatarState,
  getResourceBySlug,
  getResourcePages,
  resourceTypeOfSegment,
} from '@/lib/resources';
import {
  childEntryPath,
  getActiveChild,
  isParentUnlocked,
  requireOnboardedParent,
} from '@/lib/session';

/**
 * LIRE UNE RESSOURCE — la maquette d'Aïda, écran 2.
 *
 * UN SEUL ÉCRAN POUR LES DEUX TYPES. Un texte thématique et une leçon se lisent
 * de la même façon : des pages, une barre d'outils, une action pour avancer.
 * Deux écrans auraient voulu dire deux fois chaque correction d'accessibilité.
 *
 * LE DÉCOUPAGE EN PAGES VIENT DE LA BASE (`resource_pages`). Ce n'est pas de la
 * mise en page déplacée au mauvais endroit : le numéro de page est ENREGISTRÉ,
 * et iOS, Android et le web doivent découper à l'identique — sinon « page 2 sur
 * 3 » ne désigne pas le même passage d'un appareil à l'autre, et l'enfant qui
 * reprend ne retrouve pas où il en était.
 */
export const dynamic = 'force-dynamic';

export default async function ReadResourcePage({
  params,
  searchParams,
}: {
  params: Promise<{ type: string; slug: string }>;
  searchParams: Promise<{ page?: string }>;
}) {
  const { type: segment, slug } = await params;
  const { page } = await searchParams;

  const type = resourceTypeOfSegment(segment);
  if (!type) notFound();

  const { client, userId, state } = await requireOnboardedParent();
  const { locale, t } = await getPage(client, state.locale);

  if (await isParentUnlocked(userId)) redirect(childEntryPath(`/enfant/lire/${segment}/${slug}`));

  const child = await getActiveChild(client, userId, locale);
  if (!child) redirect('/qui-joue');

  // Un brouillon ne sort pas de la RLS : un identifiant deviné ne rend rien.
  const resource = await getResourceBySlug(client, locale, type, slug);
  if (!resource) notFound();

  const [pages, subjects, avatar, definitionsEnabled] = await Promise.all([
    getResourcePages(client, locale, type, resource.id),
    getActiveSubjects(client, locale),
    getAvatarState(client, child.id),
    getAppSettingBool(client, 'reading_word_definitions_enabled', false),
  ]);

  if (pages.length === 0) notFound();

  const { data: childRow } = await client
    .from('children')
    .select('reading_preferences')
    .eq('id', child.id)
    .maybeSingle();

  // Les questions d'un texte : seules celles RATTACHÉES à ce texte. Une leçon
  // n'en a pas encore — c'est voulu, et l'écran ne promet donc rien.
  const exercises =
    type === 'text'
      ? await listExercises(client, locale, {
          levelCode: resource.levelCode,
          textId: resource.id,
          types: ['comprehension'],
        })
      : [];

  // Adresse signée, demandée avec la session de l'enfant : la politique du
  // seau n'ouvre que les images dont la fiche est publiée.
  const imageUrl = resource.mediaPath ? await signedMediaUrl(client, resource.mediaPath) : null;

  const subjectLabel =
    subjects.find((subject) => subject.code === resource.subjectCode)?.label ?? '';

  const requested = Number(page ?? '1');
  const initialPage = Number.isFinite(requested) ? Math.trunc(requested) : 1;

  return (
    <ChildShell fixed t={t} tab="courses">
      {/* L'image vient AVANT le texte, et son texte de remplacement est celui
          de sa fiche : une illustration sans description n'existe pas pour un
          enfant qui utilise un lecteur d'écran. */}
      {imageUrl ? (
        // `img` et non `next/image` : l'adresse signée expire, et
        // l'optimiseur ne saurait pas la réutiliser.
        <img alt={resource.mediaAlt} className="ol-illustration" src={imageUrl} />
      ) : null}

      <ReadingScreen
        avatar={<Avatar choice={avatar.choice} shapes={avatar.shapes} size="small" />}
        backHref="/enfant/lire"
        chips={[subjectLabel, child.level_label, t(`resource.type.${type}`)].filter(Boolean)}
        // La promesse de définition n'est affichée que si la source existe.
        // Un bouton qui ne fait rien est pire qu'une fonction absente.
        hint={definitionsEnabled ? t('reading.word.hint.definitions') : t('reading.word.hint')}
        initialPage={initialPage}
        initialPreferences={readPreferences(childRow?.reading_preferences)}
        labels={{
          back: t('common.back'),
          pageCounter: t('reading.page.counter'),
          previous: t('reading.page.previous'),
          next: t('reading.page.next'),
          listen: t('speech.listen'),
          stop: t('speech.stop'),
          unavailable: t('speech.unavailable'),
          bigger: t('reading.size.bigger'),
          biggerLabel: t('reading.size.bigger.label'),
          smaller: t('reading.size.smaller'),
          smallerLabel: t('reading.size.smaller.label'),
          dysFont: t('reading.font.dys'),
          dysFontOff: t('reading.font.dys.off'),
          hint: t('reading.word.hint'),
          panel: t('reading.panel'),
          toQuestions: t('reading.to.questions'),
          finished: t('reading.finished'),
          settings: t('reading.settings'),
          textSize: t('reading.text.size'),
          lineHeight: t('reading.line.height'),
          letterSpacing: t('reading.letter.spacing'),
          speed: t('speech.rate'),
          font: t('reading.font'),
          fonts: {
            lexend: t('reading.font.lexend'),
            atkinson: t('reading.font.atkinson'),
            opendyslexic: t('reading.font.opendyslexic'),
          },
          sizes: {
            small: t('reading.size.small'),
            medium: t('reading.size.medium'),
            large: t('reading.size.large'),
            xlarge: t('reading.size.xlarge'),
          },
          sectionKinds: {
            notion: t('lesson.kind.notion'),
            exemple: t('lesson.kind.exemple'),
            astuce: t('lesson.kind.astuce'),
          },
        }}
        onPageSeen={async (seen: number) => {
          'use server';
          await recordReadingProgressAction(type, resource.id, seen);
        }}
        onSavePreferences={saveReadingPreferencesAction}
        pages={pages}
        questions={
          exercises.length > 0 ? (
            <form action={startSessionAction}>
              <input name="subject_code" type="hidden" value={resource.subjectCode} />
              <input name="text_id" type="hidden" value={resource.id} />
              <input name="kind" type="hidden" value="practice" />
              <Submit block label={t('reading.to.questions')} variant="accent" />
            </form>
          ) : null
        }
        title={resource.title}
      />
    </ChildShell>
  );
}
