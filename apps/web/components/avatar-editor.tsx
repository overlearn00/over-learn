'use client';

import { useState } from 'react';
import { Avatar, type AvatarChoice } from '@/components/avatar';
import { Icon } from '@/components/icon';
import { Submit } from '@/components/ui';

/**
 * CONSTRUIRE SON AVATAR.
 *
 * Défaut relevé à la revue de la phase D : l'écran était une liste de plus de
 * trente boutons radio, un par ligne, avec le nom de la pièce à côté. Pour
 * choisir un teint, un enfant devait lire « Teint 3 » et imaginer la couleur ;
 * pour voir le résultat, il devait enregistrer et attendre le rechargement.
 *
 * Maintenant : une grille de pastilles visuelles par catégorie, et l'aperçu qui
 * suit la sélection. Trois décisions tiennent cet écran :
 *
 *  1. LES TEINTS SONT DES COULEURS, pas des mots. Les huit nuances de la charte
 *     s'affichent comme huit pastilles. Leur nom reste là, caché à l'oeil mais
 *     lu par les lecteurs d'écran : une couleur seule ne dit rien à qui ne la
 *     voit pas, et les tests cliquent dessus par son nom.
 *
 *  2. L'APERÇU EST VIVANT. C'est la seule raison pour laquelle ce composant est
 *     client : choisir une coiffure sans voir ce qu'elle donne, c'est choisir au
 *     hasard. Le formulaire reste un vrai formulaire — les pastilles sont des
 *     boutons radio, l'envoi est une action serveur — donc sans JavaScript on
 *     retombe sur l'écran précédent : il fonctionne, l'aperçu ne bouge qu'après
 *     l'enregistrement.
 *
 *  3. LES PIÈCES VERROUILLÉES RESTENT VISIBLES, désactivées, avec le badge qui
 *     les ouvre. Les cacher ferait disparaître l'objectif : un enfant ne
 *     travaille pas pour quelque chose qu'il ignore.
 *
 * SÉMANTIQUE : un `<fieldset>` avec sa `<legend>` et des boutons radio de même
 * nom EST un groupe de boutons radio pour le navigateur — les flèches y
 * circulent, la sélection s'annonce, et Tab saute au groupe suivant. Des `div`
 * avec `role="radio"` auraient demandé de réécrire tout cela à la main, et une
 * seule erreur aurait suffi à rendre l'écran inutilisable au clavier.
 */

export interface AvatarItem {
  key: string;
  category: string;
  label: string;
  shapeKey: string;
  /**
   * La phrase « À gagner avec le badge « X » », déjà traduite et interpolée.
   *
   * `null` quand la pièce est libre. Interpolée côté serveur : un composant
   * client ne reçoit pas le traducteur, et recoller une phrase ici reviendrait
   * à écrire du texte dans le code.
   */
  lockedLabel: string | null;
}

export interface AvatarEditorLabels {
  /** Libellé de chaque catégorie, par code. */
  categories: Record<string, string>;
  none: string;
  save: string;
  preview: string;
}

/** Teint : `skin-3` -> la variable de la charte. Hors plage, rien. */
function skinColor(shapeKey: string): string | null {
  const match = /^skin-([1-8])$/.exec(shapeKey);
  return match ? `var(--color-avatar-skin-${match[1]})` : null;
}

export function AvatarEditor({
  action,
  categories,
  items,
  shapes,
  current,
  defaults,
  alwaysSet,
  labels,
}: {
  action: (formData: FormData) => Promise<void>;
  /** Ordre d'affichage des catégories. */
  categories: readonly string[];
  items: AvatarItem[];
  shapes: Record<string, string>;
  current: AvatarChoice;
  /** Pièce par défaut des catégories obligatoires. */
  defaults: AvatarChoice;
  /** Catégories qui portent toujours une valeur (teint, fond). */
  alwaysSet: readonly string[];
  labels: AvatarEditorLabels;
}) {
  const [choice, setChoice] = useState<AvatarChoice>({ ...defaults, ...current });

  function pick(category: string, key: string): void {
    setChoice((previous) => ({ ...previous, [category]: key === '' ? undefined : key }));
  }

  return (
    <form action={action} className="ol-stack">
      {/* L'aperçu reste visible pendant qu'on fait défiler les catégories : un
          aperçu qu'il faut remonter voir ne sert à rien. */}
      <div className="ol-avatar-preview">
        <Avatar choice={choice} shapes={shapes} />
        <p className="ol-card-meta">{labels.preview}</p>
      </div>

      {categories.map((category) => {
        const ofCategory = items.filter((item) => item.category === category);
        if (ofCategory.length === 0) return null;
        const optional = !alwaysSet.includes(category);

        return (
          <fieldset className="ol-stack ol-stack--tight" key={category}>
            <legend className="ol-section-label">{labels.categories[category]}</legend>

            <div className="ol-chip-grid">
              {optional ? (
                <label className="ol-piece" htmlFor={`${category}-none`}>
                  <input
                    checked={!choice[category as keyof AvatarChoice]}
                    className="ol-piece__input"
                    id={`${category}-none`}
                    name={category}
                    onChange={() => pick(category, '')}
                    type="radio"
                    value=""
                  />
                  <span aria-hidden="true" className="ol-piece__visual ol-piece__visual--none">
                    <Icon name="close" />
                  </span>
                  <span className="ol-piece__name">{labels.none}</span>
                </label>
              ) : null}

              {ofCategory.map((item) => {
                const unlocked = item.lockedLabel === null;
                const skin = skinColor(item.shapeKey);

                return (
                  <label
                    className={`ol-piece ${unlocked ? '' : 'ol-piece--locked'}`}
                    htmlFor={`item-${item.key}`}
                    key={item.key}
                  >
                    <input
                      checked={choice[category as keyof AvatarChoice] === item.key}
                      className="ol-piece__input"
                      disabled={!unlocked}
                      id={`item-${item.key}`}
                      name={category}
                      onChange={() => pick(category, item.key)}
                      type="radio"
                      value={item.key}
                    />

                    {/* LA PASTILLE. Pour un teint, c'est la couleur elle-même,
                        prise dans les huit nuances de la charte. Pour les
                        autres pièces, c'est l'avatar PORTANT cette pièce : voir
                        la coiffure sur une tête vaut mieux que lire son nom. */}
                    {skin ? (
                      <span
                        aria-hidden="true"
                        className="ol-piece__visual ol-piece__visual--swatch"
                        style={{ backgroundColor: skin }}
                      />
                    ) : (
                      <span aria-hidden="true" className="ol-piece__visual">
                        <Avatar
                          choice={{ ...choice, [category]: item.key }}
                          shapes={shapes}
                          size="small"
                        />
                      </span>
                    )}

                    {/* Le nom est le nom accessible du bouton radio. Caché à
                        l'oeil pour un teint — la couleur parle — mais jamais
                        absent : « pastille 4 » ne veut rien dire au casque. */}
                    <span className={skin ? 'ol-visually-hidden' : 'ol-piece__name'}>
                      {item.label}
                    </span>

                    {/* Le verrou : l'icône dit « fermé », la ligne courte dit par
                        quoi il s'ouvre. Le bouton radio est désactivé, et le
                        lecteur d'écran lit le nom de la pièce puis ce badge. */}
                    {unlocked ? null : (
                      <span className="ol-piece__lock">
                        <Icon name="locked" />
                        {item.lockedLabel}
                      </span>
                    )}
                  </label>
                );
              })}
            </div>
          </fieldset>
        );
      })}

      <Submit label={labels.save} variant="primary" />
    </form>
  );
}
