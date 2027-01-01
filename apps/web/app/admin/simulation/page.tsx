import type { Metadata } from 'next';
import Link from 'next/link';
import { formatDateTime, formatList, formatNumber } from '@over-learn/i18n';
import {
  createTestFamilyAction,
  deleteDemoContentAction,
  resetTestFamilyAction,
  setTestTimeAction,
} from '@/app/admin/simulation/actions';
import { AdminShell } from '@/components/admin-shell';
import { Card, ConfirmAction, Field, FormStatus, SelectField, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { getAppSettingInt, getStaffLevels } from '@/lib/reference';
import { getSimulationState, listTestFamilies, SECONDS_PER_DAY } from '@/lib/simulation';
import { requireStaff } from '@/lib/staff';
import { pageMetadata } from '@/lib/metadata';

/**
 * SIMULATION.
 *
 * POURQUOI CET ÉCRAN EXISTE. Trois des sept scénarios à éprouver se jouent
 * dans le temps : une série de sept jours, un essai gratuit qui s'écoule, un
 * abonnement qui expire. Sans outil, les vérifier veut dire attendre une
 * semaine, ou écrire du SQL — et Aïda n'écrit pas de SQL.
 *
 * CE QUE L'ÉCRAN MONTRE ET QUI N'EST PAS DÉCORATIF : les DEUX dates, la réelle
 * et la simulée. Un décalage qu'on ne voit pas est un décalage qu'on oublie, et
 * on finit par expliquer un bogue par une règle métier alors que le compte
 * vivait trois semaines dans le futur.
 *
 * L'heure simulée affichée vient de `app_now`, côté base : c'est exactement
 * celle que la logique métier applique, pas un calcul refait ici.
 */
export const dynamic = 'force-dynamic';

/** Le titre du document, depuis `ui_strings` (phase G). */
export async function generateMetadata(): Promise<Metadata> {
  return pageMetadata('admin.simulation.title');
}

export default async function AdminSimulationPage({
  searchParams,
}: {
  searchParams: Promise<{
    e?: string;
    ok?: string;
    exercises?: string;
    texts?: string;
    lessons?: string;
    badges?: string;
  }>;
}) {
  const params = await searchParams;

  const { client, state, role } = await requireStaff(['admin']);
  const { locale, t } = await getPage(client, state.locale);

  /*
    AUTANT DE LIGNES QUE L'OFFRE EN PERMET, et pas une de plus.

    Trois lignes étaient écrites en dur. Depuis que la limite d'enfants n'a
    plus qu'une source (`max_children_per_account`, recette du 11 novembre
    2026, n° 3), une troisième ligne remplie se heurterait au trigger et la
    création de la famille de test échouerait sur OL002 — après avoir demandé
    un mot de passe.
  */
  const maxChildren = await getAppSettingInt(client, 'max_children_per_account', 2);
  const childRows = Array.from({ length: maxChildren }, (_, index) => index + 1);

  const simulation = await getSimulationState(client);

  /*
    OUTILS FERMÉS : on s'arrête ici.

    Pas par prudence d'écran — la base refuse déjà tout — mais parce qu'un
    formulaire qui échoue à tous les coups est pire qu'un formulaire absent.
    C'est l'état attendu en production, et la page le dit au lieu de laisser
    chercher.
  */
  if (!simulation.enabled) {
    return (
      <AdminShell
        accountName={state.display_name}
        client={client}
        current="simulation"
        hasMfa={state.has_mfa_factor}
        locale={locale}
        narrow
        role={role}
        t={t}
      >
        <h1>{t('admin.simulation.title')}</h1>
        <p className="ol-alert ol-alert--info">{t('admin.simulation.closed')}</p>
      </AdminShell>
    );
  }

  const [families, levels] = await Promise.all([
    listTestFamilies(client),
    getStaffLevels(client, locale, t),
  ]);

  const levelLabel = new Map(levels.map((level) => [level.value, level.label]));

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="simulation"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      role={role}
      t={t}
    >
      <h1>{t('admin.simulation.title')}</h1>
      <FormStatus
        errorKey={params.e}
        successKey={params.ok}
        t={t}
        vars={{
          exercises: params.exercises ?? '0',
          texts: params.texts ?? '0',
          lessons: params.lessons ?? '0',
          badges: params.badges ?? '0',
        }}
      />

      <p className="ol-alert ol-alert--info">{t('admin.simulation.intro')}</p>

      <Card>
        <h2>{t('admin.simulation.create.title')}</h2>
        <p className="ol-prose">{t('admin.simulation.create.intro')}</p>

        <form action={createTestFamilyAction} className="ol-stack ol-stack--tight">
          <Field label={t('admin.simulation.create.name')} maxLength={100} name="display_name" />
          {/*
            Les suffixes autorisés viennent du réglage, pas du code : une liste
            recopiée ici divergerait du jour où quelqu'un la change, et c'est
            cette liste qui empêche de désigner une famille réelle.
          */}
          <Field
            autoComplete="off"
            hint={t('admin.simulation.domains', {
              domains: formatList(simulation.emailDomains, locale),
            })}
            label={t('admin.simulation.create.email')}
            name="email"
            type="email"
          />
          {/*
            Le mot de passe est CHOISI par l'administrateur et jamais réaffiché.
            En générer un obligerait à le montrer, donc à le faire voyager par
            l'adresse ou par une page — un secret de moins en circulation.
          */}
          <Field
            autoComplete="new-password"
            hint={t('admin.simulation.create.password.hint')}
            label={t('admin.simulation.create.password')}
            name="password"
            type="password"
          />
          <Field
            autoComplete="off"
            hint={t('admin.simulation.create.pin.hint')}
            inputMode="numeric"
            label={t('admin.simulation.create.pin')}
            maxLength={6}
            name="pin"
          />

          {childRows.map((index) => (
            <div className="ol-stack ol-stack--tight" key={index}>
              <Field
                {...(index === 1 ? {} : { hint: t('admin.simulation.create.childHint') })}
                label={t('admin.simulation.create.childName', { n: String(index) })}
                name={`child_${index}_name`}
                required={index === 1}
              />
              <SelectField
                label={t('admin.simulation.create.childLevel', { n: String(index) })}
                name={`child_${index}_level`}
                options={levels}
                required={index === 1}
              />
            </div>
          ))}

          <Submit label={t('admin.simulation.create.submit')} variant="primary" />
        </form>
      </Card>

      {/*
        Le contenu de démonstration part d'ici, à côté des familles de test :
        les deux gestes se font le même jour, juste avant d'ouvrir à de vraies
        familles. La fonction existait depuis la phase 0 et aucun écran ne
        l'appelait.
      */}
      <Card>
        <h2>{t('admin.simulation.demo.title')}</h2>
        <p className="ol-prose">{t('admin.simulation.demo.intro')}</p>
        <ConfirmAction
          label={t('admin.simulation.demo.delete')}
          target={t('admin.simulation.demo.title')}
        >
          <form action={deleteDemoContentAction}>
            <Submit label={t('admin.simulation.demo.delete')} variant="danger" />
          </form>
        </ConfirmAction>
      </Card>

      {families.length === 0 ? <p className="ol-muted">{t('admin.simulation.none')}</p> : null}

      {families.map((family) => (
        <Card key={family.parentId}>
          <h2>{family.displayName ?? family.parentId}</h2>

          <dl className="ol-stack ol-stack--tight">
            <dt>{t('admin.simulation.realNow')}</dt>
            <dd>{formatDateTime(family.realNow, locale)}</dd>
            <dt>{t('admin.simulation.simulatedNow')}</dt>
            <dd>{formatDateTime(family.simulatedNow, locale)}</dd>
            <dt>{t('admin.simulation.offset')}</dt>
            <dd>
              {t('admin.simulation.offset.days', {
                n: formatNumber(family.offsetSeconds / SECONDS_PER_DAY, locale, {
                  maximumFractionDigits: 2,
                }),
              })}
            </dd>
          </dl>

          <form action={setTestTimeAction} className="ol-stack ol-stack--tight">
            <input name="parent_id" type="hidden" value={family.parentId} />
            {/*
              Le NOM reste `days` pour toutes les familles — c'est ce que
              l'action attend — mais l'IDENTIFIANT est unique. Sans cela,
              chaque étiquette de la page désignerait le champ de la première
              carte, et le clavier n'atteindrait jamais les autres.
            */}
            <Field
              defaultValue={String(family.offsetSeconds / SECONDS_PER_DAY)}
              hint={t('admin.simulation.days.hint')}
              id={`days-${family.parentId}`}
              label={`${t('admin.simulation.days')} — ${family.displayName ?? ''}`}
              name="days"
              type="text"
            />
            <Submit label={t('admin.simulation.days.submit')} />
          </form>

          <form action={setTestTimeAction} className="ol-row">
            <input name="parent_id" type="hidden" value={family.parentId} />
            <input name="days" type="hidden" value="0" />
            <Submit label={t('admin.simulation.realTime')} />
          </form>

          <nav className="ol-row">
            {family.children.map((child) => (
              <Link href={`/admin/simulation/enfant/${child.childId}`} key={child.childId}>
                <span>{t('admin.simulation.viewChild', { name: child.firstName })}</span>
                <span className="ol-hint">
                  {levelLabel.get(child.levelCode) ?? child.levelCode}
                </span>
              </Link>
            ))}
          </nav>

          <p className="ol-hint">{t('admin.simulation.reset.hint')}</p>
          <ConfirmAction
            label={t('admin.simulation.reset')}
            target={family.displayName ?? family.parentId}
          >
            <form action={resetTestFamilyAction}>
              <input name="parent_id" type="hidden" value={family.parentId} />
              <Submit label={t('admin.simulation.reset')} variant="danger" />
            </form>
          </ConfirmAction>
        </Card>
      ))}
    </AdminShell>
  );
}
