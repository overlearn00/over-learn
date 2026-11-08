import Link from 'next/link';
import { unenrollFactorAction, verifyFactorAction } from '@/app/admin/securite/actions';
import { AdminShell } from '@/components/admin-shell';
import { Card, Field, FormStatus, SelectField, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { requireStaffPendingMfa } from '@/lib/staff';

/**
 * SECOND FACTEUR DE L'ÉQUIPE.
 *
 * Le seul écran d'administration qui s'ouvre à une session en `aal1`, puisque
 * c'est lui qui la fait passer en `aal2`.
 *
 * CETTE PAGE ÉCRIT, et c'est assumé : avec `?nouveau=1` elle appelle
 * `enroll()`. La clé secrète d'un facteur n'est renvoyée qu'une fois, dans
 * cette réponse ; une action serveur se termine par une redirection et ne
 * pourrait donc pas l'afficher, et la faire voyager par l'adresse
 * l'inscrirait dans l'historique du navigateur.
 *
 * La clé est montrée en TEXTE, pas en code à photographier. Un QR venu du
 * serveur d'authentification serait du SVG injecté dans la page, et une clé de
 * trente-deux caractères se recopie dans une application
 * d'authentification — c'est moins joli, et cela ne demande pas de faire
 * confiance à du balisage distant.
 *
 * DEUX CLÉS PAR COMPTE (phase 4). Avec une seule, un téléphone perdu ferme
 * l'administration à son titulaire, et le dernier administrateur ferme
 * l'administration à TOUT LE MONDE — y compris à lui-même, puisqu'il n'y a
 * personne pour effacer son facteur. Une seconde clé, inscrite sur un autre
 * appareil (l'ordinateur du bureau, un gestionnaire de mots de passe), est le
 * moyen de récupération. La procédure complète, y compris le cas où les deux
 * sont perdues, est écrite dans `docs/recuperation-second-facteur.md`.
 */
export const dynamic = 'force-dynamic';

/**
 * DEUX facteurs au plus.
 *
 * Pourquoi une borne : chaque clé inscrite est une porte d'entrée de plus.
 * Deux couvrent la perte d'un appareil ; au-delà, on ne sait plus combien de
 * clés traînent sur combien de machines.
 */
const MAX_FACTORS = 2;

export default async function StaffSecurityPage({
  searchParams,
}: {
  searchParams: Promise<{ nouveau?: string; e?: string; ok?: string }>;
}) {
  const params = await searchParams;
  const { client, state, role } = await requireStaffPendingMfa();
  const { locale, t } = await getPage(client, state.locale);

  const { data: factors } = await client.auth.mfa.listFactors();
  const verified = (factors?.all ?? []).filter((factor) => factor.status === 'verified');

  // Inscription demandée : on retire d'abord les tentatives abandonnées, qui
  // comptent dans la limite de facteurs du compte.
  let secret: string | null = null;
  let pendingFactorId: string | null = null;

  if (params.nouveau === '1' && verified.length < MAX_FACTORS) {
    for (const factor of factors?.all ?? []) {
      if (factor.status !== 'verified') {
        await client.auth.mfa.unenroll({ factorId: factor.id });
      }
    }

    const { data: enrolled } = await client.auth.mfa.enroll({
      factorType: 'totp',
      friendlyName: `overlearn-${Date.now()}`,
    });

    if (enrolled) {
      secret = enrolled.totp.secret;
      pendingFactorId = enrolled.id;
    }
  }

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="security"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      narrow
      role={role}
      t={t}
    >
      <h1>{t('admin.mfa.title')}</h1>

      <FormStatus errorKey={params.e} successKey={params.ok} t={t} />

      <p className="ol-prose">{t('admin.mfa.why')}</p>
      <p className="ol-hint">{t(`admin.role.${role}`)}</p>

      {/* Inscription en cours : la clé est affichée une seule fois. */}
      {secret && pendingFactorId ? (
        <Card>
          <h2>{t('admin.mfa.enroll.title')}</h2>
          <p className="ol-prose">{t('admin.mfa.enroll.steps')}</p>
          <p className="ol-alert ol-alert--info">{t('admin.mfa.enroll.once')}</p>
          <p className="ol-reading">{secret}</p>
          <form action={verifyFactorAction} className="ol-stack ol-stack--tight">
            <input name="factor_id" type="hidden" value={pendingFactorId} />
            <Field
              autoComplete="one-time-code"
              inputMode="numeric"
              label={t('admin.mfa.code')}
              maxLength={6}
              name="code"
            />
            <Submit label={t('admin.mfa.enroll.confirm')} variant="primary" />
          </form>
        </Card>
      ) : null}

      {/*
        Facteur déjà inscrit, session encore en aal1 : il faut le présenter.

        UN SEUL formulaire, même avec deux clés : deux champs portant la même
        étiquette seraient deux « Code à six chiffres » dans la page, ce qu'un
        lecteur d'écran annonce de façon indistinguable. Le choix de la clé
        passe donc par une liste, et seulement quand il y en a plusieurs.
      */}
      {!secret && verified.length > 0 && state.aal !== 'aal2' ? (
        <Card>
          <h2>{t('admin.mfa.challenge.title')}</h2>
          <form action={verifyFactorAction} className="ol-stack ol-stack--tight">
            {verified.length > 1 ? (
              <SelectField
                hint={t('admin.mfa.which.hint')}
                label={t('admin.mfa.which')}
                name="factor_id"
                options={verified.map((factor, index) => ({
                  value: factor.id,
                  label: t('admin.mfa.key.nth', { n: String(index + 1) }),
                }))}
              />
            ) : (
              <input name="factor_id" type="hidden" value={verified[0]?.id ?? ''} />
            )}
            <Field
              autoComplete="one-time-code"
              autoFocus
              inputMode="numeric"
              label={t('admin.mfa.code')}
              maxLength={6}
              name="code"
            />
            <Submit label={t('admin.mfa.challenge.submit')} variant="primary" />
          </form>
        </Card>
      ) : null}

      {/* Aucun facteur : il faut en inscrire un, et rien d'autre n'est possible. */}
      {!secret && verified.length === 0 ? (
        <Card>
          <h2>{t('admin.mfa.none.title')}</h2>
          <p className="ol-prose">{t('admin.mfa.none.intro')}</p>
          <nav className="ol-row">
            <Link className="ol-button ol-button--primary" href="/admin/securite?nouveau=1">
              {t('admin.mfa.none.start')}
            </Link>
          </nav>
        </Card>
      ) : null}

      {/* Session déjà vérifiée : on peut gérer ses clés, et seulement là. */}
      {!secret && state.aal === 'aal2' && verified.length > 0 ? (
        <Card>
          <h2>{t('admin.mfa.active.title')}</h2>
          <p className="ol-muted">{t('admin.mfa.active.intro')}</p>

          {verified.map((factor, index) => (
            <form action={unenrollFactorAction} className="ol-row" key={factor.id}>
              <input name="factor_id" type="hidden" value={factor.id} />
              <span>{t('admin.mfa.key.nth', { n: String(index + 1) })}</span>
              <Submit label={t('admin.mfa.active.remove')} variant="danger" />
            </form>
          ))}

          {/*
            La seconde clé est le SEUL moyen de récupération : sans elle, un
            téléphone perdu ferme l'administration, et pour le dernier
            administrateur il n'existe personne pour effacer son facteur.
          */}
          {verified.length < MAX_FACTORS ? (
            <>
              <p className="ol-alert ol-alert--info">{t('admin.mfa.second.why')}</p>
              <nav className="ol-row">
                <Link className="ol-button" href="/admin/securite?nouveau=1">
                  {t('admin.mfa.second.start')}
                </Link>
              </nav>
            </>
          ) : (
            <p className="ol-hint">{t('admin.mfa.second.full')}</p>
          )}
        </Card>
      ) : null}

      <nav className="ol-row">
        <Link href="/espace-parent">{t('common.back')}</Link>
      </nav>
    </AdminShell>
  );
}
