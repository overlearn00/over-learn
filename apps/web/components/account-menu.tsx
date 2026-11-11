import Link from 'next/link';
import type { Translator } from '@over-learn/i18n';
import { Icon } from '@/components/icon';
import { signOutAction } from '@/app/actions';

/**
 * MENU DU COMPTE.
 *
 * Un `<details>`, pas un menu piloté par du JavaScript. Trois raisons, dans
 * l'ordre d'importance :
 *
 *  1. il s'ouvre et se ferme au clavier sans une ligne de script ;
 *  2. le lecteur d'écran l'annonce comme un groupe dépliable, avec son état ;
 *  3. il marche sans JavaScript, comme le reste de l'application.
 *
 * Le libellé du déclencheur est le nom affiché du compte, à défaut son adresse.
 * Ce sont des DONNÉES, pas un texte d'interface : rien à traduire, donc rien à
 * mettre dans `ui_strings`. Quand ni l'un ni l'autre n'est connu (une session
 * qui n'a pas encore chargé son état), on retombe sur « Espace parent », qui
 * est une clé.
 *
 * Ce menu ne s'affiche jamais en mode enfant : l'enfant ne doit pas pouvoir
 * déconnecter son parent. La sortie du mode enfant passe par le code parental.
 */
export function AccountMenu({
  locked = false,
  t,
  name,
  staffRole,
}: {
  t: Translator;
  name?: string | null | undefined;
  staffRole?: string | null | undefined;
  /**
   * Écran de verrou : le menu ne propose plus aucune zone.
   *
   * Relevé à la recette du 11 novembre — l'écran du code parental gardait
   * « Espace parent », « Réglages » et l'administration dans sa barre, alors
   * qu'ils ramènent tous au verrou. Proposer une porte fermée n'aide personne.
   * La déconnexion, elle, reste : c'est la seule sortie honnête.
   */
  locked?: boolean;
}) {
  return (
    <details className="ol-menu">
      <summary>
        <Icon name="account" />
        {name ?? t('nav.parentArea')}
        <Icon name="expand" />
      </summary>

      <div className="ol-menu__panel">
        {locked ? null : (
          <>
            <Link className="ol-menu__item" href="/espace-parent">
              <Icon name="dashboard" />
              {t('nav.parentArea')}
            </Link>

            <Link className="ol-menu__item" href="/espace-parent/reglages">
              <Icon name="settings" />
              {t('settings.title')}
            </Link>

            {/* L'entrée vers l'administration n'apparaît que pour un compte qui a un
            rôle. Ce n'est pas la barrière — `is_staff()` en base l'est, et elle
            exige en plus le second facteur — mais afficher un lien que la base
            refusera n'apprendrait rien d'utile à personne. */}
            {staffRole ? (
              <Link className="ol-menu__item" href="/admin">
                <Icon name="security" />
                {t('admin.title')}
              </Link>
            ) : null}
          </>
        )}

        <form action={signOutAction}>
          <button className="ol-menu__item" type="submit">
            <Icon name="signOut" />
            {t('common.signOut')}
          </button>
        </form>
      </div>
    </details>
  );
}
