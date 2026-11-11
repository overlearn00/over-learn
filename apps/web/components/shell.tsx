import type { ReactNode } from 'react';
import type { SupabaseClient } from '@over-learn/db';
import type { Locale, Translator } from '@over-learn/i18n';
import { getActiveLanguages } from '@/lib/i18n';
import { TopBar } from '@/components/top-bar';

/**
 * Enveloppe commune : barre du haut, lien d'évitement, zone de contenu, et —
 * au design v2 — une colonne latérale optionnelle.
 *
 * Chaque page l'appelle elle-même plutôt que de l'hériter d'un layout, parce
 * que le mode enfant doit pouvoir retirer le bouton de déconnexion, et qu'un
 * layout Next ne connaît pas la page qu'il enveloppe.
 *
 * `sidebar` est rendue AVANT le contenu dans le document. Sur un grand écran,
 * l'ordre de tabulation suit donc l'ordre visuel (navigation à gauche, contenu
 * à droite) ; sur un écran étroit, la navigation est une bande qui défile en
 * haut du contenu, ce qui est aussi l'ordre du document. Le lien d'évitement
 * reste là pour aller droit au contenu dans les deux cas.
 */
export async function Shell({
  client,
  locale,
  t,
  signedIn = false,
  childMode = false,
  locked = false,
  narrow = false,
  accountName,
  staffRole,
  status,
  sidebar,
  brandPanel,
  children,
}: {
  client: SupabaseClient;
  locale: Locale;
  t: Translator;
  signedIn?: boolean;
  childMode?: boolean;
  /** Écran de verrou : la barre ne propose plus aucune zone fermée. */
  locked?: boolean;
  narrow?: boolean;
  /** Nom affiché du compte, à défaut son adresse : le menu du compte s'en sert. */
  accountName?: string | null | undefined;
  staffRole?: string | null | undefined;
  /** Information d'état posée dans la barre du haut (rôle, second facteur). */
  status?: ReactNode | undefined;
  sidebar?: ReactNode | undefined;
  /**
   * Panneau de marque posé À CÔTÉ du formulaire, sur les écrans de connexion.
   *
   * Un formulaire de six champs centré sur 1 440 px laisse deux tiers de
   * l'écran vides, et le vide n'inspire pas confiance au moment précis où l'on
   * demande une adresse électronique. Sous 1 024 px, le panneau disparaît : il
   * pousserait le formulaire sous la ligne de flottaison.
   */
  brandPanel?: ReactNode | undefined;
  children: ReactNode;
}) {
  const languages = await getActiveLanguages(client, locale);
  const main = (
    <main className={narrow ? 'ol-page ol-page--narrow' : 'ol-page'} id="contenu">
      {children}
    </main>
  );

  return (
    <>
      <a className="ol-skip-link" href="#contenu">
        {t('common.skipToContent')}
      </a>
      <TopBar
        accountName={accountName}
        childMode={childMode}
        languages={languages}
        locale={locale}
        locked={locked}
        signedIn={signedIn}
        staffRole={staffRole}
        status={status}
        t={t}
      />
      {sidebar ? (
        <div className="ol-app">
          {sidebar}
          {main}
        </div>
      ) : brandPanel ? (
        <div className="ol-auth">
          {brandPanel}
          {main}
        </div>
      ) : (
        main
      )}
    </>
  );
}
