'use server';

import { redirect } from 'next/navigation';
import { appUrl } from '@/lib/env';
import { authErrorKey } from '@/lib/errors';
import { clearActiveChildId, lockParentArea, unlockParentArea } from '@/lib/session';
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

export async function signInAction(formData: FormData): Promise<void> {
  const email = field(formData, 'email');
  const password = String(formData.get('password') ?? '');
  // Destination demandée (reconnexion avant une action sensible). Chemin
  // interne uniquement : une URL complète ferait une redirection ouverte.
  const requested = String(formData.get('next') ?? '');
  const next =
    requested.startsWith('/') && !requested.startsWith('//') ? requested : '/apres-connexion';

  const client = await getServerClient();
  const { data, error } = await client.auth.signInWithPassword({ email, password });

  if (error || !data.user) redirect(`/connexion?e=${authErrorKey(error)}`);

  // Le mot de passe est une preuve PLUS FORTE que le code parental : exiger le
  // code juste après l'avoir saisi n'ajouterait aucune sécurité, seulement de
  // la friction. L'espace parent est donc ouvert pour trente minutes.
  await unlockParentArea(data.user.id);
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

/** Sortie du mode enfant : on referme le verrou et on redemande le code. */
export async function leaveChildModeAction(): Promise<void> {
  await lockParentArea();
  redirect('/espace-parent/verrou?next=/espace-parent');
}
