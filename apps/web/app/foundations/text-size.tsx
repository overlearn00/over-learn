'use client';

import { useEffect, useState } from 'react';

const STEP = 0.125;
const MIN = 0.875;
const MAX = 1.5;

/**
 * Taille de texte réglable (critère d'accessibilité du projet).
 * Agit sur le token --ol-text-scale, jamais sur une taille en dur : tout ce qui
 * est exprimé en rem suit automatiquement.
 */
export function TextSizeControls({
  labelIncrease,
  labelDecrease,
  labelReset,
}: {
  labelIncrease: string;
  labelDecrease: string;
  labelReset: string;
}) {
  const [scale, setScale] = useState(1);

  useEffect(() => {
    document.documentElement.style.setProperty('--ol-text-scale', String(scale));
  }, [scale]);

  return (
    <div style={{ display: 'flex', gap: 'var(--spacing-inline-sm)', flexWrap: 'wrap' }}>
      <button
        type="button"
        className="ol-button"
        onClick={() => setScale((value) => Math.max(MIN, value - STEP))}
      >
        {labelDecrease}
      </button>
      <button type="button" className="ol-button" onClick={() => setScale(1)}>
        {labelReset}
      </button>
      <button
        type="button"
        className="ol-button"
        onClick={() => setScale((value) => Math.min(MAX, value + STEP))}
      >
        {labelIncrease}
      </button>
    </div>
  );
}
