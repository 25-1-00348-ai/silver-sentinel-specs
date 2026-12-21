# Sentri (Dasaka) UI/UX implementation roadmap

**Status:** proposed, 2026-12-13. Aligns the UI/UX design specs in `Design/UI/UX/` with the
proposed Android milestones (`M0`–`M5`) in `Development/handoff/android-acceptance.md`. This
document is a planning record and does not replace approved milestone procedures.

## Prerequisites before writing Android UI code

| # | Prerequisite | Why it blocks implementation | Current state |
|---|---|---|---|
| P1 | Pull the active Android branch in `silver-sentinel-android` | Avoids overwriting existing `Theme.kt`, Gradle setup, and passing instrumented tests (`F-30`, `AC-02`) | Confirm active Android base branch in `silver-sentinel-android` before creating feature branches |
| P2 | Verify `Theme.kt` against `Design/UI/UX/design-system.md` | Enforces lockstep rule `L7` (web `tokens.css` ↔ specs ↔ Android theme) | Must stay synced with `Design/UI/UX/design-system.md` |
| P3 | Seed dummy corridor data (`F-04`) | Needed to verify live browsing end-to-end instead of fake fixtures | Assigned to Francois-Beltran (decided 2026-12-08) |
| P4 | Resolve open UX findings (`F-14`, `F-15`, `F-25`) | Affects stop-to-route search, recent reports list, and baseline vs. crowd fare display | Fallbacks defined in `Design/UI/UX/ui-ux-decisions.md` |

## Milestone build plan (`silver-sentinel-android`)

Target base package: `com.dasaka.sentri.ui` (Jetpack Compose + Material 3, API 26–36).

| Milestone | Screens & Components | Target Compose files (proposed) | Acceptance criteria |
|---|---|---|---|
| **M0 — Foundation** | Theme tokens, typography, shapes, `48.dp` minimum touch targets, base scaffold & nav graph | `ui/theme/{Color,Theme,Type}.kt`, `ui/navigation/SentriNavHost.kt`, `ui/components/ScreenStateView.kt` | `AC-01`–`AC-04`, `AC-53` (baseline) |
| **M1 — Guest browsing** | `S1` (Routes & Search), `S2` (Stops, Schedules, Fares tabs), pagination, Loading/Empty/Error/Retry states | `ui/routes/RoutesScreen.kt`, `ui/detail/{RouteDetailScreen,SchedulesTab,FaresTab}.kt`, `ui/components/RouteCard.kt` | `AC-10`–`AC-13` |
| **M2 — Live info & offline** | `S2` Live tab, `StatusBadge`, confidence & age labels, stale fallbacks, 30–60 s foreground polling, offline cache `"Last updated"` banner | `ui/detail/LiveTab.kt`, `ui/components/{StatusBadge,LiveReportCard,OfflineCacheBanner}.kt` | `AC-20`–`AC-24` |
| **M3 — Sign-in & account** | `S5` (Google Sign-In via Credential Manager + Consent v`2026-11-30`), `S4` (Saved Favorites with offline sync), `S6` (Account status banners & deletion) | `ui/auth/SignInConsentScreen.kt`, `ui/saved/SavedScreen.kt`, `ui/account/AccountScreen.kt`, `ui/components/AccountStatusBanner.kt` | `AC-30`–`AC-35` |
| **M4 — Reporting** | `S3` (`<= 15 s` fixed-button form, required bus type after route), single-shot location + stop-list fallback, `SendStatusBanner`, 5-min offline queue with send-time proximity check, `opCode` error mapping | `ui/report/SubmitReportScreen.kt`, `ui/components/{FixedChoiceGroup,SendStatusBanner}.kt` | `AC-40`–`AC-47` |
| **M5 — Responses & release** | `S2` half-window `"Still true?"` prompt, `Still true`/`Wrong`/`Flag`, `en`/`fil`/`ceb` resources (`localization-strings.md`), TalkBack, `200%` font scale, small/large screen QA | `res/values{,-b+fil,-b+ceb}/strings.xml`, UI & accessibility tests | `AC-50`–`AC-56` |

## Handoff sequence (Specs → Figma → Android)

1. Review `Design/UI/UX/app-framework.md` and `Design/UI/UX/ui-ux-decisions.md` (`U1`–`U10`) with
   the team.
2. Import `Design/UI/UX/wireframes/sentri-wireframes.svg` into Figma for visual polish and link the
   Figma URL in `Design/UI/UX/design-system.md`.
3. Validate the `<= 15 s` report flow using `Design/UI/UX/wireframes/sentri-prototype.html` and
   record results in `Testing/ui-ux-verification.md`.
4. Pull the active Android branch in `silver-sentinel-android`, create a feature branch per
   `Deployment/git-guidelines.md`, and implement milestones `M1` → `M5` in order.
