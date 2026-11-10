Audit of PR #17 and #18 (by Claude). Migrations in #17 approved. Fix, then merge in this order.

PR #17 (fix/revue-phase-d-ui) — add, then merge yourself after green CI (merge commit authored by overlearn00):
1. pgTAP for settled_exercise_answer: returns NULL while a try remains; returns the choice id once solved; returns it once tries are exhausted; raises OL010 for another family's session.
2. pgTAP for daily_exercise.done_today: false with no ended practice session today; false for an ended session with no answered attempt; true after one; respects the family timezone and app_now offset on a test account.

PR #18 (fix/admin-behind-parent-lock) — rebase on main after #17, fix, then STOP for a last check:
3. Same leak as listChildren, two more places: selectChildAction checks ownership through RLS only (passes for admin/support on ANY child) and espace-parent/enfants/[id]/progres reads the child by id only. Add .eq('parent_id', userId) to both, fix the now-false comments, and add an e2e: a family+staff account cannot select or view another family's child.
4. The admin gate reuses the 30-min parent unlock window: an editor working in /admin gets bounced to the PIN screen every 30 min, and a server action submitted after expiry redirects and loses the form. The threat is child mode, not elapsed time (admin is already behind aal2). Gate /admin on an explicit signed "child lock engaged" marker: set when entering child mode (selectChildAction / lockParentArea), cleared by a valid PIN. The parent area keeps its 30-min window. Tests: admin stays open after the unlock window expires when child mode was never engaged; admin asks the PIN after entering child mode.
5. child_metrics: solved_first_try and solved_without_hints use bool_or across all sessions, so a question failed twice (answer now revealed by settled_exercise_answer) then redone right first try in a later series counts as "first try". Compute both on the FIRST session in which the question was answered; keep solved as bool_or. pgTAP: series 1 fails Q twice, series 2 solves Q first try → solved=1, solved_first_try=0.
6. TACHES.md, phase F ideas (do not start): admin/support RLS select policies on parents/children/consents bypass the audited find_family path; decide whether family reads go only through audited functions.

Report in French: each point done / not done with the reason.
