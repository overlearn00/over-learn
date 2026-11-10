import Link from 'next/link';
import { redirect } from 'next/navigation';
import { ChildShell } from '@/components/child-shell';
import { Card } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { childEntryPath, mustEnterChildMode, requireOnboardedParent } from '@/lib/session';

/**
 * LA CARTE D'AIDE.
 *
 * Atteignable à tout moment depuis le mode enfant, sans condition. Elle ne
 * déclenche rien, n'alerte personne et ne journalise pas qui l'ouvre : aucune
 * tentative n'est enregistrée, aucune notification n'est créée.
 *
 * C'est le pendant assumé d'une décision écrite dans l'ADR : l'application ne
 * détecte pas la détresse d'un enfant, parce que détecter sans personne pour
 * lire serait une promesse qu'on ne tient pas. Alors on ne promet rien, et on
 * donne les numéros de ceux dont c'est le métier.
 */
export const dynamic = 'force-dynamic';

/**
 * Les trois numéros, dans cet ordre.
 *
 * Ils vivent ici et non en base : ce ne sont pas des contenus qu'Aïda règle,
 * ce sont les numéros publics français de l'aide à l'enfance, et leur ordre est
 * une décision — l'enfance en danger d'abord. Leurs libellés, eux, sont dans
 * `ui_strings` comme tout le reste.
 */
const HELP_LINES = ['119', '3114', '15'] as const;

export default async function HelpPage() {
  const { client, userId, state } = await requireOnboardedParent();
  const { t } = await getPage(client, state.locale);

  if (await mustEnterChildMode(userId)) redirect(childEntryPath('/enfant/aide'));

  return (
    <ChildShell t={t} tab="home">
      <h1 className="ol-screen-title">{t('help.title')}</h1>

      <Card>
        <p className="ol-prose">{t('help.intro')}</p>

        {/*
          LES NUMÉROS SONT DES LIENS `tel:` (revue de la phase D, point 12).

          Sur un téléphone — l'appareil pour lequel cet écran est dessiné — un
          numéro écrit en texte oblige à le retenir, à quitter l'application, à
          ouvrir le clavier et à le retaper. Au moment où un enfant ouvre cette
          carte, c'est exactement trois occasions d'abandonner.

          Le numéro et sa description sont deux clés distinctes : `tel:` ne
          supporte ni espace ni tiret, et le libellé, lui, doit rester lisible
          et traduisible. Une seule chaîne découpée par un `split` aurait fait
          dépendre un numéro d'urgence de la ponctuation d'une traduction.
        */}
        <ul className="ol-list ol-help-lines">
          {HELP_LINES.map((line) => (
            <li key={line}>
              <a className="ol-help-line" href={`tel:${t(`help.line.${line}.number`)}`}>
                <span className="ol-help-line__number">{t(`help.line.${line}.number`)}</span>
                <span className="ol-help-line__what">{t(`help.line.${line}.what`)}</span>
              </a>
            </li>
          ))}
        </ul>
      </Card>

      <p className="ol-muted ol-prose">{t('help.note')}</p>

      <nav className="ol-row">
        <Link className="ol-button" href="/enfant">
          {t('common.back')}
        </Link>
      </nav>
    </ChildShell>
  );
}
