'use server';

import { cookies, headers } from 'next/headers';
import { redirect } from 'next/navigation';
import { resolveLocale } from '@over-learn/i18n';
import { getServerClient } from '@/lib/supabase';
import { clearActiveChildId, lockParentArea, releaseChildLock } from '@/lib/session';
import { internalPath } from '@/lib/safe-next';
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
