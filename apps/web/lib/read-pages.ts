/**
 * LIRE UNE TABLE ENTIÈRE, par pages.
 *
 * L'API coupe toute réponse à mille lignes, SANS erreur : la requête réussit, et
 * il manque la fin. Un export s'arrêtait donc à la millième ligne, et le fichier
 * avait l'air complet.
 *
 * On avance du nombre de lignes REÇUES, pas du nombre demandé, et on ne
 * s'arrête qu'à une page vide : si la limite de l'API baissait un jour sous la
 * taille de nos pages, on lirait plus de pages, sans rien perdre.
 *
 * La requête doit porter un ordre TOTAL (une clé unique en dernier) : sans lui,
 * la base peut rendre deux fois une ligne et en oublier une autre.
 *
 * Une page en erreur lève : un fichier partiel ne se distingue pas d'un fichier
 * complet, donc on n'en rend aucun.
 */
const PAGE_SIZE = 500;

interface Page<Row> {
  data: Row[] | null;
  error: { code?: string; message: string } | null;
}

export async function readPages<Row>(
  read: (from: number, to: number) => PromiseLike<Page<Row>>,
): Promise<Row[]> {
  const rows: Row[] = [];
  for (;;) {
    const { data, error } = await read(rows.length, rows.length + PAGE_SIZE - 1);
    if (error) throw error;
    if (!data) throw new Error('La base a répondu sans lignes et sans erreur.');
    if (data.length === 0) return rows;
    rows.push(...data);
  }
}
