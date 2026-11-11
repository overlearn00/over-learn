# Brief — corrections de la recette manuelle (verbatim)

> Brief reçu d'Ibrahima le 11 novembre 2026, après son audit du rapport
> `docs/recette-manuelle-2026-11-11.md`. Recopié mot pour mot.

Report reviewed by Claude. Good report.

PR #24: do NOT merge as is. It deletes ~350 lines of the "Fait" history in TACHES.md without archiving them. Restore TACHES.md from main, re-apply only your new lines, then merge after green CI (overlearn00).

Then fix the report's bugs in two PRs: fix/recette-ui (no migration: merge after green CI) and fix/recette-db (any migration, RLS or audit change: STOP for audit). Brief verbatim first (docs/brief-recette-corrections.md). Precisions by bug number:
1. On OL012 (exercise no longer available) mark the item skipped in the session and go to the next question with a neutral message; the end screen counts answered items only. e2e: unpublish an exercise mid-series, the child continues.
2. Child-facing content must be published regardless of the caller's role: filter status='published' (and publish_at) explicitly in lib/content.ts AND in any SQL that builds a series. e2e: a staff account in child mode never sees a draft.
3. One source of truth for the child limit: app_settings.max_children_per_account, set to 2 (what is announced today), enforced in SQL by child creation, read by the site and the subscription page. Per-plan limits come later, when Ibrahima fixes the offer. pgTAP: third child refused.
4. Keep the submitted values when a content form is refused (useActionState or equivalent).
5. Edit screens: exercise type (drafts never attempted only), subject, level, linked text; text slug (drafts only), subject, level.
6–8. Export format == import format for texts, exercises and lessons; import updates by stable key (slug / exercise external key) with an explicit "update existing" choice; staff-only exercise export includes the correct answer; add the lesson export button; fix the [kind] route branch; a lesson is imported all-or-nothing. Round-trip e2e per type.
9–10. Audit creations, saves and restores of content (title snapshot); journal rows show title and time (Intl).
11. publish_at editable in the edit form. 12. History shows time, author and a preview before restore.
13. Add an "À revoir" list (exercises not solved first try in their first session), computed in SQL; keep the existing numbers.
14. Account deletion: exact, case-sensitive match of the localized confirmation word.
17. Disable "Publier" with the reason when not publishable.
18. Allow deleting a draft that was never published and never attempted (exercise, text, lesson, FAQ) and a plan with no stripe_price_id, guarded in SQL; then remove the two [QA] leftovers.
19. Abandoning a series shows the end screen. 20. Log empty family searches as "search without result", WITHOUT storing the searched email. 22. The locking attempt says the area is now locked. 23. No area links on the lock screen. 24. Fix the "Code oublié" wording. 25. Format the domain list with Intl.ListFormat. 15–16. Page titles; keep the email after a failed sign-in.
21 (English corpus): note in TACHES.md, not now.
Report in French: each number done / not done with the reason.
