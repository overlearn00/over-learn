/**
 * LA COULEUR D'UNE MATIÈRE.
 *
 * Trois teintes, et ce sont les trois que la charte v2 laisse disponibles :
 * l'indigo, le lilas et l'or. Le corail n'en fait pas partie — il habille le
 * bouton qui fait avancer, et lui seul, sur chaque écran.
 *
 * POURQUOI UN RANG ET NON UNE TABLE « matière -> couleur ».
 *
 * Les matières sont des DONNÉES : Aïda les crée, les renomme et les réordonne
 * depuis `/admin/matieres`. Une table écrite ici — « maths = or » — serait du
 * contenu en dur dans le code, donc exactement ce que les règles du projet
 * interdisent : la quatrième matière n'aurait pas de couleur, et la renommer
 * en changerait une.
 *
 * La couleur suit donc l'ORDRE D'AFFICHAGE, celui de `subjects.sort_order`.
 * Conséquences assumées, et c'est le bon compromis :
 *
 *   * trois teintes pour un nombre quelconque de matières : au-delà, on
 *     recommence. Deux matières partageront une couleur le jour où il y en
 *     aura quatre, et le NOM reste écrit dans la pastille — la couleur n'a
 *     jamais porté l'information seule ;
 *   * réordonner les matières en administration redistribue les couleurs.
 *     C'est visible, immédiat, et réversible dans le même écran.
 *
 * Une quatrième teinte propre demanderait une couleur qui n'est pas dans la
 * charte. Elle ne s'invente pas ici : les candidates sont posées sur
 * `/dev/couleurs` pour qu'Aïda tranche.
 */

export const SUBJECT_TONES = ['a', 'b', 'c'] as const;

export type SubjectTone = (typeof SUBJECT_TONES)[number];

/** La teinte du rang `index` (0 pour la première matière affichée). */
export function subjectTone(index: number): SubjectTone {
  const tones = SUBJECT_TONES;
  // `%` sur un index négatif rendrait un index négatif : on s'en protège, parce
  // qu'un `findIndex` qui n'a rien trouvé rend -1.
  const safe = Number.isFinite(index) && index >= 0 ? Math.trunc(index) : 0;
  return tones[safe % tones.length] as SubjectTone;
}
