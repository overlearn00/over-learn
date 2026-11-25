import { redirect } from 'next/navigation';
import { saveReadingPreferencesAction } from '@/app/enfant/lire/actions';
import { ChildShell } from '@/components/child-shell';
import { ReadingSettings } from '@/components/reading-settings';
import { ThemeSelect } from '@/components/theme-select';
import { getPage } from '@/lib/i18n';
import { readPreferences } from '@/lib/reading';
import { readThemeCookie } from '@/lib/theme-cookie';
import {
  childEntryPath,
  getActiveChild,
  mustEnterChildMode,
  requireOnboardedParent,
} from '@/lib/session';

/**
 * LE CONFORT DE LECTURE DE L'ÉLÈVE.
 *
 * Interligne, espacement des lettres, vitesse de lecture à voix haute et
 * police : des réglages qu'on pose une fois et qui suivent partout. Ils
 * vivaient dans un panneau dépliable au milieu de l'écran de lecture, où ils
 * prenaient la place du texte.
 *
 * Ce qui reste sur l'écran de lecture : les trois gestes fréquents de la
 * maquette — écouter, A− / A+, police dys.
 */
export const dynamic = 'force-dynamic';

export default async function ChildSettingsPage() {
  const { client, userId, state } = await requireOnboardedParent();
  const { locale, t } = await getPage(client, state.locale);

  if (await mustEnterChildMode(userId)) redirect(childEntryPath('/enfant/reglages'));

  const child = await getActiveChild(client, userId, locale);
  if (!child) redirect('/qui-joue');

  const { data: childRow } = await client
    .from('children')
    .select('reading_preferences')
    .eq('id', child.id)
    .maybeSingle();

  const theme = await readThemeCookie();

  return (
    <ChildShell t={t} tab="home">
      <h1 className="ol-screen-title">{t('child.settings.title')}</h1>
      <p className="ol-card-meta">{t('child.settings.intro')}</p>

      {/* LES COULEURS DE L'ÉCRAN, en premier et dans la même page que le
          reste du confort de lecture. C'est un réglage de la même nature que
          l'interligne : il se pose une fois et il suit l'enfant d'un appareil
          à l'autre. « Automatique » suit le téléphone ou la tablette. */}
      <ThemeSelect
        field
        label={t('child.settings.theme')}
        labels={{
          auto: t('theme.auto'),
          light: t('theme.light'),
          dark: t('theme.dark'),
        }}
        submitLabel={t('common.save')}
        theme={theme}
      />

      <ReadingSettings
        initial={readPreferences(childRow?.reading_preferences)}
        labels={{
          textSize: t('reading.text.size'),
          lineHeight: t('reading.line.height'),
          letterSpacing: t('reading.letter.spacing'),
          speed: t('speech.rate'),
          font: t('reading.font'),
          fonts: {
            lexend: t('reading.font.lexend'),
            atkinson: t('reading.font.atkinson'),
            opendyslexic: t('reading.font.opendyslexic'),
          },
          sizes: {
            small: t('reading.size.small'),
            medium: t('reading.size.medium'),
            large: t('reading.size.large'),
            xlarge: t('reading.size.xlarge'),
          },
          sample: t('child.settings.sample'),
        }}
        onSave={saveReadingPreferencesAction}
      />
    </ChildShell>
  );
}
