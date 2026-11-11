# Brief — audit des PR 25 et 26 (recopié verbatim)

Reçu d'Ibrahima le 2026-11-11. Recopié mot pour mot avant toute
correction, comme le veut la règle du projet.

---

Audit by Claude of PR #25 and #26.

CI: the e2e failures on PR #25 and on main (cffb64b) are a GitHub runner DNS outage ("Temporary failure resolving security.ubuntu.com" while installing Playwright deps), not code. Re-run the failed jobs on main's latest Recette run so the redeploy goes through, then re-run PR #25's e2e and merge it after green (overlearn00). Note in TACHES.md (do not start): run e2e in the official Playwright container image so CI never depends on apt mirrors.

PR #26: fix before merge, then STOP for a last check:
1. delete_content / content_delete_check: plans are admin-only; for p_entity = 'plan' require is_staff(array['admin']), not admin or editor. pgTAP: an editor cannot delete a plan.
2. Exercise type change is only guarded in Next (lib/admin.ts), so import "update existing" and restore_content_revision can change the type of an exercise children already answered. Add a BEFORE UPDATE trigger on exercises: a type change is refused (clear error) unless the exercise is a draft, never published and has no attempts. Covers form, import and restore. pgTAP for all three paths.
3. "Never published" relies on the audit log only, so content published before the log existed (demo content inserted as published) counts as never published and becomes deletable. Also refuse deletion when any child data references it (reading progress for texts and lessons, attempts on linked exercises). pgTAP.
4. Skipped rows must not count as tries: in record_attempt (attempt_no and the max-tries check) and settled_exercise_answer, count outcome = 'answered' only.
5. Import preview: when "update existing" touches published content, say so ("N contenus publiés seront modifiés en ligne") before the write.
Report in French.
