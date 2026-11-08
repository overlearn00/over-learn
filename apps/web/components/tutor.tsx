import type { ReactNode } from 'react';
import type { Translator } from '@over-learn/i18n';

/**
 * BRIQUES DE L'ESPACE PROFESSEUR (maquettes 3 et 4 d'Aïda).
 *
 * AUCUNE LOGIQUE N'EST BRANCHÉE DERRIÈRE, et c'est volontaire. Le tutorat —
 * réservation, visioconférence, Stripe Connect, vérification des profils — est
 * une fonction de la V2 : rien n'en est décidé. Ces composants ne font que
 * DESSINER ce qu'on leur passe.
 *
 * Pourquoi les construire maintenant quand même :
 *
 *   1. la charte est éprouvée sur un troisième registre, après l'élève et le
 *      parent. S'il manquait une brique — une pastille de décompte, un bouton à
 *      deux états, un liseré d'alerte — on le voit aujourd'hui, pas dans six
 *      mois au milieu d'un chantier de réservation ;
 *   2. ces briques vivent dans la bibliothèque COMMUNE, avec les mêmes tokens.
 *      Le professeur n'a pas sa propre charte, et le jour où l'espace devient
 *      un vrai parcours, il n'y a rien à redessiner.
 *
 * Tous les libellés arrivent en propriété, déjà traduits : aucun texte n'est
 * écrit ici, pas même « Accepter ».
 *
 * Les boutons sont `type="button"` et sans gestionnaire : ils ne font rien, et
 * ils ne doivent surtout pas faire semblant. Un bouton qui semble agir mais
 * n'agit pas est pire qu'un bouton absent.
 */

export type SlotState = 'available' | 'unavailable' | 'booked';

/** En-tête : sur-titre, salutation en Fraunces, pastille de décompte en or. */
export function TutorHeader({
  eyebrow,
  greeting,
  chip,
}: {
  eyebrow: string;
  greeting: string;
  /** Décompte affiché en or. Absent quand il n'y a rien à compter. */
  chip?: string | undefined;
}) {
  return (
    <header className="ol-child-header">
      <div>
        <p className="ol-greeting">{eyebrow}</p>
        <h1 className="ol-greeting__name">{greeting}</h1>
      </div>
      {chip ? <p className="ol-count-chip">{chip}</p> : null}
    </header>
  );
}

/** Carte des revenus : le montant en Fraunces, parce que c'est le moment clé. */
export function TutorRevenueCard({
  title,
  amount,
  meta,
}: {
  title: string;
  /** Déjà formaté par `Intl` avec la locale : jamais assemblé à la main. */
  amount: string;
  meta: string;
}) {
  return (
    <section className="ol-panel ol-stack ol-stack--tight">
      <p className="ol-card-meta">{title}</p>
      <p className="ol-amount">{amount}</p>
      <p className="ol-card-meta">{meta}</p>
    </section>
  );
}

/**
 * Le prochain cours : carte au contour indigo, une action corail et une au
 * contour. Le corail n'habille qu'elle sur cet écran.
 */
export function TutorNextLessonCard({
  eyebrow,
  title,
  meta,
  primaryLabel,
  secondaryLabel,
}: {
  eyebrow: string;
  title: string;
  meta: string;
  primaryLabel: string;
  secondaryLabel: string;
}) {
  return (
    <section className="ol-outline-card">
      <p className="ol-eyebrow">{eyebrow}</p>
      <h2 className="ol-card-title">{title}</h2>
      <p className="ol-card-meta">{meta}</p>
      <div className="ol-button-pair">
        <button className="ol-button ol-button--accent ol-button--tall" type="button">
          {primaryLabel}
        </button>
        <button className="ol-button ol-button--tall" type="button">
          {secondaryLabel}
        </button>
      </div>
    </section>
  );
}

/**
 * Une demande de réservation : deux boutons de MÊME POIDS.
 *
 * Accepter est en corail et Refuser au contour, comme sur la maquette, mais les
 * deux occupent la même largeur : refuser doit être aussi facile qu'accepter —
 * un professeur qui n'est pas libre ne doit pas avoir à viser.
 */
export function TutorRequestCard({
  title,
  when,
  acceptLabel,
  refuseLabel,
}: {
  title: string;
  when: string;
  acceptLabel: string;
  refuseLabel: string;
}) {
  return (
    <li className="ol-panel ol-stack ol-stack--tight">
      <div className="ol-stack ol-stack--pair">
        <p>{title}</p>
        <p className="ol-card-meta">{when}</p>
      </div>
      <div className="ol-button-pair">
        <button className="ol-button ol-button--accent ol-button--tall" type="button">
          {acceptLabel}
        </button>
        <button className="ol-button ol-button--tall" type="button">
          {refuseLabel}
        </button>
      </div>
    </li>
  );
}

/**
 * Remplacement urgent : liseré or au début de la ligne.
 *
 * L'or ne porte PAS l'information tout seul — le titre dit « Remplacement
 * urgent ». C'est la règle de la charte pour les élèves daltoniens, et elle
 * vaut aussi pour les adultes.
 */
export function TutorUrgentCard({
  title,
  meta,
  actionLabel,
}: {
  title: string;
  meta: string;
  actionLabel: string;
}) {
  return (
    <section className="ol-panel ol-panel--urgent ol-stack ol-stack--tight">
      <h2 className="ol-section-label">{title}</h2>
      <p className="ol-card-meta">{meta}</p>
      <button className="ol-button ol-button--block ol-button--tall" type="button">
        {actionLabel}
      </button>
    </section>
  );
}

/**
 * Barre d'onglets du professeur. Même brique que celle de l'élève, d'autres
 * entrées : l'onglet actif porte `aria-current`, et jamais la couleur seule.
 *
 * Des `span` et non des liens : aucune de ces destinations n'existe. Un lien
 * mort dans une maquette finit toujours par être cliqué.
 */
export function TutorTabBar({
  label,
  tabs,
  active,
}: {
  label: string;
  tabs: { key: string; label: string }[];
  active: string;
}) {
  return (
    <nav aria-label={label} className="ol-tabbar">
      <div className="ol-tabbar__inner">
        {tabs.map((tab) => (
          <span
            className="ol-tabbar__item"
            key={tab.key}
            {...(tab.key === active ? { 'aria-current': 'page' as const } : {})}
          >
            {tab.label}
          </span>
        ))}
      </div>
    </nav>
  );
}

/** Sélecteur de jour : sept boutons à deux états, défilables latéralement. */
export function TutorDayPicker({
  label,
  days,
  selected,
}: {
  label: string;
  days: { key: string; label: string }[];
  selected: string;
}) {
  return (
    <div aria-label={label} className="ol-day-row" role="group">
      {days.map((day) => (
        <button
          aria-pressed={day.key === selected}
          className="ol-toggle"
          key={day.key}
          type="button"
        >
          {day.label}
        </button>
      ))}
    </div>
  );
}

/**
 * Un créneau et son état.
 *
 * « Réservé » est une PASTILLE, pas un bouton : on ne libère pas un créneau
 * réservé d'un clic, et un bouton qui refuserait d'agir serait un piège.
 */
export function TutorSlotRow({
  time,
  state,
  labels,
}: {
  time: string;
  state: SlotState;
  labels: Record<SlotState, string>;
}) {
  return (
    <li className="ol-slot">
      <span className="ol-slot__time">{time}</span>
      {state === 'booked' ? (
        <span className="ol-status-pill">{labels.booked}</span>
      ) : (
        <button aria-pressed={state === 'available'} className="ol-toggle" type="button">
          {state === 'available' ? labels.available : labels.unavailable}
        </button>
      )}
    </li>
  );
}

/** Liste de cases à cocher sur fond crème : les types de cours proposés. */
export function TutorCheckList({
  items,
}: {
  items: { key: string; label: string; checked: boolean }[];
}) {
  return (
    <div className="ol-check-list">
      {items.map((item) => (
        <span className="ol-check" key={item.key}>
          <input defaultChecked={item.checked} id={item.key} name={item.key} type="checkbox" />
          <label htmlFor={item.key}>{item.label}</label>
        </span>
      ))}
    </div>
  );
}

/**
 * Rangée de boutons à deux états : les matières enseignées.
 *
 * `grid` répartit les trois matières en colonnes de MÊME largeur, comme sur la
 * maquette. En rangée souple, « Français » serait plus large que « Maths », et
 * trois choix de même rang se liraient comme trois poids différents.
 */
export function TutorToggleRow({
  label,
  options,
  grid = false,
}: {
  label: string;
  options: { key: string; label: string; on: boolean }[];
  grid?: boolean;
}) {
  return (
    <div
      aria-label={label}
      className={grid ? 'ol-toggle-row ol-toggle-row--grid' : 'ol-toggle-row'}
      role="group"
    >
      {options.map((option) => (
        <button aria-pressed={option.on} className="ol-toggle" key={option.key} type="button">
          {option.label}
        </button>
      ))}
    </div>
  );
}

/** Section titrée : un titre de niveau 2 et son contenu. */
export function TutorSection({ title, children }: { title: string; children: ReactNode }) {
  return (
    <section className="ol-section">
      <h2 className="ol-section-label">{title}</h2>
      {children}
    </section>
  );
}

/**
 * Bandeau d'aperçu. Il n'existe que sur la page de chantier, et il doit être
 * impossible de confondre ces écrans avec un parcours réel.
 */
export function TutorPreviewNotice({ t }: { t: Translator }) {
  return <p className="ol-alert ol-alert--info ol-prose">{t('tutor.preview.note')}</p>;
}
