'use server';

import { redirect } from 'next/navigation';
import { rpcErrorKey } from '@/lib/errors';
import { internalPath } from '@/lib/safe-next';
import {
  isParentUnlocked,
  releaseChildLock,
  requireOnboardedParent,
  requireParentWithPin,
  requireUnlockedParent,
  unlockParentArea,
} from '@/lib/session';

/**
 * Code parental : vérifier, changer, réinitialiser.
 *
 * Tout est en base, et pour de bonnes raisons :
 *  - `verify_parent_pin` compare un haché et COMPTE les échecs. Cinq erreurs
 *    verrouillent quinze minutes. Un compteur côté navigateur se remettrait à
 *    zéro en rechargeant la page.
 *
 *    Elle rend un STATUT — `ok`, `wrong`, `locked` — et non une exception,
 *    parce qu'une exception annulerait la transaction, donc l'échec qu'elle
 *    vient d'écrire. `locked` est renvoyé par l'essai QUI verrouille : c'est
 *    lui qui doit le dire, pas le suivant (recette du 11 novembre 2026,
 *    n° 22). OL001 n'arrive que si le verrou était DÉJÀ actif.
 *  - `set_parent_pin` exige le code actuel.
 *  - `reset_parent_pin` exige une connexion de moins de cinq minutes (OL004),
 *    donc le mot de passe du compte : la seule chose qu'un enfant n'a pas.
 *
 * Le code lui-même ne transite jamais ailleurs que vers ces fonctions, et
 * n'est jamais écrit dans un cookie, un journal ou une URL.
 */

const PIN_PATTERN = /^[0-9]{4,6}$/;

function safeNext(value: FormDataEntryValue | null): string {
  return internalPath(value, '/espace-parent');
}

export async function verifyPinAction(formData: FormData): Promise<void> {
  const pin = String(formData.get('pin') ?? '');
  const next = safeNext(formData.get('next'));
  const gate = `/espace-parent/verrou?next=${encodeURIComponent(next)}`;

  const { client, userId } = await requireParentWithPin();
  const { data, error } = await client.rpc('verify_parent_pin', { p_pin: pin });

  // OL001 arrive ici : le verrou était déjà actif avant cet essai.
  if (error) redirect(`${gate}&e=${rpcErrorKey(error)}`);
  // Et voici l'essai qui vient de le poser : même message que OL001, parce
  // que c'est la même situation vue une tentative plus tôt.
  if (data === 'locked') redirect(`${gate}&e=error.OL001`);
  if (data !== 'ok') redirect(`${gate}&e=pin.gate.wrong`);

  await unlockParentArea(userId);
  // Un adulte est revenu devant l'écran : le marqueur « mode enfant engagé »
  // tombe, et l'administration se rouvre — durablement, pas pour trente
  // minutes (audit de la PR 18, point 4).
  await releaseChildLock();
  redirect(next);
}

export async function changePinAction(formData: FormData): Promise<void> {
  const currentPin = String(formData.get('current_pin') ?? '');
  const pin = String(formData.get('pin') ?? '');
  const confirmation = String(formData.get('pin_confirmation') ?? '');

  if (!PIN_PATTERN.test(pin)) redirect('/espace-parent/code?e=onboarding.pin.format');
  if (pin !== confirmation) redirect('/espace-parent/code?e=onboarding.pin.mismatch');

  const { client, userId } = await requireUnlockedParent('/espace-parent/code');
  const { data, error } = await client.rpc('set_parent_pin', {
    p_new_pin: pin,
    p_current_pin: currentPin,
  });

  if (error) redirect(`/espace-parent/code?e=${rpcErrorKey(error)}`);
  // La fonction rend un statut au lieu de lever une exception : une exception
  // annulerait la transaction, donc l'échec qu'elle vient d'enregistrer.
  // Se tromper cinq fois de code ACTUEL verrouille aussi, et le dit aussi.
  if (data === 'locked') redirect('/espace-parent/code?e=error.OL001');
  if (data !== 'ok') redirect('/espace-parent/code?e=pin.gate.wrong');

  await unlockParentArea(userId);
  await releaseChildLock();
  redirect('/espace-parent/reglages?ok=pin.change.done');
}

/**
 * Code oublié. Aucun mot de passe n'est comparé ici : la base regarde l'âge de
 * la connexion dans le jeton signé. Si elle a plus de cinq minutes, elle lève
 * OL004 et l'écran invite à se reconnecter.
 *
 * Une connexion récente ne suffit pas si l'appareil est passé entre-temps à un
 * enfant. Se connecter ouvre l'espace parent ; entrer en mode enfant le
 * referme. On demande donc qu'il soit encore ouvert, et le refus propose la
 * même sortie que la base : se reconnecter.
 */
export async function resetPinAction(formData: FormData): Promise<void> {
  const pin = String(formData.get('pin') ?? '');
  const confirmation = String(formData.get('pin_confirmation') ?? '');

  if (!PIN_PATTERN.test(pin)) redirect('/espace-parent/code/oublie?e=onboarding.pin.format');
  if (pin !== confirmation) redirect('/espace-parent/code/oublie?e=onboarding.pin.mismatch');

  const { client, userId } = await requireOnboardedParent();
  if (!(await isParentUnlocked(userId))) redirect('/espace-parent/code/oublie?e=error.OL004');

  const { data, error } = await client.rpc('reset_parent_pin', { p_new_pin: pin });

  if (error) redirect(`/espace-parent/code/oublie?e=${rpcErrorKey(error)}`);
  if (data !== 'ok') redirect('/espace-parent/code/oublie?e=error.generic');

  await unlockParentArea(userId);
  await releaseChildLock();
  redirect('/espace-parent/reglages?ok=pin.reset.done');
}
