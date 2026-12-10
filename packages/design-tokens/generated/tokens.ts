/* GÉNÉRÉ depuis packages/design-tokens/tokens.json — ne pas éditer.
   Régénérer avec : pnpm tokens:build */
export const tokenMeta = {
  "name": "over-learn-charte-v2",
  "version": "1.0.0",
  "isPlaceholderTheme": false,
  "source": "docs/sources/design/Charte graphique — Over’learn.html",
  "$comment": "isPlaceholderTheme passe à faux : ces couleurs ne sont plus un décor d'attente, elles viennent de la charte. Elles restent susceptibles d'ajustement après tests avec de vrais élèves — mais l'ajustement se fait ICI, et nulle part ailleurs."
} as const;

/**
 * Les deux modes de la charte, valeurs résolues. La page de preuve s'en sert
 * pour afficher les pastilles : aucune couleur n'y est donc écrite à la main,
 * et une valeur modifiée dans tokens.json se voit sans toucher au JSX.
 */
export const paletteModes = [
  {
    "mode": "light",
    "colors": {
      "surface.page": "#FAF7F2",
      "surface.card": "#FFFFFF",
      "surface.sunken": "#F1EBE1",
      "surface.inverse": "#2E3457",
      "surface.brand-subtle": "#E6DDEC",
      "surface.accent-subtle": "#F5A38F",
      "surface.celebrate": "#F4C95D",
      "text.primary": "#232049",
      "text.secondary": "#5A5678",
      "text.muted": "#5A5678",
      "text.on-inverse": "#FAF7F2",
      "text.on-celebrate": "#1D2140",
      "text.link": "#2E3457",
      "text.brand": "#2E3457",
      "text.accent": "#B8442B",
      "brand.primary": "#2E3457",
      "brand.primary-hover": "#1D2140",
      "brand.on-primary": "#FAF7F2",
      "brand.accent": "#E8735A",
      "brand.accent-hover": "#E26A50",
      "brand.on-accent": "#1D2140",
      "border.subtle": "rgba(35, 32, 73, 0.12)",
      "border.default": "rgba(35, 32, 73, 0.28)",
      "border.strong": "#2E3457",
      "border.accent": "#8B6F9E",
      "nav.bg": "#2E3457",
      "nav.fg": "#FAF7F2",
      "nav.fg-active": "#F4C95D",
      "track.bg": "#D9D2C4",
      "track.fill": "#2E3457",
      "track.bg-alt": "#E6DDEC",
      "track.fill-alt": "#8B6F9E",
      "feedback.success.fg": "#2F7D6B",
      "feedback.success.bg": "#F0F7F4",
      "feedback.success.solid": "#2F7D6B",
      "feedback.success.on-solid": "#FFFFFF",
      "feedback.error.fg": "#B3402F",
      "feedback.error.bg": "#FCEDEA",
      "feedback.error.solid": "#B3402F",
      "feedback.error.on-solid": "#FFFFFF",
      "feedback.warning.fg": "#1D2140",
      "feedback.warning.bg": "#F4C95D",
      "feedback.warning.solid": "#F4C95D",
      "feedback.warning.on-solid": "#1D2140",
      "feedback.info.fg": "#2E3457",
      "feedback.info.bg": "#E6DDEC",
      "feedback.info.solid": "#E6DDEC",
      "feedback.info.on-solid": "#2E3457",
      "focus.ring": "#2E3457",
      "shadow.soft": "rgba(35, 32, 73, 0.07)",
      "shadow.ambient": "rgba(35, 32, 73, 0.12)",
      "avatar.bg": "#E6DDEC",
      "avatar.outline": "rgba(35, 32, 73, 0.3)",
      "avatar.skin.1": "#F6DFCB",
      "avatar.skin.2": "#EBC7A3",
      "avatar.skin.3": "#D9A97C",
      "avatar.skin.4": "#C08A5D",
      "avatar.skin.5": "#A06A44",
      "avatar.skin.6": "#7F4E31",
      "avatar.skin.7": "#5E3722",
      "avatar.skin.8": "#3E2518",
      "avatar.hair.1": "#1C1A17",
      "avatar.hair.2": "#3E2518",
      "avatar.hair.3": "#7F4E31",
      "avatar.hair.4": "#C9A47A",
      "avatar.outfit.streetwear.1": "#1C1C22",
      "avatar.outfit.streetwear.2": "#3A3A44",
      "avatar.outfit.streetwear.3": "#E8735A",
      "avatar.outfit.gothique.1": "#14101F",
      "avatar.outfit.gothique.2": "#3D1F3F",
      "avatar.outfit.gothique.3": "#8B6F9E",
      "avatar.outfit.classique.1": "#2E3457",
      "avatar.outfit.classique.2": "#FAF7F2",
      "avatar.outfit.classique.3": "#C9A47A",
      "avatar.outfit.boheme.1": "#C97B5A",
      "avatar.outfit.boheme.2": "#9DAE8F",
      "avatar.outfit.boheme.3": "#F4C95D",
      "avatar.outfit.sportif.1": "#3B4CCA",
      "avatar.outfit.sportif.2": "#FAF7F2",
      "avatar.outfit.sportif.3": "#E8735A"
    }
  },
  {
    "mode": "dark",
    "colors": {
      "surface.page": "#1A1830",
      "surface.card": "#232049",
      "surface.sunken": "#2A2750",
      "surface.inverse": "#1D2140",
      "surface.brand-subtle": "#322C4D",
      "surface.accent-subtle": "#3C2733",
      "surface.celebrate": "#F4C95D",
      "text.primary": "#F2EFE9",
      "text.secondary": "#C9C5DE",
      "text.muted": "#C9C5DE",
      "text.on-inverse": "#FAF7F2",
      "text.on-celebrate": "#1D2140",
      "text.link": "#B9C0E0",
      "text.brand": "#B9C0E0",
      "text.accent": "#F5A38F",
      "brand.primary": "#B9C0E0",
      "brand.primary-hover": "#D5DAEE",
      "brand.on-primary": "#1D2140",
      "brand.accent": "#F5A38F",
      "brand.accent-hover": "#E8735A",
      "brand.on-accent": "#1D2140",
      "border.subtle": "rgba(242, 239, 233, 0.14)",
      "border.default": "rgba(242, 239, 233, 0.32)",
      "border.strong": "#B9C0E0",
      "border.accent": "#D6C9E2",
      "nav.bg": "#1D2140",
      "nav.fg": "#FAF7F2",
      "nav.fg-active": "#F4C95D",
      "track.bg": "#3A3660",
      "track.fill": "#B9C0E0",
      "track.bg-alt": "#322C4D",
      "track.fill-alt": "#D6C9E2",
      "feedback.success.fg": "#9FD8C7",
      "feedback.success.bg": "#1E3B35",
      "feedback.success.solid": "#9FD8C7",
      "feedback.success.on-solid": "#1E3B35",
      "feedback.error.fg": "#F2B5AA",
      "feedback.error.bg": "#3D201A",
      "feedback.error.solid": "#F2B5AA",
      "feedback.error.on-solid": "#3D201A",
      "feedback.warning.fg": "#F4C95D",
      "feedback.warning.bg": "#2A2750",
      "feedback.warning.solid": "#F4C95D",
      "feedback.warning.on-solid": "#1D2140",
      "feedback.info.fg": "#D6C9E2",
      "feedback.info.bg": "#322C4D",
      "feedback.info.solid": "#D6C9E2",
      "feedback.info.on-solid": "#322C4D",
      "focus.ring": "#F4C95D",
      "shadow.soft": "rgba(10, 8, 24, 0.45)",
      "shadow.ambient": "rgba(10, 8, 24, 0.65)",
      "avatar.bg": "#322C4D",
      "avatar.outline": "rgba(242, 239, 233, 0.32)",
      "avatar.skin.1": "#F6DFCB",
      "avatar.skin.2": "#EBC7A3",
      "avatar.skin.3": "#D9A97C",
      "avatar.skin.4": "#C08A5D",
      "avatar.skin.5": "#A06A44",
      "avatar.skin.6": "#7F4E31",
      "avatar.skin.7": "#5E3722",
      "avatar.skin.8": "#3E2518",
      "avatar.hair.1": "#1C1A17",
      "avatar.hair.2": "#3E2518",
      "avatar.hair.3": "#7F4E31",
      "avatar.hair.4": "#C9A47A",
      "avatar.outfit.streetwear.1": "#1C1C22",
      "avatar.outfit.streetwear.2": "#3A3A44",
      "avatar.outfit.streetwear.3": "#E8735A",
      "avatar.outfit.gothique.1": "#14101F",
      "avatar.outfit.gothique.2": "#3D1F3F",
      "avatar.outfit.gothique.3": "#8B6F9E",
      "avatar.outfit.classique.1": "#2E3457",
      "avatar.outfit.classique.2": "#FAF7F2",
      "avatar.outfit.classique.3": "#C9A47A",
      "avatar.outfit.boheme.1": "#C97B5A",
      "avatar.outfit.boheme.2": "#9DAE8F",
      "avatar.outfit.boheme.3": "#F4C95D",
      "avatar.outfit.sportif.1": "#3B4CCA",
      "avatar.outfit.sportif.2": "#FAF7F2",
      "avatar.outfit.sportif.3": "#E8735A"
    }
  }
] as const;

export type PaletteMode = (typeof paletteModes)[number]['mode'];

export const semanticColorTokens = [
  {
    "token": "surface.page",
    "cssVar": "--color-surface-page"
  },
  {
    "token": "surface.card",
    "cssVar": "--color-surface-card"
  },
  {
    "token": "surface.sunken",
    "cssVar": "--color-surface-sunken"
  },
  {
    "token": "surface.inverse",
    "cssVar": "--color-surface-inverse"
  },
  {
    "token": "surface.brand-subtle",
    "cssVar": "--color-surface-brand-subtle"
  },
  {
    "token": "surface.accent-subtle",
    "cssVar": "--color-surface-accent-subtle"
  },
  {
    "token": "surface.celebrate",
    "cssVar": "--color-surface-celebrate"
  },
  {
    "token": "text.primary",
    "cssVar": "--color-text-primary"
  },
  {
    "token": "text.secondary",
    "cssVar": "--color-text-secondary"
  },
  {
    "token": "text.muted",
    "cssVar": "--color-text-muted"
  },
  {
    "token": "text.on-inverse",
    "cssVar": "--color-text-on-inverse"
  },
  {
    "token": "text.on-celebrate",
    "cssVar": "--color-text-on-celebrate"
  },
  {
    "token": "text.link",
    "cssVar": "--color-text-link"
  },
  {
    "token": "text.brand",
    "cssVar": "--color-text-brand"
  },
  {
    "token": "text.accent",
    "cssVar": "--color-text-accent"
  },
  {
    "token": "brand.primary",
    "cssVar": "--color-brand-primary"
  },
  {
    "token": "brand.primary-hover",
    "cssVar": "--color-brand-primary-hover"
  },
  {
    "token": "brand.on-primary",
    "cssVar": "--color-brand-on-primary"
  },
  {
    "token": "brand.accent",
    "cssVar": "--color-brand-accent"
  },
  {
    "token": "brand.accent-hover",
    "cssVar": "--color-brand-accent-hover"
  },
  {
    "token": "brand.on-accent",
    "cssVar": "--color-brand-on-accent"
  },
  {
    "token": "border.subtle",
    "cssVar": "--color-border-subtle"
  },
  {
    "token": "border.default",
    "cssVar": "--color-border-default"
  },
  {
    "token": "border.strong",
    "cssVar": "--color-border-strong"
  },
  {
    "token": "border.accent",
    "cssVar": "--color-border-accent"
  },
  {
    "token": "nav.bg",
    "cssVar": "--color-nav-bg"
  },
  {
    "token": "nav.fg",
    "cssVar": "--color-nav-fg"
  },
  {
    "token": "nav.fg-active",
    "cssVar": "--color-nav-fg-active"
  },
  {
    "token": "track.bg",
    "cssVar": "--color-track-bg"
  },
  {
    "token": "track.fill",
    "cssVar": "--color-track-fill"
  },
  {
    "token": "track.bg-alt",
    "cssVar": "--color-track-bg-alt"
  },
  {
    "token": "track.fill-alt",
    "cssVar": "--color-track-fill-alt"
  },
  {
    "token": "feedback.success.fg",
    "cssVar": "--color-feedback-success-fg"
  },
  {
    "token": "feedback.success.bg",
    "cssVar": "--color-feedback-success-bg"
  },
  {
    "token": "feedback.success.solid",
    "cssVar": "--color-feedback-success-solid"
  },
  {
    "token": "feedback.success.on-solid",
    "cssVar": "--color-feedback-success-on-solid"
  },
  {
    "token": "feedback.error.fg",
    "cssVar": "--color-feedback-error-fg"
  },
  {
    "token": "feedback.error.bg",
    "cssVar": "--color-feedback-error-bg"
  },
  {
    "token": "feedback.error.solid",
    "cssVar": "--color-feedback-error-solid"
  },
  {
    "token": "feedback.error.on-solid",
    "cssVar": "--color-feedback-error-on-solid"
  },
  {
    "token": "feedback.warning.fg",
    "cssVar": "--color-feedback-warning-fg"
  },
  {
    "token": "feedback.warning.bg",
    "cssVar": "--color-feedback-warning-bg"
  },
  {
    "token": "feedback.warning.solid",
    "cssVar": "--color-feedback-warning-solid"
  },
  {
    "token": "feedback.warning.on-solid",
    "cssVar": "--color-feedback-warning-on-solid"
  },
  {
    "token": "feedback.info.fg",
    "cssVar": "--color-feedback-info-fg"
  },
  {
    "token": "feedback.info.bg",
    "cssVar": "--color-feedback-info-bg"
  },
  {
    "token": "feedback.info.solid",
    "cssVar": "--color-feedback-info-solid"
  },
  {
    "token": "feedback.info.on-solid",
    "cssVar": "--color-feedback-info-on-solid"
  },
  {
    "token": "focus.ring",
    "cssVar": "--color-focus-ring"
  },
  {
    "token": "shadow.soft",
    "cssVar": "--color-shadow-soft"
  },
  {
    "token": "shadow.ambient",
    "cssVar": "--color-shadow-ambient"
  },
  {
    "token": "avatar.bg",
    "cssVar": "--color-avatar-bg"
  },
  {
    "token": "avatar.outline",
    "cssVar": "--color-avatar-outline"
  },
  {
    "token": "avatar.skin.1",
    "cssVar": "--color-avatar-skin-1"
  },
  {
    "token": "avatar.skin.2",
    "cssVar": "--color-avatar-skin-2"
  },
  {
    "token": "avatar.skin.3",
    "cssVar": "--color-avatar-skin-3"
  },
  {
    "token": "avatar.skin.4",
    "cssVar": "--color-avatar-skin-4"
  },
  {
    "token": "avatar.skin.5",
    "cssVar": "--color-avatar-skin-5"
  },
  {
    "token": "avatar.skin.6",
    "cssVar": "--color-avatar-skin-6"
  },
  {
    "token": "avatar.skin.7",
    "cssVar": "--color-avatar-skin-7"
  },
  {
    "token": "avatar.skin.8",
    "cssVar": "--color-avatar-skin-8"
  },
  {
    "token": "avatar.hair.1",
    "cssVar": "--color-avatar-hair-1"
  },
  {
    "token": "avatar.hair.2",
    "cssVar": "--color-avatar-hair-2"
  },
  {
    "token": "avatar.hair.3",
    "cssVar": "--color-avatar-hair-3"
  },
  {
    "token": "avatar.hair.4",
    "cssVar": "--color-avatar-hair-4"
  },
  {
    "token": "avatar.outfit.streetwear.1",
    "cssVar": "--color-avatar-outfit-streetwear-1"
  },
  {
    "token": "avatar.outfit.streetwear.2",
    "cssVar": "--color-avatar-outfit-streetwear-2"
  },
  {
    "token": "avatar.outfit.streetwear.3",
    "cssVar": "--color-avatar-outfit-streetwear-3"
  },
  {
    "token": "avatar.outfit.gothique.1",
    "cssVar": "--color-avatar-outfit-gothique-1"
  },
  {
    "token": "avatar.outfit.gothique.2",
    "cssVar": "--color-avatar-outfit-gothique-2"
  },
  {
    "token": "avatar.outfit.gothique.3",
    "cssVar": "--color-avatar-outfit-gothique-3"
  },
  {
    "token": "avatar.outfit.classique.1",
    "cssVar": "--color-avatar-outfit-classique-1"
  },
  {
    "token": "avatar.outfit.classique.2",
    "cssVar": "--color-avatar-outfit-classique-2"
  },
  {
    "token": "avatar.outfit.classique.3",
    "cssVar": "--color-avatar-outfit-classique-3"
  },
  {
    "token": "avatar.outfit.boheme.1",
    "cssVar": "--color-avatar-outfit-boheme-1"
  },
  {
    "token": "avatar.outfit.boheme.2",
    "cssVar": "--color-avatar-outfit-boheme-2"
  },
  {
    "token": "avatar.outfit.boheme.3",
    "cssVar": "--color-avatar-outfit-boheme-3"
  },
  {
    "token": "avatar.outfit.sportif.1",
    "cssVar": "--color-avatar-outfit-sportif-1"
  },
  {
    "token": "avatar.outfit.sportif.2",
    "cssVar": "--color-avatar-outfit-sportif-2"
  },
  {
    "token": "avatar.outfit.sportif.3",
    "cssVar": "--color-avatar-outfit-sportif-3"
  }
] as const;

export const modelessTokens = [
  {
    "group": "typography",
    "token": "font.body",
    "cssVar": "--font-body",
    "value": "var(--ol-font-lexend), 'Verdana', 'Tahoma', sans-serif"
  },
  {
    "group": "typography",
    "token": "font.heading",
    "cssVar": "--font-heading",
    "value": "var(--ol-font-fraunces), 'Georgia', 'Times New Roman', serif"
  },
  {
    "group": "typography",
    "token": "font.mono",
    "cssVar": "--font-mono",
    "value": "'SFMono-Regular', 'Consolas', monospace"
  },
  {
    "group": "typography",
    "token": "text.body",
    "cssVar": "--text-body",
    "value": "1rem"
  },
  {
    "group": "typography",
    "token": "text.body-small",
    "cssVar": "--text-body-small",
    "value": "0.875rem"
  },
  {
    "group": "typography",
    "token": "text.label",
    "cssVar": "--text-label",
    "value": "0.875rem"
  },
  {
    "group": "typography",
    "token": "text.meta",
    "cssVar": "--text-meta",
    "value": "0.8125rem"
  },
  {
    "group": "typography",
    "token": "text.caption",
    "cssVar": "--text-caption",
    "value": "0.75rem"
  },
  {
    "group": "typography",
    "token": "text.card-title",
    "cssVar": "--text-card-title",
    "value": "clamp(1.25rem, 1.15rem + 0.5vw, 1.375rem)"
  },
  {
    "group": "typography",
    "token": "text.title",
    "cssVar": "--text-title",
    "value": "clamp(1.375rem, 1.1rem + 1.4vw, 1.625rem)"
  },
  {
    "group": "typography",
    "token": "text.display",
    "cssVar": "--text-display",
    "value": "clamp(1.5rem, 1.05rem + 2.2vw, 1.875rem)"
  },
  {
    "group": "typography",
    "token": "text.hero",
    "cssVar": "--text-hero",
    "value": "clamp(2rem, 1.2rem + 3.6vw, 3.5rem)"
  },
  {
    "group": "typography",
    "token": "leading.body",
    "cssVar": "--leading-body",
    "value": "1.6"
  },
  {
    "group": "typography",
    "token": "leading.reading",
    "cssVar": "--leading-reading",
    "value": "1.9"
  },
  {
    "group": "typography",
    "token": "leading.title",
    "cssVar": "--leading-title",
    "value": "1.2"
  },
  {
    "group": "typography",
    "token": "weight.regular",
    "cssVar": "--ol-weight-regular",
    "value": "400"
  },
  {
    "group": "typography",
    "token": "weight.medium",
    "cssVar": "--ol-weight-medium",
    "value": "500"
  },
  {
    "group": "typography",
    "token": "weight.heading",
    "cssVar": "--ol-weight-heading",
    "value": "600"
  },
  {
    "group": "typography",
    "token": "weight.bold",
    "cssVar": "--ol-weight-bold",
    "value": "700"
  },
  {
    "group": "typography",
    "token": "tracking.title",
    "cssVar": "--ol-tracking-title",
    "value": "-0.01em"
  },
  {
    "group": "typography",
    "token": "font.reading-lexend",
    "cssVar": "--font-reading-lexend",
    "value": "var(--ol-font-lexend), 'Verdana', 'Tahoma', sans-serif"
  },
  {
    "group": "typography",
    "token": "font.reading-atkinson",
    "cssVar": "--font-reading-atkinson",
    "value": "var(--ol-font-atkinson), 'Verdana', 'Tahoma', sans-serif"
  },
  {
    "group": "typography",
    "token": "font.reading-opendyslexic",
    "cssVar": "--font-reading-opendyslexic",
    "value": "var(--ol-font-opendyslexic), 'Verdana', 'Tahoma', sans-serif"
  },
  {
    "group": "space",
    "token": "space.none",
    "cssVar": "--spacing-none",
    "value": "0rem"
  },
  {
    "group": "space",
    "token": "space.inline-xs",
    "cssVar": "--spacing-inline-xs",
    "value": "0.25rem"
  },
  {
    "group": "space",
    "token": "space.inline-sm",
    "cssVar": "--spacing-inline-sm",
    "value": "0.5rem"
  },
  {
    "group": "space",
    "token": "space.inline-tight",
    "cssVar": "--spacing-inline-tight",
    "value": "0.625rem"
  },
  {
    "group": "space",
    "token": "space.inline-md",
    "cssVar": "--spacing-inline-md",
    "value": "1rem"
  },
  {
    "group": "space",
    "token": "space.inline-lg",
    "cssVar": "--spacing-inline-lg",
    "value": "1.25rem"
  },
  {
    "group": "space",
    "token": "space.stack-xs",
    "cssVar": "--spacing-stack-xs",
    "value": "0.25rem"
  },
  {
    "group": "space",
    "token": "space.stack-2xs",
    "cssVar": "--spacing-stack-2xs",
    "value": "0.375rem"
  },
  {
    "group": "space",
    "token": "space.stack-sm",
    "cssVar": "--spacing-stack-sm",
    "value": "0.75rem"
  },
  {
    "group": "space",
    "token": "space.stack-md",
    "cssVar": "--spacing-stack-md",
    "value": "1rem"
  },
  {
    "group": "space",
    "token": "space.stack-lg",
    "cssVar": "--spacing-stack-lg",
    "value": "2rem"
  },
  {
    "group": "space",
    "token": "space.stack-xl",
    "cssVar": "--spacing-stack-xl",
    "value": "3rem"
  },
  {
    "group": "space",
    "token": "space.card-padding-block",
    "cssVar": "--spacing-card-padding-block",
    "value": "0.75rem"
  },
  {
    "group": "space",
    "token": "space.card-padding-inline",
    "cssVar": "--spacing-card-padding-inline",
    "value": "0.875rem"
  },
  {
    "group": "space",
    "token": "space.panel-padding",
    "cssVar": "--spacing-panel-padding",
    "value": "1rem"
  },
  {
    "group": "space",
    "token": "space.reading-padding",
    "cssVar": "--spacing-reading-padding",
    "value": "1.125rem"
  },
  {
    "group": "space",
    "token": "space.chip-padding-block",
    "cssVar": "--spacing-chip-padding-block",
    "value": "0.375rem"
  },
  {
    "group": "space",
    "token": "space.chip-padding-inline",
    "cssVar": "--spacing-chip-padding-inline",
    "value": "0.625rem"
  },
  {
    "group": "space",
    "token": "space.page-gutter",
    "cssVar": "--spacing-page-gutter",
    "value": "1.25rem"
  },
  {
    "group": "space",
    "token": "space.page-top",
    "cssVar": "--spacing-page-top",
    "value": "1.75rem"
  },
  {
    "group": "shape",
    "token": "radius.small",
    "cssVar": "--radius-small",
    "value": "0.375rem"
  },
  {
    "group": "shape",
    "token": "radius.control",
    "cssVar": "--radius-control",
    "value": "0.75rem"
  },
  {
    "group": "shape",
    "token": "radius.card",
    "cssVar": "--radius-card",
    "value": "1rem"
  },
  {
    "group": "shape",
    "token": "radius.bubble",
    "cssVar": "--radius-bubble",
    "value": "0.875rem"
  },
  {
    "group": "shape",
    "token": "radius.pill",
    "cssVar": "--radius-pill",
    "value": "9999px"
  },
  {
    "group": "shape",
    "token": "border.hairline",
    "cssVar": "--ol-border-hairline",
    "value": "0.0625rem"
  },
  {
    "group": "shape",
    "token": "border.control",
    "cssVar": "--ol-border-control",
    "value": "0.09375rem"
  },
  {
    "group": "shape",
    "token": "border.focus",
    "cssVar": "--ol-border-focus",
    "value": "0.1875rem"
  },
  {
    "group": "motion",
    "token": "duration.fast",
    "cssVar": "--ol-duration-fast",
    "value": "120ms"
  },
  {
    "group": "motion",
    "token": "duration.normal",
    "cssVar": "--ol-duration-normal",
    "value": "220ms"
  },
  {
    "group": "size",
    "token": "size.touch-target",
    "cssVar": "--ol-size-touch-target",
    "value": "2.75rem"
  },
  {
    "group": "size",
    "token": "size.control",
    "cssVar": "--ol-size-control",
    "value": "3rem"
  },
  {
    "group": "size",
    "token": "size.control-tall",
    "cssVar": "--ol-size-control-tall",
    "value": "3.25rem"
  },
  {
    "group": "size",
    "token": "size.nav-height",
    "cssVar": "--ol-size-nav-height",
    "value": "4.5rem"
  },
  {
    "group": "size",
    "token": "size.avatar-large",
    "cssVar": "--ol-size-avatar-large",
    "value": "5.25rem"
  },
  {
    "group": "size",
    "token": "size.thumb",
    "cssVar": "--ol-size-thumb",
    "value": "5rem"
  },
  {
    "group": "size",
    "token": "size.avatar-small",
    "cssVar": "--ol-size-avatar-small",
    "value": "3.25rem"
  },
  {
    "group": "size",
    "token": "size.track-height",
    "cssVar": "--ol-size-track-height",
    "value": "0.375rem"
  },
  {
    "group": "size",
    "token": "size.reading-measure",
    "cssVar": "--ol-size-reading-measure",
    "value": "68ch"
  },
  {
    "group": "size",
    "token": "size.page-measure",
    "cssVar": "--ol-size-page-measure",
    "value": "64rem"
  },
  {
    "group": "size",
    "token": "size.child-measure",
    "cssVar": "--ol-size-child-measure",
    "value": "26rem"
  },
  {
    "group": "size",
    "token": "size.form-measure",
    "cssVar": "--ol-size-form-measure",
    "value": "32rem"
  },
  {
    "group": "size",
    "token": "size.card-min-measure",
    "cssVar": "--ol-size-card-min-measure",
    "value": "16rem"
  },
  {
    "group": "size",
    "token": "size.check-target",
    "cssVar": "--ol-size-check-target",
    "value": "1.25rem"
  },
  {
    "group": "size",
    "token": "size.hidden",
    "cssVar": "--ol-size-hidden",
    "value": "0.0625rem"
  },
  {
    "group": "size",
    "token": "size.phone-width",
    "cssVar": "--ol-size-phone-width",
    "value": "23.4375rem"
  },
  {
    "group": "size",
    "token": "size.container-measure",
    "cssVar": "--ol-size-container-measure",
    "value": "75rem"
  },
  {
    "group": "size",
    "token": "size.text-measure",
    "cssVar": "--ol-size-text-measure",
    "value": "65ch"
  },
  {
    "group": "size",
    "token": "size.sidebar-measure",
    "cssVar": "--ol-size-sidebar-measure",
    "value": "15.5rem"
  },
  {
    "group": "size",
    "token": "size.icon",
    "cssVar": "--ol-size-icon",
    "value": "1.25rem"
  },
  {
    "group": "size",
    "token": "size.icon-large",
    "cssVar": "--ol-size-icon-large",
    "value": "1.5rem"
  },
  {
    "group": "size",
    "token": "size.grid-columns",
    "cssVar": "--ol-size-grid-columns",
    "value": "12"
  },
  {
    "group": "shadow",
    "token": "shadow.none",
    "cssVar": "--shadow-none",
    "value": "none"
  },
  {
    "group": "shadow",
    "token": "shadow.card",
    "cssVar": "--shadow-card",
    "value": "0 0.0625rem 0.125rem var(--color-shadow-soft)"
  },
  {
    "group": "shadow",
    "token": "shadow.raised",
    "cssVar": "--shadow-raised",
    "value": "0 0.125rem 0.25rem var(--color-shadow-soft), 0 0.5rem 1rem var(--color-shadow-ambient)"
  },
  {
    "group": "shadow",
    "token": "shadow.overlay",
    "cssVar": "--shadow-overlay",
    "value": "0 0.75rem 2rem var(--color-shadow-ambient)"
  },
  {
    "group": "breakpoint",
    "token": "breakpoint.xs",
    "cssVar": "--breakpoint-xs",
    "value": "23.4375rem"
  },
  {
    "group": "breakpoint",
    "token": "breakpoint.md",
    "cssVar": "--breakpoint-md",
    "value": "48rem"
  },
  {
    "group": "breakpoint",
    "token": "breakpoint.lg",
    "cssVar": "--breakpoint-lg",
    "value": "64rem"
  },
  {
    "group": "breakpoint",
    "token": "breakpoint.xl",
    "cssVar": "--breakpoint-xl",
    "value": "90rem"
  }
] as const;

export const componentTokens = [
  {
    "token": "button.primary.bg",
    "cssVar": "--ol-button-primary-bg"
  },
  {
    "token": "button.primary.fg",
    "cssVar": "--ol-button-primary-fg"
  },
  {
    "token": "button.primary.bg-hover",
    "cssVar": "--ol-button-primary-bg-hover"
  },
  {
    "token": "button.secondary.bg",
    "cssVar": "--ol-button-secondary-bg"
  },
  {
    "token": "button.secondary.fg",
    "cssVar": "--ol-button-secondary-fg"
  },
  {
    "token": "button.secondary.border",
    "cssVar": "--ol-button-secondary-border"
  },
  {
    "token": "button.accent.bg",
    "cssVar": "--ol-button-accent-bg"
  },
  {
    "token": "button.accent.fg",
    "cssVar": "--ol-button-accent-fg"
  },
  {
    "token": "button.accent.bg-hover",
    "cssVar": "--ol-button-accent-bg-hover"
  },
  {
    "token": "button.radius",
    "cssVar": "--ol-button-radius"
  },
  {
    "token": "button.padding-block",
    "cssVar": "--ol-button-padding-block"
  },
  {
    "token": "button.padding-inline",
    "cssVar": "--ol-button-padding-inline"
  },
  {
    "token": "button.min-size",
    "cssVar": "--ol-button-min-size"
  },
  {
    "token": "button.height",
    "cssVar": "--ol-button-height"
  },
  {
    "token": "button.height-tall",
    "cssVar": "--ol-button-height-tall"
  },
  {
    "token": "card.bg",
    "cssVar": "--ol-card-bg"
  },
  {
    "token": "card.border",
    "cssVar": "--ol-card-border"
  },
  {
    "token": "card.radius",
    "cssVar": "--ol-card-radius"
  },
  {
    "token": "card.padding",
    "cssVar": "--ol-card-padding"
  },
  {
    "token": "card.padding-block",
    "cssVar": "--ol-card-padding-block"
  },
  {
    "token": "card.padding-inline",
    "cssVar": "--ol-card-padding-inline"
  },
  {
    "token": "panel.bg",
    "cssVar": "--ol-panel-bg"
  },
  {
    "token": "panel.radius",
    "cssVar": "--ol-panel-radius"
  },
  {
    "token": "panel.padding",
    "cssVar": "--ol-panel-padding"
  },
  {
    "token": "outline-card.border",
    "cssVar": "--ol-outline-card-border"
  },
  {
    "token": "outline-card.width",
    "cssVar": "--ol-outline-card-width"
  },
  {
    "token": "bubble.bg",
    "cssVar": "--ol-bubble-bg"
  },
  {
    "token": "bubble.fg",
    "cssVar": "--ol-bubble-fg"
  },
  {
    "token": "bubble.radius",
    "cssVar": "--ol-bubble-radius"
  },
  {
    "token": "chip.bg",
    "cssVar": "--ol-chip-bg"
  },
  {
    "token": "chip.fg",
    "cssVar": "--ol-chip-fg"
  },
  {
    "token": "chip.radius",
    "cssVar": "--ol-chip-radius"
  },
  {
    "token": "chip.padding-block",
    "cssVar": "--ol-chip-padding-block"
  },
  {
    "token": "chip.padding-inline",
    "cssVar": "--ol-chip-padding-inline"
  },
  {
    "token": "celebrate.bg",
    "cssVar": "--ol-celebrate-bg"
  },
  {
    "token": "celebrate.fg",
    "cssVar": "--ol-celebrate-fg"
  },
  {
    "token": "nav.bg",
    "cssVar": "--ol-nav-bg"
  },
  {
    "token": "nav.fg",
    "cssVar": "--ol-nav-fg"
  },
  {
    "token": "nav.fg-active",
    "cssVar": "--ol-nav-fg-active"
  },
  {
    "token": "nav.height",
    "cssVar": "--ol-nav-height"
  },
  {
    "token": "track.bg",
    "cssVar": "--ol-track-bg"
  },
  {
    "token": "track.fill",
    "cssVar": "--ol-track-fill"
  },
  {
    "token": "track.height",
    "cssVar": "--ol-track-height"
  },
  {
    "token": "field.bg",
    "cssVar": "--ol-field-bg"
  },
  {
    "token": "field.border",
    "cssVar": "--ol-field-border"
  },
  {
    "token": "field.fg",
    "cssVar": "--ol-field-fg"
  },
  {
    "token": "field.radius",
    "cssVar": "--ol-field-radius"
  },
  {
    "token": "reading.bg",
    "cssVar": "--ol-reading-bg"
  },
  {
    "token": "reading.fg",
    "cssVar": "--ol-reading-fg"
  },
  {
    "token": "reading.leading",
    "cssVar": "--ol-reading-leading"
  },
  {
    "token": "reading.measure",
    "cssVar": "--ol-reading-measure"
  },
  {
    "token": "reading.font-lexend",
    "cssVar": "--ol-reading-font-lexend"
  },
  {
    "token": "reading.font-atkinson",
    "cssVar": "--ol-reading-font-atkinson"
  },
  {
    "token": "reading.font-opendyslexic",
    "cssVar": "--ol-reading-font-opendyslexic"
  },
  {
    "token": "reading.padding",
    "cssVar": "--ol-reading-padding"
  },
  {
    "token": "reading.radius",
    "cssVar": "--ol-reading-radius"
  },
  {
    "token": "title.font",
    "cssVar": "--ol-title-font"
  },
  {
    "token": "title.weight",
    "cssVar": "--ol-title-weight"
  },
  {
    "token": "title.tracking",
    "cssVar": "--ol-title-tracking"
  },
  {
    "token": "logo.mark",
    "cssVar": "--ol-logo-mark"
  },
  {
    "token": "logo.bubble",
    "cssVar": "--ol-logo-bubble"
  },
  {
    "token": "logo.on-bubble",
    "cssVar": "--ol-logo-on-bubble"
  },
  {
    "token": "logo.tile",
    "cssVar": "--ol-logo-tile"
  },
  {
    "token": "page.measure",
    "cssVar": "--ol-page-measure"
  },
  {
    "token": "child.measure",
    "cssVar": "--ol-child-measure"
  },
  {
    "token": "form.measure",
    "cssVar": "--ol-form-measure"
  },
  {
    "token": "card.min-measure",
    "cssVar": "--ol-card-min-measure"
  },
  {
    "token": "check.size",
    "cssVar": "--ol-check-size"
  },
  {
    "token": "hidden.size",
    "cssVar": "--ol-hidden-size"
  },
  {
    "token": "preview.width",
    "cssVar": "--ol-preview-width"
  },
  {
    "token": "hero.bg",
    "cssVar": "--ol-hero-bg"
  },
  {
    "token": "hero.fg",
    "cssVar": "--ol-hero-fg"
  },
  {
    "token": "highlight.bg",
    "cssVar": "--ol-highlight-bg"
  },
  {
    "token": "highlight.fg",
    "cssVar": "--ol-highlight-fg"
  },
  {
    "token": "avatar.bg",
    "cssVar": "--ol-avatar-bg"
  },
  {
    "token": "avatar.outline",
    "cssVar": "--ol-avatar-outline"
  },
  {
    "token": "avatar.size-large",
    "cssVar": "--ol-avatar-size-large"
  },
  {
    "token": "avatar.size-small",
    "cssVar": "--ol-avatar-size-small"
  },
  {
    "token": "card.shadow",
    "cssVar": "--ol-card-shadow"
  },
  {
    "token": "menu.shadow",
    "cssVar": "--ol-menu-shadow"
  },
  {
    "token": "menu.bg",
    "cssVar": "--ol-menu-bg"
  },
  {
    "token": "menu.border",
    "cssVar": "--ol-menu-border"
  },
  {
    "token": "menu.radius",
    "cssVar": "--ol-menu-radius"
  },
  {
    "token": "sidebar.bg",
    "cssVar": "--ol-sidebar-bg"
  },
  {
    "token": "sidebar.fg",
    "cssVar": "--ol-sidebar-fg"
  },
  {
    "token": "sidebar.fg-active",
    "cssVar": "--ol-sidebar-fg-active"
  },
  {
    "token": "sidebar.measure",
    "cssVar": "--ol-sidebar-measure"
  },
  {
    "token": "page.container",
    "cssVar": "--ol-page-container"
  },
  {
    "token": "prose.measure",
    "cssVar": "--ol-prose-measure"
  },
  {
    "token": "icon.size",
    "cssVar": "--ol-icon-size"
  },
  {
    "token": "icon.size-large",
    "cssVar": "--ol-icon-size-large"
  },
  {
    "token": "grid.columns",
    "cssVar": "--ol-grid-columns"
  },
  {
    "token": "grid.gutter",
    "cssVar": "--ol-grid-gutter"
  },
  {
    "token": "band.plain.bg",
    "cssVar": "--ol-band-plain-bg"
  },
  {
    "token": "band.tint.bg",
    "cssVar": "--ol-band-tint-bg"
  },
  {
    "token": "subject.a.bg",
    "cssVar": "--ol-subject-a-bg"
  },
  {
    "token": "subject.a.fg",
    "cssVar": "--ol-subject-a-fg"
  },
  {
    "token": "subject.a.track-bg",
    "cssVar": "--ol-subject-a-track-bg"
  },
  {
    "token": "subject.a.track-fill",
    "cssVar": "--ol-subject-a-track-fill"
  },
  {
    "token": "subject.b.bg",
    "cssVar": "--ol-subject-b-bg"
  },
  {
    "token": "subject.b.fg",
    "cssVar": "--ol-subject-b-fg"
  },
  {
    "token": "subject.b.track-bg",
    "cssVar": "--ol-subject-b-track-bg"
  },
  {
    "token": "subject.b.track-fill",
    "cssVar": "--ol-subject-b-track-fill"
  },
  {
    "token": "subject.c.bg",
    "cssVar": "--ol-subject-c-bg"
  },
  {
    "token": "subject.c.fg",
    "cssVar": "--ol-subject-c-fg"
  },
  {
    "token": "subject.c.track-bg",
    "cssVar": "--ol-subject-c-track-bg"
  },
  {
    "token": "subject.c.track-fill",
    "cssVar": "--ol-subject-c-track-fill"
  },
  {
    "token": "feature-icon.tint.bg",
    "cssVar": "--ol-feature-icon-tint-bg"
  },
  {
    "token": "feature-icon.tint.fg",
    "cssVar": "--ol-feature-icon-tint-fg"
  },
  {
    "token": "feature-icon.celebrate.bg",
    "cssVar": "--ol-feature-icon-celebrate-bg"
  },
  {
    "token": "feature-icon.celebrate.fg",
    "cssVar": "--ol-feature-icon-celebrate-fg"
  },
  {
    "token": "plan.accent",
    "cssVar": "--ol-plan-accent"
  },
  {
    "token": "plan.check-bg",
    "cssVar": "--ol-plan-check-bg"
  },
  {
    "token": "plan.check-fg",
    "cssVar": "--ol-plan-check-fg"
  },
  {
    "token": "plan.detail-bg",
    "cssVar": "--ol-plan-detail-bg"
  },
  {
    "token": "plan.detail-fg",
    "cssVar": "--ol-plan-detail-fg"
  },
  {
    "token": "plan.detail-rule",
    "cssVar": "--ol-plan-detail-rule"
  }
] as const;

/**
 * Les huit teints de peau de l'avatar, dans l'ordre de la charte. Numérotés, et
 * jamais nommés par une référence ethnique : c'est une décision de la charte,
 * pas une précaution de langage.
 */
export const avatarSkinTokens = [
  {
    "token": "avatar.skin.1",
    "number": 1,
    "cssVar": "--color-avatar-skin-1"
  },
  {
    "token": "avatar.skin.2",
    "number": 2,
    "cssVar": "--color-avatar-skin-2"
  },
  {
    "token": "avatar.skin.3",
    "number": 3,
    "cssVar": "--color-avatar-skin-3"
  },
  {
    "token": "avatar.skin.4",
    "number": 4,
    "cssVar": "--color-avatar-skin-4"
  },
  {
    "token": "avatar.skin.5",
    "number": 5,
    "cssVar": "--color-avatar-skin-5"
  },
  {
    "token": "avatar.skin.6",
    "number": 6,
    "cssVar": "--color-avatar-skin-6"
  },
  {
    "token": "avatar.skin.7",
    "number": 7,
    "cssVar": "--color-avatar-skin-7"
  },
  {
    "token": "avatar.skin.8",
    "number": 8,
    "cssVar": "--color-avatar-skin-8"
  }
] as const;

/** Palettes vestimentaires de la charte : trois couleurs par style. */
export const avatarOutfitPalettes = [
  {
    "style": "streetwear",
    "cssVars": [
      "--color-avatar-outfit-streetwear-1",
      "--color-avatar-outfit-streetwear-2",
      "--color-avatar-outfit-streetwear-3"
    ]
  },
  {
    "style": "gothique",
    "cssVars": [
      "--color-avatar-outfit-gothique-1",
      "--color-avatar-outfit-gothique-2",
      "--color-avatar-outfit-gothique-3"
    ]
  },
  {
    "style": "classique",
    "cssVars": [
      "--color-avatar-outfit-classique-1",
      "--color-avatar-outfit-classique-2",
      "--color-avatar-outfit-classique-3"
    ]
  },
  {
    "style": "boheme",
    "cssVars": [
      "--color-avatar-outfit-boheme-1",
      "--color-avatar-outfit-boheme-2",
      "--color-avatar-outfit-boheme-3"
    ]
  },
  {
    "style": "sportif",
    "cssVars": [
      "--color-avatar-outfit-sportif-1",
      "--color-avatar-outfit-sportif-2",
      "--color-avatar-outfit-sportif-3"
    ]
  }
] as const;
