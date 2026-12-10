import type { SupabaseClient } from '@over-learn/db';
import { DEFAULT_LOCALE, type Locale } from '@over-learn/i18n';

/**
 * LA COUVERTURE DU CONTENU : matière × niveau.
 *
 * Le comptage est fait par `content_coverage()` en base, en `security
 * invoker` : la RLS s'applique, donc la fonction ne peut pas montrer plus que
 * ce que l'appelant a le droit de lire. Ce module ne fait que mettre les
 * lignes en forme de grille — une colonne par niveau, une rangée par matière —
 * parce qu'une table se dessine par rangées et que SQL rend une liste plate.
 */

export interface CoverageCell {
  levelCode: string;
  publishedExercises: number;
  publishedResources: number;
  waiting: number;
}

export interface CoverageRow {
  subjectCode: string;
  subjectLabel: string;
  cells: CoverageCell[];
}

export interface Coverage {
  /** Les niveaux, dans l'ordre du référentiel : les en-têtes de colonnes. */
  levels: { code: string; label: string }[];
  rows: CoverageRow[];
  /** Couples matière/niveau sans RIEN de publié : ce qu'on vient chercher. */
  gaps: number;
  /**
   * `true` quand la base a refusé le comptage.
   *
   * Une grille vide et une grille refusée ne sont pas la même information : la
   * première dit « rien n'est écrit », la seconde « je ne sais pas ». La leçon
   * de la revue de la phase D, où un refus s'affichait en zéro.
   */
  unavailable: boolean;
}

interface CoverageRowRaw {
  subject_code: string;
  subject_label: Record<string, string> | null;
  level_code: string;
  level_label: Record<string, string> | null;
  published_exercises: number;
  published_resources: number;
  draft_exercises: number;
  draft_resources: number;
}

function label(byLang: Record<string, string> | null, locale: Locale, fallback: string): string {
  return byLang?.[locale] ?? byLang?.[DEFAULT_LOCALE] ?? fallback;
}

/**
 * `includeClosed` : ajouter les niveaux FERMÉS à la grille.
 *
 * Le tableau de bord ne les veut pas — on y regarde ce qu'on sert aujourd'hui.
 * L'écran qui ouvre et ferme les niveaux, lui, en a besoin : sans la case d'un
 * niveau fermé, rien ne dit s'il a du contenu, donc personne ne peut décider
 * de le rouvrir. Le comptage reste le MÊME, en base : un second comptage à
 * côté aurait dérivé du premier.
 *
 * La RLS décide quand même : seuls `admin` et `editor` voient les lignes des
 * niveaux fermés (`school_levels_write_staff` est `for all`).
 */
export async function getCoverage(
  client: SupabaseClient,
  locale: Locale,
  includeClosed = false,
): Promise<Coverage> {
  const { data, error } = await client.rpc('content_coverage', {
    p_include_closed: includeClosed,
  });

  if (error) {
    return { levels: [], rows: [], gaps: 0, unavailable: true };
  }

  const raw = (data as CoverageRowRaw[] | null) ?? [];

  const levels: { code: string; label: string }[] = [];
  const seen = new Set<string>();
  for (const row of raw) {
    if (seen.has(row.level_code)) continue;
    seen.add(row.level_code);
    levels.push({ code: row.level_code, label: label(row.level_label, locale, row.level_code) });
  }

  const rows: CoverageRow[] = [];
  let gaps = 0;

  for (const row of raw) {
    let current = rows.find((candidate) => candidate.subjectCode === row.subject_code);
    if (!current) {
      current = {
        subjectCode: row.subject_code,
        subjectLabel: label(row.subject_label, locale, row.subject_code),
        cells: [],
      };
      rows.push(current);
    }

    const published = row.published_exercises + row.published_resources;
    if (published === 0) gaps += 1;

    current.cells.push({
      levelCode: row.level_code,
      publishedExercises: row.published_exercises,
      publishedResources: row.published_resources,
      waiting: row.draft_exercises + row.draft_resources,
    });
  }

  return { levels, rows, gaps, unavailable: false };
}
