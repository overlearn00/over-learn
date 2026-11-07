'use server';

import { revalidatePath } from 'next/cache';
import { cookies } from 'next/headers';
import { DESIGN_THEME_COOKIE, isDesignThemeKey } from '@/lib/design-theme';
import { devThemesEnabled, isProduction } from '@/lib/env';

/**
 * Pose le thème choisi dans un cookie. Rien d'autre.
 *
 * Refus silencieux si le drapeau de chantier est fermé ou si la valeur n'est
 * pas l'un des trois thèmes : une action serveur reste joignable même quand sa
 * page ne s'affiche pas, donc elle revérifie sa propre porte.
 */
export async function chooseDesignThemeAction(formData: FormData): Promise<void> {
  if (!devThemesEnabled()) return;

  const key = formData.get('theme');
  if (typeof key !== 'string' || !isDesignThemeKey(key)) return;

  const store = await cookies();
  store.set(DESIGN_THEME_COOKIE, key, {
    httpOnly: false,
    sameSite: 'lax',
    secure: isProduction(),
    path: '/',
  });

  // La mise en page racine lit ce cookie : sans revalidation, l'attribut de
  // <html> resterait celui du rendu précédent.
  revalidatePath('/', 'layout');
}
