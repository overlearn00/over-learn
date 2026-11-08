# Design v0 — a clean provisional look (Ibrahima's decision)

Save verbatim as docs/brief-design-v0.md. This lifts, for a PROVISIONAL theme only, the CLAUDE.md rule "do not invent brand colors": the real brand guidelines will replace it later through tokens.json alone. All other rules stay (tokens 3 layers, no hard-coded color/px/text, WCAG AA checked in CI, logical CSS properties, no analytics).

## Step 1 — three directions, then STOP and wait for my choice

Branch design-v0. Build 3 complete token themes (primitives + semantics), switchable on a page /dev/themes:

- A "Encre & abricot": deep ink blue primary, apricot accent, warm paper background — calm, credible for lycée students and parents.
- B "Forêt & soleil": deep green primary, warm yellow accent.
- C "Prune & corail": plum primary, coral accent, more vivid.
  Typography for all: Lexend (UI and body), self-hosted via next/font (no Google Fonts CDN — no IP sent to Google). Reading fonts offered in reading settings: Lexend, Atkinson Hyperlegible, OpenDyslexic (all self-hosted, check licences).
  Screenshots at 375 px and 1280 px of: landing, sign-in, child home, an exercise with its explanation, parent area, admin dashboard — for each theme, in docs/screens/design-v0/. Open a draft PR and stop.

## Step 2 — after my choice, polish the whole web app in the chosen theme

- Landing page: hero, the 3 promises (understanding the instruction / dys-friendly reading / an avatar that looks like you), how it works in 3 steps, pricing, FAQ, footer. Marketing copy is provisional, stored in ui_strings, flagged "to validate by Aïda".
- Shared components: buttons, inputs, cards, navigation, toasts, empty states, progress rings, badges. Original simple SVG illustrations only (no third-party characters or brands).
- Child mode: larger targets, rounded shapes, playful but not babyish (works from CP to Terminale), clear feedback on right/wrong answers. Parent area: calm dashboard. Admin: dense, functional, clear tables.
- Avatar: a provisional layered SVG avatar (skin tone, hair/head covering, outfit, accessory) using the existing avatar_items axes, replaceable by the illustrator's assets later.
- Keep every screen AA, keyboard-navigable, RTL-safe. Re-capture all screenshots.

## Also in this PR

- README: a "Getting into the admin" section (local launch, demo admin account, MFA enrolment, import a file, publish).
- docs/guide-admin.md in plain French for Aïda (non-developer): sign in, MFA, import with the template, read the error report, publish, preview — with screenshots.
  Final French report listing anything not delivered.
