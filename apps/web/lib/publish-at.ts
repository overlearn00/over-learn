/**
 * LA DATE DE MISE EN LIGNE, ENTRE UN CHAMP DE FORMULAIRE ET POSTGRES.
 *
 * Le champ `datetime-local` du navigateur ne porte AUCUN fuseau : il envoie
 * « 2026-12-01T08:00 » et rien d'autre. Lu tel quel par Postgres, ce texte
 * serait interprété dans le fuseau de la session — celui du serveur, que
 * personne n'a choisi. Un exercice programmé pour huit heures du matin
 * paraîtrait à neuf, ou à trois.
 *
 * Les deux fonctions ci-dessous posent donc explicitement le fuseau du compte
 * (`account_state().timezone`, Europe/Paris par défaut), dans les deux sens.
 *
 * POURQUOI PAS UN DÉCALAGE EN HEURES : parce que l'heure d'été existe. Un
 * « +01:00 » calculé en novembre serait faux en juillet. Le NOM du fuseau,
 * lui, reste juste toute l'année — c'est Postgres qui connaît les règles, et
 * `Intl` qui les connaît côté affichage.
 *
 * Rien ici n'est une règle métier : la visibilité réelle est décidée en base,
 * par `status = 'published' and (publish_at is null or publish_at <= now())`.
 * Ce fichier ne fait que mettre un instant en forme, et le relire.
 */

/** Le format attendu par `<input type="datetime-local">` : AAAA-MM-JJTHH:MM. */
const LOCAL = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/u;

/**
 * L'instant enregistré, écrit dans le fuseau du compte, prêt pour le champ.
 *
 * `Intl` fait tout le travail : c'est lui qui sait qu'au 1er juillet Paris est
 * à deux heures de l'heure universelle et à une seule au 1er janvier.
 */
export function toLocalInput(value: string | null, timeZone: string): string {
  if (!value) return '';

  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return '';

  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    hour12: false,
  }).formatToParts(date);

  const get = (type: Intl.DateTimeFormatPartTypes): string =>
    parts.find((part) => part.type === type)?.value ?? '';

  // `hourCycle` h23 rend parfois « 24 » pour minuit selon la plateforme : on
  // le ramène à « 00 », sinon le champ refuse la valeur en silence.
  const hour = get('hour') === '24' ? '00' : get('hour');

  return `${get('year')}-${get('month')}-${get('day')}T${hour}:${get('minute')}`;
}

/**
 * Ce que la personne a écrit, trié en trois cas.
 *
 * Trois et non deux : un champ VIDE et un champ MAL REMPLI ne veulent pas dire
 * la même chose. Le premier demande « mets-le en ligne avec le statut », le
 * second est une erreur de saisie — ou un formulaire forgé. Les confondre
 * effacerait silencieusement une date de rentrée réglée la semaine d'avant.
 */
export type PublishAtInput =
  { kind: 'empty' } | { kind: 'at'; value: string } | { kind: 'invalid' };

/**
 * Ce que la personne a écrit, prêt pour une colonne `timestamptz`.
 *
 * On rend la chaîne « 2026-12-01 08:00:00 Europe/Paris » : Postgres la
 * convertit lui-même, avec sa propre table des fuseaux. Aucun calcul d'heure
 * n'est fait ici — c'est précisément ce qu'on veut éviter.
 */
export function fromLocalInput(value: string, timeZone: string): PublishAtInput {
  const typed = value.trim();
  if (typed.length === 0) return { kind: 'empty' };
  if (!LOCAL.test(typed)) return { kind: 'invalid' };

  return { kind: 'at', value: `${typed.replace('T', ' ')}:00 ${timeZone}` };
}
