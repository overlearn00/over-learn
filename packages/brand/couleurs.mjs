/**
 * LES COULEURS DU LOGO, RÉSOLUES DEPUIS LES TOKENS — jamais recopiées.
 *
 * La chaîne est celle du projet, dans l'ordre et sans raccourci :
 *
 *     component.logo.bubble -> semantic.color.<mode>.brand.accent -> primitives.color.coral
 *
 * Aucun `#rrggbb` n'est écrit ici. Changer `coral` dans `tokens.json` change la
 * valeur rendue par cette fonction, donc le contenu des SVG générés, donc le
 * résultat de la barrière `scripts/check-logo-tokens.mjs`. C'est la seule
 * manière qu'une épreuve de couleur puisse ÉCHOUER au lieu de se contenter de
 * rappeler une règle.
 */

import { tokens, semanticColors } from '../design-tokens/scripts/lib.mjs';

/** Les trois tokens de composant dont le logo a besoin. */
export const TOKENS_DU_LOGO = ['logo.bubble', 'logo.on-bubble', 'logo.tile'];

const REFERENCE = /^\{([^}]+)\}$/;

/**
 * Résout un token de composant en valeur littérale pour un mode donné.
 * Lève si la chaîne est rompue — un logo qui tomberait silencieusement sur une
 * couleur de repli serait pire qu'un build cassé.
 */
function resoudre(cleComposant, mode) {
  const brut = tokens.component[cleComposant];
  if (!brut) throw new Error(`Token de composant absent : ${cleComposant}`);
  const ref = REFERENCE.exec(brut);
  if (!ref) throw new Error(`Token de composant littéral interdit : ${cleComposant} = ${brut}`);
  const chemin = ref[1];
  const prefixe = 'semantic.color.';
  if (!chemin.startsWith(prefixe)) {
    throw new Error(`${cleComposant} doit viser semantic.color.*, il vise ${chemin}`);
  }
  const cleSemantique = chemin.slice(prefixe.length);
  const valeur = semanticColors(mode)[cleSemantique];
  if (!valeur) throw new Error(`Token semantic absent en mode ${mode} : ${cleSemantique}`);
  return valeur;
}

/** Les couleurs du logo pour un mode (`light` ou `dark`). */
export function couleursDuLogo(mode) {
  return {
    bulle: resoudre('logo.bubble', mode),
    surBulle: resoudre('logo.on-bubble', mode),
    tuile: resoudre('logo.tile', mode),
  };
}

/** La correspondance couleur -> token, dont la barrière se sert pour nommer le coupable. */
export function tokensParValeur(mode) {
  return new Map(TOKENS_DU_LOGO.map((cle) => [resoudre(cle, mode).toUpperCase(), cle]));
}

/**
 * LA PALETTE SÉMANTIQUE D'UN MODE, telle quelle.
 *
 * Elle sert aux PAGES DE PREUVE (planche de contrôle, masques Android), qui
 * ont besoin d'un fond, d'une encre et d'un papier peint. Ces pages ne font
 * pas partie du produit, mais elles n'ont pas pour autant le droit d'écrire une
 * couleur en dur : la barrière `couleur-en-dur` lit les `.mjs`, et c'est très
 * bien — une preuve rendue sur une teinte inventée ne prouverait rien du
 * produit.
 */
export function palette(mode) {
  return semanticColors(mode);
}
