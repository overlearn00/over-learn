# Brief phase 3d — reçu d'Ibrahima, verbatim

Reçu le 2026-11-07, après l'audit des PR #5, #6 et #7. Recopié mot pour mot.

```text
Phase 3 audit: PRs #5, #6, #7 are approved — merge them into main in order (#5, #6, #7), waiting for green CI on main after each. Stop on any conflict.

Then Phase 3d, on a new branch phase-3d (one PR to main). These items from docs/brief-phase-3.md were not delivered and not reported — deliver them:
1. Staff MFA (Supabase TOTP, AAL2): enrolment + challenge in /admin; enforce in the DB: `is_staff()` returns true only when `auth.jwt()->>'aal' = 'aal2'`. pgTAP: an aal1 staff member is refused everywhere (writes, find_family, staff_list, audit log). ADR.
2. Excel/CSV bulk import + export: downloadable template per content type; a DB function validates every row and returns a line-by-line report before writing anything; valid rows imported as `draft` in one transaction. Playwright: file with errors → report → fixed file → drafts created → publish → visible in child mode.
3. Media: Supabase Storage bucket(s) with RLS policies (staff write, published media readable), allowed types and max size, EXIF stripped, picker in editors.
4. Phone-sized live preview in the exercise and text editors, with the dys reading settings.
5. Restrict `content_publish_blocker` to staff.
Rule from now on: every final report must list each brief item NOT delivered, with the reason. Update TACHES.md.
```

## Note

Les points 1 à 4 ne figuraient pas dans `docs/brief-phase-3.md` — ce fichier
avait été rédigé par Claude, pas reçu d'Ibrahima, et c'est précisément ce qui a
conduit à la règle « tout brief reçu est recopié verbatim dans `docs/` ».
Le point 5 était un vrai oubli de la phase 3a.
