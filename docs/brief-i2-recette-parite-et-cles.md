# Brief — I2 : la vraie Recette, la parité visuelle, et les six clés

> Brief reçu d'Ibrahima le 07/12/2026, recopié **verbatim** ci-dessous avant
> toute ligne de code (règle `CLAUDE.md`). Il porte sur la PR #41, qui reste en
> brouillon jusqu'à ce que ses points 1 à 3 soient faits.

Audit of PR #41 (I2) by Claude: security and tests are solid, but we are drifting. Before any I3 work:
1. REAL BACKEND FIRST. Every iOS test so far runs against the DEBUG TestBackend; the app has never talked to Recette. Ibrahima gives you the Recette host and the publishable key (both public) and his Team ID for Local.xcconfig. Then run the full I2 journey against Recette with a dedicated test account he creates (sign in, consent, PIN, create/edit/delete a [QA] child, Qui joue, lock, account deletion on a throwaway account). Report each step with what really happened.
2. VISUAL PARITY NOW, not in I6. The I2 screens are stacked outlined buttons (parent home, Qui joue, lock). Port the web design v2 components: parent home with one card per child (avatar, progress ring per subject, last activity) like /espace-parent on the web; Qui joue with avatars and large tappable cards; icons from the same set as the web; one coral accent per screen. Screenshots light/dark, iPhone SE + large iPhone, side by side with the matching web screen.
3. The 6 missing ui_strings: add them in a migration (insert-only, texts from docs/ios/i2-cles-manquantes.md, Aïda can reword in the admin later). A Release build must never show an empty title. This PR then stops for audit.
4. Save the briefs: docs/brief-orchestration.md (my previous message, verbatim) and docs/brief-i2.md. Every unit of work from now on starts with its brief saved.
Keep PR #41 in draft until 1–3 are done. Report in French, short.
