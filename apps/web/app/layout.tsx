import type { ReactNode } from 'react';
import { cookies } from 'next/headers';
import { getDirection, resolveLocale } from '@over-learn/i18n';
import { fontVariables } from '@/lib/fonts';
import { pageMetadata } from '@/lib/metadata';
import { THEME_COOKIE } from '@/lib/cookie-names';
import { resolveTheme, themeAttribute } from '@/lib/theme';
import { LOCALE_COOKIE } from '@/lib/signed-cookie';
import './globals.css';

/**
 * LE TITRE PAR DÉFAUT DU DOCUMENT.
 *
 * Avant la phase G, cette constante posait `title: { absolute: '' }` en
 * annonçant que « chaque page pose son titre depuis ui_strings » — et aucune
 * ne le faisait : toutes les pages sortaient SANS titre, ce que Lighthouse a
 * fini par dire. Le nom du produit est désormais le repli, et les écrans qui
 * ont un nom propre l'ajoutent devant (`pageMetadata`).
 */
export async function generateMetadata() {
  return pageMetadata();
}

/**
 * `lang` et `dir` sont posés ici parce qu'ils appartiennent au document, et
 * qu'un lecteur d'écran choisit sa voix à partir de `lang`. Le sens d'écriture
 * passe par getDirection : jamais « ltr » écrit en dur, sinon l'arabe casserait
 * toute la mise en page le jour où il arrive.
 *
 * `data-theme` EST POSÉ ICI, ET PAR LE SERVEUR. C'est ce qui évite le
 * clignotement : le HTML qui arrive porte déjà le mode, donc le premier pixel
 * peint est le bon. La seule autre voie — lire la préférence en JavaScript
 * après l'hydratation — repeint la page une fois, et cela se voit.
 *
 * En « automatique », l'attribut est ABSENT : c'est la media query de
 * `tokens.css` qui décide, comme avant ce réglage.
 */
export default async function RootLayout({ children }: { children: ReactNode }) {
  const store = await cookies();
  const locale = resolveLocale(store.get(LOCALE_COOKIE)?.value);
  const theme = themeAttribute(resolveTheme(store.get(THEME_COOKIE)?.value));

  return (
    <html className={fontVariables} data-theme={theme} dir={getDirection(locale)} lang={locale}>
      <body>{children}</body>
    </html>
  );
}
