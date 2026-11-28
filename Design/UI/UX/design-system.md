# Dasaka design system (draft)

**Status:** draft, 2026-11-28. Not yet checked against a Figma design (none is linked).

**Source of truth:** `silver-sentinel-web/app/assets/css/tokens.css`. Change the stylesheet and
this document in the same change; a web test compares token names and color values.

## Principles

1. **Readable on a low-end phone.** Mobile first, system fonts, no web-font downloads (business
   logic, layer 5).
2. **Contrast.** Text and button color pairs meet WCAG AA (4.5:1) in light and dark.
3. **Touch targets** are at least `--size-control` tall for buttons and the home link.
4. **One place for values.** Components and pages use tokens, never raw colors. Spacing and type
   come from the scales below.

## Color

The theme follows the device (`prefers-color-scheme`).

| Token | Light | Dark | Use |
|---|---|---|---|
| `--color-bg` | #f7f9f9 | #0f1716 | Page background |
| `--color-surface` | #ffffff | #172220 | Nav, cards, dialog, notice |
| `--color-text` | #16211f | #e8f0ee | Body text |
| `--color-text-muted` | #4d5f5c | #a9bcb8 | Secondary text |
| `--color-border` | #d5dfdd | #2f423e | Dividers (decorative) |
| `--color-brand` | #0b6158 | #6fd0c2 | Links, buttons |
| `--color-brand-strong` | #084a43 | #9be0d5 | Hover |
| `--color-on-brand` | #ffffff | #05211d | Text on brand fills |
| `--color-focus` | #b35c00 | #ffb454 | Focus outline |
| `--color-backdrop` | 55% black | 70% black | Behind dialogs |

## Spacing

A 4 px base: `--space-1` 4, `--space-2` 8, `--space-3` 12, `--space-4` 16, `--space-5` 24,
`--space-6` 32, `--space-7` 48 (px at the default root size).

## Type

| Token | Value | Use |
|---|---|---|
| `--font-sans` | System UI stack | All text |
| `--font-mono` | System monospace stack | Keys, code |
| `--text-sm` | 14 px | Muted text, tables |
| `--text-md` | 16 px | Body |
| `--text-lg` | 20 px | h3, brand name |
| `--text-xl` | 24 px | h2 |
| `--text-2xl` | 32 px | h1 |
| `--leading-tight` | 1.25 | Headings |
| `--leading-normal` | 1.6 | Body |
| `--weight-regular` | 400 | Body |
| `--weight-bold` | 700 | Headings, buttons |

## Shape and layout

| Token | Value | Use |
|---|---|---|
| `--radius-sm` | 6 px | Buttons |
| `--radius-md` | 12 px | Cards, dialog |
| `--border-width` | 1 px | All borders |
| `--shadow-raised` | Soft drop shadow | Dialog, notice |
| `--focus-width` | 3 px | Focus outline and offset |
| `--size-control` | 44 px | Minimum control height |
| `--size-icon` | 32 px | Nav icon |
| `--width-text` | 704 px | Reading column, dialog |
| `--width-page` | 1024 px | Page container |

## Base components

Classes live in `silver-sentinel-web/app/assets/css/base.css`.

| Component | Class or file | Notes |
|---|---|---|
| Container | `.container`, `.prose` | Page width and reading width |
| Muted text | `.muted` | Dates, retention notes |
| Button | `.btn`, `.btn-primary`, `.btn-link` | Primary for the one main action; link style for footer actions |
| Button row | `.actions` | Wraps on narrow screens |
| Card | `.card` | Grouped content |
| Table | `.table-wrap` + `.table` | Wide tables scroll inside the wrapper |
| Dialog | `.dialog` | Native `<dialog>` opened with `showModal()` |
| Notice | `.notice` | Sticky bottom bar |
| Navigation bar | `SiteNav.vue` | Icon and product name on the left, linking home |
| Footer | `SiteFooter.vue` | Legal links, Manage Cookies, copyright; on every page |

## Icon

`silver-sentinel-web/public/icon.svg` is a **placeholder** bus mark until a product icon is
approved. It carries its own brand color because a favicon cannot read page tokens.

## Not covered yet

Form fields, status labels (Unconfirmed, Verified, Stale), lists, loading and error states,
and the Filipino/Bisaya string table. Add them with the first screen that needs them.
