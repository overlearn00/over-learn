import type { Translator } from '@over-learn/i18n';
import { Avatar } from '@/components/avatar';
import type { Subject } from '@/lib/content';

/**
 * L'ACCUEIL DE L'ÉLÈVE, EN FIGURANT.
 *
 * Le même balisage et les mêmes classes que `/enfant` — en-tête de salutation,
 * carte de l'avatar et sa bulle, exercice du jour, matières — mais sans aucune
 * donnée réelle : ni enfant, ni série, ni progression. C'est ce qu'on montre
 * dans le cadre de téléphone de la page d'accueil et dans la démonstration.
 *
 * POURQUOI RECOPIER LE BALISAGE PLUTÔT QUE RÉUTILISER L'ÉCRAN. L'écran
 * `/enfant` lit une session, un enfant actif, une série en cours et trois
 * fonctions SQL. Le rendre sans session demanderait de lui passer partout des
 * valeurs fictives, donc de truffer de « si c'est une démonstration » un écran
 * qu'un enfant utilise vraiment. Un figurant séparé coûte un fichier ; l'autre
 * voie coûte une branche dans chaque écran du mode enfant.
 *
 * La conséquence est assumée et surveillée : si la maquette de l'accueil
 * change, ce figurant doit changer avec elle. C'est pour cela qu'il n'invente
 * AUCUNE classe — tout ce qu'il emploie existe déjà dans `globals.css`.
 */
export function DemoHome({
  t,
  subjects,
}: {
  t: Translator;
  /** Les matières actives, lues en base : ce sont des référentiels, pas du contenu. */
  subjects: Subject[];
}) {
  const name = t('demo.child.name');

  return (
    <div className="ol-child ol-child--bare ol-demo-home">
      <div className="ol-child__main">
        <header className="ol-child-header">
          <div>
            <p className="ol-greeting">{t('child.home.hello')}</p>
            {/* `h2` et non `h3` : ce bloc suit directement le `h1` de la page
                qui l'accueille (le bandeau de l'accueil public, l'écran de
                démonstration), et sauter un niveau de titre fait perdre le plan
                du document à un lecteur d'écran. Les titres des cartes qui
                suivent restent en `h3`. */}
            <h2 className="ol-greeting__name">{t('child.home.greeting', { name })}</h2>
          </div>
          <p className="ol-streak">{t('child.home.streak', { days: '7' })}</p>
        </header>

        <section className="ol-panel ol-panel--row">
          <Avatar
            choice={{ skin: 'skin-3', hair: 'hair-tresses', outfit: 'outfit-boheme' }}
            shapes={DEMO_SHAPES}
          />
          <p className="ol-bubble">{t('child.home.placeholder')}</p>
        </section>

        <section className="ol-outline-card">
          <p className="ol-eyebrow">{t('child.home.daily')}</p>
          <h3 className="ol-card-title">{t('demo.reading.title')}</h3>
          <p className="ol-card-meta">{t('child.home.level', { level: t('demo.child.level') })}</p>
        </section>

        <section className="ol-section">
          <h3 className="ol-section-label">{t('child.home.subjects')}</h3>
          <div className="ol-subject-row">
            {subjects.map((subject) => (
              <span className="ol-subject-button" key={subject.code}>
                {subject.shortLabel}
              </span>
            ))}
          </div>
        </section>
      </div>
    </div>
  );
}

/**
 * Les pièces d'avatar du figurant.
 *
 * `Avatar` attend une table « clé de pièce -> forme », qui vient normalement de
 * la base. Ici elle est posée à la main, parce qu'une démonstration ne doit pas
 * tomber en panne le jour où une pièce est dépubliée. Les trois formes
 * choisies existent dans le composant : teint 3, tresses, palette bohème.
 */
const DEMO_SHAPES: Record<string, string> = {
  'skin-3': 'skin-3',
  'hair-tresses': 'tresses',
  'outfit-boheme': 'boheme',
};
