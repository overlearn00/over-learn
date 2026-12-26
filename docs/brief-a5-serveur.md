# Brief A5-S — three actions of the native administration go through the website

Written by Claude (lead session) on 2026-12-26, not by Ibrahima. His decision, same
day, to the question « Es-tu d'accord pour que les apps passent par le site pour ces
trois actions ? »: **« Oui, par le site »**.

Inviting a team member, creating a test family and aligning a plan with Stripe need a
secret key. That key never goes into an app. The apps call the existing website, which
already holds the keys. Every other A5 action goes straight to the database with the
session of the staff member and gets NO entry point here.

Read first: `app/admin/{equipe,simulation,formules}/actions.ts`, `lib/{staff,env,
errors,session}.ts`, `proxy.ts`, `api/stripe/webhook/route.ts`, `packages/db/src/
clients.ts`, ADR 0029, 0035, 0092.

## Three entry points, `POST` only, JSON in and out

| Path                       | Body                                        | Role  |
| -------------------------- | ------------------------------------------- | ----- |
| `/api/admin/invitation`    | `email`, `role`                             | admin |
| `/api/admin/famille-test`  | name, email, password, code, children (1–3) | admin |
| `/api/admin/formule-stripe`| `code` of the plan                          | admin |

Answer: `{"ok": "<text key>"}` or `{"error": "<text key>"}`, the same keys as the web
page shows, and an honest status (400, 401, 403, 409, 502). Never a raw message.

## Who may call

- `Authorization: Bearer <access token>` ONLY. A request with a cookie and no header is
  refused: no cookie read, therefore no cross-site request to fear. No CORS header.
- The token is validated by the auth server, not merely decoded. Then the DATABASE
  answers whether it is an administrator with a second factor, through a client bound
  to that token. `aal1`, editor, support, tutor, parent, expired token: refused.
- **All of this happens before `createServiceClient()` or Stripe is touched.** A test
  proves that a refused caller never reaches them.
- Check that `proxy.ts` lets these paths through without a cookie, and opens nothing
  else.

## One rule, written once

Take the body of each action out into a plain server function used by the web page and
by the entry point. The page keeps its redirects and its messages, unchanged. What
must survive the move:

- the role is granted with the session of the ADMINISTRATOR, so that the journal names
  its author; the service key only creates the account;
- a test address is checked by the database BEFORE the account is created;
- if the preparation fails, the account just created is deleted. If that deletion
  fails as well, the answer says the creation failed, not that all is well;
- the plan is read again from the database: the app sends its code, never an amount;
- a Stripe price is saved with a proof of write.

## Safety

- Validate types and lengths, bound the body, refuse unknown roles and more than three
  children.
- Never log a password, a parental code, a token or an address. `cache-control:
  no-store` on every answer.
- `import 'server-only'` on the shared functions. No secret in the answer.
- A double tap: two identical invitations or alignments leave the same result.

## Tests

- Unit tests with fake clients: each refusal of the table above, order of the calls,
  account deleted on failure, amounts never read from the body.
- Browser suite: the web pages behave as before; one request without a header and one
  with a parent token are refused. Nothing real is sent: no e-mail, no Stripe call.

## Record

ADR 0093 (his words, the choice, what was set aside: Supabase functions, and the
exception to « pas dans Next.js »). In `docs/admin-natif-briques.md`, the contract of
the three calls, precise enough for both apps to be written from it. The site address
is already known to the apps; say where they read it.

## Rules

- Branch `feat/admin-a5-server` from an `origin/main` that contains PR 137. One pull
  request, no merge, no push to `main`. Web and docs only.
- No new variable, service or dependency. If one seems needed, stop and say so.
- No Docker, no local app build. Never write to the remote database, never read, type
  or store a credential, never call these entry points on the live site.

## Done means

CI green, and a short final report in French with what is not delivered and why.
