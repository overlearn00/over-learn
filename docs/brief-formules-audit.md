Audit by Claude.
PR #20 (phase E): approved, its migration only inserts ui_strings. Merge after green CI (overlearn00).

PR #21 (plans): fix before merge, then STOP for a last check:
1. Displayed price must equal charged price. Checkout reads the price by lookup_key from Stripe while the site shows plans.amount_cents: if a sync failed, Stripe was not configured at save time, or someone edited Stripe directly, the customer pays a different amount than displayed. In startCheckoutAction, retrieve the Stripe price and refuse (billing.no.price + server log) unless unit_amount, currency and recurring.interval match the plan. In /admin/formules, show a "not synced" badge when stripe_price_id is null or differs from the active price for the lookup key, with a "Resynchroniser" action. Tests.
2. Freeze stripe_lookup_key once stripe_price_id is set (trigger raising a clear error); changing it leaves the old price active in Stripe.
3. Forbid deleting a plan once it has a stripe_price_id (deactivate only); simplest: drop the delete policy and grant, since the admin has no delete action.
4. Rebase on main after #20 (both touch the subscription page).
Note in TACHES.md for Ibrahima: plan trial_days (Stripe trial) and the product trial setting subscription_trial_days can add up; one must be chosen.
Report in French.
