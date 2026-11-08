import type { ReactNode } from 'react';
import Link from 'next/link';
import type { SupabaseClient } from '@over-learn/db';
import type { Locale, Translator } from '@over-learn/i18n';
import { Icon, type IconName } from '@/components/icon';
import { Shell } from '@/components/shell';

/**
 * COQUILLE DE L'ESPACE PARENT.
 *
 * Les cinq écrans de l'espace parent étaient atteignables par des liens posés
 * dans le contenu de chacun, différents d'un écran à l'autre. Un parent qui
 * ouvrait l'abonnement ne savait plus comment revenir aux profils de ses
 * enfants sans passer par l'accueil.
 *
 * Une seule navigation, au même endroit partout : bande qui défile sous
 * 1024 px, colonne latérale au-dessus. La même mécanique que l'administration,
 * sans l'indigo — l'espace parent est un espace de lecture, pas un poste de
 * travail.
 *
 * LES ÉCRANS DE VERROU N'EN ONT PAS. `/espace-parent/verrou` et la saisie du
 * code demandent une chose et une seule ; leur ajouter cinq destinations
 * donnerait cinq façons de ne pas répondre à la question posée.
 */

export type ParentSection = 'overview' | 'children' | 'notifications' | 'billing' | 'settings';

interface ParentEntry {
  section: ParentSection;
  href: string;
  labelKey: string;
  icon: IconName;
}

const ENTRIES: readonly ParentEntry[] = [
  {
    section: 'overview',
    href: '/espace-parent',
    labelKey: 'parent.area.title',
    icon: 'dashboard',
  },
  {
    section: 'children',
    href: '/espace-parent/enfants',
    labelKey: 'children.title',
    icon: 'children',
  },
  {
    section: 'notifications',
    href: '/espace-parent/messages',
    labelKey: 'notifications.title',
    icon: 'notifications',
  },
  {
    section: 'billing',
    href: '/espace-parent/abonnement',
    labelKey: 'billing.title',
    icon: 'billing',
  },
  {
    section: 'settings',
    href: '/espace-parent/reglages',
    labelKey: 'settings.title',
    icon: 'settings',
  },
];

function ParentNav({ t, current }: { t: Translator; current?: ParentSection | undefined }) {
  return (
    <nav aria-label={t('parent.area.title')} className="ol-sidebar">
      <div className="ol-sidebar__group">
        {ENTRIES.map((entry) => (
          <Link
            className="ol-sidebar__item"
            href={entry.href}
            key={entry.section}
            {...(entry.section === current ? { 'aria-current': 'page' as const } : {})}
          >
            <Icon name={entry.icon} />
            {t(entry.labelKey)}
          </Link>
        ))}
      </div>
    </nav>
  );
}

export async function ParentShell({
  client,
  locale,
  t,
  current,
  accountName,
  staffRole,
  narrow = false,
  children,
}: {
  client: SupabaseClient;
  locale: Locale;
  t: Translator;
  current?: ParentSection | undefined;
  accountName?: string | null | undefined;
  staffRole?: string | null | undefined;
  narrow?: boolean;
  children: ReactNode;
}) {
  return (
    <Shell
      accountName={accountName}
      client={client}
      locale={locale}
      narrow={narrow}
      sidebar={<ParentNav current={current} t={t} />}
      signedIn
      staffRole={staffRole}
      t={t}
    >
      {children}
    </Shell>
  );
}
