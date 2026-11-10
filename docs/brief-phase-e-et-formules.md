Phase D is closed (PR #17–#19 live, checked by Claude). Next:

1. Start phase E (parent area) per docs/plan-design-v2.md. Same rules: brief verbatim, UI-only PRs merge after green CI (overlearn00), any PR with a migration or auth/RLS change stops for audit.

2. Separate PR, feat/plans-editables (migration → STOP for audit). Prices must never be hard-coded:
   - table `plans`: code, name and features as JSONB per language (fr required), amount in cents, currency, billing interval (month/year), trial days, is_active, sort_order, stripe_lookup_key; RLS deny by default, clients read active plans only, admin writes;
   - admin screen to create, edit, order and (de)activate plans; every change audited;
   - landing, pricing page and parent subscription screen read `plans` (amounts via Intl with the locale);
   - Stripe: a server-side function (Edge Function or server action, never the client) creates/updates the Stripe Price when a plan is saved, by lookup_key, test mode only; a price change creates a new Stripe Price and archives the old one (Stripe prices are immutable);
   - seed: two demo plans flagged is_demo, amounts to be confirmed by Ibrahima (no real price invented);
   - pgTAP: clients cannot write plans or read inactive ones.
   Remove the price setting that phase C reads, once the landing uses `plans`.

Report in French: done / not done with the reason.
