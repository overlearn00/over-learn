'use server';

import { redirect } from 'next/navigation';
import type { SupabaseClient } from '@over-learn/db';
import { appUrl } from '@/lib/env';
import { authErrorKey } from '@/lib/errors';
import { refused, type FormState } from '@/lib/form-state';
import { getPage } from '@/lib/i18n';
import { internalPath } from '@/lib/safe-next';
import {
  clearActiveChildId,
  consumePasswordLink,
  engageChildLock,
  lockParentArea,
  owesSecondFactor,
  releaseChildLock,
  requirePasswordLink,
  requireUnlockedParent,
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

/**
 * Second facteur présenté avant de choisir un nouveau mot de passe. Même preuve
 * de lien que l'écran suivant : la page et l'action se vérifient séparément.
 */
export async function verifySecondFactorAction(formData: FormData): Promise<void> {
  const { client } = await requirePasswordLink();
  await presentSecondFactor(client, formData, '/nouveau-mot-de-passe');
}

/** Le même geste depuis les réglages, derrière le code parental. */
export async function verifySettingsSecondFactorAction(formData: FormData): Promise<void> {
  const { client } = await requireUnlockedParent('/espace-parent/reglages');
  await presentSecondFactor(client, formData, '/espace-parent/reglages');
}

async function presentSecondFactor(
  client: SupabaseClient,
  formData: FormData,
  screen: string,
): Promise<never> {
  const factorId = field(formData, 'factor_id');
  const code = field(formData, 'code').replaceAll(/\s/gu, '');
  if (!factorId || !/^\d{6}$/u.test(code)) redirect(`${screen}?e=admin.mfa.badCode`);

  const { error } = await client.auth.mfa.challengeAndVerify({ factorId, code });
  redirect(error ? `${screen}?e=admin.mfa.badCode` : screen);
}

/**
 * Mot de passe choisi après un lien reçu par courriel. La page a déjà demandé
 * la preuve de ce lien ; l'action la redemande, parce qu'elle s'appelle sans
 * passer par la page. La preuve ne sert qu'une fois : un mot de passe refusé
 * par GoTrue la laisse en place, un mot de passe accepté l'efface.
 */
export async function updatePasswordAction(formData: FormData): Promise<void> {
  const { client, state } = await requirePasswordLink();
  if (owesSecondFactor(state)) redirect('/nouveau-mot-de-passe');

  const password = String(formData.get('password') ?? '');
  const confirmation = String(formData.get('password_confirmation') ?? '');

  if (password !== confirmation) {
    redirect('/nouveau-mot-de-passe?e=onboarding.pin.mismatch');
  }

  const { data, error } = await client.auth.updateUser({ password });

  if (error || !data.user) redirect(`/nouveau-mot-de-passe?e=${authErrorKey(error)}`);

  await consumePasswordLink();
  await unlockParentArea(data.user.id);
  await releaseChildLock();
  redirect('/apres-connexion?ok=auth.reset.update.done');
}

/**
 * Changement de mot de passe depuis les réglages.
 *
 * CE QUI GARDE CE GESTE EST LE CODE PARENTAL, vérifié ici et pas seulement par
 * l'adresse de la page. `secure_password_change`, côté Supabase, répond à une
 * autre question : il porte sur l'âge de la session (vingt-quatre heures), pas
 * sur la personne qui est devant l'écran.
 */
export async function changePasswordAction(formData: FormData): Promise<void> {
  const { client, state } = await requireUnlockedParent('/espace-parent/reglages');
  if (owesSecondFactor(state)) redirect('/espace-parent/reglages');

  const password = String(formData.get('password') ?? '');
  const confirmation = String(formData.get('password_confirmation') ?? '');

  if (password !== confirmation) {
    redirect('/espace-parent/reglages?e=onboarding.pin.mismatch');
  }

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
