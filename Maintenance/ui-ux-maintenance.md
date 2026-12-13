# Sentri (Dasaka) UI/UX maintenance & drift prevention

**Status:** proposed, 2026-12-13. Extends `Development/skills/04_CHANGE_RULES.md` for ongoing
UI/UX maintenance across `silver-sentinel-specs`, `silver-sentinel-web`, `silver-sentinel-android`,
and Figma.

## UI/UX lockstep sets

When any item in a row changes, update every linked file in the same task or coordinated PR:

| Lockstep ID | What changed | Files that must update together | Risk if missed |
|---|---|---|---|
| **L7 (existing)** | Color, spacing, or typography token | 1. `silver-sentinel-web/app/assets/css/tokens.css` (source of truth)<br>2. `Design/UI/UX/design-system.md`<br>3. `silver-sentinel-android/.../ui/theme/Theme.kt`<br>4. Figma variables | Web token test fails or Android UI drifts from brand contrast pairs |
| **L3 (existing)** | Report status or occupancy/arrival vocabulary | 1. DB migrations / `silver-sentinel-api`<br>2. `Design/api/README.md`<br>3. `Design/UI/UX/localization-strings.md`<br>4. `silver-sentinel-android/.../res/values*/strings.xml` | Unknown status renders blank or untranslated |
| **L8 (proposed)** | Privacy notice version (`D4`) or data disclosures | 1. `silver-sentinel-web/shared/data-inventory.ts` & policy pages (`L6`)<br>2. `Design/auth/google-sign-in.md`<br>3. `Design/UI/UX/app-framework.md` & `ui-ux-decisions.md`<br>4. Android consent constant (`AC-31`, `AC-56`) | App sends stale `privacy_notice_version` or policy text contradicts actual permissions |
| **L9 (proposed)** | Screen layout, navigation, or component state | 1. `Design/UI/UX/app-framework.md`<br>2. `Design/UI/UX/wireframes/sentri-wireframes.svg` & `sentri-prototype.html`<br>3. Figma file (once linked)<br>4. `Testing/ui-ux-verification.md` | Specs and wireframes go stale vs. shipped Android screens |
| **L10 (proposed)** | New user-facing label or error `opCode` | 1. `Design/UI/UX/ui-ux-decisions.md` (if new `opCode`)<br>2. `Design/UI/UX/localization-strings.md` (`en`, `fil`, `ceb`)<br>3. `silver-sentinel-android/.../res/values{,-fil,-ceb}/strings.xml` | Fails `AC-52` (missing translation) or leaves an unhandled `opCode` (`AC-46`) |

## Routine UI/UX hygiene checks (before every beta/release tag)

Follow the `main` → `beta` → `release` cadence in `Deployment/git-guidelines.md`:

1. **Accessibility regression check (`AC-53`):** Run Compose `@Preview` visual checks and lint at
   `fontScale = 2.0f`, Light & Dark modes, and verify `>= 48.dp` touch targets on any modified
   screen.
2. **Translation completeness (`AC-52`):** Run `gradlew lintDebug` and confirm zero
   `MissingTranslation` issues across `en`, `fil`, and `ceb`.
3. **Privacy & permissions parity (`AC-56`):** Confirm Android permissions, storage (in-memory token
   only, `AC-34`), and SDKs still match the published Privacy, Terms, Cookie, and Data Deletion
   pages.
4. **Payload & performance budget (`AC-24`):** Re-check that key browsing screens stay within
   `<= 100 KB` API payload and `< 3 s` median load on throttled 3G.
5. **Web-only boundary (`AC-55`):** Re-verify no `/api/moderation/*` or `/api/admin/*` route was
   introduced in `silver-sentinel-android`.
