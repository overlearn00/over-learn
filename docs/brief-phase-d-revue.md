Phase D live review (by Claude, on over-learn.vercel.app, 10 Nov 2026). Save this brief verbatim as docs/brief-phase-d-revue.md, then fix. Two PRs.

PR A — fix/revue-phase-d-ui (UI only, no migration: merge yourself after green CI, merge commit authored by overlearn00)

1. Admin dashboard "Exercices par statut" shows 0 for every status while /admin/exercices lists 4 (3 published, 1 draft). Fix the count query (suspect a select * or a column the role cannot read, e.g. correct_choice_id). Add an e2e assertion: dashboard counts == list counts on seed data.
2. Daily series shows a comprehension question without its source text ("Pourquoi Lina hésite-t-elle au rayon fruits ?"). Add a "Relire le texte" link that opens the reader and returns to the same question.
3. Answer feedback: also show the correct answer text ("La bonne réponse : …") above "Pourquoi".
4. End-of-series screen is one line + two buttons. Make it the reward moment: avatar with a message, score phrased positively, badges earned during this series, one coral CTA for the next step, secondary "Retour à l'accueil".
5. Child home: (a) badge rail says "À gagner" while "Premier pas" is earned: show earned badges first; (b) remove the double greeting ("Bonjour" + "Salut Lina"); (c) mobile: "Exercice du jour" first, before avatar/streak/help/badges; (d) once today's series is done, show a done state and offer another series.
6. Reader (text + lesson): (a) mobile: no fixed-height box with inner scroll, let the page scroll; (b) one coral button per screen: "Passer aux questions" stays coral, "Écouter" becomes secondary; (c) each word is a Tab stop (~150): make the text one Tab stop with arrow-key navigation between words (roving tabindex), Enter/Space reads the word; (d) tapping a word switches the main button to "Arrêter la lecture": a word tap must read that word only.
7. French typography at render time (stored content untouched): insert U+202F before : ; ! ? » % and after «, so no guillemet starts a line. One shared presentation helper with unit tests.
8. Progression: big numbers, one bar per subject, streak, earned badges, use the content width (today a ~430 px column on 1440 px).
9. Badges page: a visual per badge, clear earned vs locked states.
10. Avatar editor: replace the 30+ radio list with visual chips in a grid: skin tones as swatches from the 8 charter tokens, live preview updating on selection, locked items show the badge to earn. Keep radiogroup semantics and keyboard access.
11. Cours filters: visible selected state; label the two rows ("Type", "Matière") so the two "Tout" are not ambiguous.
12. Help page: phone numbers as tel: links.
13. Profile menu trigger "Lina" must be a real button (keyboard, aria-expanded).
    All strings via ui_strings, all styles via tokens, logical CSS properties only.

PR B — fix/admin-behind-parent-lock (auth/proxy + migration: open the PR and STOP, Claude audits before merge) 14. After "Sortir du mode enfant" the parent lock screen shows, but typing /admin opens the admin panel without the PIN (staff session still aal2). While child mode or the parent lock is engaged on this browser, /admin and /espace-parent/* must require the parent PIN (same lock flow). Enforce in proxy.ts AND server-side in the admin layout. e2e test: enter child mode → go to /admin → expect the lock screen. 15. Metrics disagree for the same run (Q1 wrong then right, Q2 right): end screen "2 bonnes réponses sur 2", Progression "Questions répondues 3 / Bonnes réponses 2 / sans aide 2". Define metrics once in SQL (one function returning: exercises attempted (distinct), solved, solved first try, hints used), used by the end screen, Progression and later the parent area. Nothing computed in Next.js. pgTAP test on that function.

Final report in French: each point done / not done with the reason. Re-measure answer validation latency (3–5 s today) after the cdg1 region change.
