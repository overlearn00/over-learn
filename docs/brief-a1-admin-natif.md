# Brief A1 — le socle de l'administration native

> **Ce brief a été rédigé par Claude, pas par Ibrahima.** Il a été écrit par la
> session de tête, à partir des phrases d'Ibrahima qu'il cite, puis donné à la
> session de lot le 2026-12-26. Il est recopié ici **verbatim**, dans un bloc pour
> qu'aucun outil ne le remette en forme.
>
> Il remplace un premier brief du même jour, qui demandait d'afficher le site dans
> l'application. Ce premier brief est nul et n'a rien laissé dans le code.

```text
Mission changed: the web view is dropped. Build lot A1 of a fully NATIVE administration, in SwiftUI and Compose.

Ibrahima's words, 2026-12-26: « Je veux que le panel admin soit 100% parité entre web et les app ios et and... Prend pas de raccourci. Prend le temps et fais moi bien les choses ». Everything in the previous brief about a web view is void. Its limits still apply (repeated below).

STEP 0. Copy `/Users/ibrahimasorydiallo/ClaudeScratch/Over-Learn/2026-12-26/plan-admin-natif.md` unchanged to `docs/plan-admin-natif.md` and commit it. It is the reference for all lots. If your reading of the web code shows an action or screen it misses, add it there and say so in your report.

LOT A1, on BOTH apps, same behaviour:
1. Second factor in the app: verify an enrolled TOTP factor, enrol a new one, remove one. Mirror `apps/web/app/admin/securite/page.tsx` and `actions.ts`, ADR 0029 and ADR 0035 (two keys, recovery). The secret is shown once, as text, with a copy button; it is never logged, stored, or kept in saved state, and the screen showing it should be excluded from the app switcher snapshot where the platform allows it. Removing a factor requires aal2. After verification the session tokens are replaced by the aal2 ones in the existing secure storage (Keychain, and `CoffreSecurise` on Android) and survive refresh and relaunch. On iOS extend `AuthGateway` and `AccountSession` in the existing HTTP style; on Android use the auth library already present if it covers MFA.
2. Routing: a staff account in aal1 goes to the second factor screen; in aal2 it lands on the admin. Today iOS shows `StaffOnWebView` and Android `EquipeSansSecondFacteurEcran`; both are replaced. Check what happens today to a staff account already in aal2. As on the web, staff can still reach their own parent area and come back (see `apps/web/components/account-menu.tsx`). Admin is unreachable from a parent account, from the demo, and while child mode is engaged: mirror `requireAdultAtScreen` in `apps/web/lib/staff.ts`, including after an app relaunch.
3. Admin shell: the 6 menu groups and 22 entries of `apps/web/components/admin-shell.tsx`, same order, same labels, same role filter, plus role and second factor status. Adapt the layout to phone and to tablet/iPad. Entries of later lots must not be dead buttons: show them as not yet available, driven by one single list that later lots flip entry by entry.
4. Dashboard: everything in `apps/web/app/admin/page.tsx`, with the same data and the same calls.
5. Security screen: complete.
6. Shared building blocks for A2 to A5, documented briefly: a staff gateway reusing the existing HTTP and error mapping, list with filters and pagination as on the web, form with field errors that keeps typed values after a refusal, status tag and transitions, publish blocker, confirmation of destructive actions, per-language editing, success and refusal messages mapped from the same `OLxxx` codes to the same strings as `apps/web/lib/errors.ts`. Build only what A1 uses plus what the web code proves A2 to A5 will need.
7. Unit tests on both platforms for the logic (routing by role, aal and child lock; role filter; error mapping; code validation; token replacement), and UI tests in the style already used by each app. Test doubles only, never real credentials.

RULES
- No business rule in the apps: the database decides, the app displays its refusal. If a rule exists only in Next.js, report it rather than silently copying it.
- Text only from `ui_strings`; 575 `admin.*` keys already exist, reuse them. New keys only if truly needed, fr and en, straight apostrophes, in ONE migration `20261226190000_ui_strings_admin_native_a1.sql`; regenerate fallbacks with the repo's tool, never by hand. Existing migrations are never edited.
- Design tokens only, no invented colour, one coral button per screen, at least 44 pt / 48 dp targets, accessibility labels, text scaling, light and dark, RTL-safe layout, no italics or capitals.
- The `service_role` key and the Stripe key never go into an app. No new Android permission.
- Write an ADR for this decision (native admin, reasons, consequences), quoting Ibrahima's words above, and fix the comments and docs that now say the admin exists only on the web.
- Do not touch the public site, the account deletion page (another session), or `TACHES.md`.
- Never write to the remote database. Never read, type or store a credential.
- Machine: disk is low, Ibrahima is handling it himself, and another project uses a simulator. Until I tell you otherwise: no Xcode build, no Gradle build, no simulator, no emulator, no Docker, no `supabase start`. Use CI to compile and test both apps; push small commits for feedback. iOS jobs cancelled with 0 steps mean a shortage of Macs: `gh run rerun <id> --failed`.

QUALITY: take the time. Read the web screens fully before writing. Prefer separate, readable commits (iOS auth, Android auth, shell, dashboard, security).

DONE means: one pull request against `main`, not merged, CI green for web, iOS and Android; the parity table in `docs/plan-admin-natif.md` updated for A1. Final report in French, short: PR link, what was verified and how, what was NOT seen on a real screen, and every point not delivered with the reason.
```
