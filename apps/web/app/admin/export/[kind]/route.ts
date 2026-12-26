import { redirect } from 'next/navigation';
import type { PostgrestError } from '@over-learn/db';
import { readExerciseBody, readLessonBody } from '@/lib/admin';
import { buildCsv, csvHeaders } from '@/lib/csv';
import { dbErrorKey } from '@/lib/errors';
import {
  buildCsvRows,
  buildExportSheet,
  EXPORTED_CHOICES,
  splitByChoices,
  type ExportValue,
} from '@/lib/export-sheet';
import { getPage } from '@/lib/i18n';
import { readPages } from '@/lib/read-pages';
import { requireStaff } from '@/lib/staff';
import { buildXlsx, xlsxHeaders } from '@/lib/xlsx';

/**
 * EXPORT.
 *
 * Le fichier produit a EXACTEMENT les colonnes du modèle d'import : on peut
 * donc exporter, corriger dans un tableur, et réimporter. Un export dans un
 * autre format que celui qu'on sait relire serait une impasse.
 *
 * LA BONNE RÉPONSE EST DANS LE FICHIER depuis la recette du 11 novembre 2026
 * (n° 7). Elle ne l'était pas : `correct_choice_id` n'est pas lisible dans la
 * table depuis l'audit de la phase 2 — un enfant connecté pouvait y lire la
 * réponse avant de répondre — et la colonne sortait vide. Conséquence : un
 * fichier exporté ne pouvait pas être réimporté sans que quelqu'un retape
 * toutes les bonnes réponses à la main, ce qui vidait l'aller-retour de son
 * sens.
 *
 * `staff_exercise_answers()` les rend en UN appel, pour l'équipe éditoriale
 * seulement, et sous la forme que l'import attend : le RANG de la bonne
 * proposition. Le besoin a donc fini par apparaître, et la réponse n'est pas
 * deux cents appels.
 *
 * Aucun identifiant interne dans le fichier : on exporte du contenu, pas une
 * base de données. Un `uuid` recollé dans un tableur ne sert qu'à se tromper.
 * `code`, lui, n'est pas un identifiant interne mais une clé ÉDITORIALE —
 * c'est elle qui permet à un réimport de reconnaître ce qu'il a déjà vu, au
 * lieu de dédoubler deux cents exercices en silence.
 *
 * DEUX FORMATS DEPUIS LE LOT N1, ET UN SEUL CHEMIN DE DONNÉES.
 *
 * `?format=xlsx` rend un vrai classeur ; sans ce paramètre, le CSV d'avant,
 * octet pour octet. Le choix est EXPLICITE : aucune adresse existante ne change
 * de sens, et une valeur inconnue (`?format=ods`) retombe sur le CSV plutôt que
 * de refuser un téléchargement pour une faute de frappe.
 *
 * Les lignes sont construites UNE fois, en valeurs (`ExportValue`), et chaque
 * format les met en forme à sa façon — voir `lib/export-sheet.ts`. Deux
 * constructions de lignes auraient dérivé au premier ajout de colonne.
 *
 * TROIS BRANCHES, PAS DEUX. La recette du 11 novembre 2026 a trouvé une
 * confusion de genre : le code testait `kind === 'text'` et traitait TOUT LE
 * RESTE comme des exercices. `/admin/export/lesson` rendait donc un fichier
 * avec l'en-tête des leçons (`slug`, `summary_fr`, `section_kind`…) rempli de
 * lignes d'exercices — un tableau dont chaque cellule était sous la mauvaise
 * colonne, et qu'aucun message n'annonçait. Le genre inconnu, lui, était déjà
 * écarté plus haut par `content_import_columns`, qui rend `null`.
 *
 * TOUT OU RIEN. Chaque table est lue par pages jusqu'au bout (`readPages`), et
 * une lecture qui échoue ramène à `/admin/import` avec le motif. Un fichier
 * partiel, ou sans ses bonnes réponses, aurait l'air complet — et serait
 * réimporté comme tel.
 *
 * LES EXERCICES À PLUS DE QUATRE PROPOSITIONS (lot A4) ne vont pas dans le
 * fichier, et on ne le donne pas sans l'avoir dit : la route ramène à
 * `/admin/import` avec leur nombre, et le bouton de cette page rappelle la même
 * adresse avec `?confirme=1`.
 */
export const dynamic = 'force-dynamic';

type StaffClient = Awaited<ReturnType<typeof requireStaff>>['client'];

interface ExportRows {
  rows: ExportValue[][];
  /** Les exercices laissés hors du fichier (voir `splitByChoices`). */
  tooLong: number;
}

/** Les lignes d'un genre de contenu. Lève l'erreur de la base si une lecture échoue. */
async function readRows(client: StaffClient, kind: string): Promise<ExportRows> {
  const rows: ExportValue[][] = [];
  let tooLong = 0;

  if (kind === 'text') {
    const texts = await readPages((from, to) =>
      client
        .from('texts')
        .select('slug, subject_code, level_code, theme_slug, title, body')
        .order('slug')
        .range(from, to),
    );

    for (const row of texts) {
      const title = row.title as Record<string, string> | null;
      const body = row.body as Record<string, string> | null;
      rows.push([
        row.slug,
        row.subject_code,
        row.level_code,
        row.theme_slug,
        title?.fr ?? '',
        body?.fr ?? '',
      ]);
    }
  } else if (kind === 'lesson') {
    /*
      UNE LIGNE PAR SECTION, et les colonnes de tête répétées à chaque ligne :
      c'est EXACTEMENT la forme que l'import relit, et c'est aussi la seule
      qu'un tableur sait porter — une cellule ne contient pas une liste. Les
      lignes qui partagent le même `slug` forment la même leçon.

      Une leçon sans section française n'est pas sautée : elle sort avec ses
      colonnes de tête et ses colonnes de section vides. Un export qui ferait
      disparaître une leçon en silence laisserait croire qu'elle n'existe pas.
    */
    const lessons = await readPages((from, to) =>
      client
        .from('lessons')
        .select('slug, subject_code, level_code, title, content')
        .order('slug')
        .range(from, to),
    );

    for (const row of lessons) {
      const title = row.title as Record<string, string> | null;
      const parsed = readLessonBody(row.content, 'fr');
      const head = [row.slug, row.subject_code, row.level_code, title?.fr ?? ''];

      if (!parsed || parsed.sections.length === 0) {
        rows.push([...head, parsed?.summary ?? '', '', '', '']);
        continue;
      }

      for (const section of parsed.sections) {
        rows.push([...head, parsed.summary, section.heading, section.body, section.kind ?? '']);
      }
    }
  } else {
    // `id` départage les exercices nés au même instant, ceux d'un même import.
    const exercises = await readPages((from, to) =>
      client
        .from('exercises')
        .select('id, code, type, subject_code, level_code, content, texts(slug)')
        .order('created_at')
        .order('id')
        .range(from, to),
    );

    // Un objet { identifiant : rang }, lu une fois pour tout le fichier, et
    // APRÈS les exercices : aucun de ceux qu'on a lus ne peut y manquer.
    const { data: answers, error } = await client.rpc('staff_exercise_answers');
    if (error) throw error;
    const correctOf = (answers ?? {}) as Record<string, number>;

    const split = splitByChoices(
      exercises,
      (row) => readExerciseBody(row.content, 'fr')?.choices.length ?? 0,
    );
    tooLong = split.tooLong;

    for (const row of split.kept) {
      const parsed = readExerciseBody(row.content, 'fr');
      const labels = Array.from(
        { length: EXPORTED_CHOICES },
        (_, index) => parsed?.choices[index]?.label ?? '',
      );
      const attached = row.texts as { slug: string } | null;
      const correct = correctOf[row.id];

      rows.push([
        row.code,
        row.type,
        row.subject_code,
        row.level_code,
        attached?.slug ?? '',
        parsed?.prompt ?? '',
        ...labels,
        // UN NOMBRE, pas la chaîne « 1 ». Dans le classeur, la colonne est
        // alors une colonne de nombres ; dans le CSV, `String()` rend la même
        // chose qu'avant. `null` quand la réponse manque : une absence n'est
        // pas un zéro.
        typeof correct === 'number' && correct > 0 ? correct : null,
        parsed?.explanation ?? '',
      ]);
    }
  }

  return { rows, tooLong };
}

export async function GET(
  request: Request,
  { params }: { params: Promise<{ kind: string }> },
): Promise<Response> {
  const { kind } = await params;
  const query = new URL(request.url).searchParams;
  const asWorkbook = query.get('format') === 'xlsx';

  const { client, state } = await requireStaff();

  const { data: columns, error } = await client.rpc('content_import_columns', { p_kind: kind });
  if (error) redirect(`/admin/import?e=${dbErrorKey(error)}`);
  const header = (columns as string[] | null) ?? null;
  if (!header) redirect('/admin/import?e=error.OL035');

  let read: ExportRows;
  try {
    read = await readRows(client, kind);
  } catch (cause) {
    console.error(`[export] lecture de « ${kind} » impossible`, cause);
    redirect(`/admin/import?e=${dbErrorKey(cause as PostgrestError)}`);
  }

  const { rows, tooLong } = read;
  if (tooLong > 0 && query.get('confirme') !== '1') {
    redirect(`/admin/import?laisses=${tooLong}${asWorkbook ? '&format=xlsx' : ''}`);
  }

  if (asWorkbook) {
    /*
      LE TRADUCTEUR N'EST LU QUE POUR LE CLASSEUR : c'est une requête de plus
      sur `ui_strings`, et le CSV n'a pas d'en-tête à traduire. Le chemin
      existant ne paie donc rien pour ce lot.
    */
    const { t } = await getPage(client, state.locale);
    const sheet = buildExportSheet({ t, kind, columns: header, rows });
    return new Response(buildXlsx(sheet), {
      headers: xlsxHeaders(`overlearn-export-${kind}.xlsx`),
    });
  }

  return new Response(buildCsv(buildCsvRows(header, rows)), {
    headers: csvHeaders(`overlearn-export-${kind}.csv`),
  });
}
