'use server';

import { cookies, headers } from 'next/headers';
import { redirect } from 'next/navigation';
import { resolveLocale } from '@over-learn/i18n';
import { getServerClient } from '@/lib/supabase';
import {
  clearActiveChildId,
  getActiveChildId,
  lockParentArea,
  releaseChildLock,
} from '@/lib/session';
import { internalPath } from '@/lib/safe-next';
import { THEME_COOKIE } from '@/lib/cookie-names';
import { resolveTheme } from '@/lib/theme';
import { cookieOptions, LOCALE_COOKIE } from '@/lib/signed-cookie';

/**
 * Actions communes à toute l'application.
 *
 * Elles vivent côté serveur : le navigateur envoie un formulaire, le serveur
 * écrit les cookies et redirige. Aucun état client, donc rien à réhydrater et
 * rien qui casse sans JavaScript.
 */

const ONE_YEAR = 365 * 24 * 60 * 60;

/**
 * Page d'où vient le formulaire, pour y revenir après le changement de langue.
 * On ne garde QUE le chemin : une URL complète venue d'un en-tête serait une
 * redirection ouverte, donc un hameçonnage possible.
 */
async function sameOriginReferer(): Promise<string> {
  const referer = (await headers()).get('referer');
  if (!referer) return '/';
  try {
    const url = new URL(referer);
    // Même règle que partout ailleurs : on ne garde que le chemin, et
    // seulement s'il reste chez nous (lib/safe-next.ts).
    return internalPath(`${url.pathname}${url.search}`, '/');
  } catch {
    return '/';
  }
}

export async function setLocaleAction(formData: FormData): Promise<void> {
  const locale = resolveLocale(formData.get('locale'));

  const store = await cookies();
  // Pas de signature : ce cookie ne décide d'aucun accès, et resolveLocale
  // retombe sur le français devant une valeur inconnue.
  store.set(LOCALE_COOKIE, locale, { ...cookieOptions(ONE_YEAR), httpOnly: false });

  // La langue du compte suit, quand il y a un compte : sinon le réglage serait
  // perdu au prochain appareil.
  const client = await getServerClient();
  const { data } = await client.auth.getUser();
  if (data.user) {
    await client.from('parents').update({ locale }).eq('id', data.user.id);
  }

  redirect(await sameOriginReferer());
}

/**
 * LE THÈME CHOISI — automatique, clair ou sombre.
 *
 * Un cookie, et c'est tout : c'est le serveur qui pose `data-theme` sur
 * `<html>` au rendu suivant (voir `app/layout.tsx`), donc le mode est bon dès
 * le premier pixel. Aucun script, aucun clignotement.
 *
 * Pourquoi un formulaire et non un lien : changer de thème ÉCRIT. Un lien GET
 * qui modifie l'état se ferait précharger par le navigateur, et la préférence
 * changerait sans que personne n'ait cliqué — c'est le même raisonnement que
 * pour la langue.
 *
 * Pas de signature : ce cookie ne décide d'aucun accès, et `resolveTheme`
 * retombe sur « automatique » devant une valeur inconnue. Pas `httpOnly` non
 * plus : il n'y a rien à cacher dans un choix de couleurs.
 *
 * Le thème n'est PAS écrit sur le compte parent. Il décrit l'appareil (un
 * téléphone le soir, un ordinateur de bureau en plein jour), pas la personne —
 * contrairement à la langue, qui suit le compte. Le thème de l'ENFANT, lui,
 * voyage avec ses préférences de lecture : c'est son confort, et il doit le
 * retrouver sur la tablette comme sur l'ordinateur familial.
 */
export async function setThemeAction(formData: FormData): Promise<void> {
  const theme = resolveTheme(formData.get('theme'));

  const store = await cookies();
  store.set(THEME_COOKIE, theme, { ...cookieOptions(ONE_YEAR), httpOnly: false });

  /*
    ET SI C'EST UN ENFANT QUI JOUE, LE CHOIX LE SUIT.

    Le cookie décrit le navigateur ; les préférences de lecture décrivent
    l'enfant. Un enfant qui règle le sombre sur la tablette doit le retrouver
    sur l'ordinateur familial, et son frère garder le clair — c'est la même
    raison qui met déjà l'interligne et la police là-dedans.

    UN SEUL APPEL, ET PLUS DE LECTURE PRÉALABLE (déplacement S1, ADR 0059).
    Cette action faisait « lire, fusionner, réécrire » pour ne pas effacer la
    taille, l'interligne, l'espacement et la police rangés dans le même objet.
    C'était une course : le frère qui changeait son interligne au même moment
    sur un autre appareil perdait son réglage. `set_reading_preferences` ne
    reçoit ici que `p_theme`, et les cinq autres clés restent où elles sont
    parce qu'elles ne sont pas transmises.

    La RLS vérifie la filiation : une écriture sur l'enfant d'un autre compte
    ne touche aucune ligne, et la fonction rend `null`.
  */
  const client = await getServerClient();
  const { data: auth } = await client.auth.getUser();
  if (!auth.user) redirect(await sameOriginReferer());

  const childId = await getActiveChildId(auth.user.id);
  if (childId) {
    const { error } = await client.rpc('set_reading_preferences', {
      p_child_id: childId,
      p_theme: theme,
    });

    // Le cookie est déjà posé : l'écran est au bon thème quoi qu'il arrive.
    // Ce qui peut manquer, c'est la mémoire de l'enfant, et une page qui
    // afficherait une erreur après un simple changement de couleurs serait
    // plus déroutante que le défaut. L'échec reste visible côté serveur.
    if (error) {
      console.error(`Thème de l'enfant non enregistré : ${error.message}`);
    }
  }

  redirect(await sameOriginReferer());
}

export async function signOutAction(): Promise<void> {
  const client = await getServerClient();
  await client.auth.signOut();
  // Les deux cookies applicatifs partent avec la session : laisser le verrou
  // parental ouvert pour le compte suivant serait une faille.
  await lockParentArea();
  await clearActiveChildId();
  await releaseChildLock();
  redirect('/');
}
