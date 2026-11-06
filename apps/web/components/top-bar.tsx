import Link from 'next/link';
import type { Translator } from '@over-learn/i18n';
import { setLocaleAction, signOutAction } from '@/app/actions';

/**
 * Barre du haut : le nom du produit, le choix de langue, la sortie.
 *
 * Le sélecteur de langue est un formulaire et non un lien : changer de langue
 * écrit un cookie (et la préférence du compte), ce qui est une écriture, donc
 * un POST. Un lien GET qui modifie l'état est aussi une mauvaise idée côté
 * navigateur (préchargement) que côté accessibilité.
 */
export function TopBar({
  t,
  languages,
  locale,
  signedIn,
  childMode,
}: {
  t: Translator;
  languages: { code: string; label: string }[];
  locale: string;
  signedIn: boolean;
  childMode?: boolean;
}) {
  return (
    <header className="ol-topbar">
      <Link href={signedIn ? '/espace-parent' : '/'}>{t('app.name')}</Link>

      <div className="ol-row">
        {languages.length > 1 ? (
          <form action={setLocaleAction} className="ol-row">
            <label className="ol-muted" htmlFor="locale">
              {t('common.language')}
            </label>
            <select className="ol-input" defaultValue={locale} id="locale" name="locale">
              {languages.map((language) => (
                <option key={language.code} value={language.code}>
                  {language.label}
                </option>
              ))}
            </select>
            <button className="ol-button" type="submit">
              {t('common.save')}
            </button>
          </form>
        ) : null}

        {/* En mode enfant, aucun bouton de déconnexion : la sortie passe par le
            code parental, sinon l'enfant déconnecterait son parent. */}
        {signedIn && !childMode ? (
          <form action={signOutAction}>
            <button className="ol-button" type="submit">
              {t('common.signOut')}
            </button>
          </form>
        ) : null}
      </div>
    </header>
  );
}
