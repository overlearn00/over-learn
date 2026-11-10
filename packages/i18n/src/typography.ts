/**
 * TYPOGRAPHIE FRANÇAISE, À L'AFFICHAGE.
 *
 * Le français met une espace avant `: ; ! ?`, avant un guillemet fermant et
 * avant `%`, et une espace après un guillemet ouvrant. Si cette espace est
 * ordinaire, le navigateur peut couper la ligne dessus : on lit alors une
 * ligne qui commence par `» mot` ou par `?`, et un lecteur débutant trébuche
 * exactement là. L'espace correcte est donc une ESPACE FINE INSÉCABLE
 * (U+202F) : même rôle, mais la ligne ne se coupe plus.
 *
 * POURQUOI À L'AFFICHAGE ET NON EN BASE. Le texte stocké reste tel qu'Aïda l'a
 * écrit : elle tape une espace ordinaire au clavier, comme tout le monde, et
 * personne ne doit lui demander de connaître U+202F. Réécrire la base
 * supposerait en plus que la règle ne changera jamais — alors qu'elle n'est pas
 * la même en anglais, et pas la même en arabe.
 *
 * UN SEUL ENDROIT. La fonction est appelée par le traducteur (`ui_strings`) et
 * par la lecture du contenu pédagogique (`pick`), donc par tout ce qui finit à
 * l'écran. Deux implémentations auraient voulu dire deux comportements, et un
 * jour une page sans fines.
 *
 * CE QU'ELLE NE TOUCHE PAS, et pourquoi :
 *   - les adresses web et électroniques (`https://`, `a@b.fr`) : une fine dans
 *     une URL la casse ;
 *   - `12:30` et `18:00` : deux points entre chiffres ne sont pas une
 *     ponctuation de phrase ;
 *   - `%` qui ne suit pas un nombre (`%s` d'un gabarit) ;
 *   - les autres langues : `frenchTypography` ne s'applique qu'au français.
 */
import { DEFAULT_LOCALE, type Locale } from './locale';

/** Espace fine insécable. */
export const NARROW_NBSP = ' ';

/** Les espaces qu'on remplace par une fine : ordinaire, insécable, déjà fine. */
const SPACES = '   ';

/** Adresses web et électroniques : protégées telles quelles. */
const PROTECTED = /(?:https?:\/\/|mailto:|tel:|www\.)\S+|[^\s@]+@[^\s@]+\.[^\s@]+/gu;

/**
 * Ponctuation qui réclame une fine AVANT elle.
 *
 * `[!?]+` en un seul groupe : « Quoi ?! » prend une fine, pas deux.
 */
const BEFORE = new RegExp(`([${SPACES}]*)([;»]|[!?]+|%|:)`, 'gu');

/** Guillemet ouvrant : la fine va APRÈS lui. */
const AFTER_OPENING = new RegExp(`(«)([${SPACES}]*)`, 'gu');

function isDigit(char: string | undefined): boolean {
  return char !== undefined && char >= '0' && char <= '9';
}

/** Applique les fines à un fragment déjà débarrassé des adresses. */
function spaceFragment(fragment: string): string {
  const withBefore = fragment.replace(
    BEFORE,
    (match, space: string, punctuation: string, offset: number, whole: string) => {
      const before = whole[offset - 1];
      const after = whole[offset + match.length];

      // Rien devant quoi poser la fine : la ponctuation ouvre le fragment.
      if (before === undefined && space === '') return match;

      if (punctuation === ':') {
        // `12:30`, et `::` d'un sélecteur recopié dans un texte.
        if (isDigit(before) && isDigit(after)) return match;
        if (after === '/' || after === ':') return match;
      }

      // `%` est un pourcentage quand il suit un nombre, et seulement là.
      if (punctuation === '%' && !isDigit(whole[offset - 1])) return match;

      return `${NARROW_NBSP}${punctuation}`;
    },
  );

  return withBefore.replace(AFTER_OPENING, (_match, quote: string) => `${quote}${NARROW_NBSP}`);
}

/**
 * Le texte, avec les espaces fines insécables du français.
 *
 * Idempotente : une fine déjà posée est simplement conservée, donc appliquer la
 * fonction deux fois ne double jamais l'espace.
 */
export function frenchTypography(text: string): string {
  if (text === '') return text;

  let result = '';
  let cursor = 0;

  // Les adresses sont recopiées sans y toucher ; tout le reste passe par la
  // règle. Un `replace` global sur la chaîne entière ne saurait pas faire la
  // différence entre le `:` de « Voir : » et celui de « https:// ».
  PROTECTED.lastIndex = 0;
  for (let match = PROTECTED.exec(text); match !== null; match = PROTECTED.exec(text)) {
    result += spaceFragment(text.slice(cursor, match.index));
    result += match[0];
    cursor = match.index + match[0].length;
  }

  return result + spaceFragment(text.slice(cursor));
}

/**
 * Le texte tel qu'il doit s'afficher dans la langue demandée.
 *
 * Seul le français a ces espaces. L'anglais colle sa ponctuation au mot, et
 * l'appliquer là-bas ajouterait un blanc que personne n'écrit.
 */
export function applyTypography(text: string, locale: Locale | string): string {
  return locale === DEFAULT_LOCALE ? frenchTypography(text) : text;
}
