import type { ReactNode } from 'react';
import Link from 'next/link';
import type { SupabaseClient } from '@over-learn/db';
import type { Locale, Translator } from '@over-learn/i18n';
import { signOutAction } from '@/app/actions';
import { Logo } from '@/components/logo';
import { LanguageSelect } from '@/components/language-select';
import { SiteNav } from '@/components/site-nav';
import { ThemeSelect } from '@/components/theme-select';
import { getActiveLanguages } from '@/lib/i18n';
import { readThemeCookie } from '@/lib/theme-cookie';
import type { SiteSettings } from '@/lib/site';

/**
 * COQUILLE DU SITE PUBLIC.
 *
 * Elle n'est PAS la coquille de l'application. Un visiteur n'a pas de compte,
 * donc ni menu de compte ni colonne latérale : une barre de navigation, le
 * contenu, un pied de page indigo. C'est le seul endroit du produit où l'on
 * s'adresse à quelqu'un qui ne sait pas encore ce qu'il regarde.
 *
 * UN SEUL BOUTON CORAIL PAR ÉCRAN, règle de la charte. Ici c'est l'appel à
 * l'action de la barre — « Créer un compte » quand l'inscription est ouverte,
 * « Essayer la démo » sinon. Tous les autres boutons de la page sont au
 * contour, y compris ceux du bandeau : deux corails sur un écran, c'est aucun
 * corail.
 *
 * Le choix entre les deux appels vient d'un RÉGLAGE, pas du code : tant que
 * l'inscription publique est fermée, la démonstration est la porte d'entrée.
 *
 * DEUX ÉTATS, pas un. Un parent déjà connecté revient sur l'accueil — pour
 * relire les tarifs, pour montrer le produit à quelqu'un. Lui proposer
 * « Connexion » le renvoie à un écran qui le redirigera aussitôt. La barre dit
 * donc, dans ce cas, les deux seules choses utiles : entrer dans son espace, ou
 * sortir. L'état vient de la PAGE (`signedIn`) et non d'un appel à Supabase
 * depuis la coquille : `auth.getUser()` est un aller-retour validé par le
 * serveur d'authentification, et la page vient de le faire.
 */
export async function SiteShell({
  client,
  locale,
  t,
  settings,
  signedIn,
  children,
}: {
  client: SupabaseClient;
  locale: Locale;
  t: Translator;
  settings: SiteSettings;
  /** La page a déjà lu la session : elle le dit, la coquille ne redemande pas. */
  signedIn: boolean;
  children: ReactNode;
}) {
  const languages = await getActiveLanguages(client, locale);
  const theme = await readThemeCookie();

  return (
    <div className="ol-site">
      <a className="ol-skip-link" href="#contenu">
        {t('common.skipToContent')}
      </a>

      <header className="ol-site-header">
        <div className="ol-site-header__inner ol-container">
          <Link href="/">
            <Logo name={t('app.name')} />
          </Link>

          {/* Sous 768 px, tout ce qui suit se replie derrière un bouton.
              Au-dessus, c'est une barre ordinaire — même balisage, c'est le
              CSS qui change, donc il n'y a pas deux navigations à tenir. */}
          <SiteNav label={t('site.nav.label')}>
            <nav aria-label={t('site.nav.label')} className="ol-site-nav">
              <Link className="ol-site-nav__link" href="/#comment">
                {t('site.nav.how')}
              </Link>
              <Link className="ol-site-nav__link" href="/#parents">
                {t('site.nav.parents')}
              </Link>
              <Link className="ol-site-nav__link" href="/etablissements">
                {t('site.nav.schools')}
              </Link>
              <Link className="ol-site-nav__link" href="/#tarifs">
                {t('site.nav.pricing')}
              </Link>
            </nav>

            <div className="ol-site-header__end">
              {languages.length > 1 ? (
                <LanguageSelect
                  label={t('common.language')}
                  languages={languages}
                  locale={locale}
                  submitLabel={t('common.save')}
                />
              ) : null}

              {/* LE THÈME, à côté de la langue. Les deux sont des réglages
                  d'affichage, et le visiteur qui veut lire en clair sur un
                  téléphone réglé en sombre ne doit pas avoir à ouvrir les
                  réglages de son système pour y arriver. */}
              <ThemeSelect
                label={t('theme.title')}
                labels={{
                  auto: t('theme.auto'),
                  light: t('theme.light'),
                  dark: t('theme.dark'),
                }}
                submitLabel={t('common.save')}
                theme={theme}
              />

              {signedIn ? (
                <>
                  <Link className="ol-site-nav__link" href="/espace-parent">
                    {t('nav.parentArea')}
                  </Link>

                  {/* Se déconnecter EFFACE des cookies : c'est une écriture,
                      donc un formulaire et un bouton, pas un lien. Même motif
                      que le menu du compte de l'application — qui marche sans
                      une ligne de JavaScript. Au contour, jamais en corail :
                      l'unique aplat corail de la page est celui du bandeau. */}
                  <form action={signOutAction} className="ol-site-header__action">
                    <button className="ol-button" type="submit">
                      {t('common.signOut')}
                    </button>
                  </form>
                </>
              ) : (
                <Link className="ol-site-nav__link" href="/connexion">
                  {t('site.nav.signIn')}
                </Link>
              )}

              {/* AU CONTOUR, et non en corail. Le corail de l'écran est celui
                  du bandeau — l'appel à l'action principal de la page. Deux
                  aplats corail et aucun ne dit plus « c'est par là ». */}
              {settings.signUpOpen ? (
                <Link className="ol-button" href="/inscription">
                  {t('welcome.cta.signUp')}
                </Link>
              ) : (
                <Link className="ol-button" href="/demo">
                  {t('site.cta.demo')}
                </Link>
              )}
            </div>
          </SiteNav>
        </div>
      </header>

      <main id="contenu">{children}</main>

      <footer aria-label={t('site.footer.label')} className="ol-site-footer">
        <div className="ol-container ol-site-footer__inner">
          {/* LE SYMBOLE N'EST PAS RÉPÉTÉ ICI. Le verrou complet est en haut de
              la même page ; le remontrer en bas ne renforce rien — c'est la
              même chose dite deux fois, à deux écrans de distance. Le pied de
              page garde donc le logotype seul. Cet emploi de `symbol={false}`
              est déclaré, avec sa raison, dans `scripts/check-logo-accent.mjs`
              — sinon le lot suivant le lirait comme un oubli. */}
          <p className="ol-stack ol-stack--pair">
            <Logo name={t('app.name')} surface="inverse" symbol={false} />
            <span>{t('site.footer.tagline')}</span>
          </p>

          <p className="ol-site-footer__links">
            <Link href="/mentions/cgu">{t('legal.terms.link')}</Link>
            <Link href="/mentions/confidentialite">{t('legal.privacy.link')}</Link>
            <Link href="/suppression-compte">{t('deletion.page.link')}</Link>
            {settings.supportEmail === '' ? null : (
              <a href={`mailto:${settings.supportEmail}`}>{t('site.footer.contact')}</a>
            )}
            <Link href="/etablissements">{t('site.nav.schools')}</Link>
          </p>
        </div>
      </footer>
    </div>
  );
}
