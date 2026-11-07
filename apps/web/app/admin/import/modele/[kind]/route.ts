import { redirect } from 'next/navigation';
import { buildCsv, csvHeaders } from '@/lib/csv';
import { requireStaff } from '@/lib/staff';

/**
 * LE MODÈLE À REMPLIR.
 *
 * Les colonnes viennent de la base (`content_import_columns`), pas d'une liste
 * recopiée ici : le modèle et la validation ne peuvent donc pas diverger. Si
 * une colonne est ajoutée un jour, le fichier téléchargé la contient le jour
 * même.
 *
 * Une ligne d'exemple accompagne l'en-tête. Un modèle vide laisse deviner ce
 * qu'on attend dans « correct » ou dans « type » ; une ligne remplie le montre,
 * et elle se supprime en un geste dans le tableur.
 */
export const dynamic = 'force-dynamic';

const EXAMPLES: Record<string, string[]> = {
  text: [
    'les-abeilles-du-quartier',
    'francais',
    'ce2',
    'nature-et-environnement',
    'Les abeilles du quartier',
    "Au printemps, les abeilles reviennent sur le balcon de Sarah. Elle a posé un pot de lavande, et elles ne s'en lassent pas.",
  ],
  exercise: [
    'reformulation',
    'francais',
    'ce2',
    '',
    'Consigne : « Relève deux indices du printemps. » Quelle reformulation est correcte ?',
    'Je dois trouver deux signes qui montrent que le printemps arrive.',
    'Je dois recopier le premier paragraphe.',
    'Je dois compter les abeilles.',
    '',
    '1',
    '« Relever des indices » veut dire trouver des signes dans le texte, pas recopier ni compter.',
  ],
};

export async function GET(
  _request: Request,
  { params }: { params: Promise<{ kind: string }> },
): Promise<Response> {
  const { kind } = await params;

  const { client } = await requireStaff();

  const { data: columns } = await client.rpc('content_import_columns', { p_kind: kind });
  const header = (columns as string[] | null) ?? null;

  if (!header) redirect('/admin/import?e=error.OL035');

  const example = EXAMPLES[kind] ?? [];
  const csv = buildCsv([header, header.map((_, index) => example[index] ?? '')]);

  return new Response(csv, { headers: csvHeaders(`overlearn-modele-${kind}.csv`) });
}
