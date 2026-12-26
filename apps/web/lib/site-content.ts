import type { SupabaseClient } from '@over-learn/db';
import { readAllUiStrings } from '@over-learn/i18n';

/**
 * LE CONTENU DU SITE PUBLIC, RASSEMBLÉ PAR PAGE.
 *
 * `/admin/textes-interface` sait déjà tout corriger : c'est une recherche sur
 * sept cents clés. Elle répond à « où est le mot que j'ai vu à l'écran » et
 * pas du tout à « qu'est-ce qui s'écrit sur la page d'accueil ». Or c'est
 * cette seconde question que se pose quelqu'un qui relit le site avant de le
 * montrer.
 *
 * LES GROUPES SONT DES PRÉFIXES DE CLÉS, écrits ici. Ce n'est pas du texte en
 * dur — aucun libellé n'est écrit dans ce fichier, chaque groupe porte une clé
 * `ui_strings` — c'est de la STRUCTURE : quelles clés vivent sur quelle page.
 * Le même choix que la liste des entrées de la colonne d'administration.
 *
 * Conséquence assumée : une page nouvelle ajoute son préfixe ici, donc un
 * déploiement. Ce qu'Aïda doit pouvoir faire sans développeur, c'est corriger
 * un texte et en publier un contenu — pas inventer une page du site.
 */

export interface SiteGroup {
  /** Identifiant du groupe ; son intitulé est `admin.site.group.<id>`. */
  id: string;
  /** Les débuts de clés qui appartiennent à ce groupe. */
  prefixes: readonly string[];
}

export const SITE_GROUPS: readonly SiteGroup[] = [
  {
    id: 'hero',
    prefixes: ['welcome.tagline', 'welcome.intro', 'welcome.cta.', 'site.hero.', 'site.cta.'],
  },
  {
    id: 'landing',
    prefixes: ['welcome.promise.', 'site.how.', 'site.parents.', 'site.sample.'],
  },
  { id: 'schools', prefixes: ['site.schools.', 'schools.page.'] },
  { id: 'pricing', prefixes: ['site.pricing.'] },
  { id: 'nav', prefixes: ['site.nav.', 'site.footer.', 'nav.', 'legal.'] },
  { id: 'demo', prefixes: ['demo.'] },
  { id: 'auth', prefixes: ['auth.signIn', 'auth.signUp', 'auth.reset', 'auth.confirm', 'signup.'] },
];

export interface SiteString {
  key: string;
  value: string;
}

export interface SiteGroupStrings extends SiteGroup {
  strings: SiteString[];
}

/**
 * Les textes de chaque groupe, pour une langue.
 *
 * UNE SEULE LECTURE, filtrée ensuite en mémoire. Un `or(...)` de vingt
 * `like` serait plus long à écrire, plus fragile (une clé avec un point
 * n'est pas un motif anodin) et pas plus rapide : la table entière d'une
 * langue fait un gros millier de lignes courtes.
 */
export async function listSiteStrings(
  client: SupabaseClient,
  lang: string,
): Promise<SiteGroupStrings[]> {
  // Par tranches : au-delà de mille clés, une lecture simple s'arrêtait à la
  // lettre R, et les pages `site.*` et `welcome.*` paraissaient vides.
  const rows = await readAllUiStrings(client, [lang]);

  return SITE_GROUPS.map((group) => ({
    ...group,
    strings: rows.filter((row) => group.prefixes.some((prefix) => row.key.startsWith(prefix))),
  }));
}
