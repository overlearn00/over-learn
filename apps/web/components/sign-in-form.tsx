'use client';

import { useActionState } from 'react';
import { signInAction } from '@/app/auth/actions';
import { ActionStatus, Field, Submit } from '@/components/ui';
import { EMPTY_FORM_STATE, type Notice } from '@/lib/form-state';

/**
 * LE FORMULAIRE DE CONNEXION.
 *
 * Le seul composant client de l'écran, et pour une seule raison : garder
 * l'adresse quand le mot de passe est faux. La recette du 11 novembre 2026 a
 * relevé qu'un mot de passe mal tapé vidait les DEUX champs — on retapait son
 * adresse pour une faute qu'on n'avait pas faite dessus.
 *
 * SANS JAVASCRIPT, le formulaire marche toujours : l'envoi part, l'action
 * s'exécute, la connexion réussit ou échoue. Seul le retour de l'adresse
 * demande le script. Un écran de connexion qui ne fonctionnerait plus derrière
 * un filtre scolaire serait un très mauvais échange.
 *
 * Aucun texte ici : les libellés arrivent en propriétés, résolus par la page
 * depuis `ui_strings`. Un composant client n'a pas de traducteur, et lui
 * envoyer le dictionnaire entier serait un poids mort dans chaque page.
 */
export interface SignInLabels {
  email: string;
  password: string;
  submit: string;
}

export function SignInForm({
  labels,
  next,
  notice,
}: {
  labels: SignInLabels;
  next: string;
  /**
   * Un message venu de l'adresse (`?ok=`, `?e=`), par exemple après une
   * suppression de compte. Il passe par ici pour qu'il n'y ait qu'UNE zone
   * `aria-live` sur l'écran : deux se feraient concurrence au lecteur
   * d'écran.
   */
  notice?: Notice | undefined;
}) {
  const [state, action] = useActionState(signInAction, EMPTY_FORM_STATE);

  return (
    <form action={action} className="ol-stack ol-stack--tight">
      <input name="next" type="hidden" value={next} />

      {/* La réponse de l'action passe devant le message de l'adresse : elle
          décrit ce qui vient de se passer. */}
      <ActionStatus
        kind={state.message ? 'error' : (notice?.kind ?? 'error')}
        message={state.message ?? notice?.message ?? null}
      />

      {/*
        `key` sur le champ d'adresse : sans elle, React garde le noeud existant
        et `defaultValue` ne vaut que pour le PREMIER rendu — le champ ne se
        remplirait pas après le refus. Le compteur de refus change à chaque
        réponse, donc le champ est recréé avec la valeur renvoyée.
      */}
      <Field
        autoComplete="email"
        autoFocus
        defaultValue={state.values.email ?? ''}
        inputMode="email"
        key={state.revision}
        label={labels.email}
        name="email"
        type="email"
      />

      {/* Le mot de passe n'est JAMAIS renvoyé : il est retapé. */}
      <Field
        autoComplete="current-password"
        label={labels.password}
        name="password"
        type="password"
      />

      <Submit label={labels.submit} variant="accent" />
    </form>
  );
}
