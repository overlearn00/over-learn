import { redirect } from 'next/navigation';
import { readExerciseBody, readLessonBody } from '@/lib/admin';
import { buildCsv, csvHeaders } from '@/lib/csv';
import { buildCsvRows, buildExportSheet, type ExportValue } from '@/lib/export-sheet';
import { getPage } from '@/lib/i18n';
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
 */
export const dynamic = 'force-dynamic';

export async function GET(
  request: Request,
  { params }: { params: Promise<{ kind: string }> },
): Promise<Response> {
  const { kind } = await params;
  const asWorkbook = new URL(request.url).searchParams.get('format') === 'xlsx';

  const { client, state } = await requireStaff();

  const { data: columns } = await client.rpc('content_import_columns', { p_kind: kind });
  const header = (columns as string[] | null) ?? null;
  if (!header) redirect('/admin/export?e=error.OL035');

  const rows: ExportValue[][] = [];

  if (kind === 'text') {
    const { data } = await client
      .from('texts')
      .select('slug, subject_code, level_code, theme_slug, title, body')
      .order('slug');

    for (const row of data ?? []) {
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
    const { data } = await client
      .from('lessons')
      .select('slug, subject_code, level_code, title, content')
      .order('slug');

    for (const row of data ?? []) {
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
    const [{ data }, { data: answers }] = await Promise.all([
      client
        .from('exercises')
        .select('id, code, type, subject_code, level_code, content, texts(slug)')
        .order('created_at'),
      client.rpc('staff_exercise_answers'),
    ]);

    // Un objet { identifiant : rang }, lu une fois pour tout le fichier.
    const correctOf = (answers ?? {}) as Record<string, number>;

    for (const row of data ?? []) {
      const parsed = readExerciseBody(row.content, 'fr');
      const labels = [0, 1, 2, 3].map((index) => parsed?.choices[index]?.label ?? '');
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
