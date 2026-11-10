import type { ReactNode } from 'react';
import Link from 'next/link';
import type { SupabaseClient } from '@over-learn/db';
import type { Locale, Translator } from '@over-learn/i18n';
import { Icon, type IconName } from '@/components/icon';
import { Shell } from '@/components/shell';
import type { StaffRole } from '@/lib/staff';

/**
 * COQUILLE DE L'ADMINISTRATION.
 *
 * Avant : dix-huit liens en une ligne qui s'enroulait sur quatre rangées, au
 * milieu du contenu, répétée identique sur chaque écran. On ne pouvait ni voir
 * où l'on était, ni deviner ce qui allait ensemble.
 *
 * Maintenant : une colonne latérale (une bande qui défile sous 1024 px),
 * GROUPÉE par nature de travail, avec une icône par entrée et l'entrée courante
 * marquée. Et l'identité du compte dans la barre du haut — rôle et état du
 * second facteur — parce que c'est l'information qu'on cherche le jour où un
 * écran refuse une écriture.
 *
 * LE FILTRE PAR RÔLE N'EST PAS UNE SÉCURITÉ. La barrière est `is_staff()` en
 * base, plus les politiques RLS, plus `requireStaff(...)` à l'entrée de chaque
 * page. Cette liste ne fait que ne pas proposer une porte qui se refermerait :
 * un compte d'assistance qui cliquerait « Exercices » serait renvoyé à son
 * espace, et aurait appris en chemin qu'un écran existe.
 */

export type AdminSection =
  | 'home'
  | 'exercises'
  | 'texts'
  | 'lessons'
  | 'media'
  | 'import'
  | 'themes'
  | 'subjects'
  | 'strings'
  | 'badges'
  | 'avatar'
  | 'families'
  | 'journal'
  | 'simulation'
  | 'settings'
  | 'plans'
  | 'legal'
  | 'team'
  | 'security';

interface AdminEntry {
  section: AdminSection;
  href: string;
  labelKey: string;
  icon: IconName;
  roles: readonly StaffRole[];
}

const EDITORIAL = ['admin', 'editor'] as const;
const ADMIN_ONLY = ['admin'] as const;
const ANY_STAFF = ['admin', 'editor', 'tutor', 'support'] as const;

/**
 * Les cinq groupes, dans l'ordre d'une journée de travail : on arrive sur le
 * tableau de bord, on écrit du contenu, on règle les référentiels dont ce
 * contenu dépend, on regarde ce qui se passe, et on touche au système en
 * dernier.
 *
 * Les groupes n'ont pas encore d'intitulé affiché : il faudrait cinq nouvelles
 * clés `ui_strings`, donc une migration, et cette livraison n'en contient
 * aucune. Ils sont séparés visuellement, et c'est déjà la moitié du gain.
 */
const GROUPS: readonly (readonly AdminEntry[])[] = [
  [
    {
      section: 'home',
      href: '/admin',
      labelKey: 'admin.nav.home',
      icon: 'dashboard',
      roles: EDITORIAL,
    },
  ],
  [
    {
      section: 'exercises',
      href: '/admin/exercices',
      labelKey: 'admin.nav.exercises',
      icon: 'exercises',
      roles: EDITORIAL,
    },
    {
      section: 'texts',
      href: '/admin/textes',
      labelKey: 'admin.nav.texts',
      icon: 'texts',
      roles: EDITORIAL,
    },
    {
      section: 'lessons',
      href: '/admin/lecons',
      labelKey: 'admin.nav.lessons',
      icon: 'lessons',
      roles: EDITORIAL,
    },
    {
      section: 'media',
      href: '/admin/medias',
      labelKey: 'admin.nav.media',
      icon: 'media',
      roles: EDITORIAL,
    },
    {
      section: 'import',
      href: '/admin/import',
      labelKey: 'admin.nav.import',
      icon: 'import',
      roles: EDITORIAL,
    },
  ],
  [
    {
      section: 'subjects',
      href: '/admin/matieres',
      labelKey: 'admin.nav.subjects',
      icon: 'subjects',
      roles: EDITORIAL,
    },
    {
      section: 'themes',
      href: '/admin/themes',
      labelKey: 'admin.nav.themes',
      icon: 'themes',
      roles: EDITORIAL,
    },
    {
      section: 'strings',
      href: '/admin/textes-interface',
      labelKey: 'admin.nav.strings',
      icon: 'strings',
      roles: EDITORIAL,
    },
    {
      section: 'badges',
      href: '/admin/badges',
      labelKey: 'admin.nav.badges',
      icon: 'badges',
      roles: EDITORIAL,
    },
    {
      section: 'avatar',
      href: '/admin/avatar',
      labelKey: 'admin.nav.avatar',
      icon: 'avatar',
      roles: EDITORIAL,
    },
  ],
  [
    {
      section: 'families',
      href: '/admin/familles',
      labelKey: 'admin.nav.families',
      icon: 'families',
      roles: ['admin', 'support'],
    },
    {
      section: 'journal',
      href: '/admin/journal',
      labelKey: 'admin.nav.journal',
      icon: 'journal',
      roles: ADMIN_ONLY,
    },
    {
      section: 'simulation',
      href: '/admin/simulation',
      labelKey: 'admin.nav.simulation',
      icon: 'simulation',
      roles: ADMIN_ONLY,
    },
  ],
  [
    {
      section: 'settings',
      href: '/admin/reglages',
      labelKey: 'admin.nav.settings',
      icon: 'settings',
      roles: ADMIN_ONLY,
    },
    {
      // Les formules d'abonnement : un prix est un engagement envers les
      // familles, réservé aux administrateurs comme les réglages.
      section: 'plans',
      href: '/admin/formules',
      labelKey: 'admin.nav.plans',
      icon: 'billing',
      roles: ADMIN_ONLY,
    },
    {
      section: 'legal',
      href: '/admin/mentions',
      labelKey: 'admin.nav.legal',
      icon: 'legal',
      roles: ADMIN_ONLY,
    },
    {
      section: 'team',
      href: '/admin/equipe',
      labelKey: 'admin.nav.team',
      icon: 'team',
      roles: ADMIN_ONLY,
    },
    {
      section: 'security',
      href: '/admin/securite',
      labelKey: 'admin.nav.security',
      icon: 'security',
      roles: ANY_STAFF,
    },
  ],
];

function AdminSidebar({
  t,
  role,
  current,
}: {
  t: Translator;
  role: StaffRole;
  current?: AdminSection | undefined;
}) {
  const groups = GROUPS.map((group) => group.filter((entry) => entry.roles.includes(role))).filter(
    (group) => group.length > 0,
  );

  return (
    <nav aria-label={t('admin.title')} className="ol-sidebar">
      {groups.map((group) => (
        <div className="ol-sidebar__group" key={group[0]?.section}>
          {group.map((entry) => (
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
      ))}
    </nav>
  );
}

/**
 * Rôle et second facteur, à côté du compte.
 *
 * Le second facteur est forcément inscrit sur les écrans qui affichent cette
 * barre — `requireStaff` renvoie vers `/admin/securite` sinon. La pastille sert
 * donc moins à alerter qu'à rappeler sur quoi repose l'accès : un membre
 * d'équipe qui voit « Second facteur actif » comprend pourquoi on le lui
 * redemande après une déconnexion.
 */
function AdminIdentity({ t, role, hasMfa }: { t: Translator; role: StaffRole; hasMfa: boolean }) {
  return (
    <div className="ol-identity">
      <span className="ol-identity__row">
        {t('admin.role.label')}
        <span className="ol-chip">{t(`admin.role.${role}`)}</span>
      </span>
      <span className="ol-identity__row">
        <span className={hasMfa ? 'ol-chip ol-chip--ok' : 'ol-chip ol-chip--alert'}>
          {hasMfa ? t('admin.mfa.active.title') : t('admin.mfa.none.title')}
        </span>
      </span>
    </div>
  );
}

export async function AdminShell({
  client,
  locale,
  t,
  role,
  current,
  accountName,
  hasMfa = true,
  narrow = false,
  children,
}: {
  client: SupabaseClient;
  locale: Locale;
  t: Translator;
  role: StaffRole;
  current?: AdminSection | undefined;
  accountName?: string | null | undefined;
  hasMfa?: boolean;
  narrow?: boolean;
  children: ReactNode;
}) {
  return (
    <Shell
      accountName={accountName}
      client={client}
      locale={locale}
      narrow={narrow}
      sidebar={<AdminSidebar current={current} role={role} t={t} />}
      signedIn
      staffRole={role}
      status={<AdminIdentity hasMfa={hasMfa} role={role} t={t} />}
      t={t}
    >
      {children}
    </Shell>
  );
}
