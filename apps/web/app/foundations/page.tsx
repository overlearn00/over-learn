import Link from 'next/link';
import { notFound } from 'next/navigation';
import {
  componentTokens,
  semanticColorTokens,
  modelessTokens,
  tokenMeta,
} from '@over-learn/design-tokens';
import { createAnonClient, createSignedInClient } from '@over-learn/db';
import {
  createServerTranslator,
  formatDateTime,
  formatNumber,
  getDirection,
  LOCALES,
  resolveLocale,
  type Locale,
} from '@over-learn/i18n';
import { demoAccounts, foundationsPageEnabled } from '@/lib/env';
import { TextSizeControls } from './text-size';

/**
 * PAGE DE PREUVE DE LA PHASE 0.
 *
 * Elle ne fait partie d'aucun parcours produit. Son seul rôle : rendre
 * vérifiable, à l'œil, ce que les règles non négociables promettent —
 * tokens appliqués, textes venant de la base, heure applicative décalable,
 * et cloisonnement des données entre deux familles.
 *
 * Fermée par défaut (OVERLEARN_FOUNDATIONS_PAGE), parce qu'elle se connecte à
 * des comptes de démonstration.
 */

type Row = { label: string; value: string; ok?: boolean };

async function probeTime(locale: Locale): Promise<Row[]> {
  const { parentA } = demoAccounts();
  if (!parentA.email || !parentA.password) return [];

  const { client, userId } = await createSignedInClient(parentA.email, parentA.password);

  // Sans argument : app_now rend l'heure réelle (le paramètre a une valeur par défaut).
  const real = await client.rpc('app_now', {});
  const shifted = await client.rpc('app_now', { p_parent_id: userId });

  if (real.error || shifted.error) {
    return [
      { label: 'app_now', value: real.error?.message ?? shifted.error?.message ?? '', ok: false },
    ];
  }

  const realDate = new Date(real.data as string);
  const shiftedDate = new Date(shifted.data as string);
  const deltaDays = Math.round((shiftedDate.getTime() - realDate.getTime()) / 86_400_000);

  return [
    { label: 'realTime', value: formatDateTime(realDate, locale) },
    { label: 'shiftedTime', value: formatDateTime(shiftedDate, locale), ok: deltaDays !== 0 },
    { label: 'deltaDays', value: formatNumber(deltaDays, locale), ok: deltaDays !== 0 },
  ];
}

async function probeIsolation(locale: Locale): Promise<Row[]> {
  const { parentA, parentB } = demoAccounts();
  if (!parentA.email || !parentA.password || !parentB.email || !parentB.password) return [];

  const a = await createSignedInClient(parentA.email, parentA.password);
  const b = await createSignedInClient(parentB.email, parentB.password);

  const childrenA = await a.client.from('children').select('id, first_name');
  const childrenB = await b.client.from('children').select('id, first_name');

  // La vraie preuve : la famille A demande explicitement les enfants de la
  // famille B. La requête aboutit, mais la RLS ne renvoie aucune ligne.
  const idsOfB = (childrenB.data ?? []).map((child) => child.id as string);
  const crossRead =
    idsOfB.length > 0
      ? await a.client.from('children').select('id').in('id', idsOfB)
      : { data: [], error: null };

  const anon = createAnonClient();
  const anonChildren = await anon.from('children').select('id');

  return [
    {
      label: 'childrenA',
      value: formatNumber((childrenA.data ?? []).length, locale),
      ok: (childrenA.data ?? []).length > 0,
    },
    {
      label: 'childrenB',
      value: formatNumber((childrenB.data ?? []).length, locale),
      ok: (childrenB.data ?? []).length > 0,
    },
    {
      label: 'crossRead',
      value: formatNumber((crossRead.data ?? []).length, locale),
      ok: (crossRead.data ?? []).length === 0,
    },
    {
      label: 'anonChildren',
      value: formatNumber((anonChildren.data ?? []).length, locale),
      ok: (anonChildren.data ?? []).length === 0,
    },
  ];
}

async function probeContent(locale: Locale): Promise<Row[]> {
  const { parentA } = demoAccounts();
  if (!parentA.email || !parentA.password) return [];

  // Un parent connecté, et non un visiteur : le contenu ne se lit plus sans
  // compte (ADR 0096).
  const { client } = await createSignedInClient(parentA.email, parentA.password);
  const published = await client.from('exercises').select('id').eq('status', 'published');
  const drafts = await client.from('exercises').select('id').eq('status', 'draft');

  return [
    {
      label: 'publishedExercises',
      value: formatNumber((published.data ?? []).length, locale),
      ok: (published.data ?? []).length > 0,
    },
    {
      label: 'draftExercises',
      value: formatNumber((drafts.data ?? []).length, locale),
      ok: (drafts.data ?? []).length === 0,
    },
  ];
}

function ProbeTable({ rows, labelOf }: { rows: Row[]; labelOf: (key: string) => string }) {
  return (
    <table style={{ borderCollapse: 'collapse', inlineSize: '100%' }}>
      <tbody>
        {rows.map((row) => (
          <tr key={row.label}>
            <th
              scope="row"
              style={{
                textAlign: 'start',
                paddingBlock: 'var(--spacing-inline-xs)',
                paddingInlineEnd: 'var(--spacing-inline-md)',
                fontWeight: 'normal',
                color: 'var(--color-text-secondary)',
              }}
            >
              {labelOf(row.label)}
            </th>
            <td
              style={{
                paddingBlock: 'var(--spacing-inline-xs)',
                fontVariantNumeric: 'tabular-nums',
              }}
            >
              {row.value}
            </td>
            <td
              style={{
                paddingInlineStart: 'var(--spacing-inline-md)',
                color:
                  row.ok === undefined
                    ? 'var(--color-text-muted)'
                    : row.ok
                      ? 'var(--color-feedback-success-fg)'
                      : 'var(--color-feedback-error-fg)',
              }}
            >
              {row.ok === undefined ? '' : row.ok ? '✓' : '✗'}
            </td>
          </tr>
        ))}
      </tbody>
    </table>
  );
}

// Lecture de la base à chaque requête : aucun prérendu au build, sinon le
// build exigerait une base joignable et figerait les textes.
export const dynamic = 'force-dynamic';

export default async function FoundationsPage({
  searchParams,
}: {
  searchParams: Promise<{ lang?: string; dir?: string }>;
}) {
  if (!foundationsPageEnabled()) notFound();

  const params = await searchParams;
  const locale = resolveLocale(params.lang);
  const direction = params.dir === 'rtl' ? 'rtl' : getDirection(locale);

  const t = await createServerTranslator(createAnonClient(), locale);

  const [time, isolation, content] = await Promise.all([
    probeTime(locale).catch((error: Error) => [
      { label: 'app_now', value: error.message, ok: false },
    ]),
    probeIsolation(locale).catch((error: Error) => [
      { label: 'crossRead', value: error.message, ok: false },
    ]),
    probeContent(locale).catch((error: Error) => [
      { label: 'publishedExercises', value: error.message, ok: false },
    ]),
  ]);

  const labelOf = (key: string) => t(`foundations.label.${key}`) || key;

  return (
    <main
      dir={direction}
      style={{
        padding: 'var(--spacing-page-gutter)',
        display: 'flex',
        flexDirection: 'column',
        gap: 'var(--spacing-stack-lg)',
      }}
    >
      <header style={{ display: 'flex', flexDirection: 'column', gap: 'var(--spacing-stack-sm)' }}>
        <h1>{t('foundations.title')}</h1>
        <p className="ol-reading">{t('foundations.intro')}</p>
        <nav style={{ display: 'flex', gap: 'var(--spacing-inline-md)', flexWrap: 'wrap' }}>
          <span style={{ color: 'var(--color-text-muted)' }}>{t('common.language')}</span>
          {LOCALES.map((code) => (
            <Link key={code} href={`/foundations?lang=${code}&dir=${direction}`}>
              {code}
            </Link>
          ))}
          <span style={{ color: 'var(--color-text-muted)' }}>{t('common.direction')}</span>
          {(['ltr', 'rtl'] as const).map((value) => (
            <Link key={value} href={`/foundations?lang=${locale}&dir=${value}`}>
              {value}
            </Link>
          ))}
        </nav>
      </header>

      <section className="ol-card">
        <h2>{t('foundations.section.time')}</h2>
        <ProbeTable rows={time} labelOf={labelOf} />
      </section>

      <section className="ol-card">
        <h2>{t('foundations.section.rls')}</h2>
        <ProbeTable rows={isolation} labelOf={labelOf} />
        <ProbeTable rows={content} labelOf={labelOf} />
      </section>

      <section className="ol-card">
        <h2>{t('foundations.section.strings')}</h2>
        <ProbeTable
          rows={[
            { label: 'appName', value: t('app.name') },
            // Clé absente en anglais : prouve le repli sur le français.
            { label: 'fallbackDemo', value: t('foundations.missingDemo') },
            // Clé inexistante : prouve qu'aucune clé brute n'atteint l'écran.
            {
              label: 'unknownKey',
              value: t('demo.cle.inexistante'),
              ok: t('demo.cle.inexistante') === '',
            },
          ]}
          labelOf={(key) => key}
        />
      </section>

      <section className="ol-card">
        <h2>{t('foundations.section.tokens')}</h2>
        <div
          style={{
            display: 'grid',
            gridTemplateColumns: 'repeat(auto-fill, minmax(12rem, 1fr))',
            gap: 'var(--spacing-inline-sm)',
          }}
        >
          {semanticColorTokens.map((token) => (
            <div
              key={token.token}
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: 'var(--spacing-inline-sm)',
                border: 'var(--ol-border-hairline) solid var(--color-border-subtle)',
                borderRadius: 'var(--radius-control)',
                padding: 'var(--spacing-inline-xs)',
              }}
            >
              <span
                aria-hidden
                style={{
                  display: 'inline-block',
                  inlineSize: 'var(--spacing-stack-md)',
                  blockSize: 'var(--spacing-stack-md)',
                  borderRadius: 'var(--radius-control)',
                  border: 'var(--ol-border-hairline) solid var(--color-border-default)',
                  backgroundColor: `var(${token.cssVar})`,
                }}
              />
              <code style={{ fontFamily: 'var(--font-mono)', fontSize: 'var(--text-caption)' }}>
                {token.token}
              </code>
            </div>
          ))}
        </div>
        <p style={{ color: 'var(--color-text-muted)', fontSize: 'var(--text-caption)' }}>
          <code>{tokenMeta.name}</code>
          <output>
            {formatNumber(
              semanticColorTokens.length + modelessTokens.length + componentTokens.length,
              locale,
            )}
          </output>
        </p>
      </section>

      <section className="ol-card">
        <h2>{t('foundations.section.reading')}</h2>
        <TextSizeControls
          labelIncrease={t('foundations.action.increaseText')}
          labelDecrease={t('foundations.action.decreaseText')}
          labelReset={t('foundations.action.resetText')}
        />
        <p className="ol-reading">{t('foundations.intro')}</p>
      </section>
    </main>
  );
}
