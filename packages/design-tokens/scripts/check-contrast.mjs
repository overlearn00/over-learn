// Échoue si une paire texte/fond déclarée dans tokens.json passe sous WCAG AA,
// dans N'IMPORTE QUEL thème et n'importe quel mode.
//
// Pourquoi tous les thèmes et pas seulement celui par défaut : pendant la
// design v0, trois palettes coexistent et l'une d'elles sera choisie. Une
// palette qui ne passe pas AA ne doit pas pouvoir être présentée au choix.
import { tokens, themeKeys, themeOf, semanticColors, contrastRatio } from './lib.mjs';

const MIN = { normal: 4.5, large: 3 };
const failures = [];
const report = [];

for (const themeKey of themeKeys) {
  for (const mode of ['light', 'dark']) {
    const colors = semanticColors(mode, themeKey);
    for (const pair of tokens.a11yPairs) {
      const fg = colors[pair.fg];
      const bg = colors[pair.bg];
      const where = `${themeKey}/${mode}`;
      if (!fg || !bg) {
        failures.push(`${where}: token inconnu dans la paire ${pair.fg} / ${pair.bg}`);
        continue;
      }
      const ratio = contrastRatio(fg, bg);
      const min = MIN[pair.size ?? 'normal'];
      const ok = ratio >= min;
      report.push(
        `${ok ? 'ok  ' : 'ÉCHEC'} ${where.padEnd(8)} ${pair.fg} sur ${pair.bg} = ${ratio.toFixed(2)}:1 (min ${min})`,
      );
      if (!ok) {
        failures.push(
          `${where}: ${pair.fg} (${fg}) sur ${pair.bg} (${bg}) = ${ratio.toFixed(2)}:1, minimum ${min}:1`,
        );
      }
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
  `\nContraste WCAG AA : ${report.length} paires vérifiées sur ${themeKeys.length} thèmes ` +
    `(${themeKeys.map((k) => themeOf(k).label).join(', ')}), toutes conformes.`,
);
