import 'server-only';
import { createHash } from 'node:crypto';

/**
 * LE TEXTE LÉGAL OUVERT EST-IL ENCORE CELUI QUI EST ENREGISTRÉ ?
 *
 * Publier envoie la version ENREGISTRÉE, et c'est irréversible. L'empreinte de
 * ce que la page montrait permet de refuser deux méprises : un texte tapé et pas
 * enregistré, et une version changée ailleurs depuis l'ouverture.
 */
export interface LegalText {
  title: string;
  body: string;
}

/** Un formulaire envoie ses fins de ligne en CRLF : ce n'est pas une modification. */
const plain = (text: string): string => text.replace(/\r\n?/gu, '\n').trim();

export function legalFingerprint({ title, body }: LegalText): string {
  return createHash('sha256')
    .update(JSON.stringify([plain(title), plain(body)]))
    .digest('hex');
}

/** Le motif de ne pas publier, ou `null`. `opened` : l'empreinte posée dans la page. */
export function legalPublishRefusal(
  typed: LegalText,
  opened: string,
  saved: LegalText,
): 'admin.legal.publish.unsaved' | 'admin.legal.publish.changed' | null {
  if (legalFingerprint(typed) !== opened) return 'admin.legal.publish.unsaved';
  if (legalFingerprint(saved) !== opened) return 'admin.legal.publish.changed';
  return null;
}
