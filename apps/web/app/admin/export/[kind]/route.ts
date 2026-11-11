import { redirect } from 'next/navigation';
import { readExerciseBody, readLessonBody } from '@/lib/admin';
import { buildCsv, csvHeaders } from '@/lib/csv';
import { requireStaff } from '@/lib/staff';

/**
 * EXPORT.
 *
 * Le fichier produit a EXACTEMENT les colonnes du modèle d'import : on peut
 * donc exporter, corriger dans un tableur, et réimporter. Un export dans un
 * autre format que celui qu'on sait relire serait une impasse.
 *
 * La bonne réponse d'un exercice n'est PAS exportable : depuis l'audit de la
 * phase 2, `correct_choice_id` n'est plus lisible dans la table, même par un
 * éditeur. La colonne figure donc dans le fichier mais reste vide, et l'écran
 * le dit. Le remplir demanderait d'appeler la fonction réservée à l'équipe pour
 * chaque ligne — ce qui est possible, mais ferait d'un export de deux cents
 * exercices deux cents appels ; à faire si le besoin apparaît.
 *
 * Aucun identifiant interne dans le fichier : on exporte du contenu, pas une
 * base de données. Un `uuid` recollé dans un tableur ne sert qu'à se tromper.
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
  _request: Request,
  { params }: { params: Promise<{ kind: string }> },
): Promise<Response> {
  const { kind } = await params;

  const { client } = await requireStaff();

  const { data: columns } = await client.rpc('content_import_columns', { p_kind: kind });
  const header = (columns as string[] | null) ?? null;
  if (!header) redirect('/admin/export?e=error.OL035');

  const rows: string[][] = [header];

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
    const { data } = await client
      .from('exercises')
      .select('type, subject_code, level_code, content, texts(slug)')
      .order('created_at');

    for (const row of data ?? []) {
      const parsed = readExerciseBody(row.content, 'fr');
      const labels = [0, 1, 2, 3].map((index) => parsed?.choices[index]?.label ?? '');
      const attached = row.texts as { slug: string } | null;

      rows.push([
        row.type,
        row.subject_code,
        row.level_code,
        attached?.slug ?? '',
        parsed?.prompt ?? '',
        ...labels,
        '',
        parsed?.explanation ?? '',
      ]);
    }
  }

  return new Response(buildCsv(rows), {
    headers: csvHeaders(`overlearn-export-${kind}.csv`),
  });
}
