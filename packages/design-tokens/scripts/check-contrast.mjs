// Échoue si une paire texte/fond déclarée dans tokens.json passe sous WCAG AA,
// en mode clair comme en mode sombre.
//
// Le fond de page du mode sert de support au calcul : une bordure ou un texte
// translucide se juge tel qu'il s'affiche, et non tel qu'il est écrit.
import { tokens, MODES, semanticColors, contrastRatio } from './lib.mjs';

const MIN = { normal: 4.5, large: 3 };
const failures = [];
const report = [];

for (const mode of MODES) {
  const colors = semanticColors(mode);
  const page = colors['surface.page'];

  for (const pair of tokens.a11yPairs) {
    const fg = colors[pair.fg];
    const bg = colors[pair.bg];
    if (!fg || !bg) {
      failures.push(`${mode}: token inconnu dans la paire ${pair.fg} / ${pair.bg}`);
      continue;
    }
    const ratio = contrastRatio(fg, bg, page);
    const min = MIN[pair.size ?? 'normal'];
    const ok = ratio >= min;
    report.push(
      `${ok ? 'ok  ' : 'ÉCHEC'} ${mode.padEnd(5)} ${pair.fg} sur ${pair.bg} = ${ratio.toFixed(2)}:1 (min ${min})`,
    );
    if (!ok) {
      failures.push(
        `${mode}: ${pair.fg} (${fg}) sur ${pair.bg} (${bg}) = ${ratio.toFixed(2)}:1, minimum ${min}:1`,
      );
    }
  }
}

console.log(report.join('\n'));

if (failures.length > 0) {
  console.error(`\nContraste WCAG AA non respecté (${failures.length}) :`);
  for (const f of failures) console.error(`  - ${f}`);
  process.exit(1);
}
console.log(
  `\nContraste WCAG AA : ${report.length} paires vérifiées sur les ${MODES.length} modes, toutes conformes.`,
);
