import Link from 'next/link';
import type { Translator } from '@over-learn/i18n';
import { Card } from '@/components/ui';

/**
 * CE QUE VOIT L'ENFANT QUAND L'ACCÈS EST FERMÉ.
 *
 * Pas de prix, pas de bouton d'achat : un enfant n'a rien à acheter. On lui dit
 * ce qui est en pause, ce qui reste (sa progression, ses badges — personne ne
 * lui retire ce qu'il a construit), et qu'il doit prévenir un adulte.
 */
export function Paywall({ t }: { t: Translator }) {
  return (
    <Card>
      <h2>{t('paywall.title')}</h2>
      <p className="ol-prose">{t('paywall.body')}</p>
      <p className="ol-prose">{t('paywall.ask.parent')}</p>
      <nav className="ol-row">
        <Link className="ol-button" href="/enfant/progres">
          {t('progress.title')}
        </Link>
        <Link className="ol-button" href="/enfant/badges">
          {t('badges.title')}
        </Link>
      </nav>
    </Card>
  );
}
