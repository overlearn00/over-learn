'use server';

import { redirect } from 'next/navigation';
import { appUrl } from '@/lib/env';
import { authErrorKey } from '@/lib/errors';
import { refused, type FormState } from '@/lib/form-state';
import { getPage } from '@/lib/i18n';
import { internalPath } from '@/lib/safe-next';
import {
  clearActiveChildId,
  engageChildLock,
  lockParentArea,
  releaseChildLock,
  unlockParentArea,
} from '@/lib/session';
import { getServerClient } from '@/lib/supabase';

/**
 * Authentification. Tout passe par Supabase Auth (GoTrue) : on ne stocke
 * jamais un mot de passe, on ne le compare jamais nous-mêmes, et la longueur
 * minimale (dix caractères) est réglée côté serveur d'authentification — pas
 * dans un formulaire, qui ne protège que le navigateur.
 *
 * Les erreurs ne sont jamais affichées telles quelles : on traduit le code
 * renvoyé par GoTrue en clé `ui_strings` (voir lib/errors.ts).
 */

function field(formData: FormData, name: string): string {
  return String(formData.get(name) ?? '').trim();
}

export async function signUpAction(formData: FormData): Promise<void> {
  const email = field(formData, 'email');
  const password = String(formData.get('password') ?? '');

  const client = await getServerClient();
  const { error } = await client.auth.signUp({
    email,
    password,
    options: { emailRedirectTo: `${appUrl()}/auth/callback?next=/apres-connexion` },
  });

  if (error) redirect(`/inscription?e=${authErrorKey(error)}`);

  // Confirmation obligatoire : il n'y a pas de session à ce stade. Si l'adresse
  // appartient déjà à un compte, GoTrue renvoie volontairement la même réponse
  // qu'une inscription réussie — on n'a donc pas à révéler qui est inscrit.
  redirect(`/verifier-courriel?email=${encodeURIComponent(email)}`);
}

/**
 * Connexion.
 *
 * Signature `useActionState` : l'état précédent, puis le formulaire. Un refus
 * ne redirige plus — il RÉPOND, avec le message et l'adresse déjà tapée. Le
 * mot de passe, lui, ne revient jamais : il est retapé, et c'est le seul champ
 * dont c'est vrai (voir lib/form-state.ts).
 *
 * L'ancien chemin renvoyait sur `/connexion?e=clé` et reconstruisait la page :
 * l'adresse était perdue à chaque faute de frappe sur le mot de passe.
 */
export async function signInAction(previous: FormState, formData: FormData): Promise<FormState> {
  const email = field(formData, 'email');
  const password = String(formData.get('password') ?? '');
  // Destination demandée (reconnexion avant une action sensible), ramenée à un
  // chemin de notre propre site : voir lib/safe-next.ts.
  const next = internalPath(formData.get('next'), '/apres-connexion');

  const client = await getServerClient();
  const { data, error } = await client.auth.signInWithPassword({ email, password });

  if (error || !data.user) {
    // Le message est résolu ICI, côté serveur, par le même corpus `ui_strings`
    // que le reste de l'écran.
    const { t } = await getPage(client);
    return refused(previous, t(authErrorKey(error)), { email });
  }

  // Le mot de passe est une preuve PLUS FORTE que le code parental : exiger le
  // code juste après l'avoir saisi n'ajouterait aucune sécurité, seulement de
  // la friction. L'espace parent est donc ouvert pour trente minutes.
  await unlockParentArea(data.user.id);
  // Le mot de passe vaut mieux que le code : le marqueur « mode enfant
  // engagé » tombe avec lui.
  await releaseChildLock();
  // Un nouveau compte connecté ne doit pas hériter du profil enfant choisi par
  // le compte précédent sur le même appareil.
  await clearActiveChildId();

  redirect(next);
}

export async function requestPasswordResetAction(formData: FormData): Promise<void> {
  const email = field(formData, 'email');

  const client = await getServerClient();
  await client.auth.resetPasswordForEmail(email, {
    redirectTo: `${appUrl()}/auth/callback?next=/nouveau-mot-de-passe`,
  });

  // Réponse volontairement identique, que le compte existe ou non : sinon ce
  // formulaire devient un moyen de savoir qui est inscrit.
  redirect('/mot-de-passe-oublie?ok=auth.reset.request.sent');
}

export async function updatePasswordAction(formData: FormData): Promise<void> {
  const password = String(formData.get('password') ?? '');
  const confirmation = String(formData.get('password_confirmation') ?? '');

  if (password !== confirmation) {
    redirect('/nouveau-mot-de-passe?e=onboarding.pin.mismatch');
  }

  const client = await getServerClient();
  const { data, error } = await client.auth.updateUser({ password });

  if (error || !data.user) redirect(`/nouveau-mot-de-passe?e=${authErrorKey(error)}`);

  await unlockParentArea(data.user.id);
  await releaseChildLock();
  redirect('/apres-connexion?ok=auth.reset.update.done');
}

/**
 * Changement de mot de passe depuis les réglages. Supabase exige une connexion
 * récente (`secure_password_change`), ce qui est exactement ce qu'on veut : un
 * enfant qui a la session en main ne doit pas pouvoir changer le mot de passe.
 */
export async function changePasswordAction(formData: FormData): Promise<void> {
  const password = String(formData.get('password') ?? '');
  const confirmation = String(formData.get('password_confirmation') ?? '');

  if (password !== confirmation) {
    redirect('/espace-parent/reglages?e=onboarding.pin.mismatch');
  }

  const client = await getServerClient();
  const { error } = await client.auth.updateUser({ password });

  if (error) redirect(`/espace-parent/reglages?e=${authErrorKey(error)}`);

  redirect('/espace-parent/reglages?ok=settings.password.done');
}

/**
 * Sortie du mode enfant : on referme le verrou et on redemande le code.
 *
 * Le marqueur « mode enfant engagé » est REPOSÉ ici, pas retiré : sortir du
 * mode enfant, c'est demander le code, pas l'avoir donné. Il l'est déjà depuis
 * l'entrée ; le reposer couvre une session ouverte avant que ce marqueur
 * existe, qui n'en porterait aucun.
 */
export async function leaveChildModeAction(): Promise<void> {
  await lockParentArea();

  const client = await getServerClient();
  const { data } = await client.auth.getUser();
  if (data.user) await engageChildLock(data.user.id);

  redirect('/espace-parent/verrou?next=/espace-parent');
}
