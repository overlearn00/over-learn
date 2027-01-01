import type { Factor } from '@over-learn/db';
import type { Translator } from '@over-learn/i18n';
import { Field, SelectField, Submit } from '@/components/ui';

/**
 * PRÉSENTER UN SECOND FACTEUR DÉJÀ INSCRIT.
 *
 * Trois écrans le demandent : l'administration, le choix d'un nouveau mot de
 * passe après un lien reçu, et le changement de mot de passe des réglages.
 *
 * UN SEUL formulaire, même avec deux clés : deux champs portant la même
 * étiquette seraient deux « Code à six chiffres » dans la page, ce qu'un
 * lecteur d'écran annonce de façon indistinguable. Le choix de la clé passe
 * donc par une liste, et seulement quand il y en a plusieurs.
 */
export function SecondFactorForm({
  action,
  factors,
  t,
  variant = 'primary',
  autoFocus = true,
}: {
  action: (formData: FormData) => Promise<void>;
  /** Les facteurs VÉRIFIÉS du compte. */
  factors: readonly Factor[];
  t: Translator;
  variant?: 'primary' | 'accent';
  /** Faux quand le code n'est pas le premier geste de l'écran. */
  autoFocus?: boolean;
}) {
  return (
    <form action={action} className="ol-stack ol-stack--tight">
      {factors.length > 1 ? (
        <SelectField
          hint={t('admin.mfa.which.hint')}
          label={t('admin.mfa.which')}
          name="factor_id"
          options={factors.map((factor, index) => ({
            value: factor.id,
            label: t('admin.mfa.key.nth', { n: String(index + 1) }),
          }))}
        />
      ) : (
        <input name="factor_id" type="hidden" value={factors[0]?.id ?? ''} />
      )}
      <Field
        autoComplete="one-time-code"
        autoFocus={autoFocus}
        inputMode="numeric"
        label={t('admin.mfa.code')}
        maxLength={6}
        name="code"
      />
      <Submit label={t('admin.mfa.challenge.submit')} variant={variant} />
    </form>
  );
}
