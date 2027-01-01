import type { ReactNode } from 'react';
import type { Translator } from '@over-learn/i18n';
import { SubmitButton } from '@/components/submit-button';
import { withStoredOption, type SelectOption } from '@/lib/select-options';

/**
 * Briques d'interface de la phase 1.
 *
 * Toutes rendues côté serveur, et toutes utilisables sans JavaScript (le bouton
 * d'envoi n'en a besoin que pour refuser un second clic). Ce n'est pas une
 * économie de confort : un formulaire qui marche sans JavaScript marche aussi
 * sur un vieux téléphone, derrière un filtre scolaire, et reste utilisable au
 * clavier et au lecteur d'écran sans effort particulier. Les erreurs arrivent
 * donc par l'URL (`?e=clé`) et s'affichent dans une zone `aria-live`.
 *
 * Aucun texte n'est écrit ici : chaque libellé est une clé `ui_strings`.
 */

export interface FieldProps {
  name: string;
  label: string;
  /**
   * Identifiant HTML, quand il ne peut pas être le nom du champ.
   *
   * Par défaut `id` vaut `name`, ce qui suffit presque partout. L'exception :
   * une page qui répète le MÊME formulaire pour plusieurs éléments (une carte
   * par famille de test, par exemple). Les noms doivent alors rester
   * identiques — l'action serveur attend `days` — tandis que les identifiants
   * doivent différer, sans quoi chaque étiquette désignerait le premier champ
   * de la page et le clavier n'atteindrait jamais les autres.
   */
  id?: string;
  type?: 'text' | 'email' | 'password' | 'tel' | 'datetime-local';
  required?: boolean;
  defaultValue?: string;
  hint?: string;
  autoComplete?: string;
  inputMode?: 'text' | 'numeric' | 'email';
  pattern?: string;
  minLength?: number;
  maxLength?: number;
  autoFocus?: boolean;
  /** Le reproche fait à CE champ, déjà traduit. */
  error?: string | undefined;
}

/** Ce qui décrit un champ : son aide, puis le reproche qui lui est fait. */
function describe(fieldId: string, hint?: string, error?: string) {
  const hintId = hint ? `${fieldId}-hint` : undefined;
  const errorId = error ? `${fieldId}-error` : undefined;
  return {
    hintId,
    errorId,
    describedBy: [hintId, errorId].filter(Boolean).join(' ') || undefined,
  };
}

function FieldError({ id, error }: { id: string | undefined; error: string | undefined }) {
  if (!error) return null;
  return (
    <span className="ol-alert ol-alert--error" id={id}>
      {error}
    </span>
  );
}

export function Field({
  name,
  id,
  label,
  type = 'text',
  required = true,
  defaultValue,
  hint,
  autoComplete,
  inputMode,
  pattern,
  minLength,
  maxLength,
  autoFocus,
  error,
}: FieldProps) {
  const fieldId = id ?? name;
  const { hintId, errorId, describedBy } = describe(fieldId, hint, error);
  return (
    <p className="ol-field">
      <label htmlFor={fieldId}>{label}</label>
      <input
        className="ol-input"
        id={fieldId}
        name={name}
        type={type}
        required={required}
        defaultValue={defaultValue}
        autoComplete={autoComplete}
        inputMode={inputMode}
        pattern={pattern}
        minLength={minLength}
        maxLength={maxLength}
        autoFocus={autoFocus}
        aria-describedby={describedBy}
        aria-invalid={error ? true : undefined}
      />
      <FieldError error={error} id={errorId} />
      {hint ? (
        <span className="ol-hint" id={hintId}>
          {hint}
        </span>
      ) : null}
    </p>
  );
}

export interface TextAreaProps {
  name: string;
  /** À donner quand le même champ apparaît deux fois sur la page. */
  id?: string;
  label: string;
  defaultValue?: string;
  hint?: string;
  required?: boolean;
  rows?: number;
  /** Le reproche fait à CE champ, déjà traduit. */
  error?: string | undefined;
}

/**
 * Champ long : consigne, explication, corps d'un texte.
 *
 * `rows` donne une hauteur de départ, pas une limite : le navigateur laisse
 * redimensionner, et un texte de lecture fait parfois vingt lignes.
 */
export function TextArea({
  name,
  id,
  label,
  defaultValue,
  hint,
  required = true,
  rows = 4,
  error,
}: TextAreaProps) {
  const fieldId = id ?? name;
  const { hintId, errorId, describedBy } = describe(fieldId, hint, error);
  return (
    <p className="ol-field">
      <label htmlFor={fieldId}>{label}</label>
      <textarea
        aria-describedby={describedBy}
        aria-invalid={error ? true : undefined}
        className="ol-input"
        defaultValue={defaultValue}
        id={fieldId}
        name={name}
        required={required}
        rows={rows}
      />
      <FieldError error={error} id={errorId} />
      {hint ? (
        <span className="ol-hint" id={hintId}>
          {hint}
        </span>
      ) : null}
    </p>
  );
}

export interface SelectFieldProps {
  name: string;
  label: string;
  options: SelectOption[];
  defaultValue?: string;
  required?: boolean;
  hint?: string;
  /** Le reproche fait à CE champ, déjà traduit. */
  error?: string | undefined;
}

/**
 * Une liste déroulante, qui n'oublie jamais la valeur ENREGISTRÉE : absente des
 * options, elle est ajoutée. Un navigateur à qui l'on demande une valeur
 * inconnue sélectionne la première, et l'enregistrement suivant l'écrit.
 */
export function SelectField({
  name,
  label,
  options,
  defaultValue,
  required = true,
  hint,
  error,
}: SelectFieldProps) {
  const { hintId, errorId, describedBy } = describe(name, hint, error);
  return (
    <p className="ol-field">
      <label htmlFor={name}>{label}</label>
      <select
        aria-describedby={describedBy}
        aria-invalid={error ? true : undefined}
        className="ol-input"
        defaultValue={defaultValue}
        id={name}
        name={name}
        required={required}
      >
        {withStoredOption(options, defaultValue).map((option) => (
          <option key={option.value} value={option.value}>
            {option.label}
          </option>
        ))}
      </select>
      <FieldError error={error} id={errorId} />
      {hint ? (
        <span className="ol-hint" id={hintId}>
          {hint}
        </span>
      ) : null}
    </p>
  );
}

export function Checkbox({
  name,
  label,
  defaultChecked,
}: {
  name: string;
  label: string;
  defaultChecked?: boolean;
}) {
  return (
    <span className="ol-check">
      <input id={name} name={name} type="checkbox" value="1" defaultChecked={defaultChecked} />
      <label htmlFor={name}>{label}</label>
    </span>
  );
}

/**
 * Zone de messages. Toujours présente dans le document, même vide : un élément
 * `aria-live` ajouté après coup n'est pas annoncé par les lecteurs d'écran.
 */
export function FormStatus({
  t,
  errorKey,
  successKey,
  infoKey,
  vars,
}: {
  t: Translator;
  errorKey?: string | undefined;
  successKey?: string | undefined;
  /**
   * Un fait, ni une réussite ni une faute.
   *
   * Exemple : « Cette question vient d'être retirée. On passe à la suivante. »
   * L'enfant n'a rien fait de mal et n'a rien réussi — le féliciter serait
   * aussi faux que l'alerter.
   */
  infoKey?: string | undefined;
  /**
   * Valeurs d'un message à trous, quand il en a.
   *
   * Exemple : « contenu de démonstration supprimé : {exercises} exercice(s)… ».
   * Sans cela, le message afficherait ses accolades, et la seule issue serait
   * une deuxième zone `aria-live` dans la page — qu'un lecteur d'écran
   * annoncerait en concurrence avec celle-ci.
   */
  vars?: Readonly<Record<string, string>> | undefined;
}) {
  const key = errorKey ?? successKey ?? infoKey;
  const message = key ? t(key, vars) : '';
  const kind = errorKey ? 'error' : successKey ? 'success' : 'info';

  return (
    <div aria-live="polite" role="status">
      {message ? <p className={`ol-alert ol-alert--${kind}`}>{message}</p> : null}
    </div>
  );
}

/**
 * Bouton d'envoi.
 *
 * QUAND METTRE `accent` (le corail). Sur l'action qui FAIT AVANCER, et sur
 * elle seule : « Se connecter », « Créer le compte », « Valider ma réponse ».
 * C'est la règle de la charte v2 — une seule couleur d'accent par écran — et
 * elle a une raison : si deux boutons sont corail, aucun ne l'est, et l'oeil
 * ne sait plus où aller. Sur l'écran d'un enfant, c'est ce qui décide s'il
 * trouve quoi faire.
 *
 * `primary` (l'indigo) est donc pour tout le RESTE : enregistrer un réglage,
 * appliquer un filtre, confirmer une étape qui n'avance pas le parcours. La
 * plupart des écrans d'administration n'ont ainsi aucun corail, et c'est
 * voulu : on n'y avance pas, on y travaille.
 */
export function Submit({
  label,
  variant,
  block = false,
  tall = block,
  disabled = false,
  describedBy,
  intent,
}: {
  label: string;
  variant?: 'primary' | 'accent' | 'danger';
  /** Pleine largeur et haut : l'action principale d'un écran d'enfant. */
  block?: boolean;
  /** `false` pour un bouton secondaire pleine largeur, à la hauteur ordinaire. */
  tall?: boolean;
  /**
   * Bouton inerte, pour une action que la base refusera de toute façon.
   *
   * Un bouton grisé ne remplace JAMAIS la garde : il explique. C'est pour cela
   * que `describedBy` l'accompagne — un bouton qu'on ne peut pas actionner
   * sans savoir pourquoi est pire qu'un bouton qui échoue, parce qu'il ne
   * laisse même pas le message d'erreur arriver.
   */
  disabled?: boolean;
  /** Identifiant de l'élément qui porte le motif, annoncé avec le bouton. */
  describedBy?: string;
  /** Ce que CE bouton demande, quand le formulaire en a deux (champ `intent`). */
  intent?: string;
}) {
  const base =
    variant === 'danger'
      ? 'ol-button ol-button--danger'
      : variant === 'accent'
        ? 'ol-button ol-button--accent'
        : variant === 'primary'
          ? 'ol-button ol-button--primary'
          : 'ol-button';
  const className = [base, block ? 'ol-button--block' : '', tall ? 'ol-button--tall' : '']
    .filter(Boolean)
    .join(' ');
  return (
    <SubmitButton
      className={className}
      describedBy={describedBy}
      disabled={disabled}
      intent={intent}
      label={label}
    />
  );
}

/**
 * UN GESTE QUI NE SE REPREND PAS, demandé en deux temps.
 *
 * Le premier bouton ouvre ; dessous, ce qui est visé et le bouton qui agit. Un
 * `<details>` et non `confirm()` : la fenêtre du navigateur ne se traduit pas,
 * ne suit pas la charte, et n'existe pas sans JavaScript.
 *
 * `children` porte le vrai bouton, avec le même libellé.
 */
export function ConfirmAction({
  label,
  target,
  children,
}: {
  label: string;
  /** Ce qui sera touché : une adresse, une famille, une version. */
  target: string;
  children: ReactNode;
}) {
  return (
    <details className="ol-confirm">
      <summary className="ol-button ol-button--danger">{label}</summary>
      <div className="ol-confirm__panel">
        <p>{target}</p>
        {children}
      </div>
    </details>
  );
}

export function Card({ children }: { children: ReactNode }) {
  return <div className="ol-card ol-stack ol-stack--tight">{children}</div>;
}

/**
 * Message d'un formulaire piloté par `useActionState`.
 *
 * Différence avec `FormStatus` : celui-ci reçoit un message DÉJÀ traduit, parce
 * qu'il est rendu dans un composant client, qui n'a pas de traducteur. La
 * phrase vient quand même de `ui_strings` — l'action serveur l'a résolue avant
 * de répondre (voir lib/form-state.ts).
 *
 * Toujours présent dans le document, même vide : un élément `aria-live` ajouté
 * après coup n'est pas annoncé par les lecteurs d'écran.
 */
export function ActionStatus({
  message,
  kind = 'error',
}: {
  message: string | null;
  kind?: 'error' | 'success';
}) {
  return (
    <div aria-live="polite" role="status">
      {message ? <p className={`ol-alert ol-alert--${kind}`}>{message}</p> : null}
    </div>
  );
}
