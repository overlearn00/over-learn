import localFont from 'next/font/local';

/**
 * POLICES AUTO-HÉBERGÉES.
 *
 * Pourquoi `next/font/local` et pas `next/font/google` : la variante Google
 * télécharge les fichiers au build, mais rien ne garantit qu'aucune requête ne
 * part ensuite vers `fonts.gstatic.com`, et surtout le dépôt ne contient alors
 * pas les fichiers — on dépend d'un tiers pour reconstruire. Ici les `.woff2`
 * sont dans le dépôt (`app/fonts/`), avec leurs licences et leur provenance
 * dans `app/fonts/LICENCES.md`. Aucune adresse IP d'enfant ne part chez Google
 * au chargement d'une page, ce qui est la seule raison qui compte.
 *
 * Les quatre familles exposent une variable CSS. Les tokens les consomment par
 * `var(--ol-font-*)` : aucune famille n'est écrite en dur dans un composant.
 *
 * DESIGN V1 — la charte ajoute Fraunces, réservée aux TITRES et aux moments
 * clés. Elle n'est jamais la police d'un texte courant : des empattements et
 * une forte personnalité fatiguent sur un paragraphe, et c'est précisément
 * l'inverse de ce que demande la règle dys.
 *
 * `display: 'swap'` : le texte s'affiche tout de suite dans la police de repli,
 * puis bascule. Un enfant ne doit pas attendre un fichier pour lire.
 */

export const fraunces = localFont({
  src: [
    { path: '../app/fonts/fraunces-400-700-latin.woff2', weight: '400 700', style: 'normal' },
    { path: '../app/fonts/fraunces-400-700-latin-ext.woff2', weight: '400 700', style: 'normal' },
  ],
  variable: '--ol-font-fraunces',
  display: 'swap',
  fallback: ['Georgia', 'Times New Roman', 'serif'],
});

export const lexend = localFont({
  src: [
    { path: '../app/fonts/lexend-400-700-latin.woff2', weight: '400 700', style: 'normal' },
    { path: '../app/fonts/lexend-400-700-latin-ext.woff2', weight: '400 700', style: 'normal' },
  ],
  variable: '--ol-font-lexend',
  display: 'swap',
  fallback: ['Verdana', 'Tahoma', 'sans-serif'],
});

export const atkinson = localFont({
  src: [
    { path: '../app/fonts/atkinson-hyperlegible-400-latin.woff2', weight: '400', style: 'normal' },
    {
      path: '../app/fonts/atkinson-hyperlegible-400-latin-ext.woff2',
      weight: '400',
      style: 'normal',
    },
    { path: '../app/fonts/atkinson-hyperlegible-700-latin.woff2', weight: '700', style: 'normal' },
    {
      path: '../app/fonts/atkinson-hyperlegible-700-latin-ext.woff2',
      weight: '700',
      style: 'normal',
    },
  ],
  variable: '--ol-font-atkinson',
  display: 'swap',
  fallback: ['Verdana', 'Tahoma', 'sans-serif'],
});

export const openDyslexic = localFont({
  src: [
    { path: '../app/fonts/opendyslexic-400-latin.woff2', weight: '400', style: 'normal' },
    { path: '../app/fonts/opendyslexic-700-latin.woff2', weight: '700', style: 'normal' },
  ],
  variable: '--ol-font-opendyslexic',
  display: 'swap',
  fallback: ['Verdana', 'Tahoma', 'sans-serif'],
});

/** Les quatre variables à poser sur <html>, en une seule chaîne. */
export const fontVariables = [
  fraunces.variable,
  lexend.variable,
  atkinson.variable,
  openDyslexic.variable,
].join(' ');
