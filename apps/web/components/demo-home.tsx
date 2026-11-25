import type { Translator } from '@over-learn/i18n';
import { Avatar } from '@/components/avatar';
import type { Subject } from '@/lib/content';
import { subjectTone } from '@/lib/subject-tone';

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
            {/* UNE SEULE SALUTATION, et elle est à nous.
                Le figurant empruntait les textes de l'écran réel : « Bonjour »
                puis « Salut Lina », donc deux salutations l'une au-dessus de
                l'autre. La clé est maintenant propre à l'aperçu, et Aïda la
                change sans toucher à l'accueil de l'élève.

                `h2` et non `h3` : ce bloc suit directement le `h1` de la page
                qui l'accueille (le bandeau de l'accueil public, l'écran de
                démonstration), et sauter un niveau de titre fait perdre le plan
                du document à un lecteur d'écran. Les titres des cartes qui
                suivent restent en `h3`. */}
            <h2 className="ol-greeting__name">{t('site.preview.greeting', { name })}</h2>
          </div>
          <p className="ol-streak">{t('child.home.streak', { days: '7' })}</p>
        </header>

        <section className="ol-panel ol-panel--row">
          <Avatar
            choice={{ skin: 'skin-3', hair: 'hair-tresses', outfit: 'outfit-boheme' }}
            shapes={DEMO_SHAPES}
          />
          {/* ET UN MESSAGE QUI DONNE ENVIE.
              La bulle reprenait `child.home.placeholder` — « Les exercices
              arrivent très bientôt » — qui est le texte d'un écran VIDE. Sur
              la page qui doit convaincre un parent, elle annonçait donc un
              produit pas encore prêt. Clé propre, et modifiable par Aïda. */}
          <p className="ol-bubble">{t('site.preview.message')}</p>
        </section>

        <section className="ol-outline-card">
          <p className="ol-eyebrow">{t('child.home.daily')}</p>
          <h3 className="ol-card-title">{t('demo.reading.title')}</h3>
          <p className="ol-card-meta">{t('child.home.level', { level: t('demo.child.level') })}</p>
        </section>

        <section className="ol-section">
          <h3 className="ol-section-label">{t('child.home.subjects')}</h3>
          <div className="ol-subject-row">
            {subjects.map((subject, index) => (
              <span
                className="ol-subject-button"
                data-subject-tone={subjectTone(index)}
                key={subject.code}
              >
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
