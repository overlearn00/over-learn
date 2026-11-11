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
 *
 * LES LEÇONS ONT DEUX LIGNES D'EXEMPLE, et c'est volontaire : une leçon
 * s'importe à raison d'UNE SECTION PAR LIGNE, et les lignes qui partagent le
 * même identifiant forment la même leçon. Une seule ligne d'exemple laisserait
 * croire le contraire — et un tableur ne sait pas porter une liste dans une
 * cellule, donc la règle doit se voir dans le modèle.
 */
export const dynamic = 'force-dynamic';

const EXAMPLES: Record<string, string[][]> = {
  text: [
    [
      'les-abeilles-du-quartier',
      'francais',
      'ce2',
      'nature-et-environnement',
      'Les abeilles du quartier',
      "Au printemps, les abeilles reviennent sur le balcon de Sarah. Elle a posé un pot de lavande, et elles ne s'en lassent pas.",
    ],
  ],
  exercise: [
    [
      // Le code : laissé VIDE dans le modèle, parce qu'une autrice qui part de
      // zéro crée. C'est l'export qui le remplit, et c'est lui qui permet au
      // réimport de reconnaître l'exercice au lieu de le dédoubler.
      '',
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
  ],
  lesson: [
    [
      'lire-un-pourcentage',
      'maths',
      'ce2',
      'Lire un pourcentage',
      'À quoi sert un pourcentage, et comment le lire sans se tromper.',
      "Ce qu'un pourcentage raconte",
      'Un pourcentage compare une partie à un tout ramené à cent. « 20 % des élèves » veut dire : sur cent élèves, vingt.',
      'notion',
    ],
    [
      'lire-un-pourcentage',
      'maths',
      'ce2',
      'Lire un pourcentage',
      'À quoi sert un pourcentage, et comment le lire sans se tromper.',
      'Un exemple chiffré',
      'Un pull coûte 40 euros, soldé à 25 %. La remise vaut 10 euros, donc le pull coûte 30 euros.',
      'exemple',
    ],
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

  const examples = EXAMPLES[kind] ?? [[]];
  const csv = buildCsv([
    header,
    ...examples.map((example) => header.map((_, index) => example[index] ?? '')),
  ]);

  return new Response(csv, { headers: csvHeaders(`overlearn-modele-${kind}.csv`) });
}
