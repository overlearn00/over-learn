import type { ReactNode } from 'react';
import { cookies } from 'next/headers';
import { getDirection, resolveLocale } from '@over-learn/i18n';
import { activeDesignTheme, designThemeAttribute } from '@/lib/design-theme';
import { fontVariables } from '@/lib/fonts';
import { LOCALE_COOKIE } from '@/lib/signed-cookie';
import './globals.css';

export const metadata = {
  // Pas de texte en dur : chaque page pose son titre depuis ui_strings.
  title: { absolute: '' },
};

/**
 * `lang` et `dir` sont posés ici parce qu'ils appartiennent au document, et
 * qu'un lecteur d'écran choisit sa voix à partir de `lang`. Le sens d'écriture
 * passe par getDirection : jamais « ltr » écrit en dur, sinon l'arabe casserait
 * toute la mise en page le jour où il arrive.
 */
export default async function RootLayout({ children }: { children: ReactNode }) {
  const store = await cookies();
  const locale = resolveLocale(store.get(LOCALE_COOKIE)?.value);
  // Design v0 : attribut de thème posé seulement si un choix est exprimé ET si
  // le drapeau de chantier est ouvert. En production, <html> n'a pas
  // l'attribut, et c'est meta.defaultTheme qui s'applique.
  const designTheme = await activeDesignTheme();

  return (
    <html
      className={fontVariables}
      dir={getDirection(locale)}
      lang={locale}
      {...(designTheme ? { [designThemeAttribute]: designTheme } : {})}
    >
      <body>{children}</body>
    </html>
  );
}
