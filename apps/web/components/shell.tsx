import type { ReactNode } from 'react';
import type { SupabaseClient } from '@over-learn/db';
import type { Locale, Translator } from '@over-learn/i18n';
import { getActiveLanguages } from '@/lib/i18n';
import { TopBar } from '@/components/top-bar';

/**
 * Enveloppe commune : barre du haut, lien d'évitement, zone de contenu.
 *
 * Chaque page l'appelle elle-même plutôt que de l'hériter d'un layout, parce
 * que le mode enfant doit pouvoir retirer le bouton de déconnexion, et qu'un
 * layout Next ne connaît pas la page qu'il enveloppe.
 */
export async function Shell({
  client,
  locale,
  t,
  signedIn = false,
  childMode = false,
  narrow = false,
  children,
}: {
  client: SupabaseClient;
  locale: Locale;
  t: Translator;
  signedIn?: boolean;
  childMode?: boolean;
  narrow?: boolean;
  children: ReactNode;
}) {
  const languages = await getActiveLanguages(client, locale);

  return (
    <>
      <a className="ol-skip-link" href="#contenu">
        {t('common.skipToContent')}
      </a>
      <TopBar
        childMode={childMode}
        languages={languages}
        locale={locale}
        signedIn={signedIn}
        t={t}
      />
      <main className={narrow ? 'ol-page ol-page--narrow' : 'ol-page'} id="contenu">
        {children}
      </main>
    </>
  );
}
