import type { Metadata } from 'next';
import { redirect } from 'next/navigation';
import { startSessionAction } from '@/app/enfant/entrainement/actions';
import { Paywall } from '@/components/paywall';
import { ChildShell } from '@/components/child-shell';
import { Card, FormStatus, Submit } from '@/components/ui';
import { getActiveSubjects, listExercises } from '@/lib/content';
import { getPage } from '@/lib/i18n';
import {
  childEntryPath,
  getActiveChild,
  mustEnterChildMode,
  requireOnboardedParent,
} from '@/lib/session';
import { pageMetadata } from '@/lib/metadata';

/**
 * CHOIX DE LA MATIÈRE avant une série d'exercices.
 *
 * Les matières sans exercice publié pour le niveau de l'enfant sont affichées
 * mais désactivées, avec un état vide explicite. Les cacher laisserait croire
 * que l'anglais n'existe pas dans le produit ; les laisser cliquables mènerait
 * à un écran vide sans explication.
 */
export const dynamic = 'force-dynamic';

/** Le titre du document, depuis `ui_strings` (phase G). */
export async function generateMetadata(): Promise<Metadata> {
  return pageMetadata('practice.title');
}

export default async function PracticePage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; matiere?: string }>;
}) {
  const { client, userId, state } = await requireOnboardedParent();
  const { locale, t } = await getPage(client, state.locale);

  if (await mustEnterChildMode(userId)) redirect(childEntryPath('/enfant/entrainement'));

  const child = await getActiveChild(client, userId, locale);
  if (!child) redirect('/qui-joue');

  // Droit d'accès : la base tranche, l'écran se contente d'obéir. Les mêmes
  // fonctions refuseraient la série de toute façon, mais afficher une liste
  // d'exercices qu'on ne peut pas commencer serait une promesse en l'air.
  const { data: access } = await client.rpc('access_state');
  if ((access as { has_access?: boolean } | null)?.has_access === false) {
    return (
      <ChildShell t={t} tab="exercises">
        <h1 className="ol-screen-title">{t('practice.title')}</h1>
        <Paywall t={t} />
      </ChildShell>
    );
  }

  // `matiere` arrive des trois boutons « Mes matières » de l'accueil : la
  // maquette y envoie directement, et l'élève ne doit pas rechoisir sa matière
  // juste après l'avoir choisie.
  const { e, matiere } = await searchParams;
  const allSubjects = await getActiveSubjects(client, locale);
  const subjects = matiere
    ? allSubjects.filter((subject) => subject.code === matiere)
    : allSubjects;

  /**
   * LE TEST DE POSITIONNEMENT.
   *
   * Les exercices de type `positioning` existaient depuis la phase 2a, publiés
   * et invisibles : aucun écran ne les proposait. Une série de type
   * `placement` existait aussi en base, et n'était jamais ouverte. Les deux se
   * rejoignent ici.
   *
   * CE QUE CE TEST NE FAIT PAS : changer le niveau de l'enfant. La règle qui
   * traduirait un score en niveau suggéré n'est pas tranchée (décision
   * d'Aïda), et l'inventer reviendrait à déplacer un enfant sur un critère que
   * personne n'a validé. L'écran de fin annonce donc le score, et dit que le
   * niveau reste celui qu'a choisi le parent.
   *
   * Toutes matières confondues : un positionnement par matière serait trois
   * tests d'affilée pour un enfant qui vient d'arriver.
   */
  const placement = await listExercises(client, locale, {
    levelCode: child.level_code,
    types: ['positioning'],
  });

  // Une requête par matière reste raisonnable : il y en a trois, et c'est la
  // seule façon de savoir ce qui est réellement jouable au niveau de l'enfant.
  const availability = await Promise.all(
    subjects.map(async (subject) => ({
      subject,
      count: (
        await listExercises(client, locale, {
          levelCode: child.level_code,
          subjectCode: subject.code,
          types: ['reformulation', 'comprehension'],
        })
      ).length,
    })),
  );

  return (
    <ChildShell t={t} tab="exercises">
      <h1 className="ol-screen-title">{t('practice.title')}</h1>
      <p className="ol-card-meta">{t('child.home.level', { level: child.level_label })}</p>

      <FormStatus errorKey={e} t={t} />

      <p>{t('practice.choose.subject')}</p>

      {placement.length > 0 ? (
        <Card>
          <h2>{t('practice.placement.title')}</h2>
          <p className="ol-prose">{t('practice.placement.intro')}</p>
          <form action={startSessionAction}>
            <input name="kind" type="hidden" value="placement" />
            <Submit label={t('practice.placement.start')} variant="accent" />
          </form>
        </Card>
      ) : null}

      <div className="ol-stack">
        {availability.map(({ subject, count }) => (
          <Card key={subject.code}>
            <h2>{subject.label}</h2>
            {count === 0 ? (
              <p className="ol-muted">{t('practice.empty')}</p>
            ) : (
              <form action={startSessionAction}>
                <input name="subject_code" type="hidden" value={subject.code} />
                <input name="kind" type="hidden" value="practice" />
                <Submit label={t('practice.start')} />
              </form>
            )}
          </Card>
        ))}
      </div>
    </ChildShell>
  );
}
