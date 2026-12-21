# Sentri (Dasaka) UI/UX verification & usability test plan

**Status:** proposed, 2026-12-13. Complements `Development/handoff/android-acceptance.md` with
concrete UI/UX test cases (`UX-01`–`UX-16`) and the timed reporting usability protocol (`AC-47`).

Evidence is recorded per milestone in `silver-sentinel-android/docs/` and summarized here or in
pull requests.

---

## Automated & manual UI/UX test matrix

| ID | Screen | Requirement / AC | Verification scenario | Pass condition | Method |
|---|---|---|---|---|---|
| UX-01 | S1, S2 | `SR2`, `AC-10`, `AC-11` | Launch app without signing in; search corridor; open both directions | Both directions render stops in rank order, schedules, and fares with no login prompt | Compose UI test |
| UX-02 | S1, S2, S4 | `AC-13` | Simulate loading, empty list, network failure, and tap Retry | Each distinct state appears and Retry recovers cleanly | Compose UI test |
| UX-03 | S2 | `SR3`, `AC-20` | Render fresh arrival and occupancy entries | Age (`"Reported X min ago"`), `Unconfirmed`/`Verified` badge, confidence, and bus type all visible | Compose UI test |
| UX-04 | S2 | `BR7`, `AC-21` | Render expired occupancy (> 15 min), arrival (> 30 min), and fare (> 30 days) | Shows `Stale` label and falls back to baseline schedule or last known fare with its age | Compose UI test |
| UX-05 | S2 | `BR20`, `AC-22` | Keep `S2` foregrounded, then background the app | Polls every 30–60 s in foreground; stops polling in background | Unit test (fake clock) |
| UX-06 | S1, S2 | `BR23`, `AC-23` | Load corridor online, switch to Airplane Mode, reopen app | Cached routes, stops, and schedules appear with `"Last updated"` label | Airplane-mode test |
| UX-07 | S5 | `SR1`, `BR15`, `AC-31` | Guest taps `+ Report`; signs in with Google; sees Consent v`2026-11-30` | Contribution stays blocked until `Accept & Continue` succeeds | Compose UI test |
| UX-08 | S6 | `BR16`, `AC-32` | Sign in with `SUSPENDED` and `DELETION_PENDING` test profiles | Banner displays suspension reason + appeal email or deletion notice; writes blocked | Compose UI test |
| UX-09 | S3 | `SR4`, `AC-40` | Submit Arrival, Occupancy, and Fare reports | Bus type is required directly after route; fixed buttons only (no free text) | Integration / UI test |
| UX-10 | S3 | `BR1`–`BR4`, `AC-41`, `AC-42` | Deny location permission or inject `> 50 m` accuracy | Prompts retry or manual stop list; coordinates never appear in logs/files/DB | UI test + logcat check |
| UX-11 | S3 | `BR21`, `AC-43`–`AC-45` | Test online send, failure retry, offline queue (< 5 min), and expired queue (> 5 min) | `Sending`, `Sent` (only after server OK), `Not sent` (retry reuses `uuid`), `Waiting for signal`, and expiry notice each appear | Unit + UI test |
| UX-12 | S3, S2 | `AC-46`, `AC-51` | Inject each error `opCode` (`TOO_FAR`, `LOCATION_INACCURATE`, `RATE_LIMITED`, `DAILY_LIMIT`, `REPORT_STALE`, `CONSENT_REQUIRED`, `OWN_REPORT`, `CONFLICT`) | Plain-language message and actionable next step appear for every code | Compose UI test |
| UX-13 | S2 | `BR22`, `AC-50` | Open `S2` when arrival > 15 min or occupancy > 7.5 min as Contributor | Inline `"Still true?"` prompt appears; confirm/dispute succeeds | Integration / UI test |
| UX-14 | S6, Global | `BR24`, `AC-52` | Switch locale between `en`, `fil`, and `ceb` | All UI labels switch with zero missing translations | Android Lint + UI test |
| UX-15 | Global | `AC-53`, `AC-54` | Inspect all screens in Light & Dark, `fontScale = 2.0f`, `360 dp` phone, and large screen with TalkBack | `>= 48.dp` targets, WCAG AA `4.5:1` contrast, no clipped text, meaningful TalkBack labels | Accessibility audit + Previews |
| UX-16 | Global | `AC-55` | Search codebase and navigation graph | Zero references to `/api/moderation/*` or `/api/admin/*` | Static code search test |

---

## Timed reporting usability protocol (`AC-47`, `BR25`)

**Goal:** Median time from tapping `+ Report` on `S2` to seeing `Sent` on `S3` is **15 seconds or
less** across at least **10 timed runs**.

**Protocol:**
1. Test first on `Design/UI/UX/wireframes/sentri-prototype.html` (pre-implementation baseline),
   then repeat on the real `silver-sentinel-android` build over throttled 3G or mobile data.
2. Start timer on tap of `+ Report`; stop timer when `Sent` confirmation appears.
3. Mix all three report types (Arrival, Occupancy, Fare) and include at least 2 runs using the
   manual stop-list fallback.

### Recording template

| Run # | Environment (Prototype / Android) | Report type | Bus type | GPS / Fallback | Duration (s) | Pass (`<= 15 s`) | Notes |
|---|---|---|---|---|---|---|---|
| 1 | | | | | | | |
| 2 | | | | | | | |
| 3 | | | | | | | |
| 4 | | | | | | | |
| 5 | | | | | | | |
| 6 | | | | | | | |
| 7 | | | | | | | |
| 8 | | | | | | | |
| 9 | | | | | | | |
| 10 | | | | | | | |

- **Median duration:** `___ s` (Pass requires `<= 15.0 s`)
