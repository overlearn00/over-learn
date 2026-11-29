/**
 * CONFORT DE LECTURE : les valeurs de PRÉSENTATION, serveur et navigateur.
 *
 * CE FICHIER NE FAIT PLUS RÉFÉRENCE POUR LES BORNES (déplacement S1, ADR
 * 0059). Les bornes, la liste des polices et le refus vivent dans
 * `set_reading_preferences`, en base, parce que le web, iOS et Android
 * écrivent la même colonne. Ce qui reste ici sert à AFFICHER : les crans du
 * curseur, les étiquettes de police, et la lecture prudente d'une ligne déjà
 * écrite. Les défauts ci-dessous sont donc une COPIE de ceux de la fonction
 * SQL ; s'ils doivent changer, ils changent d'abord en base.
 *
 * Pourquoi un module à part et non une exportation du composant de lecture :
 * `reading-screen.tsx` porte `'use client'`, et Next remplace les exportations
 * d'un module client par des RÉFÉRENCES quand un composant serveur les importe.
 * Un tableau devient alors un objet qui n'a plus de méthode `includes`, et la
 * page de lecture échoue au rendu — exactement ce qui est arrivé.
 *
 * Les constantes et les types vivent donc ici, sans directive : les deux côtés
 * importent la même chose, et la frontière ne transforme rien.
 */
import { DEFAULT_THEME, resolveTheme, type Theme } from '@/lib/theme';

/**
 * Les trois familles proposées. `lexend` est le défaut parce que c'est déjà la
 * police de l'interface : l'enfant qui ne touche à rien lit dans la même, et un
 * changement de police reste un acte volontaire.
 *
 * Aucune des trois n'est présentée comme un remède : il n'existe pas de police
 * qui soigne la dyslexie, les études ne le montrent pas. Ce qui aide, c'est de
 * pouvoir essayer. ADR 0034.
 */
export const READING_FONTS = ['lexend', 'atkinson', 'opendyslexic'] as const;

export type ReadingFont = (typeof READING_FONTS)[number];

/** Police proposée par le bouton « Police dys » de la barre d'outils. */
export const DYS_FONT: ReadingFont = 'opendyslexic';

export interface ReadingPreferences {
  size: number;
  line: number;
  letter: number;
  rate: number;
  font: ReadingFont;
  /**
   * LE THÈME DE L'ENFANT vit avec ses préférences de lecture, et non sur le
   * compte parent : c'est son confort, pas celui de l'appareil. Un enfant qui
   * lit en sombre le retrouve sur la tablette comme sur l'ordinateur familial,
   * et son frère qui préfère le clair garde le sien.
   *
   * Le cookie reste la source du RENDU (le serveur ne connaît pas l'enfant
   * actif quand il pose `<html>`) ; cette valeur est la mémoire, recopiée dans
   * le cookie au moment où l'enfant entre en mode enfant.
   */
  theme: Theme;
}

export const DEFAULT_READING_PREFERENCES: ReadingPreferences = {
  size: 1,
  line: 1.8,
  letter: 0,
  rate: 1,
  font: 'lexend',
  theme: DEFAULT_THEME,
};

/** Les quatre tailles proposées, dans l'ordre. A− et A+ se déplacent dedans. */
export const READING_SIZES = [1, 1.15, 1.35, 1.6] as const;

export function isReadingFont(value: unknown): value is ReadingFont {
  return typeof value === 'string' && (READING_FONTS as readonly string[]).includes(value);
}

/**
 * Préférences enregistrées, lues avec prudence : une valeur absente, d'un
 * ancien format ou hors liste retombe sur le défaut plutôt que de casser la
 * lecture. C'est le même repli que fait `set_reading_preferences` à
 * l'écriture — ici il protège le RENDU, pas la donnée.
 */
export function readPreferences(value: unknown): ReadingPreferences {
  const stored = (value ?? {}) as Partial<ReadingPreferences>;
  return {
    size: typeof stored.size === 'number' ? stored.size : DEFAULT_READING_PREFERENCES.size,
    line: typeof stored.line === 'number' ? stored.line : DEFAULT_READING_PREFERENCES.line,
    letter: typeof stored.letter === 'number' ? stored.letter : DEFAULT_READING_PREFERENCES.letter,
    rate: typeof stored.rate === 'number' ? stored.rate : DEFAULT_READING_PREFERENCES.rate,
    font: isReadingFont(stored.font) ? stored.font : DEFAULT_READING_PREFERENCES.font,
    theme: resolveTheme(stored.theme),
  };
}
