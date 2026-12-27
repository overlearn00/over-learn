'use client';

import { useActionState, type ReactNode } from 'react';
import { editLegalVersionAction } from '@/app/admin/mentions/actions';
import { ActionStatus, Card, ConfirmAction, Field, Submit, TextArea } from '@/components/ui';
import { EMPTY_FORM_STATE, type Notice } from '@/lib/form-state';

/**
 * LES VERSIONS DES TEXTES LÉGAUX.
 *
 * Composant client pour garder la saisie après un refus. Toutes les versions
 * vivent ici, et non une par composant : l'écran n'a ainsi qu'UNE zone
 * `aria-live`, même avec plusieurs brouillons.
 *
 * « Enregistrer » vient AVANT « Publier » dans le formulaire : c'est lui que
 * déclenche la touche Entrée.
 *
 * Aucun texte ici : les libellés arrivent résolus depuis `ui_strings`.
 */
export interface LegalVersionView {
  id: string;
  type: string;
  version: string;
  state: string;
  title: string;
  body: string;
  /** La phrase d'une version publiée, donc figée. `null` pour un brouillon. */
  frozen: string | null;
  /** L'empreinte du texte montré (`legalFingerprint`). */
  opened: string;
}

export function LegalVersions({
  versions,
  labels,
  notice,
  page,
  children,
}: {
  versions: LegalVersionView[];
  labels: {
    heading: string;
    body: string;
    save: string;
    cancel: string;
    publish: string;
    warning: string;
  };
  /** Un message venu de l'adresse (`?ok=`, `?e=`). */
  notice?: Notice | undefined;
  page: string;
  children: ReactNode;
}) {
  const [state, action] = useActionState(editLegalVersionAction, EMPTY_FORM_STATE);

  return (
    <>
      <ActionStatus
        kind={state.message ? 'error' : (notice?.kind ?? 'error')}
        message={state.message ?? notice?.message ?? null}
      />

      {children}

      {versions.map((version) => {
        const refused = state.message !== null && state.values.id === version.id;
        const kept = refused ? state.values : {};
        const key = `${version.id}-${refused ? state.revision : 0}`;

        return (
          <Card key={version.id}>
            <h2>{version.type}</h2>
            <p className="ol-hint">{version.version}</p>
            <p className="ol-muted">{version.state}</p>

            {version.frozen ? (
              <>
                <p className="ol-alert ol-alert--info">{version.frozen}</p>
                <p className="ol-prose">{version.title}</p>
              </>
            ) : (
              <form action={action} className="ol-stack ol-stack--tight" key={key}>
                <input name="id" type="hidden" value={version.id} />
                <input name="opened" type="hidden" value={kept.opened ?? version.opened} />
                {/* Un brouillon et le formulaire du bas portent les mêmes champs :
                    sans `id` propre, une étiquette désignait celui de l'autre. */}
                <Field
                  defaultValue={kept.title ?? version.title}
                  id={`title-${version.id}`}
                  label={labels.heading}
                  name="title"
                />
                <TextArea
                  defaultValue={kept.body ?? version.body}
                  id={`body-${version.id}`}
                  label={labels.body}
                  name="body"
                  rows={14}
                />
                <div className="ol-row">
                  <Submit label={labels.save} />
                  {/* Un lien simple, qui recharge : la page revient au texte
                      enregistré, avec ou sans JavaScript. */}
                  <a className="ol-button" href={page}>
                    {labels.cancel}
                  </a>
                </div>

                <p className="ol-alert ol-alert--error">{labels.warning}</p>
                {/* Le refus se lit aussi ici : la zone annoncée est en haut de
                    l'écran, et un texte légal est long. */}
                {refused ? <p id={`refus-${version.id}`}>{state.message}</p> : null}
                <ConfirmAction
                  label={labels.publish}
                  target={`${version.type} · ${version.version}`}
                >
                  <Submit
                    {...(refused ? { describedBy: `refus-${version.id}` } : {})}
                    intent="publish"
                    label={labels.publish}
                    variant="danger"
                  />
                </ConfirmAction>
              </form>
            )}
          </Card>
        );
      })}
    </>
  );
}
