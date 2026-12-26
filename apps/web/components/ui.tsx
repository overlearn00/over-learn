import type { ReactNode } from 'react';
import type { Translator } from '@over-learn/i18n';

/**
 * Briques d'interface de la phase 1.
 *
 * Toutes rendues côté serveur, sans JavaScript client. Ce n'est pas une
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
}: FieldProps) {
  const fieldId = id ?? name;
  const hintId = hint ? `${fieldId}-hint` : undefined;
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
        aria-describedby={hintId}
      />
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
}: TextAreaProps) {
  const fieldId = id ?? name;
  const hintId = hint ? `${fieldId}-hint` : undefined;
  return (
    <p className="ol-field">
      <label htmlFor={fieldId}>{label}</label>
      <textarea
        aria-describedby={hintId}
        className="ol-input"
        defaultValue={defaultValue}
        id={fieldId}
        name={name}
        required={required}
        rows={rows}
      />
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
  options: { value: string; label: string }[];
  defaultValue?: string;
  required?: boolean;
  hint?: string;
}

export function SelectField({
  name,
  label,
  options,
  defaultValue,
  required = true,
  hint,
}: SelectFieldProps) {
  const hintId = hint ? `${name}-hint` : undefined;
  return (
    <p className="ol-field">
      <label htmlFor={name}>{label}</label>
      <select
        aria-describedby={hintId}
        className="ol-input"
        defaultValue={defaultValue}
        id={name}
        name={name}
        required={required}
      >
        {options.map((option) => (
          <option key={option.value} value={option.value}>
            {option.label}
          </option>
        ))}
      </select>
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
  disabled = false,
  describedBy,
}: {
  label: string;
  variant?: 'primary' | 'accent' | 'danger';
  /** Pleine largeur et haut : l'action principale d'un écran d'enfant. */
  block?: boolean;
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
}) {
  const base =
    variant === 'danger'
      ? 'ol-button ol-button--danger'
      : variant === 'accent'
        ? 'ol-button ol-button--accent'
        : variant === 'primary'
          ? 'ol-button ol-button--primary'
          : 'ol-button';
  const className = block ? `${base} ol-button--block ol-button--tall` : base;
  return (
    <button aria-describedby={describedBy} className={className} disabled={disabled} type="submit">
      {label}
    </button>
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
