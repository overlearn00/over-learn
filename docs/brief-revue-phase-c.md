# Revue de la phase C sur le site en ligne — brief d'Ibrahima (verbatim)

Reçu le 2026-11-10. Recopié mot pour mot avant de coder, selon la règle du
projet : sans cela, on ne sait plus ce qui a été demandé.

---

Phase C live review — fix in a small PR before continuing D. Points 1–4 and 6 are UI only; point 5 adds a migration, so wait for my audit before merging.

1. Mobile header: one row (logo + menu button), nav links + language + Connexion + CTA in an accessible slide-down panel (focus trap, Esc, aria-expanded). Today it is 170 px on 3 rows with no nav on mobile.
2. Desktop hero headline too small (26 px): use a display size token ~44–56 px via clamp; remove the duplicated wordmark in the hero; one coral CTA only ("Essayer la démo"), secondary outlined.
3. Demo: the avatar says "Les exercices arrivent très bientôt" — use an encouraging demo message from ui_strings.
4. /etablissements on desktop: wider layout (2-column hero with an original illustration), larger cards, a clear contact block; contact address from a setting, hide the block if empty instead of saying it is not open.
5. Pricing fully editable from the admin, nothing hard-coded: a `plans` table (translatable name and description, monthly amount in cents, currency, max children, sort order, active, Stripe price id) with RLS (public read of active plans, admin write) and pgTAP tests. Landing, pricing section and subscription page read it. Admin screen "Formules et tarifs": create/edit/deactivate a plan; changing an amount creates a new Stripe Price via the API (server-side, Stripe test mode) and links it — never edits the old one; existing subscribers keep their price. Seed two plans as placeholders: "1 enfant" 15 € and "2 enfants" 20 €, flagged to confirm. A setting hides the pricing section (default hidden in recette until prices are confirmed). Legal mentions next to prices (withdrawal, cancellation) come from ui_strings, flagged "à valider".
6. vercel.json: set function region to cdg1 (Paris) so "Hébergé en France" is true for the app server too; mention it in docs/environnements.md.

---

## Découpage retenu, et pourquoi il diffère du brief

Le brief classe les points 1 à 4 et 6 comme « UI seule ». Deux d'entre eux ne
le sont pas tout à fait :

- **point 3** demande un message d'avatar « encourageant » tiré de
  `ui_strings` : s'il n'existe pas déjà, l'ajouter est une migration ;
- **point 4** demande une adresse de contact **venue d'un réglage** :
  `app_settings` refuse une clé inconnue, et un réglage s'ajoute par migration
  (avec la description de son champ).

La politique de fusion du plan réserve **toute** PR portant une migration à
l'audit. Le découpage est donc :

| PR    | contenu                                               | fusion          |
| ----- | ----------------------------------------------------- | --------------- |
| UI    | points 1, 2, 6, et la mise en page élargie du point 4 | moi, CI verte   |
| Audit | points 3 et 5, plus le réglage d'adresse du point 4   | après ton audit |
