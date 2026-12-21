# Dasaka UI/UX specifications: Sentri (Android)

**Audience:** designers and Android developers implementing the Sentri Jetpack Compose UI.
**Status:** draft, 2026-12-13. Proposed specifications aligned to `Analysis/business-logic-v1.1.md`,
`Design/api/README.md`, `Design/auth/google-sign-in.md`, and
`Development/handoff/android-acceptance.md`.

## Read in this order

1. [design-system.md](design-system.md): visual tokens (colors, spacing, typography, shape).
   Source of truth for colors is `silver-sentinel-web/app/assets/css/tokens.css` (lockstep rule L7).
2. [app-framework.md](app-framework.md): screen inventory (`S1`–`S6`), navigation shell, layout
   skeletons, and requirement/milestone traceability.
3. [ui-ux-decisions.md](ui-ux-decisions.md): proposed UX decisions (`U1`–`U10`), interactive state
   machines, Jetpack Compose component matrix, and API `opCode` UI feedback rules.
4. [localization-strings.md](localization-strings.md): English, Filipino, and Bisaya (`en` / `fil` /
   `ceb`) UI label table for `AC-52` and `BR24`.
5. [wireframes/sentri-wireframes.svg](wireframes/sentri-wireframes.svg) and
   [wireframes/sentri-prototype.html](wireframes/sentri-prototype.html): matching `360 × 800 dp`
   Figma-importable vector screens and clickable browser prototype.

## What this folder holds

| Path | Content | State |
|---|---|---|
| `design-system.md` | Shared color, type, spacing, and shape tokens (web + Android) | Draft; compared against `tokens.css` by web test |
| `app-framework.md` | Screen-by-screen blueprint (`S1`–`S6`) and milestone mapping | Draft |
| `ui-ux-decisions.md` | UX decision records (`U1`–`U10`), state flows, Compose components, error UX | Proposed |
| `localization-strings.md` | `en` / `fil` / `ceb` Android string resource table | Draft |
| `wireframes/sentri-wireframes.svg` | Static `360 × 800` vector wireframes (drag into Figma) | Draft |
| `wireframes/sentri-prototype.html` | Interactive HTML prototype matching the SVG frames | Draft |

## Cross-SDLC references

| Stage | File | Purpose |
|---|---|---|
| Planning | `Planning/ui-ux-roadmap.md` | Milestone-ordered Compose build plan (`M0`–`M5`) and blockers |
| Analysis | `Analysis/business-logic-v1.1.md` | Authoritative system requirements (`SR1`–`SR9`) and rules (`BR1`–`BR25`) |
| Development | `Development/handoff/android-acceptance.md` | Pass conditions (`AC-01`–`AC-56`) and open decisions |
| Testing | `Testing/ui-ux-verification.md` | UI/UX test cases (`UX-01`–`UX-16`) and 15 s reporting usability log |
| Maintenance | `Maintenance/ui-ux-maintenance.md` | Lockstep rules and drift checks across Figma, specs, web, and Android |

## Rules for changes

- Do **not** alter token names or hex values in `design-system.md` without updating
  `silver-sentinel-web/app/assets/css/tokens.css` and
  `silver-sentinel-android/.../ui/theme/Theme.kt` in the same change (lockstep rule `L7`).
- Moderation (`/api/moderation/*`) and Admin (`/api/admin/*`) screens are **web-only** and must
  never be designed into the Android app (`AC-55`).
- Keep `wireframes/sentri-wireframes.svg` and `wireframes/sentri-prototype.html` visually aligned
  when screen structures change.
