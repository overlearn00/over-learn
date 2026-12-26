import type { Translator } from '@over-learn/i18n';
import type { PreviewLabels } from '@/components/editor-preview';
import type { BadgeFormLabels } from '@/components/badge-form';
import type { ExerciseFormLabels } from '@/components/exercise-form';
import type { FaqFormLabels } from '@/components/faq-form';
import type { LessonFormLabels } from '@/components/lesson-form';
import type { SubjectFormLabels } from '@/components/subject-form';
import type { TextFormLabels } from '@/components/text-form';
import type { ThemeFormLabels } from '@/components/theme-form';
import { EXERCISE_TYPES, LESSON_SECTION_KINDS, lessonSectionSlots, MAX_CHOICES } from '@/lib/admin';
import { RULE_KINDS } from '@/lib/pilotage';

/**
 * LES LIBELLÉS DES FORMULAIRES CLIENTS.
 *
 * Pourquoi ce fichier existe. Les formulaires de contenu sont devenus des
 * composants clients à la recette du 11 novembre 2026, pour garder ce qui a
 * été tapé quand l'enregistrement est refusé. Or un composant client n'a pas
 * de traducteur : `Translator` est une fonction, et une fonction ne traverse
 * pas la frontière serveur/client.
 *
 * On résout donc les phrases ICI, côté serveur, et on envoie un objet simple.
 * L'alternative — expédier tout le corpus `ui_strings` au navigateur — ferait
 * voyager plusieurs centaines de phrases dans chaque page d'administration
 * pour en afficher quinze.
 *
 * Aucune phrase n'est écrite dans ce fichier : seulement des clés.
 */

export function previewLabels(t: Translator): PreviewLabels {
  return {
    comfort: t('admin.preview.comfort'),
    width: t('admin.preview.width'),
    sizes: {
      small: t('reading.size.small'),
      medium: t('reading.size.medium'),
      large: t('reading.size.large'),
      xlarge: t('reading.size.xlarge'),
    },
  };
}

/**
 * `timeZone` entre ici parce que l'aide du champ de mise en ligne le NOMME :
 * un champ `datetime-local` ne porte aucun fuseau, et une heure affichée sans
 * dire laquelle est une heure qui ment une fois sur deux.
 */
export function exerciseFormLabels(t: Translator, timeZone: string): ExerciseFormLabels {
  return {
    frRequired: t('admin.lang.frRequired'),
    type: t('admin.exercise.type'),
    typeOptions: EXERCISE_TYPES.map((value) => ({ value, label: t(`admin.type.${value}`) })),
    subject: t('admin.subject'),
    level: t('admin.level'),
    text: t('admin.exercise.text'),
    textHint: t('admin.exercise.text.hint'),
    textNone: t('admin.exercise.text.none'),
    prompt: t('admin.exercise.prompt'),
    choices: Array.from({ length: MAX_CHOICES }, (_, index) =>
      t('admin.exercise.choice', { n: index + 1 }),
    ),
    choiceHint: t('admin.exercise.choice.hint'),
    correct: t('admin.exercise.correct'),
    correctHint: t('admin.exercise.correct.hint'),
    explanation: t('admin.exercise.explanation'),
    explanationHint: t('admin.exercise.explanation.hint'),
    publishAt: t('admin.content.publishAt'),
    publishAtHint: t('admin.content.publishAt.hint', { zone: timeZone }),
    save: t('common.save'),
    previewTitle: t('admin.preview.title'),
    previewIntro: t('admin.preview.intro'),
    preview: previewLabels(t),
  };
}

export function textFormLabels(t: Translator, timeZone: string): TextFormLabels {
  return {
    slug: t('admin.text.slug'),
    slugHint: t('admin.text.slug.hint'),
    subject: t('admin.subject'),
    level: t('admin.level'),
    theme: t('admin.text.theme'),
    media: t('admin.text.media'),
    mediaHint: t('admin.text.media.hint'),
    mediaNone: t('admin.text.media.none'),
    heading: t('admin.text.heading'),
    body: t('admin.text.body'),
    publishAt: t('admin.content.publishAt'),
    publishAtHint: t('admin.content.publishAt.hint', { zone: timeZone }),
    save: t('common.save'),
    previewTitle: t('admin.preview.title'),
    previewIntro: t('admin.preview.intro'),
    preview: previewLabels(t),
  };
}

/**
 * Les libellés d'une leçon.
 *
 * `filled` — le nombre de sections déjà remplies — entre ici parce que deux
 * phrases en dépendent : le compte affiché, dont le pluriel est résolu par
 * `Intl.PluralRules`, et le nombre d'emplacements numérotés à étiqueter. Les
 * calculer côté client obligerait à y envoyer le corpus.
 */
export function lessonFormLabels(
  t: Translator,
  filled: number,
  timeZone: string,
): LessonFormLabels {
  const slots = lessonSectionSlots(filled);
  const numbers = Array.from({ length: slots }, (_, index) => index + 1);

  return {
    slug: t('admin.lesson.slug'),
    slugHint: t('admin.text.slug.hint'),
    subject: t('admin.subject'),
    level: t('admin.level'),
    heading: t('admin.lesson.heading'),
    summary: t('admin.lesson.summary'),
    summaryHint: t('admin.lesson.summary.hint'),
    sections: t('admin.lesson.sections'),
    sectionsHint: t('admin.lesson.sections.hint'),
    sectionCount: t('admin.lesson.section.count', { count: filled }),
    sectionHeadings: numbers.map((number) => t('admin.lesson.section.heading', { number })),
    sectionBodies: numbers.map((number) => t('admin.lesson.section.body', { number })),
    sectionKinds: numbers.map((number) => t('admin.lesson.section.kind', { number })),
    kindOptions: [
      { value: '', label: t('admin.lesson.section.kind.none') },
      ...LESSON_SECTION_KINDS.map((kind) => ({ value: kind, label: t(`lesson.kind.${kind}`) })),
    ],
    publishAt: t('admin.content.publishAt'),
    publishAtHint: t('admin.content.publishAt.hint', { zone: timeZone }),
    save: t('common.save'),
    previewTitle: t('admin.preview.title'),
    preview: previewLabels(t),
  };
}

export function subjectFormLabels(t: Translator): SubjectFormLabels {
  return {
    label: t('admin.subject.label'),
    shortLabel: t('admin.subject.shortLabel'),
    shortLabelHint: t('admin.subject.shortLabel.hint'),
    order: t('admin.subject.order'),
    active: t('admin.subject.active'),
    save: t('common.save'),
  };
}

export function themeFormLabels(t: Translator): ThemeFormLabels {
  return {
    slug: t('admin.theme.slug'),
    label: t('admin.theme.label'),
    description: t('admin.theme.description'),
    order: t('admin.theme.order'),
    active: t('admin.theme.active'),
    save: t('common.save'),
  };
}

export function faqFormLabels(t: Translator): FaqFormLabels {
  return {
    questionFr: `${t('admin.faq.question')} · ${t('admin.lang.fr')}`,
    answerFr: `${t('admin.faq.answer')} · ${t('admin.lang.fr')}`,
    questionEn: `${t('admin.faq.question')} · ${t('admin.lang.en')}`,
    answerEn: `${t('admin.faq.answer')} · ${t('admin.lang.en')}`,
    save: t('common.save'),
  };
}

export function badgeFormLabels(t: Translator): BadgeFormLabels {
  return {
    code: t('admin.badge.code'),
    label: t('admin.badge.label'),
    description: t('admin.badge.description'),
    icon: t('admin.badge.icon'),
    iconHint: t('admin.badge.icon.hint'),
    order: t('admin.theme.order'),
    rule: t('admin.badge.rule'),
    ruleNone: t('admin.exercise.text.none'),
    ruleKinds: RULE_KINDS.map((value) => ({ value, label: t(`admin.badge.rule.${value}`) })),
    count: t('admin.badge.rule.count'),
    withoutHints: t('admin.badge.rule.withoutHints'),
    subject: t('admin.badge.rule.subject'),
    subjectAny: t('admin.badge.rule.subject.any'),
    threshold: t('admin.badge.rule.threshold'),
    minAnswers: t('admin.badge.rule.minAnswers'),
    minAnswersHint: t('admin.badge.rule.minAnswers.hint'),
    save: t('common.save'),
  };
}
