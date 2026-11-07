import { redirect } from 'next/navigation';
import { readExerciseBody } from '@/lib/admin';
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
