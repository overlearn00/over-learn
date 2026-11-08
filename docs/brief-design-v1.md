# Brief — design v1 (reçu d'Ibrahima, recopié verbatim)

> Recopié mot pour mot, sans correction ni reformulation (règle de `CLAUDE.md`).
> Date de réception : 2026-11-07. Remplace `docs/brief-design-v0.md`.

---

# Design v1 — apply Aïda's brand guidelines and wireframes (replaces design-v0)

Stop the 3-direction work: Aïda delivered the brand guidelines and wireframes. Save this brief verbatim as docs/brief-design-v1.md. Aïda's files are in the project folder ("Charte graphique — Over_learn.html", "Wireframes MVP — Accueil élève et consultation d'une ressource" .html and .pdf): move them to docs/sources/design/ and treat them as the visual reference. The 2 wireframed screens must match pixel-close at 375 px; every other screen follows the same system.

## 1. Tokens from the charter (tokens.json only, 3 layers kept)

- Colors: indigo #2E3457 (base, nav, text structure), indigo deep #1D2140, ink #232049 (text), text-soft #5A5678, coral #E8735A (single action accent; text on coral = indigo deep), coral soft #F5A38F, lilas #8B6F9E (avatar/diversity), gold #F4C95D (success moments only: streak, badge, right answer), paper #FAF7F2 (background, never pure white), card #FFFFFF, line rgba(35,32,73,.12), the warm card tint used in the wireframes for panels.
- States (always with a word or icon): success #2F7D6B, error #B3402F, warning #F4C95D on indigo deep, info #E6DDEC.
- Fonts: Fraunces (titles and key moments only), Lexend (everything else), self-hosted via next/font (no Google Fonts CDN). Reading-font option in reading settings: add a dys alternative (OpenDyslexic or Atkinson Hyperlegible, licence checked).
- Dys rules as tokens/components: body ≥ 16 px, line-height 1.6–1.9, left-aligned never justified, no long italics or capitals, touch targets ≥ 44 px, one accent color per screen.
- Avatar: 8 skin tones (#F6DFCB #EBC7A3 #D9A97C #C08A5D #A06A44 #7F4E31 #5E3722 #3E2518) numbered 1–8, never ethnic labels; outfit palettes Streetwear, Gothique, Classique, Bohème, Sportif from the charter. Provisional layered SVG avatar with round shapes and soft outlines.
- Logo: wordmark "Over’learn" in Fraunces with the apostrophe in coral (3 variants from the charter). Display name everywhere = "Over’learn" (from ui_strings / settings, not hard-coded).
- Update CLAUDE.md rule 2: the neutral theme is replaced by Aïda's charter v2; tokens.json stays the single source. Keep CI AA contrast checks green.

## 2. Screens matching the wireframes

- Child home: greeting "Bonjour / Salut [Prénom]", gold streak chip, avatar card with a speech bubble (avatar message), "Exercice du jour" card (title in Fraunces, count + duration, coral "Commencer"), "Mes matières" (3 outlined buttons), "Reprendre une ressource" (cards with progress bar), bottom tab bar on indigo: Accueil, Exercices, Cours, Progression (active = gold).
- Resource reading: Retour button, "Page 1 sur 3", chips (subject, level, type), Fraunces title, toolbar Écouter (coral) / A− / A+ / Police dys, text panel with wide line spacing, avatar hint, coral "Passer aux questions".
- Apply the same system to: landing, auth, consent, parent area, settings, admin (admin can be denser but same tokens and fonts).

## 3. New features required by the wireframes

- "Cours" tab: library of published resources (texts now, lessons next).
- New content type `lesson` (JSON Schema, editor + preview, CSV import template), readable in "Cours". pgTAP + RLS like other content.
- Reading progress per child and resource (pages read, last page, completion), feeding "Reprendre une ressource". Pagination of long texts.
- Tap a word → read it aloud (Web Speech API). Word definitions: NOT now — leave a disabled hook and note it in TACHES.md (source to be decided by Aïda).

## 4. Tone of voice (ui_strings)

Child: tutoiement, short, encouraging; never "Faux" → "Pas tout à fait…". Parents: vouvoiement, factual. Review existing strings accordingly.

## Deliverables

Branch design-v1, one PR. Side-by-side screenshots (wireframe vs build) for the 2 wireframed screens + all screens at 375/1280 px in docs/screens/design-v1/. README "Getting into the admin" section and docs/guide-admin.md for Aïda (from the previous brief). Final French report listing anything not delivered, with the reason.

---

## Addendum (reçu d'Ibrahima le 2026-11-08, recopié verbatim)

Addendum to docs/brief-design-v1.md (save it verbatim at the end of that file).

Aïda updated "Wireframes MVP — Accueil élève et consultation d'une ressource.pdf" (now 4 pages). Replace the copy in docs/sources/design/ with the new version from the project root. Pages 1–2 are unchanged. Pages 3–4 are the tutor space ("Espace professeur" home and "Mes disponibilités").

Tutor features stay V2 (booking, video, Stripe Connect, vetting): do NOT build that logic now. In design-v1:

1. Build the tutor UI components in the shared component library, matching pages 3–4: greeting header with gold count chip, revenue card (Fraunces amount), "next lesson" card with coral primary + outlined secondary buttons, booking request cards (Accept / Refuse), urgent-replacement card with gold inline-start border, tutor bottom tab bar (Accueil, Agenda, Élèves, Revenus), weekday selector (selected = indigo filled), time-slot rows with status (Disponible = indigo filled, Indisponible = outlined, Réservé = gold pill), checkbox list for lesson types, subject toggle buttons, full-width coral save button.
2. Assemble both screens on a dev-only preview route (/dev/espace-professeur) with demo data, not linked from the app, not reachable in production.
3. Tutor pay amounts shown (15 €/h individual, 21 €/h group of 2) must come from settings / ui_strings, never hard-coded: they are business decisions still to confirm.
   Add side-by-side screenshots (wireframe vs build) for pages 3–4 in docs/screens/design-v1/. Note in TACHES.md that the tutor logic is V2.
