PR #19 audited by Claude: migrations approved. Before merging, two code-only fixes (no re-audit needed):
1. packages/i18n/src/message.ts: '#' and {var} numbers must go through Intl.NumberFormat(locale) (rule: numbers via Intl), e.g. 1000 -> "1 000" in fr. Unit test.
2. Same file: replace `name in vars` with Object.hasOwn(vars, name) so {constructor} or {toString} never resolve to inherited properties. Unit test.
Then merge after green CI (including e2e), merge commit authored by overlearn00, watch the Recette deploy.
Add to TACHES.md, phase F: the admin must validate ICU syntax (balanced braces, plural has an `other` branch) when a ui_string is saved, so a typo never shows raw braces to a child.
Report in French.
