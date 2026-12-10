import type { SupabaseClient } from '@over-learn/db';
import { DEFAULT_LOCALE, type Locale } from '@over-learn/i18n';
import { getCoverage } from '@/lib/coverage';

/**
 * LES NIVEAUX SCOLAIRES, VUS PAR L'ÉQUIPE.
 *
 * Un niveau se ferme en décochant une case. La case est facile ; ce qui est
 * difficile est de savoir ce qu'on ferme. Ce module rassemble les trois
 * informations qui décident, chacune venue de l'endroit qui la détient :
 *
 *   * le référentiel lui-même (`school_levels`), libellé et cycle compris ;
 *   * la COUVERTURE, comptée en base par `content_coverage()` — la même
 *     fonction que le tableau de bord, niveaux fermés compris ;
 *   * le NOMBRE D'ENFANTS inscrits, compté en base par
 *     `children_count_by_level()`.
 *
 * Rien n'est recompté ici : ce fichier met en ligne ce que la base a compté.
 * C'est la règle du projet — web, iOS et Android liront les mêmes nombres par
 * le même chemin — et c'est aussi la seule façon de ne pas voir deux écrans
 * annoncer deux totaux.
 */

export interface AdminLevel {
  code: string;
  label: string;
  /** Clé de cycle (`primaire`, `college`, `lycee`) : l'écran la traduit. */
  cycle: string;
  isActive: boolean;
  publishedExercises: number;
  publishedResources: number;
  waiting: number;
  /**
   * `null` quand la base n'a pas rendu le compte des enfants.
   *
   * Une grille refusée et un zéro ne sont pas la même information : la leçon
   * de la revue de la phase D. Ici, elle coûte plus cher qu'ailleurs — un
   * refus affiché en zéro ferait fermer un niveau en croyant qu'il ne porte
   * personne.
   */
  children: number | null;
}

export interface AdminLevels {
  levels: AdminLevel[];
  /** `true` quand la couverture a été refusée : les comptes publiés sont alors inconnus. */
  coverageUnavailable: boolean;
  /** `true` quand le compte des enfants a été refusé. */
  childrenUnavailable: boolean;
}

interface LevelRow {
  code: string;
  label: Record<string, string> | null;
  cycle: string;
  sort_order: number;
  is_active: boolean;
}

interface ChildrenCountRow {
  level_code: string;
  children: number;
}

export async function getAdminLevels(client: SupabaseClient, locale: Locale): Promise<AdminLevels> {
  // Les douze, actifs ou non : on vient ici justement pour en rouvrir un. La
  // RLS le permet à `admin` et `editor` seuls (`school_levels_write_staff` est
  // `for all`), et c'est elle qui tranche, pas ce fichier.
  const [{ data: rows }, coverage, counts] = await Promise.all([
    client
      .from('school_levels')
      .select('code, label, cycle, sort_order, is_active')
      .order('sort_order'),
    getCoverage(client, locale, true),
    client.rpc('children_count_by_level'),
  ]);

  const published = new Map<string, { exercises: number; resources: number; waiting: number }>();
  for (const row of coverage.rows) {
    for (const cell of row.cells) {
      const current = published.get(cell.levelCode) ?? { exercises: 0, resources: 0, waiting: 0 };
      published.set(cell.levelCode, {
        exercises: current.exercises + cell.publishedExercises,
        resources: current.resources + cell.publishedResources,
        waiting: current.waiting + cell.waiting,
      });
    }
  }

  const childrenUnavailable = Boolean(counts.error);
  const children = new Map<string, number>();
  for (const row of (counts.data as ChildrenCountRow[] | null) ?? []) {
    children.set(row.level_code, row.children);
  }

  const levels = ((rows as LevelRow[] | null) ?? []).map((row) => {
    const totals = published.get(row.code) ?? { exercises: 0, resources: 0, waiting: 0 };
    return {
      code: row.code,
      label: row.label?.[locale] ?? row.label?.[DEFAULT_LOCALE] ?? row.code,
      cycle: row.cycle,
      isActive: row.is_active,
      publishedExercises: totals.exercises,
      publishedResources: totals.resources,
      waiting: totals.waiting,
      children: childrenUnavailable ? null : (children.get(row.code) ?? 0),
    };
  });

  return {
    levels,
    coverageUnavailable: coverage.unavailable,
    childrenUnavailable,
  };
}
