import Link from 'next/link';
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
import { internalPath } from '@/lib/safe-next';
import { signedMediaUrl } from '@/lib/media';
import { getAppSettingBool } from '@/lib/reference';
import { getAvatarState, getResourceBySlug, resourceTypeOfSegment } from '@/lib/resources';
import {
  childEntryPath,
  getActiveChild,
  mustEnterChildMode,
  requireOnboardedParent,
} from '@/lib/session';
import { accessIsClosed } from '@/lib/subscription';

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
  searchParams: Promise<{ page?: string; retour?: string }>;
}) {
  const { type: segment, slug } = await params;
  const { page, retour } = await searchParams;

  const type = resourceTypeOfSegment(segment);
  if (!type) notFound();

  const { client, userId, state } = await requireOnboardedParent();
  const { locale, t } = await getPage(client, state.locale);

  if (await mustEnterChildMode(userId)) redirect(childEntryPath(`/enfant/lire/${segment}/${slug}`));

  const child = await getActiveChild(client, userId, locale);
  if (!child) redirect('/qui-joue');

  // Un brouillon ne sort pas de la RLS : un identifiant deviné ne rend rien.
  const resource = await getResourceBySlug(client, locale, type, slug);
  if (!resource) {
    // La base refuse aussi de lire quand l'accès est fermé (ADR 0099) : l'onglet le dit,
    // là où une page introuvable mentirait.
    if (await accessIsClosed(client, userId)) redirect('/enfant/lire');
    notFound();
  }

  // Les pages viennent AVEC la fiche depuis le lot H : un seul appel pour un
  // écran, et la jointure `media` n'est plus faite ici.
  const pages = resource.pages;

  const [subjects, avatar, definitionsEnabled] = await Promise.all([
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

  /**
   * ON VIENT D'UNE QUESTION, ET ON Y RETOURNE.
   *
   * Une question de compréhension peut arriver dans une série ouverte sur une
   * MATIÈRE, donc sans le texte sous les yeux (revue de la phase D, point 2).
   * Le lien « Relire le texte » amène ici avec l'adresse de retour, et cet
   * écran la rend : le bouton d'action ramène alors à LA MÊME question, parce
   * que l'état de la série vit en base et n'a pas bougé pendant la relecture.
   *
   * La destination est ramenée à un chemin de notre propre site
   * (lib/safe-next.ts) : un `retour` forgé ne peut pas emmener un enfant
   * ailleurs. Vide = on n'est pas venu d'une série, et l'écran se comporte
   * comme avant.
   */
  const back = retour ? internalPath(retour, '') : '';

  return (
    <ChildShell bare fixed t={t} tab="courses" wide>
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
        backHref={back || '/enfant/lire'}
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
          previousGlyph: t('reading.page.previous.glyph'),
          next: t('reading.page.next'),
          nextGlyph: t('reading.page.next.glyph'),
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
          wordsHelp: t('reading.words.help'),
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
          // Venu d'une série : l'action principale RAMÈNE à la question, elle
          // n'en ouvre pas une nouvelle. Ouvrir une seconde série depuis ici
          // laisserait la première en cours et compterait deux fois le travail.
          back ? (
            <Link
              className="ol-button ol-button--accent ol-button--block ol-button--tall"
              href={back}
            >
              {t('reading.back.to.questions')}
            </Link>
          ) : exercises.length > 0 ? (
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
