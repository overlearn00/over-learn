'use client';

import { useState } from 'react';
import { createBrowserClientWith } from '@over-learn/db';
import { formatMessage } from '@over-learn/i18n/message';
import { csvToObjects, parseCsv } from '@/lib/csv';

/**
 * LE PANNEAU D'IMPORT.
 *
 * Le SEUL écran du produit qui exige JavaScript, et il faut dire pourquoi.
 *
 * Lire un fichier choisi par la personne, montrer un rapport ligne par ligne,
 * puis confirmer : trois étapes qui doivent partager un état. Sans JavaScript,
 * une action serveur se termine par une redirection et ne peut donc pas
 * afficher de rapport ; faire voyager le fichier deux fois obligerait à le
 * resélectionner, ce que le navigateur ne permet pas de pré-remplir. Les
 * solutions sans JavaScript consistaient toutes à stocker le fichier quelque
 * part entre les deux étapes — c'est-à-dire à inventer un dépôt temporaire
 * pour contourner une limite d'interface.
 *
 * CE QUI NE CHANGE PAS : la validation vit en BASE. Ce composant découpe le
 * CSV et envoie des lignes JSON ; c'est `validate_content_import` qui dit
 * lesquelles sont bonnes, et `import_content` qui écrit. Le navigateur
 * n'applique aucune règle — il ne fait que montrer la réponse de Postgres.
 *
 * C'est aussi pour cela qu'un import reste sûr : la personne qui trafiquerait
 * la page n'obtiendrait rien de plus que ce que la RLS et les fonctions
 * autorisent.
 */

/**
 * Les textes arrivent en TEXTE, pas sous forme de traducteur : une fonction ne
 * traverse pas la frontière serveur → client. Ceux qui portent des valeurs
 * arrivent donc comme modèles (`{total}`, `{line}`…), et la substitution se
 * fait ici — avec la même convention que `packages/i18n`.
 */
export interface ImportLabels {
  file: string;
  fileHint: string;
  empty: string;
  report: string;
  line: string;
  confirm: string;
  done: string;
}

/**
 * Remplit un gabarit venu de `ui_strings`, pluriels compris.
 *
 * Le même moteur que le traducteur du serveur (`formatMessage`), importé par
 * son sous-chemin léger : le panneau compte les lignes DANS LE NAVIGATEUR, et
 * « 1 ligne lue » ne doit pas devenir « 1 lignes lues » parce qu'un
 * remplacement maison ignorait la forme plurielle. Le paquet entier
 * embarquerait le repli français de neuf cents textes dans le navigateur.
 */
function fill(template: string, vars: Record<string, string | number>, locale: string): string {
  return formatMessage(template, vars, locale);
}

interface ReportRow {
  line: number;
  ok: boolean;
  errors: string[];
}

interface Report {
  total: number;
  valid: number;
  rejected: number;
  rows: ReportRow[];
}

interface ImportResult {
  imported: number;
  rejected: { line: number; errors: string[] }[];
}

export function ImportPanel({
  kind,
  labels,
  locale,
  supabase,
}: {
  kind: 'text' | 'exercise' | 'lesson';
  labels: ImportLabels;
  /** La langue de l'écran : c'est elle qui choisit la règle du pluriel. */
  locale: string;
  /** Adresse et clé publiable, passées par la page : voir createBrowserClientWith. */
  supabase: { url: string; key: string };
}) {
  const [rows, setRows] = useState<Record<string, string>[]>([]);
  const [report, setReport] = useState<Report | null>(null);
  const [result, setResult] = useState<ImportResult | null>(null);
  const [failure, setFailure] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  async function onFile(file: File): Promise<void> {
    setReport(null);
    setResult(null);
    setFailure(null);
    setBusy(true);

    try {
      const parsed = csvToObjects(parseCsv(await file.text()));
      setRows(parsed);

      if (parsed.length === 0) {
        setFailure(labels.empty);
        return;
      }

      const client = createBrowserClientWith(supabase.url, supabase.key);
      const { data, error } = await client.rpc('validate_content_import', {
        p_kind: kind,
        p_rows: parsed,
      });

      if (error) {
        setFailure(error.message);
        return;
      }

      setReport(data as unknown as Report);
    } finally {
      setBusy(false);
    }
  }

  async function onImport(): Promise<void> {
    setBusy(true);
    setFailure(null);

    try {
      const client = createBrowserClientWith(supabase.url, supabase.key);
      const { data, error } = await client.rpc('import_content', {
        p_kind: kind,
        p_rows: rows,
      });

      if (error) {
        setFailure(error.message);
        return;
      }

      setResult(data as unknown as ImportResult);
      setReport(null);
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="ol-stack ol-stack--tight">
      <p className="ol-field">
        <label htmlFor={`fichier-${kind}`}>{labels.file}</label>
        <input
          accept=".csv,text/csv"
          className="ol-input"
          disabled={busy}
          id={`fichier-${kind}`}
          onChange={(event) => {
            const file = event.target.files?.[0];
            if (file) void onFile(file);
          }}
          type="file"
        />
        <span className="ol-hint">{labels.fileHint}</span>
      </p>

      <div aria-live="polite" role="status">
        {failure ? <p className="ol-alert ol-alert--error">{failure}</p> : null}

        {report ? (
          <>
            <p
              className={
                report.rejected > 0 ? 'ol-alert ol-alert--info' : 'ol-alert ol-alert--success'
              }
            >
              {fill(
                labels.report,
                {
                  total: report.total,
                  valid: report.valid,
                  rejected: report.rejected,
                },
                locale,
              )}
            </p>

            {report.rejected > 0 ? (
              <ul className="ol-list">
                {report.rows
                  .filter((row) => !row.ok)
                  .map((row) => (
                    <li key={row.line}>
                      {fill(
                        labels.line,
                        {
                          line: row.line,
                          errors: row.errors.join(' · '),
                        },
                        locale,
                      )}
                    </li>
                  ))}
              </ul>
            ) : null}

            {report.valid > 0 ? (
              <button
                className="ol-button ol-button--primary"
                disabled={busy}
                onClick={() => void onImport()}
                type="button"
              >
                {fill(labels.confirm, { count: report.valid }, locale)}
              </button>
            ) : null}
          </>
        ) : null}

        {result ? (
          <p className="ol-alert ol-alert--success">
            {fill(
              labels.done,
              {
                imported: result.imported,
                rejected: result.rejected.length,
              },
              locale,
            )}
          </p>
        ) : null}
      </div>
    </div>
  );
}
