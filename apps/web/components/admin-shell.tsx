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
  | 'levels'
  | 'strings'
  | 'faq'
  | 'site'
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

interface AdminGroup {
  /** L'intitulé du groupe, en clé `ui_strings`. */
  labelKey: string;
  entries: readonly AdminEntry[];
}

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
 * ILS ONT MAINTENANT UN INTITULÉ (phase F). À la phase B, les groupes étaient
 * séparés par un filet et rien de plus : il aurait fallu cinq clés
 * `ui_strings`, donc une migration, et cette livraison-là n'en contenait
 * aucune. Le filet disait qu'il y avait une frontière, pas ce qu'elle
 * séparait — et deux entrées s'appelaient « Textes ».
 */
const GROUPS: readonly AdminGroup[] = [
  {
    labelKey: 'admin.nav.group.overview',
    entries: [
      {
        section: 'home',
        href: '/admin',
        labelKey: 'admin.nav.home',
        icon: 'dashboard',
        roles: EDITORIAL,
      },
    ],
  },
  {
    labelKey: 'admin.nav.group.content',
    entries: [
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
  },
  {
    // LE SITE PUBLIC EST DU CONTENU, LUI AUSSI. Il a son groupe : ce qu'un
    // visiteur lit ne se règle pas au même moment que ce qu'un élève travaille,
    // et Aïda doit pouvoir y aller sans traverser les exercices.
    labelKey: 'admin.nav.group.site',
    entries: [
      {
        section: 'site',
        href: '/admin/site',
        labelKey: 'admin.nav.site',
        icon: 'site',
        roles: EDITORIAL,
      },
      {
        section: 'faq',
        href: '/admin/faq',
        labelKey: 'admin.nav.faq',
        icon: 'help',
        roles: EDITORIAL,
      },
    ],
  },
  {
    labelKey: 'admin.nav.group.reference',
    entries: [
      {
        section: 'subjects',
        href: '/admin/matieres',
        labelKey: 'admin.nav.subjects',
        icon: 'subjects',
        roles: EDITORIAL,
      },
      {
        // LES NIVEAUX, juste après les matières : ce sont les deux
        // référentiels dont tout le contenu dépend, et on les règle le même
        // jour — « qu'est-ce qu'on sert, et à qui ».
        section: 'levels',
        href: '/admin/niveaux',
        labelKey: 'admin.nav.levels',
        icon: 'levels',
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
  },
  {
    labelKey: 'admin.nav.group.watch',
    entries: [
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
  },
  {
    labelKey: 'admin.nav.group.system',
    entries: [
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
  },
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
  const groups = GROUPS.map((group) => ({
    labelKey: group.labelKey,
    entries: group.entries.filter((entry) => entry.roles.includes(role)),
  })).filter((group) => group.entries.length > 0);

  return (
    <nav aria-label={t('admin.title')} className="ol-sidebar">
      {groups.map((group) => (
        <div className="ol-sidebar__group" key={group.labelKey}>
          {/* L'intitulé n'est pas un titre de section du document : c'est une
              étiquette de groupe de liens. `<p>` et non `<h2>`, pour ne pas
              injecter cinq niveaux de titres dans le plan de chaque page. */}
          <p className="ol-sidebar__group-label">{t(group.labelKey)}</p>
          {group.entries.map((entry) => (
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
