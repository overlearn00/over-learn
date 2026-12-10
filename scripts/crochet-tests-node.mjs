/**
 * CROCHET DE RÉSOLUTION POUR LES TESTS UNITAIRES NODE.
 *
 * Node 24 exécute le TypeScript directement (il enlève les types), ce qui
 * permet de tester `packages/i18n/src` sans bundler, sans navigateur et sans
 * base — donc sans Docker. Mais il résout les modules comme Node, et le dépôt
 * les écrit comme un bundler :
 *
 *   - `import x from './locale'`        — sans extension ;
 *   - `import j from '../x.json'`       — sans `with { type: 'json' }`.
 *
 * Next, Metro, SwiftPM et Gradle acceptent les deux ; Node seul refuse. Ce
 * crochet aligne Node sur le bundler, POUR LES TESTS UNIQUEMENT, afin que le
 * test lise exactement le code qui partira en production. L'autre voie —
 * réécrire les imports du produit pour plaire à Node — ferait porter au code
 * de production la contrainte d'un outil de test, et ne serait vérifiable que
 * par un `next build` complet.
 *
 * Chargé par `--import`, donc avant le code testé. `registerHooks` est
 * synchrone et dans le même fil : pas de thread de chargement à attendre.
 */
import { registerHooks } from 'node:module';

registerHooks({
  resolve(specifier, context, nextResolve) {
    let result;
    try {
      result = nextResolve(specifier, context);
    } catch (error) {
      // Spécificateur relatif sans extension : le bundler y lit un `.ts`.
      if (specifier.startsWith('.') && !/\.[cm]?[jt]s(on)?$/.test(specifier)) {
        return nextResolve(`${specifier}.ts`, context);
      }
      throw error;
    }
    // Node réclame un attribut d'import pour le JSON ; le bundler non.
    if (result.url.endsWith('.json')) {
      return { ...result, format: 'json', importAttributes: { type: 'json' } };
    }
    return result;
  },
});
