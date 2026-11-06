// Échoue si une paire texte/fond déclarée dans tokens.json passe sous WCAG AA,
// dans le thème clair OU dans le thème sombre.
import { tokens, semanticColors, contrastRatio } from './lib.mjs';

const MIN = { normal: 4.5, large: 3 };
const failures = [];
const report = [];

for (const theme of ['light', 'dark']) {
  const colors = semanticColors(theme);
  for (const pair of tokens.a11yPairs) {
    const fg = colors[pair.fg];
    const bg = colors[pair.bg];
    if (!fg || !bg) {
      failures.push(`${theme}: token inconnu dans la paire ${pair.fg} / ${pair.bg}`);
      continue;
    }
    const ratio = contrastRatio(fg, bg);
    const min = MIN[pair.size ?? 'normal'];
    const ok = ratio >= min;
    report.push(
      `${ok ? 'ok  ' : 'ÉCHEC'} ${theme.padEnd(5)} ${pair.fg} sur ${pair.bg} = ${ratio.toFixed(2)}:1 (min ${min})`,
    );
    if (!ok) {
      failures.push(
        `${theme}: ${pair.fg} (${fg}) sur ${pair.bg} (${bg}) = ${ratio.toFixed(2)}:1, minimum ${min}:1`,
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
console.log(`\nContraste WCAG AA : ${report.length} paires vérifiées, toutes conformes.`);
