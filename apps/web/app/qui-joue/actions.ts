'use server';

import { getServerClient } from '@/lib/supabase';

/**
 * Transmet le fuseau de l'appareil. Rend celui que la base garde, ou `null` si elle n'a
 * pas répondu : ce n'est jamais une raison de montrer une erreur.
 */
export async function rememberTimezoneAction(timezone: string): Promise<string | null> {
  const client = await getServerClient();
  const { data } = await client.rpc('remember_device_timezone', { p_timezone: timezone });
  return data;
}
