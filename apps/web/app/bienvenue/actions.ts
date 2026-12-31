'use server';

import { redirect } from 'next/navigation';
import { rpcErrorKey } from '@/lib/errors';
import { requireConsentingParent, requireParent, unlockParentArea } from '@/lib/session';

/**
 * Mise en route : consentement, puis code parental.
 *
 * Les deux écritures passent par des fonctions de la base. Ce fichier ne
 * décide rien : il transmet, et traduit un éventuel code d'erreur en clé de
 * texte. La règle (version obsolète refusée, format du code, verrouillage)
 * vit dans Postgres, donc s'appliquera identiquement sur iOS et Android.
 */

const PIN_PATTERN = /^[0-9]{4,6}$/;

export async function recordConsentAction(formData: FormData): Promise<void> {
  const acceptsTerms = formData.get('terms') === '1';
  const acceptsPrivacy = formData.get('privacy') === '1';
  const termsVersion = String(formData.get('terms_version') ?? '');
  const privacyVersion = String(formData.get('privacy_version') ?? '');

  if (!acceptsTerms || !acceptsPrivacy) {
    redirect('/bienvenue?e=consent.error.notAccepted');
  }

  const { client } = await requireConsentingParent();
  const { error } = await client.rpc('record_consent', {
    p_terms_version: termsVersion,
    p_privacy_version: privacyVersion,
  });

  if (error) redirect(`/bienvenue?e=${rpcErrorKey(error)}`);

  redirect('/bienvenue/code');
}

export async function createPinAction(formData: FormData): Promise<void> {
  const pin = String(formData.get('pin') ?? '');
  const confirmation = String(formData.get('pin_confirmation') ?? '');

  // Deux vérifications côté serveur avant l'appel : le format, que la base
  // refuserait de toute façon, et l'égalité des deux saisies, qu'elle ne peut
  // pas connaître. Aucune des deux n'est une règle métier, seulement de la
  // saisie — c'est pourquoi elles peuvent vivre ici.
  if (!PIN_PATTERN.test(pin)) {
    redirect('/bienvenue/code?e=onboarding.pin.format');
  }
  if (pin !== confirmation) {
    redirect('/bienvenue/code?e=onboarding.pin.mismatch');
  }

  const { client, userId } = await requireParent();
  const { data, error } = await client.rpc('set_parent_pin', { p_new_pin: pin });

  if (error) redirect(`/bienvenue/code?e=${rpcErrorKey(error)}`);
  if (data !== 'ok') redirect('/bienvenue/code?e=pin.gate.wrong');

  // Le code vient d'être choisi par la personne qui tient le compte : l'espace
  // parent n'a pas à le redemander dans la seconde.
  await unlockParentArea(userId);

  redirect('/bienvenue/enfant');
}
