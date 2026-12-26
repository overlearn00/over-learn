import type { SupabaseClient } from '@over-learn/db';
import { publicEnv } from '@/lib/env';
import { getAppSettingBool, getAppSettingText } from '@/lib/reference';

/**
 * LES RÉGLAGES DU SITE PUBLIC.
 *
 * Trois valeurs lues en base et modifiables depuis `/admin/reglages` —
 * l'inscription est-elle ouverte, la démonstration est-elle ouverte, et à
 * quelle adresse nous écrire — plus une quatrième, qui ne vient pas de notre
 * base : l'inscription est-elle ouverte CÔTÉ SUPABASE.
 *
 * Pourquoi les deux. Le réglage `public_signup_open` décide de ce que le site
 * RACONTE ; l'interrupteur de GoTrue décide de ce que le serveur
 * d'authentification ACCEPTE. Tant qu'on ne lisait que le premier, les deux
 * pouvaient se contredire — et c'est exactement ce qui est arrivé : le site
 * affichait un formulaire d'inscription qu'aucune inscription ne pouvait
 * franchir, et le refus sortait en « L'opération n'a pas abouti ».
 *
 * `signUpOpen` est donc le ET des deux. Fermé d'un côté, fermé des deux.
 *
 * Les replis sont les valeurs de la migration : un projet dont la table de
 * réglages aurait été vidée se retrouve fermé, pas ouvert.
 */
export interface SiteSettings {
  signUpOpen: boolean;
  demoOpen: boolean;
  /** Adresse de contact publique. Vide : aucun lien de contact n'est affiché. */
  supportEmail: string;
}

/**
 * L'inscription publique est-elle ouverte SUR LE SERVEUR D'AUTHENTIFICATION ?
 *
 * `/auth/v1/settings` est l'endpoint public de GoTrue : il décrit ce que le
 * serveur accepte (fournisseurs activés, inscription ouverte ou non) et ne
 * révèle rien de personnel. Il est lu ICI, côté serveur, jamais dans le
 * navigateur.
 *
 * Mis en cache une minute. La valeur ne bouge qu'à la main, dans le tableau de
 * bord Supabase ; la relire à chaque rendu ajouterait un aller-retour à chaque
 * visite de la page d'accueil pour une réponse qui ne change pas.
 *
 * EN CAS D'ÉCHEC, ON NE FERME PAS. Une coupure réseau n'est pas une décision
 * de produit : si l'on ne peut pas savoir, on s'en remet au réglage de notre
 * propre base, qui lui est toujours lisible. Fermer sur un timeout
 * transformerait un incident en porte verrouillée.
 */
async function authAllowsSignUp(): Promise<boolean> {
  try {
    const response = await fetch(`${publicEnv.supabaseUrl()}/auth/v1/settings`, {
      headers: { apikey: publicEnv.supabasePublishableKey() },
      next: { revalidate: 60 },
    });
    if (!response.ok) return true;
    const body = (await response.json()) as { disable_signup?: boolean };
    return body.disable_signup !== true;
  } catch {
    return true;
  }
}

export async function getSiteSettings(client: SupabaseClient): Promise<SiteSettings> {
  // Le PRIX n'est plus un réglage : il vit dans `plans`, que la page lit
  // elle-même (`listActivePlans`). Un repli codé ici (« 990 ») affichait un
  // prix inventé dès que le réglage manquait — c'est exactement ce qu'un prix
  // ne doit jamais être.
  const [settingOpen, authOpen, demoOpen, supportEmail] = await Promise.all([
    getAppSettingBool(client, 'public_signup_open', false),
    authAllowsSignUp(),
    getAppSettingBool(client, 'demo_mode_enabled', true),
    // Repli VIDE, et non l'adresse de la migration : une adresse périmée écrite
    // dans le code enverrait quelqu'un écrire dans le vide.
    getAppSettingText(client, 'support_email', ''),
  ]);

  return { signUpOpen: settingOpen && authOpen, demoOpen, supportEmail };
}
