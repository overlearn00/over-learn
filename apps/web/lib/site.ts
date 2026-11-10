import type { SupabaseClient } from '@over-learn/db';
import { getAppSettingBool, getAppSettingInt } from '@/lib/reference';

/**
 * LES RÉGLAGES DU SITE PUBLIC.
 *
 * Quatre valeurs, toutes lues en base, toutes modifiables depuis
 * `/admin/reglages` : l'inscription est-elle ouverte, la démonstration
 * est-elle ouverte, et quel tarif annonce-t-on.
 *
 * ATTENTION à ce que `signUpOpen` n'est PAS : une barrière. Cacher le bouton
 * « Créer un compte » n'empêche personne d'appeler l'API d'authentification.
 * La vraie fermeture est l'interrupteur du tableau de bord Supabase, et les
 * deux se posent ensemble (`docs/environnements.md`). Ce réglage-ci décide de
 * ce que le site RACONTE, pas de ce que la base ACCEPTE.
 *
 * Les replis sont les valeurs de la migration : un projet dont la table de
 * réglages aurait été vidée se retrouve fermé, pas ouvert.
 */
export interface SiteSettings {
  signUpOpen: boolean;
  demoOpen: boolean;
  priceCents: number;
  currency: string;
}

const DEFAULT_CURRENCY = 'EUR';

async function settingText(client: SupabaseClient, key: string, fallback: string): Promise<string> {
  const { data } = await client.from('app_settings').select('value').eq('key', key).maybeSingle();
  return typeof data?.value === 'string' && data.value.length > 0 ? data.value : fallback;
}

export async function getSiteSettings(client: SupabaseClient): Promise<SiteSettings> {
  const [signUpOpen, demoOpen, priceCents, currency] = await Promise.all([
    getAppSettingBool(client, 'public_signup_open', false),
    getAppSettingBool(client, 'demo_mode_enabled', true),
    getAppSettingInt(client, 'public_price_month_cents', 990),
    settingText(client, 'public_price_currency', DEFAULT_CURRENCY),
  ]);

  return { signUpOpen, demoOpen, priceCents, currency };
}
