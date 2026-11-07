/* GÉNÉRÉ depuis packages/design-tokens/tokens.json — ne pas éditer.
   Régénérer avec : pnpm tokens:build */
export const tokenMeta = {
  "name": "over-learn-design-v0",
  "version": "0.2.0",
  "isPlaceholderTheme": true,
  "defaultTheme": "a",
  "$comment": "isPlaceholderTheme reste vrai : ces palettes sont provisoires et seront remplacées par la charte graphique, dans ce fichier et nulle part ailleurs. defaultTheme est le thème appliqué quand aucun choix n'est exprimé."
} as const;

export const themeAttribute = "data-design-theme" as const;

export const defaultDesignTheme = "a" as const;

/**
 * Les trois thèmes de la design v0, valeurs résolues. La page /dev/themes s'en
 * sert pour afficher les pastilles : aucune couleur n'y est donc écrite à la
 * main, et une palette modifiée dans tokens.json se voit sans toucher au JSX.
 */
export const designThemes = [
  {
    "key": "a",
    "label": "Encre & abricot",
    "note": "Bleu d'encre profond, accent abricot, fond papier chaud. Registre calme et crédible : lisible pour un lycéen comme pour un parent.",
    "light": {
      "surface.page": "#FAF6EF",
      "surface.card": "#FFFDF9",
      "surface.sunken": "#F2ECE1",
      "surface.inverse": "#0D1A30",
      "surface.brand-subtle": "#EFF3FA",
      "surface.accent-subtle": "#FDF2E6",
      "text.primary": "#171510",
      "text.secondary": "#443E35",
      "text.muted": "#5C5447",
      "text.on-inverse": "#EFF3FA",
      "text.link": "#254471",
      "text.brand": "#1A3157",
      "brand.primary": "#1A3157",
      "brand.primary-hover": "#254471",
      "brand.on-primary": "#FFFDF9",
      "brand.accent": "#A05415",
      "brand.on-accent": "#FFFDF9",
      "border.subtle": "#E4D9C8",
      "border.default": "#C9BCA6",
      "border.strong": "#786C5B",
      "feedback.success.fg": "#1F5A3C",
      "feedback.success.bg": "#DDEFE3",
      "feedback.error.fg": "#8C241F",
      "feedback.error.bg": "#FAE2DF",
      "feedback.info.fg": "#254471",
      "feedback.info.bg": "#DCE5F2",
      "feedback.warning.fg": "#7A5312",
      "feedback.warning.bg": "#F8ECD5",
      "focus.ring": "#35598E"
    },
    "dark": {
      "surface.page": "#0E0D0A",
      "surface.card": "#2A2620",
      "surface.sunken": "#171510",
      "surface.inverse": "#FAF6EF",
      "surface.brand-subtle": "#0D1A30",
      "surface.accent-subtle": "#5C2F0C",
      "text.primary": "#FAF6EF",
      "text.secondary": "#E4D9C8",
      "text.muted": "#C9BCA6",
      "text.on-inverse": "#171510",
      "text.link": "#B9C9E4",
      "text.brand": "#B9C9E4",
      "brand.primary": "#B9C9E4",
      "brand.primary-hover": "#DCE5F2",
      "brand.on-primary": "#0D1A30",
      "brand.accent": "#F5C796",
      "brand.on-accent": "#5C2F0C",
      "border.subtle": "#443E35",
      "border.default": "#5C5447",
      "border.strong": "#9C8E78",
      "feedback.success.fg": "#DDEFE3",
      "feedback.success.bg": "#1F5A3C",
      "feedback.error.fg": "#FAE2DF",
      "feedback.error.bg": "#8C241F",
      "feedback.info.fg": "#DCE5F2",
      "feedback.info.bg": "#254471",
      "feedback.warning.fg": "#F8ECD5",
      "feedback.warning.bg": "#7A5312",
      "focus.ring": "#B9C9E4"
    }
  },
  {
    "key": "b",
    "label": "Forêt & soleil",
    "note": "Vert forestier profond, accent jaune chaud. Registre nature et optimiste, moins institutionnel que A.",
    "light": {
      "surface.page": "#F8F7F1",
      "surface.card": "#FFFEFB",
      "surface.sunken": "#EFEEE5",
      "surface.inverse": "#0C2418",
      "surface.brand-subtle": "#ECF4EE",
      "surface.accent-subtle": "#FDF6E0",
      "text.primary": "#151510",
      "text.secondary": "#403F37",
      "text.muted": "#57564A",
      "text.on-inverse": "#ECF4EE",
      "text.link": "#1F5A39",
      "text.brand": "#17432B",
      "brand.primary": "#17432B",
      "brand.primary-hover": "#1F5A39",
      "brand.on-primary": "#FFFEFB",
      "brand.accent": "#96700F",
      "brand.on-accent": "#FFFEFB",
      "border.subtle": "#DFDDCF",
      "border.default": "#C3C1AE",
      "border.strong": "#727061",
      "feedback.success.fg": "#1F5A39",
      "feedback.success.bg": "#D6E8DC",
      "feedback.error.fg": "#8E2A20",
      "feedback.error.bg": "#FAE3DF",
      "feedback.info.fg": "#1C4F74",
      "feedback.info.bg": "#DCEAF4",
      "feedback.warning.fg": "#74560B",
      "feedback.warning.bg": "#FAEBBE",
      "focus.ring": "#2A7048"
    },
    "dark": {
      "surface.page": "#0C0C09",
      "surface.card": "#272621",
      "surface.sunken": "#151510",
      "surface.inverse": "#F8F7F1",
      "surface.brand-subtle": "#0C2418",
      "surface.accent-subtle": "#543D08",
      "text.primary": "#F8F7F1",
      "text.secondary": "#DFDDCF",
      "text.muted": "#C3C1AE",
      "text.on-inverse": "#151510",
      "text.link": "#AAD0B8",
      "text.brand": "#AAD0B8",
      "brand.primary": "#AAD0B8",
      "brand.primary-hover": "#D6E8DC",
      "brand.on-primary": "#0C2418",
      "brand.accent": "#F4D880",
      "brand.on-accent": "#543D08",
      "border.subtle": "#403F37",
      "border.default": "#57564A",
      "border.strong": "#95937E",
      "feedback.success.fg": "#D6E8DC",
      "feedback.success.bg": "#1F5A39",
      "feedback.error.fg": "#FAE3DF",
      "feedback.error.bg": "#8E2A20",
      "feedback.info.fg": "#DCEAF4",
      "feedback.info.bg": "#1C4F74",
      "feedback.warning.fg": "#FAEBBE",
      "feedback.warning.bg": "#74560B",
      "focus.ring": "#AAD0B8"
    }
  },
  {
    "key": "c",
    "label": "Prune & corail",
    "note": "Prune profond, accent corail. Registre plus vif et plus jeune, assume de parler d'abord aux enfants.",
    "light": {
      "surface.page": "#FAF5F6",
      "surface.card": "#FFFCFC",
      "surface.sunken": "#F2EAEC",
      "surface.inverse": "#27132C",
      "surface.brand-subtle": "#F5EEF6",
      "surface.accent-subtle": "#FFF0EC",
      "text.primary": "#171215",
      "text.secondary": "#43363C",
      "text.muted": "#5B4A52",
      "text.on-inverse": "#F5EEF6",
      "text.link": "#63306F",
      "text.brand": "#4B2454",
      "brand.primary": "#4B2454",
      "brand.primary-hover": "#63306F",
      "brand.on-primary": "#FFFCFC",
      "brand.accent": "#AE3F26",
      "brand.on-accent": "#FFFCFC",
      "border.subtle": "#E3D6DA",
      "border.default": "#C7B3BA",
      "border.strong": "#78636C",
      "feedback.success.fg": "#1D5A3E",
      "feedback.success.bg": "#DEEFE4",
      "feedback.error.fg": "#93221F",
      "feedback.error.bg": "#FBE1DF",
      "feedback.info.fg": "#26487E",
      "feedback.info.bg": "#E2E8F6",
      "feedback.warning.fg": "#7D5010",
      "feedback.warning.bg": "#F9EBD2",
      "focus.ring": "#7A3F89"
    },
    "dark": {
      "surface.page": "#0D0A0C",
      "surface.card": "#2A2126",
      "surface.sunken": "#171215",
      "surface.inverse": "#FAF5F6",
      "surface.brand-subtle": "#27132C",
      "surface.accent-subtle": "#632316",
      "text.primary": "#FAF5F6",
      "text.secondary": "#E3D6DA",
      "text.muted": "#C7B3BA",
      "text.on-inverse": "#171215",
      "text.link": "#D3B6DB",
      "text.brand": "#D3B6DB",
      "brand.primary": "#D3B6DB",
      "brand.primary-hover": "#EADCEE",
      "brand.on-primary": "#27132C",
      "brand.accent": "#FFB8A6",
      "brand.on-accent": "#632316",
      "border.subtle": "#43363C",
      "border.default": "#5B4A52",
      "border.strong": "#9A838C",
      "feedback.success.fg": "#DEEFE4",
      "feedback.success.bg": "#1D5A3E",
      "feedback.error.fg": "#FBE1DF",
      "feedback.error.bg": "#93221F",
      "feedback.info.fg": "#E2E8F6",
      "feedback.info.bg": "#26487E",
      "feedback.warning.fg": "#F9EBD2",
      "feedback.warning.bg": "#7D5010",
      "focus.ring": "#D3B6DB"
    }
  }
] as const;

export type DesignThemeKey = (typeof designThemes)[number]['key'];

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
    "token": "text.link",
    "cssVar": "--color-text-link"
  },
  {
    "token": "text.brand",
    "cssVar": "--color-text-brand"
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
    "token": "feedback.success.fg",
    "cssVar": "--color-feedback-success-fg"
  },
  {
    "token": "feedback.success.bg",
    "cssVar": "--color-feedback-success-bg"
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
    "token": "feedback.info.fg",
    "cssVar": "--color-feedback-info-fg"
  },
  {
    "token": "feedback.info.bg",
    "cssVar": "--color-feedback-info-bg"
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
    "token": "focus.ring",
    "cssVar": "--color-focus-ring"
  }
] as const;

export const themelessTokens = [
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
    "value": "var(--ol-font-lexend), 'Verdana', 'Tahoma', sans-serif"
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
    "value": "1.0625rem"
  },
  {
    "group": "typography",
    "token": "text.body-small",
    "cssVar": "--text-body-small",
    "value": "0.9375rem"
  },
  {
    "group": "typography",
    "token": "text.caption",
    "cssVar": "--text-caption",
    "value": "0.8125rem"
  },
  {
    "group": "typography",
    "token": "text.title",
    "cssVar": "--text-title",
    "value": "1.5rem"
  },
  {
    "group": "typography",
    "token": "text.display",
    "cssVar": "--text-display",
    "value": "2.375rem"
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
    "value": "1.8"
  },
  {
    "group": "typography",
    "token": "leading.title",
    "cssVar": "--leading-title",
    "value": "1.25"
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
    "token": "space.inline-md",
    "cssVar": "--spacing-inline-md",
    "value": "1rem"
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
    "value": "1.5rem"
  },
  {
    "group": "space",
    "token": "space.stack-lg",
    "cssVar": "--spacing-stack-lg",
    "value": "3rem"
  },
  {
    "group": "space",
    "token": "space.page-gutter",
    "cssVar": "--spacing-page-gutter",
    "value": "1.5rem"
  },
  {
    "group": "shape",
    "token": "radius.control",
    "cssVar": "--radius-control",
    "value": "0.5rem"
  },
  {
    "group": "shape",
    "token": "radius.card",
    "cssVar": "--radius-card",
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
    "token": "page.measure",
    "cssVar": "--ol-page-measure"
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
    "token": "button.primary.bg-hover",
    "cssVar": "--ol-button-primary-bg-hover"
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
  }
] as const;
