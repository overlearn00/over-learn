import Link from 'next/link';
import { notFound } from 'next/navigation';
import {
  componentTokens,
  designThemes,
  semanticColorTokens,
  themeAttribute,
  tokenMeta,
} from '@over-learn/design-tokens';
import { Card, Submit } from '@/components/ui';
import { chooseDesignThemeAction } from '@/app/dev/themes/actions';
import { resolvedDesignTheme } from '@/lib/design-theme';
import { devThemesEnabled } from '@/lib/env';

/**
 * PAGE DE CHOIX DU THÈME — DESIGN V0.
 *
 * Elle ne fait partie d'aucun parcours produit, et disparaîtra avec les deux
 * thèmes non retenus. Son rôle : montrer les trois directions côte à côte, en
 * clair ET en sombre, avec les mêmes composants, pour que le choix se fasse sur
 * ce qu'on voit et non sur un nom de couleur.
 *
 * AUCUN TEXTE D'INTERFACE N'EST ÉCRIT ICI, et aucun n'est allé dans
 * `ui_strings` : tout ce qui s'affiche vient de `tokens.json` — libellés des
 * thèmes, phrase de présentation, noms de tokens, valeurs. C'est volontaire à
 * double titre. D'abord la règle « rien en dur » tient sans exception. Ensuite
 * Aïda gère le contenu du produit : des libellés de chantier dans son écran de
 * traduction seraient du bruit qu'elle ne pourrait ni comprendre ni supprimer.
 *
 * Les phrases de présentation servent aussi d'échantillon typographique : ce
 * sont de vraies phrases françaises, avec accents et ponctuation, donc elles
 * disent mieux qu'un alphabet ce que donne une police.
 */
export const dynamic = 'force-dynamic';

type DesignTheme = (typeof designThemes)[number];

/** Les deux modes affichés côte à côte, forcés par data-theme. */
const MODES = ['light', 'dark'] as const;
type Mode = (typeof MODES)[number];

/** Les trois familles de lecture proposées, et le token qui porte chacune. */
const READING_FONTS = [
  { key: 'lexend', cssVar: '--ol-reading-font-lexend' },
  { key: 'atkinson', cssVar: '--ol-reading-font-atkinson' },
  { key: 'opendyslexic', cssVar: '--ol-reading-font-opendyslexic' },
] as const;

/**
 * Les écrans à regarder dans le thème choisi. Ce sont des adresses, pas des
 * libellés : elles s'affichent telles quelles, et restent justes même quand le
 * titre de l'écran change.
 */
const SCREENS = [
  '/',
  '/connexion',
  '/qui-joue',
  '/enfant',
  '/espace-parent',
  '/admin/familles',
] as const;

/** Les couleurs les plus parlantes d'abord : la palette avant les détails. */
const HEADLINE_TOKENS = [
  'brand.primary',
  'brand.accent',
  'surface.page',
  'surface.card',
  'text.primary',
  'text.link',
] as const;

/** Lecture d'une couleur résolue. Les valeurs viennent de la sortie générée. */
function colorOf(theme: DesignTheme, mode: Mode, token: string): string {
  return (theme[mode] as Record<string, string>)[token] ?? '';
}

function Swatch({ value }: { value: string }) {
  // La valeur vient de tokens.json : aucune couleur n'est écrite ici.
  return <span className="ol-swatch" style={{ backgroundColor: value }} />;
}

export default async function DevThemesPage() {
  if (!devThemesEnabled()) notFound();

  const active = await resolvedDesignTheme();
  const activeLine = `${themeAttribute} = ${active}`;
  const chosenMark = (label: string): string => `${label} ✓`;
  const panelTitle = (key: string, mode: Mode): string => `${key} / ${mode}`;

  return (
    <main className="ol-page">
      <h1>{tokenMeta.name}</h1>
      <p className="ol-muted">{tokenMeta.$comment}</p>

      {/* Choix du thème : un formulaire par thème, le libellé du bouton EST le
          nom du thème. Le thème rendu actuellement est marqué. */}
      <Card>
        <div className="ol-row">
          {designThemes.map((theme) => (
            <form action={chooseDesignThemeAction} key={theme.key}>
              <input name="theme" type="hidden" value={theme.key} />
              {theme.key === active ? (
                <Submit label={chosenMark(theme.label)} variant="primary" />
              ) : (
                <Submit label={theme.label} />
              )}
            </form>
          ))}
        </div>
        <p className="ol-hint">{activeLine}</p>
      </Card>

      {/* Les écrans réels, à ouvrir dans le thème choisi. */}
      <Card>
        <ul className="ol-list">
          {SCREENS.map((href) => (
            <li key={href}>
              <Link href={href}>{href}</Link>
            </li>
          ))}
        </ul>
      </Card>

      {/* Les trois thèmes, chacun en clair et en sombre. */}
      {designThemes.map((theme) => (
        <section className="ol-stack" key={theme.key}>
          <h2>{theme.label}</h2>
          <p className="ol-muted">{theme.note}</p>

          <div className="ol-theme-modes">
            {MODES.map((mode) => (
              <div
                className="ol-theme-panel"
                data-theme={mode}
                key={mode}
                {...{ [themeAttribute]: theme.key }}
              >
                <h3>{panelTitle(theme.key, mode)}</h3>

                {/* Composants, dans ce thème et ce mode. */}
                <div className="ol-hero">
                  <p>{theme.note}</p>
                </div>

                <div className="ol-row">
                  <span className="ol-button ol-button--primary">{theme.label}</span>
                  <span className="ol-button ol-button--accent">{theme.key}</span>
                  <span className="ol-button">{mode}</span>
                </div>

                <div className="ol-highlight">
                  <p>{theme.label}</p>
                </div>

                <div className="ol-alert ol-alert--success">{theme.key}</div>
                <div className="ol-alert ol-alert--error">{theme.key}</div>
                <div className="ol-alert ol-alert--info">{theme.key}</div>

                <div className="ol-field">
                  <label htmlFor={`sample-${theme.key}-${mode}`}>{theme.label}</label>
                  <input
                    className="ol-input"
                    defaultValue={theme.label}
                    id={`sample-${theme.key}-${mode}`}
                    readOnly
                  />
                </div>

                {/* Échantillons de lecture : la même phrase dans les trois
                    polices proposées en réglages de lecture. */}
                {READING_FONTS.map((font) => (
                  <div className="ol-prose" key={font.key}>
                    <p className="ol-hint">{font.key}</p>
                    <p style={{ fontFamily: `var(${font.cssVar})` }}>{theme.note}</p>
                  </div>
                ))}

                {/* Les couleurs en tête, nom et valeur : une pastille seule
                    serait illisible pour qui ne distingue pas les teintes. */}
                {HEADLINE_TOKENS.map((token) => (
                  <div className="ol-swatch-row" key={token}>
                    <Swatch value={colorOf(theme, mode, token)} />
                    <span>{token}</span>
                    <span>{colorOf(theme, mode, token)}</span>
                  </div>
                ))}
              </div>
            ))}
          </div>
        </section>
      ))}

      {/* Inventaire complet : toutes les couleurs semantic, dans les trois
          thèmes, pour vérifier qu'aucune ne manque nulle part. */}
      <section className="ol-stack">
        <h2>{semanticColorTokens.length}</h2>
        <table>
          <thead>
            <tr>
              <th scope="col">{themeAttribute}</th>
              {designThemes.flatMap((theme) =>
                MODES.map((mode) => (
                  <th key={panelTitle(theme.key, mode)} scope="col">
                    {panelTitle(theme.key, mode)}
                  </th>
                )),
              )}
            </tr>
          </thead>
          <tbody>
            {semanticColorTokens.map(({ token }) => (
              <tr key={token}>
                <th scope="row">{token}</th>
                {designThemes.flatMap((theme) =>
                  MODES.map((mode) => (
                    <td key={panelTitle(theme.key, mode)}>
                      <Swatch value={colorOf(theme, mode, token)} />
                      {colorOf(theme, mode, token)}
                    </td>
                  )),
                )}
              </tr>
            ))}
          </tbody>
        </table>
      </section>

      {/* Les tokens de composant sont communs aux trois thèmes : on les liste
          pour montrer qu'un thème ne touche QUE des couleurs. */}
      <section className="ol-stack">
        <h2>{componentTokens.length}</h2>
        <ul className="ol-list">
          {componentTokens.map(({ token, cssVar }) => (
            <li className="ol-hint" key={token}>
              {token}
              {cssVar}
            </li>
          ))}
        </ul>
      </section>
    </main>
  );
}
