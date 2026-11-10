/**
 * MESSAGES AVEC PLURIEL — un sous-ensemble du format ICU.
 *
 * Défaut relevé au contrôle de la phase D : « Tu as réussi 1 questions sur 2 »,
 * « 1 badges gagnés sur 6 ». Les textes écrivaient le nombre et le nom côte à
 * côte, sans accord. Quelques clés avaient une sœur `.one` choisie par l'écran
 * (« 1 page lue »), mais c'était l'écran qui décidait de la grammaire — et la
 * règle n'est pas la même partout : en français 0 est singulier (« 0 badge
 * gagné »), en anglais il est pluriel (« 0 badges »).
 *
 * La forme est donc écrite DANS LE TEXTE, comme le fait tout l'outillage de
 * traduction du monde :
 *
 *   {count, plural, one {# question} other {# questions}}
 *
 * et la catégorie (`one`, `other`, et les autres qu'une langue réclamerait)
 * vient d'`Intl.PluralRules`, qui connaît la règle de chaque langue. Aïda
 * corrige un accord depuis l'administration, sans toucher au code, et une
 * langue ajoutée demain apporte sa propre règle sans qu'on l'écrive ici.
 *
 * Ce qui est pris en charge, et rien de plus :
 *   - `{nom}`                               remplacé par sa valeur ;
 *   - `{nom, plural, =0 {…} one {…} other {…}}`
 *       `=N` d'abord (valeur exacte), puis la catégorie de la langue, puis
 *       `other` ; `#` dans la branche choisie devient le nombre ;
 *   - des `{nom}` à l'intérieur d'une branche.
 *
 * Ce qui ne l'est pas : `select`, `selectordinal`, l'échappement par
 * apostrophe. Personne ne les emploie aujourd'hui, et un format à moitié
 * implémenté vaut mieux qu'un format entièrement implémenté que personne ne
 * relit.
 *
 * Une variable absente laisse le texte tel quel — `{nom}` comme le bloc
 * `{nom, plural, …}` entier : un trou visible vaut mieux qu'un nombre inventé.
 * C'est aussi ce qui permet à une page de passer un GABARIT intact à un
 * composant client, qui le remplira lui-même avec `formatMessage` (le panneau
 * d'import en a besoin : il compte les lignes dans le navigateur).
 */

export type MessageVars = Readonly<Record<string, string | number>>;

const PLURAL_HEAD = /^\s*(\w+)\s*,\s*plural\s*,([\s\S]*)$/;

/**
 * La valeur d'une variable — PROPRE à l'objet, jamais héritée.
 *
 * `name in vars` répondait vrai pour `{constructor}` ou `{toString}` : un texte
 * qui contiendrait l'un de ces mots entre accolades aurait affiché le code
 * source d'une fonction JavaScript au lieu de rester tel quel. `Object.hasOwn`
 * ne regarde que les clés réellement passées par l'écran.
 */
function own(vars: MessageVars | undefined, name: string): string | number | undefined {
  return vars && Object.hasOwn(vars, name) ? vars[name] : undefined;
}

/**
 * UN NOMBRE S'ÉCRIT AVEC `Intl`, jamais à la main (règle du projet).
 *
 * `String(1000)` donne « 1000 » ; le français écrit « 1 000 », avec une espace
 * fine insécable, et l'anglais « 1,000 ». Seules les valeurs de type `number`
 * passent par ici : une chaîne reste telle que l'écran l'a donnée, parce
 * qu'une version (« cgu-2026-01 ») ou un code n'est pas une quantité.
 */
function show(value: string | number, locale: string): string {
  return typeof value === 'number' && Number.isFinite(value)
    ? new Intl.NumberFormat(locale).format(value)
    : String(value);
}

/** `#` est TOUJOURS une quantité : il passe par `Intl`, même reçu en chaîne. */
function showCount(value: string | number, locale: string): string {
  const number = typeof value === 'number' ? value : Number(value);
  return Number.isFinite(number) ? new Intl.NumberFormat(locale).format(number) : String(value);
}

/** Rend l'indice de l'accolade fermante qui répond à celle de `start`. */
function matchingBrace(text: string, start: number): number {
  let depth = 0;
  for (let i = start; i < text.length; i += 1) {
    if (text[i] === '{') depth += 1;
    else if (text[i] === '}') {
      depth -= 1;
      if (depth === 0) return i;
    }
  }
  return -1;
}

/** `one {…} other {…}` -> { one: '…', other: '…' } */
function parseOptions(body: string): Map<string, string> {
  const options = new Map<string, string>();
  let i = 0;

  while (i < body.length) {
    while (i < body.length && /\s/.test(body[i] ?? '')) i += 1;
    if (i >= body.length) break;

    const selectorStart = i;
    while (i < body.length && body[i] !== '{' && !/\s/.test(body[i] ?? '')) i += 1;
    const selector = body.slice(selectorStart, i);

    while (i < body.length && /\s/.test(body[i] ?? '')) i += 1;
    if (body[i] !== '{') break;

    const end = matchingBrace(body, i);
    if (end < 0) break;
    options.set(selector, body.slice(i + 1, end));
    i = end + 1;
  }

  return options;
}

function selectBranch(
  options: Map<string, string>,
  raw: string | number | undefined,
  locale: string,
): string | undefined {
  const value = typeof raw === 'number' ? raw : Number(raw);

  if (Number.isFinite(value)) {
    const exact = options.get(`=${value}`);
    if (exact !== undefined) return exact;

    const category = new Intl.PluralRules(locale).select(value);
    const byCategory = options.get(category);
    if (byCategory !== undefined) return byCategory;
  }

  return options.get('other');
}

/**
 * Le message, ses variables remplacées et ses pluriels résolus pour la langue.
 *
 * Pure : elle se teste sans base ni navigateur (`e2e/00-pluriels.spec.ts`).
 */
export function formatMessage(
  template: string,
  vars: MessageVars | undefined,
  locale: string,
): string {
  if (!template.includes('{')) return template;

  let out = '';
  let i = 0;

  while (i < template.length) {
    const open = template.indexOf('{', i);
    if (open < 0) {
      out += template.slice(i);
      break;
    }

    out += template.slice(i, open);
    const close = matchingBrace(template, open);
    if (close < 0) {
      // Accolade orpheline : on rend le reste tel quel plutôt que de deviner.
      out += template.slice(open);
      break;
    }

    const inner = template.slice(open + 1, close);
    const plural = PLURAL_HEAD.exec(inner);

    if (plural) {
      const name = plural[1] ?? '';
      const raw = own(vars, name);
      const branch =
        raw === undefined ? undefined : selectBranch(parseOptions(plural[2] ?? ''), raw, locale);

      if (branch === undefined) {
        out += template.slice(open, close + 1);
      } else {
        out += formatMessage(
          branch.replaceAll('#', showCount(raw as string | number, locale)),
          vars,
          locale,
        );
      }
    } else {
      const name = inner.trim();
      const value = /^\w+$/.test(name) ? own(vars, name) : undefined;
      out += value === undefined ? template.slice(open, close + 1) : show(value, locale);
    }

    i = close + 1;
  }

  return out;
}
