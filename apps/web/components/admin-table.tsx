import type { ReactNode } from 'react';
import type { Translator } from '@over-learn/i18n';
import type { ContentStatus } from '@/lib/admin';

/**
 * LES TABLES DE L'ADMINISTRATION.
 *
 * Avant la phase F, chaque écran de gestion était une PILE DE CARTES : une
 * carte par exercice, par thème, par membre d'équipe, chacune empilant son
 * titre, son statut, ses dates et ses boutons. Sur quarante exercices, cela
 * fait quarante écrans de haut, et comparer deux lignes demande de faire
 * défiler entre les deux.
 *
 * Une table répond à la question qu'on se pose vraiment devant une liste :
 * « lesquels sont encore en brouillon, et lequel n'a pas bougé depuis trois
 * semaines ». Les colonnes alignent, donc elles comparent.
 *
 * CE QUI EST TENU ICI, et qu'un `<table>` écrit à la main perd vite :
 *
 *  1. UN EN-TÊTE QUI EST UN EN-TÊTE. `<th scope="col">`, pas une première
 *     ligne en gras : sans cela, un lecteur d'écran lit « Brouillon » sans
 *     jamais dire « Statut ».
 *  2. UNE LÉGENDE. `<caption>` porte le nombre de lignes affichées. C'est la
 *     première chose qu'un lecteur d'écran annonce, et la dernière qu'on
 *     penserait à écrire.
 *  3. UNE ZONE DÉFILABLE ATTEIGNABLE AU CLAVIER. Une table de huit colonnes ne
 *     tient pas sur un téléphone ; elle défile horizontalement. Une zone qui
 *     défile sans être `tabindex="0"` est inatteignable sans souris.
 *  4. DES PASTILLES D'ÉTAT QUI NE REPOSENT PAS SUR LA COULEUR. Le mot est
 *     toujours là ; la couleur ne fait que le confirmer.
 *
 * Aucun texte n'est écrit dans ce fichier : chaque libellé est une clé
 * `ui_strings`, en-têtes de colonnes comprises.
 */

export interface TableColumn {
  /** Le libellé, déjà traduit par l'écran. */
  label: string;
  /**
   * Colonne de chiffres : alignée à la fin de la ligne d'écriture
   * (`text-align: end`, jamais `right` — l'arabe viendra).
   */
  numeric?: boolean;
}

export function DataTable({
  caption,
  columns,
  children,
}: {
  /** Ce que la table montre et combien de lignes : lu avant la table. */
  caption: string;
  columns: readonly TableColumn[];
  children: ReactNode;
}) {
  return (
    <div aria-label={caption} className="ol-table-wrap" role="region" tabIndex={0}>
      <table className="ol-table">
        <caption className="ol-table__caption">{caption}</caption>
        <thead>
          <tr>
            {columns.map((column) => (
              <th
                className={column.numeric ? 'ol-table__num' : undefined}
                key={column.label}
                scope="col"
              >
                {column.label}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>{children}</tbody>
      </table>
    </div>
  );
}

/**
 * La cellule « titre » d'une ligne : un en-tête de RANGÉE.
 *
 * `scope="row"` fait que le lecteur d'écran répète le titre de la ligne devant
 * chaque cellule : « Le loup et l'agneau, Statut, Brouillon ». Sans lui, on
 * entend une suite de valeurs sans savoir de quoi elles parlent.
 */
export function RowHead({ children, hint }: { children: ReactNode; hint?: string | undefined }) {
  return (
    <th className="ol-table__head" scope="row">
      <span className="ol-table__title">{children}</span>
      {hint ? <span className="ol-hint">{hint}</span> : null}
    </th>
  );
}

/** Les actions d'une ligne, sur une seule rangée qui s'enroule si besoin. */
export function RowActions({ children }: { children: ReactNode }) {
  return <div className="ol-table__actions">{children}</div>;
}

/**
 * Une table vide n'affiche pas un tableau vide : elle dit ce qui manque, dans
 * une ligne qui couvre toute la largeur.
 */
export function EmptyRow({ columns, children }: { columns: number; children: ReactNode }) {
  return (
    <tr>
      <td className="ol-table__empty" colSpan={columns}>
        {children}
      </td>
    </tr>
  );
}

export type PillTone = 'neutral' | 'ok' | 'wait' | 'off' | 'alert';

/**
 * Pastille d'état. Le TEXTE porte l'information, la couleur l'accompagne —
 * règle de la charte, et condition de l'accessibilité : un daltonien, un écran
 * en plein soleil et une impression en noir et blanc disent la même chose.
 */
export function Pill({ tone = 'neutral', children }: { tone?: PillTone; children: ReactNode }) {
  const suffix =
    tone === 'ok'
      ? ' ol-chip--ok'
      : tone === 'wait'
        ? ' ol-chip--wait'
        : tone === 'off'
          ? ' ol-chip--off'
          : tone === 'alert'
            ? ' ol-chip--alert'
            : '';
  return <span className={`ol-chip${suffix}`}>{children}</span>;
}

/**
 * Le statut d'un contenu, en pastille.
 *
 * Les quatre états n'ont pas le même poids : publié est un aboutissement
 * (vert), en relecture une attente (or), brouillon un travail en cours
 * (neutre), archivé une sortie (éteint). C'est la seule information de ces
 * listes qu'on cherche du coin de l'oeil.
 */
export function StatusPill({ status, t }: { status: ContentStatus; t: Translator }) {
  const tone: PillTone =
    status === 'published'
      ? 'ok'
      : status === 'review'
        ? 'wait'
        : status === 'archived'
          ? 'off'
          : 'neutral';

  return <Pill tone={tone}>{t(`admin.status.${status}`)}</Pill>;
}

/**
 * La barre d'outils d'une liste : filtres et recherche, en une seule rangée.
 *
 * Un `<form method="get">` et non une action serveur : un filtre n'écrit rien,
 * et il doit rester dans l'URL — la page reste partageable (« regarde les
 * trois exercices en relecture ») et le bouton de retour du navigateur fait ce
 * qu'on attend.
 */
export function Toolbar({
  action,
  legend,
  children,
}: {
  action: string;
  legend: string;
  children: ReactNode;
}) {
  return (
    <form action={action} className="ol-toolbar" method="get">
      <fieldset className="ol-toolbar__fields">
        <legend className="ol-hint">{legend}</legend>
        {children}
      </fieldset>
    </form>
  );
}
