import Link from 'next/link';
import { ParentShell } from '@/components/parent-shell';
import { Card, Checkbox, Field, FormStatus, SelectField, Submit } from '@/components/ui';
import { createServerTranslator, resolveLocale } from '@over-learn/i18n';
import { getActiveLanguages, getPage } from '@/lib/i18n';
import { owesSecondFactor, requireUnlockedParent } from '@/lib/session';
import { setThemeAction } from '@/app/actions';
import { readThemeCookie } from '@/lib/theme-cookie';
import { changePasswordAction, verifySettingsSecondFactorAction } from '@/app/auth/actions';
import { SecondFactorForm } from '@/components/second-factor-form';
import {
  deleteAccountAction,
  signOutForFreshLoginAction,
  updateProfileAction,
} from '@/app/espace-parent/reglages/actions';

/**
 * Réglages du compte : nom affiché, langue, mot de passe, code parental, et
 * suppression.
 *
 * La suppression est la dernière section, avec un fond d'alerte, un mot à
 * recopier et un bouton qui dit ce qu'il fait. Elle appelle `delete_account()`,
 * qui efface tout en cascade — y compris les profils enfants — et n'écrit
 * aucune donnée personnelle dans la trace de suppression.
 */
export const dynamic = 'force-dynamic';

export default async function SettingsPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { e, ok } = await searchParams;
  const { client, state, email } = await requireUnlockedParent('/espace-parent/reglages');
  const { locale, t } = await getPage(client, state.locale);

  const languages = await getActiveLanguages(client, locale);
  const theme = await readThemeCookie();

  /*
    LE MOT À RECOPIER VIENT DE LA LANGUE DU COMPTE, pas de la langue
    d'affichage.

    La base le lit dans `parents.locale` (OL068), alors que l'écran parle la
    langue du cookie, qui passe devant (`lib/i18n.ts`). Les deux divergent dès
    qu'un parent change de langue sans changer son compte : l'écran demandait
    alors un mot que la base refuse. Le libellé porte donc un trou, et le mot
    qu'on y met est celui que la base attend (ADR 0055).
  */
  const accountT = await createServerTranslator(client, resolveLocale(state.locale));
  const expectedWord = accountT('settings.delete.keyword');

  return (
    <ParentShell
      accountName={state.display_name}
      client={client}
      current="settings"
      locale={locale}
      narrow
      staffRole={state.staff_role}
      t={t}
    >
      <h1>{t('settings.title')}</h1>

      <FormStatus errorKey={e} successKey={ok} t={t} />

      <Card>
        <h2>{t('settings.profile.title')}</h2>
        <p className="ol-muted">{email}</p>
        <form action={updateProfileAction} className="ol-stack ol-stack--tight">
          <Field
            autoComplete="name"
            defaultValue={state.display_name ?? ''}
            label={t('common.displayName')}
            maxLength={100}
            name="display_name"
            required={false}
          />
          <SelectField
            defaultValue={locale}
            label={t('settings.language.title')}
            name="locale"
            options={languages.map((language) => ({
              value: language.code,
              label: language.label,
            }))}
          />
          <Submit label={t('common.save')} variant="primary" />
        </form>
      </Card>

      {/* LE THÈME, DANS SA PROPRE CARTE et non dans celle du profil.
          Deux raisons : il ne suit pas le compte mais l'APPAREIL (un téléphone
          le soir, un ordinateur en plein jour), et il s'applique tout de suite
          — la carte du profil, elle, attend « Enregistrer ». Les mélanger
          aurait donné un formulaire dont une moitié part au clic et l'autre
          au bouton. */}
      <Card>
        <h2>{t('theme.title')}</h2>
        <form action={setThemeAction} className="ol-stack ol-stack--tight">
          <SelectField
            defaultValue={theme}
            hint={t('theme.hint')}
            label={t('theme.title')}
            name="theme"
            options={[
              { value: 'auto', label: t('theme.auto') },
              { value: 'light', label: t('theme.light') },
              { value: 'dark', label: t('theme.dark') },
            ]}
          />
          <Submit label={t('common.save')} variant="primary" />
        </form>
      </Card>

      {/* TROIS SECTIONS, et elles ne pèsent pas pareil (phase E) : le compte,
          la sécurité, puis — séparée, en bas, et marquée comme telle — la
          suppression. Elle était une carte de plus au milieu des autres, avec
          le même poids visuel que « changer de langue ». */}
      <h2 className="ol-section-label">{t('settings.section.security')}</h2>

      <Card>
        <h2>{t('settings.password.title')}</h2>
        {owesSecondFactor(state) ? (
          <>
            <p className="ol-prose">{t('auth.reset.mfa.body')}</p>
            <SecondFactorForm
              action={verifySettingsSecondFactorAction}
              autoFocus={false}
              factors={(await client.auth.mfa.listFactors()).data?.totp ?? []}
              t={t}
            />
          </>
        ) : (
          <form action={changePasswordAction} className="ol-stack ol-stack--tight">
            <Field
              autoComplete="new-password"
              hint={t('common.passwordHint')}
              label={t('common.password')}
              minLength={10}
              name="password"
              type="password"
            />
            <Field
              autoComplete="new-password"
              label={t('auth.reset.update.confirm')}
              minLength={10}
              name="password_confirmation"
              type="password"
            />
            <Submit label={t('settings.password.submit')} />
          </form>
        )}
      </Card>

      <Card>
        <h2>{t('settings.pin.title')}</h2>
        <nav className="ol-row">
          <Link className="ol-button" href="/espace-parent/code">
            {t('pin.change.title')}
          </Link>
          <Link href="/espace-parent/code/oublie">{t('pin.gate.forgot')}</Link>
        </nav>
      </Card>

      <h2 className="ol-section-label">{t('settings.section.danger')}</h2>

      <section className="ol-danger-zone ol-stack ol-stack--tight">
        <h2>{t('settings.delete.title')}</h2>
        <p className="ol-alert ol-alert--error">{t('settings.delete.warning.site')}</p>
        <form action={deleteAccountAction} className="ol-stack ol-stack--tight">
          <Checkbox label={t('settings.delete.step1')} name="understood" />
          <Field
            autoComplete="off"
            label={t('settings.delete.step2Word', { word: expectedWord })}
            name="keyword"
            required={false}
          />
          {/* Le code parental, redemandé ici alors que l'espace parent est
              déjà ouvert : le verrou d'écran est un état d'appareil (ADR 0012,
              ADR 0050), que la base ne connaît pas. La garde qui compte est
              dans `delete_account`, partagée avec iOS et Android (ADR 0055). */}
          <Field
            autoComplete="off"
            hint={t('delete.pin.hint')}
            inputMode="numeric"
            label={t('onboarding.pin.field')}
            maxLength={6}
            minLength={4}
            name="pin"
            pattern="[0-9]{4,6}"
            required={false}
            type="password"
          />
          <Submit label={t('settings.delete.submit')} variant="danger" />
        </form>
        {/* La base exige une connexion de moins de cinq minutes (OL004). Plutôt
            que de redemander le mot de passe pour le comparer nous-mêmes, on
            propose de se reconnecter : c'est GoTrue qui vérifie. */}
        <form action={signOutForFreshLoginAction}>
          <input name="next" type="hidden" value="/espace-parent/reglages" />
          <Submit label={t('settings.delete.freshLogin')} />
        </form>
      </section>

      <nav className="ol-row">
        <Link href="/espace-parent">{t('common.back')}</Link>
      </nav>
    </ParentShell>
  );
}
