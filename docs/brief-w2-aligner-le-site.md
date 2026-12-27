# Brief W2 — align the website with the two apps

Written by Claude (lead session) on 2026-12-27, not by Ibrahima. His goal: the website
and both apps behave the same. Parity goes both ways: where the apps behave better, the
website follows.

1. Plans page (`apps/web/app/admin/formules/page.tsx`): when the read fails, show the
   error, never an empty list.
2. Settings: an emptied number is refused, never written as zero. Same rule and same
   message as the apps. An emptied time shift in the simulation is refused too: returning
   to real time has its own button.
3. Ask for a confirmation before removing a role, resetting a test family, deleting the
   demo content and publishing a legal text. Reuse the confirmation the site already has
   for deleting content, and the texts that already exist. For a legal text, name its type
   and its version, and refuse while the typed text is not saved.
4. One migration for two rules that only live in the screens today:
   - deleting an image is for administrators only (`media_write_staff` accepts an editor);
   - the address identifier of a text no longer changes once it has left draft.

   pgTAP tests must try the forbidden access. First check that no legitimate path in the
   three clients relies on the current behaviour: import with "Mettre à jour", restoring a
   revision, seeding.
5. `admin.nav.notYet` is not used by anyone any more: remove it in that same migration,
   unless a TestFlight build already installed still shows it. Build 592 may; if so, leave
   it and say so.
6. Update the "what the app does differently" lists in `docs/plan-admin-natif.md`.

Out of scope: the import that may create drafts twice when a reply is lost. Leave it
documented.

## Found on the way

The website had no confirmation for deleting content: the button submits at once. The four
confirmations use a new small component, `ConfirmAction`. A second pull request, asked for
by the lead session the same day, uses it for every permanent deletion as well.
