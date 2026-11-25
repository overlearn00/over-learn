# Brief — couleur et thème

Brief reçu d'Ibrahima le 2026-11-25, recopié verbatim.

---

Feedback from real people on the live site (iPhone, dark mode): hero colours OK; from the pricing section down it reads as "only indigo", needs more tint. Save this brief verbatim as docs/brief-couleur-et-theme.md first. One PR feat/couleur-et-theme (UI only; if a migration is needed, STOP for audit).

1. Theme choice. The app only follows prefers-color-scheme today. Add a visible choice "Automatique / Clair / Sombre" (default Automatique) in the site header menu, the parent area settings and the child's reading comfort settings. Use :root[data-theme] overriding the media query (same mechanism as Aïda's charter file). Store the choice in a first-party cookie so the server renders the right theme with no flash; for a child, keep it with the reading preferences. Labels via ui_strings. e2e: the choice persists across reload, no flash of the wrong theme.

2. More colour using ONLY the charter's existing colours (no new hex; coral stays reserved to the single forward button):
   - landing below the hero: consecutive sections never share the same surface (e.g. a lilas-tinted band for pricing, a distinct band for the FAQ), in light and dark;
   - pricing card: gold accent for the highlight and the check icons, lilas for secondary details;
   - benefit/feature icons in lilas and gold instead of monochrome;
   - child and parent screens: subject chips and progress bars get a colour per subject drawn from the charter.
   Add semantic/component tokens only (primitives unchanged); AA contrast in both modes via the existing CI barrier.
   If a third subject colour or any new hue seems needed, do NOT ship it: build a preview page behind the dev flag (not in navigation) showing candidates next to the current palette, light and dark, for Aïda to decide.

3. Landing hero preview: the avatar bubble reuses child.home.placeholder ("Les exercices arrivent très bientôt…"), which undersells the product, and the greeting is doubled ("Bonjour" + "Salut Lina"). Give the preview its own ui_strings (one greeting, an encouraging message), editable by Aïda.

Put before/after screenshots of the landing at 375 px, light and dark, in the PR description. Report in French.
