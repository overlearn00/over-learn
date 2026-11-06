import type { ReactNode } from 'react';
import { DEFAULT_LOCALE, getDirection } from '@over-learn/i18n';
import './globals.css';

export const metadata = {
  // Pas de texte en dur : le titre réel viendra de ui_strings quand la landing
  // sera construite. En phase 0, on ne nomme rien côté code.
  title: { absolute: '' },
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang={DEFAULT_LOCALE} dir={getDirection(DEFAULT_LOCALE)}>
      <body>{children}</body>
    </html>
  );
}
