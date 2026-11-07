'use server';

import { redirect } from 'next/navigation';
import { authErrorKey } from '@/lib/errors';
import { MFA_PATH, requireStaffPendingMfa } from '@/lib/staff';

/**
 * L'INSCRIPTION ELLE-MÊME N'EST PAS ICI, et c'est une contrainte de GoTrue, pas
 * un choix : la clé secrète d'un facteur n'est renvoyée QU'UNE FOIS, dans la
 * réponse à `enroll()`. Une action serveur se termine par une redirection, donc
 * elle ne peut pas afficher cette réponse — et faire passer la clé par
 * l'adresse l'inscrirait dans l'historique du navigateur et dans les journaux.
 *
 * C'est donc la page `/admin/securite?nouveau=1` qui appelle `enroll()` et
 * rend la clé dans le même souffle. Une page qui écrit est inhabituel ; ici
 * c'est la seule façon de ne pas faire circuler un secret.
 */

/**
 * SECOND FACTEUR DE L'ÉQUIPE.
 *
 * Trois gestes : inscrire un facteur, confirmer son inscription, et se
 * vérifier à chaque connexion. Tous passent par GoTrue, côté serveur, avec la
 * session du membre : la clé secrète du facteur ne traverse donc jamais notre
 * base, et nous ne la stockons nulle part.
 *
 * Pourquoi côté serveur et non dans le navigateur : le reste de
 * l'administration est rendu côté serveur et marche sans JavaScript. Un écran
 * de sécurité qui exigerait JavaScript serait le seul à ne pas marcher sur un
 * vieux téléphone, et ce serait précisément celui qui bloque l'accès.
 */

/**
 * Confirme l'inscription, ou vérifie un facteur déjà inscrit.
 *
 * Le même geste pour les deux : `challengeAndVerify` fait passer la session en
 * `aal2`, et c'est tout ce que la base regarde.
 */
export async function verifyFactorAction(formData: FormData): Promise<void> {
  const factorId = String(formData.get('factor_id') ?? '');
  const code = String(formData.get('code') ?? '').replaceAll(/\s/gu, '');

  if (factorId.length === 0) redirect(`${MFA_PATH}?e=error.generic`);
  if (!/^\d{6}$/u.test(code)) redirect(`${MFA_PATH}?e=admin.mfa.badCode`);

  const { client } = await requireStaffPendingMfa();

  const { error } = await client.auth.mfa.challengeAndVerify({ factorId, code });
  if (error) redirect(`${MFA_PATH}?e=admin.mfa.badCode`);

  redirect('/admin?ok=admin.mfa.verified');
}

/**
 * Retire un facteur vérifié.
 *
 * Exige une session DÉJÀ en aal2 — c'est-à-dire d'avoir présenté le facteur
 * qu'on veut retirer. Sans cela, un mot de passe volé suffirait à désactiver
 * la protection qu'il est censé ne pas pouvoir franchir.
 */
export async function unenrollFactorAction(formData: FormData): Promise<void> {
  const factorId = String(formData.get('factor_id') ?? '');

  const { client, state } = await requireStaffPendingMfa();
  if (state.aal !== 'aal2') redirect(`${MFA_PATH}?e=admin.mfa.needsVerification`);

  const { error } = await client.auth.mfa.unenroll({ factorId });
  if (error) redirect(`${MFA_PATH}?e=${authErrorKey(error)}`);

  redirect(`${MFA_PATH}?ok=admin.mfa.removed`);
}
