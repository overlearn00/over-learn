import Link from 'next/link';
import { notFound, redirect } from 'next/navigation';
import { startSessionAction } from '@/app/enfant/entrainement/actions';
import { saveReadingPreferencesAction } from '@/app/enfant/lire/actions';
import {
  DEFAULT_READING_PREFERENCES,
  READING_FONTS,
  ReadingPane,
  type ReadingFont,
  type ReadingPreferences,
} from '@/components/reading-pane';
import { Shell } from '@/components/shell';
import { Submit } from '@/components/ui';
import { getText, listExercises } from '@/lib/content';
import { getPage } from '@/lib/i18n';
import { signedMediaUrl } from '@/lib/media';
import { getActiveChildId, isParentUnlocked, requireOnboardedParent } from '@/lib/session';

/**
 * UN TEXTE À LIRE, avec son confort de lecture.
 *
 * La page est rendue côté serveur ; seuls les réglages et la voix sont
 * client, parce qu'ils vivent dans le navigateur. Le texte, lui, arrive déjà
 * dans la bonne langue : rien n'est traduit dans le navigateur.
 */
export const dynamic = 'force-dynamic';

function readPreferences(value: unknown): ReadingPreferences {
  const stored = (value ?? {}) as Partial<ReadingPreferences>;
  return {
    size: typeof stored.size === 'number' ? stored.size : DEFAULT_READING_PREFERENCES.size,
    line: typeof stored.line === 'number' ? stored.line : DEFAULT_READING_PREFERENCES.line,
    letter: typeof stored.letter === 'number' ? stored.letter : DEFAULT_READING_PREFERENCES.letter,
    rate: typeof stored.rate === 'number' ? stored.rate : DEFAULT_READING_PREFERENCES.rate,
    font: (READING_FONTS as readonly string[]).includes(stored.font ?? '')
      ? (stored.font as ReadingFont)
      : DEFAULT_READING_PREFERENCES.font,
  };
}

export default async function ReadTextPage({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const { client, userId, state } = await requireOnboardedParent();
  const { locale, t } = await getPage(client, state.locale);

  if (await isParentUnlocked(userId)) redirect('/enfant/entrer');

  const childId = await getActiveChildId(userId);
  if (!childId) redirect('/qui-joue');

  // Un brouillon ne sort pas de la RLS : un slug deviné ne rend rien.
  const text = await getText(client, locale, slug);
  if (!text) notFound();

  const { data: child } = await client
    .from('children')
    .select('reading_preferences')
    .eq('id', childId)
    .maybeSingle();

  const exercises = await listExercises(client, locale, {
    levelCode: text.levelCode,
    textId: text.id,
    types: ['comprehension'],
  });

  // Adresse signée, demandée avec la session de l'enfant : la politique du
  // seau n'ouvre que les images dont la fiche est publiée.
  const imageUrl = text.mediaPath ? await signedMediaUrl(client, text.mediaPath) : null;

  return (
    <Shell childMode client={client} locale={locale} signedIn t={t}>
      <h1>{text.title}</h1>

      {/* L'image vient AVANT le texte, et son texte de remplacement est celui
          de sa fiche : une illustration sans description n'existe pas pour un
          enfant qui utilise un lecteur d'écran. */}
      {imageUrl ? (
        // `img` et non `next/image` : l'adresse signée expire, et
        // l'optimiseur ne saurait pas la réutiliser.
        <img alt={text.mediaAlt} className="ol-illustration" src={imageUrl} />
      ) : null}

      <ReadingPane
        body={text.body}
        initial={readPreferences(child?.reading_preferences)}
        labels={{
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
          read: t('speech.read'),
          stop: t('speech.stop'),
          unavailable: t('speech.unavailable'),
          save: t('common.save'),
          sizes: {
            small: t('reading.size.small'),
            medium: t('reading.size.medium'),
            large: t('reading.size.large'),
            xlarge: t('reading.size.xlarge'),
          },
        }}
        onSave={saveReadingPreferencesAction}
      />

      <nav className="ol-row">
        {exercises.length > 0 ? (
          <form action={startSessionAction}>
            <input name="subject_code" type="hidden" value={text.subjectCode} />
            <input name="text_id" type="hidden" value={text.id} />
            <input name="kind" type="hidden" value="practice" />
            <Submit label={t('read.exercises')} variant="primary" />
          </form>
        ) : null}
        <Link className="ol-button" href="/enfant/lire">
          {t('read.back')}
        </Link>
      </nav>
    </Shell>
  );
}
