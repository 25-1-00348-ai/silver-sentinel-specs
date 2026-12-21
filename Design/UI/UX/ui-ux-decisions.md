# Sentri (Dasaka) UI/UX decisions & interaction specification

**Status:** proposed, 2026-12-13. Team review is open. Defines the interaction model, Jetpack
Compose component contract, screen state machines, and API error UX needed to implement
interactive screens in `silver-sentinel-android`.

**Dependencies:** `Analysis/business-logic-v1.1.md`, `Design/api/README.md`,
`Design/auth/google-sign-in.md` (D1–D6), `Design/UI/UX/design-system.md`, and
`Development/handoff/android-acceptance.md` (AC-10 to AC-56).

---

## Decisions (proposed)

| ID | Decision | Recommendation | Why |
|---|---|---|---|
| U1 | Top-level navigation shell | 3-tab bottom bar (`Routes`, `Saved`, `Account`) plus a contextual `+ Report` button on Route Detail (`S2`) | Flat hierarchy keeps browsing 1–2 taps deep on low-end phones and pre-fills route context on `S3` to meet the `<= 15 s` reporting target (`BR25`, `AC-47`) |
| U2 | Android touch target size | Minimum `48.dp × 48.dp` on all interactive controls (buttons, chips, icon buttons, list rows) | Matches Material 3 accessibility guidance and `AC-53` (web uses `44 px` in `design-system.md`) |
| U3 | Guest access & lazy sign-in gate | Launch directly into `S1` (Routes) without login. Trigger `S5` (Google Sign-In + Consent) only when a Guest taps `+ Report`, `★`, `Still true`/`Wrong`/`Flag`, or `Continue with Google` | Satisfies `SR2` (browse without login) and `BR15` / `AC-31` (block contributions until notice version `2026-11-30` is accepted) |
| U4 | Reporting form structure (`S3`) | Single-screen scrollable form with fixed buttons only (zero free-text fields); required `Bus type` placed immediately after `Route` | Enforces `SR4`, `BR25`, and `AC-40`; eliminates typing on moving buses and keeps median submit time `<= 15 s` |
| U5 | Live updates & offline presentation | Poll `GET /api/routes/{id}/live` every `45 s` (within `30–60 s`) only while `S2` is in `STARTED`/`RESUMED`; pause on `STOPPED`. Show pull-to-refresh and a `"Last updated <time>"` offline banner over cached data | Meets `BR20`, `BR23`, `AC-22`, and `AC-23` while conserving 3G bandwidth (`<= 100 KB` per key screen, `AC-24`) |
| U6 | Location check & manual fallback UX | Request location **once** when the rider taps `Send report` (and when a queued offline report is sent). Never show a live map or store/log coordinates. Only when permission is denied, GPS is off, or accuracy `> 50 m`, offer a 1-tap fallback to submit with the chosen stop (tagged `"Location not verified"`). If GPS succeeds and the server returns `TOO_FAR`, offer only **Retry location** or **Cancel** | Satisfies `BR1`–`BR4`, `AC-41`, and `AC-42` without allowing riders to bypass the 300 m proximity check |
| U7 | Status, confidence & stale fallback | Never rely on color alone. Pair every status badge (`Verified`, `Unconfirmed`, `Stale`) with text, bus type, confidence (`Low`/`Medium`/`High`), and relative age (`"Reported X min ago"`). Expired entries show `Stale` plus the baseline schedule or last known fare with its age | Meets `SR3`, `BR7`–`BR9`, `AC-20`, `AC-21`, and WCAG AA accessibility (`AC-53`) |
| U8 | Half-window `"Still true?"` prompt | In-app inline card on `S2` for signed-in Contributors when arrival age `> 15 min` (half of 30 min) or occupancy age `> 7.5 min` (half of 15 min). No push notifications | Matches `BR22`, `AC-50`, and MVP out-of-scope rules (no push notifications) |
| U9 | Restricted account visibility | On `S6` (and when blocked on `S3`), show a persistent banner for `SUSPENDED` (displaying `reason` and `appeal_email`) or `DELETION_PENDING`, while keeping read-only browsing accessible | Matches `BR16`, `D4`/`D6` in `google-sign-in.md`, and `AC-32` |
| U10 | Low-end phone & accessibility baseline | System fonts only (`FontFamily.Default`), WCAG AA `4.5:1` contrast in light & dark, layouts tested at `360 dp` width and `200%` font scale (`fontScale = 2.0f`) with wrapping chips/buttons and explicit TalkBack semantics | Satisfies Layer 5 low-bandwidth principles, `AC-53`, and `AC-54` |

---

## Interaction state machines

### 1. Report submission lifecycle (`S3` — `BR21`, `AC-43`–`AC-45`)

```
[Ready]
   │ tap "Send report" (client mints report uuid once)
   ├── offline? ──► [Waiting for signal]
   │                    ├── > 300 s elapsed ──────────────► [Discarded] ("Report expired after 5 min")
   │                    └── signal returns within 300 s ──┐
   │                                                      ▼
   └── online ──────────────────────────────────► single-shot location check (unless stop-list fallback chosen for unusable GPS)
                                                       ├── GPS off / denied / accuracy > 50 m ──► [Not sent: LOCATION_INACCURATE]
                                                       │                                          (actions: Retry location | Submit with stop list)
                                                       └── GPS ok or stop-list fallback ───────► [Sending] (POST /api/reports + queued_seconds)
                                                                                                     ├── opCode OK/SAVED/ALREADY_DONE ──► [Sent]
                                                                                                     ├── opCode TOO_FAR ────────────────► [Not sent: TOO_FAR]
                                                                                                     │                                    (actions: Retry location | Cancel)
                                                                                                     └── other error / timeout ─────────► [Not sent]
                                                                                                                                          (Retry reuses same uuid)
```

Rules:
1. **Never show `Sent` optimistically.** Transition to `Sent` only after the server accepts the
   request (`SAVED` or `ALREADY_DONE`, `AC-45`).
2. **Idempotent retries.** A retry after `Not sent` reuses the original client-generated `uuid` so
   the server stores at most one report (`AC-43`).
3. **5-minute offline cap and send-time proximity check.** Queued reports older than `300 s` are
   discarded locally and the rider is told clearly (`AC-44`). When signal returns within `300 s`,
   the proximity location check runs before sending.
4. **No bypassing `TOO_FAR`.** When a valid GPS fix is more than ~300 m from the route, offer only
   **Retry location** or **Cancel** — never the stop-list fallback.

### 2. Sign-in & privacy consent gate (`S5` — `BR15`, `AC-30`, `AC-31`, `AC-34`)

```
Guest taps write action (+ Report / ★ / Still true / Wrong / Flag)
   │
   ▼
[S5: Google Sign-In] ──► Credential Manager / Google ID token
   │                       │
   │                       ▼
   │               POST /api/auth/google {id_token}
   │               (store returned session token IN MEMORY ONLY — never disk)
   │
   ├── profile.privacy_notice_version != "2026-11-30" ──► [S5: Privacy Consent]
   │                                                          │ tap "Accept & Continue"
   │                                                          ▼
   │                                                      POST /api/me/consent
   │                                                          │
   └── profile.privacy_notice_version == "2026-11-30" ────────┴──► Resume intended action
```

Rules:
1. If `profile.status` is `suspended` or `deletion_pending`, allow `GET /api/me` to populate the
   restriction banner on `S6` (`AC-32`), and keep write actions disabled.
2. On cold app start or after the 12-hour token expiry (`D3`), request a fresh Google ID token
   silently without storing any token on disk (`D2`, `AC-34`).

---

## Jetpack Compose component contract

Target package in `silver-sentinel-android`: `com.dasaka.sentri.ui.components` (alongside existing
`com.dasaka.sentri.ui.theme.Theme.kt`).

| Component | Required inputs | Visual / interactive states | Accessibility & layout rules |
|---|---|---|---|
| `SentriTopBar` | `title`, optional `subtitle`, `onBack`, optional `actions` | Standard, Back, With Favorite + Report CTA | `56.dp` height; `48.dp` icon buttons; `contentDescription` on icons |
| `SentriBottomNav` | `currentTab`, `onSelectTab` | `Routes`, `Saved`, `Account` | `64.dp` height; active pill + bold text; never relies on color alone |
| `StatusBadge` | `status: LiveStatus` (`VERIFIED`, `UNCONFIRMED`, `STALE`, `LOCATION_UNVERIFIED`) | Uses `design-system.md` tokens only (brand fill vs. bordered surface) | Always renders visible text label; `semantics { contentDescription = ... }` |
| `RouteCard` | `code`, `name`, `subtitle`, `stopCount`, `liveSummary`, `onClick` | Default, Pressed, Offline cached | `12.dp` radius, `1.dp` border; stacks cleanly at `200%` font scale |
| `LiveReportCard` | `stopName`, `busType`, `value`, `status`, `confidence`, `ageText`, `showStillTruePrompt`, `onRespond` | Fresh, Half-window prompt, Stale fallback, Responded | One card or dedicated response row per individual report (never one row covering two reports); `48.dp` response buttons |
| `FixedChoiceGroup` | `options`, `selected`, `onSelect` | Single-select (`FlowRow` / stacked buttons) | Minimum `48.dp` button height; `semantics { selected = ... }` |
| `SendStatusBanner` | `state: SendState`, `message`, optional `onRetry`, optional `onCancel`, optional `onFallbackStopList` | `Ready`, `Sending`, `Sent`, `NotSent`, `WaitingForSignal`, `Discarded` | Placed above the fold near the top of `S3`; live region (`LiveRegionMode.Polite`) so TalkBack announces status updates |
| `OfflineCacheBanner` | `lastUpdatedText` | Visible only when offline with cached data | Uses `design-system.md` surface/border/text tokens; placed above scrollable list |
| `AccountStatusBanner` | `status`, `reason`, `appealEmail` | `Suspended`, `DeletionPending` | Selectable/tappable appeal email; visible at top of `S6` |
| `ScreenStateView` | `state: Loading \| Empty \| Error` + `onRetry` | Skeleton/spinner, Empty explanation, Error + `48.dp` Retry button | Used consistently across `S1`, `S2`, and `S4` (`AC-13`) |

---

## API `opCode` to UI feedback mapping (`AC-46`, `AC-51`)

Branch strictly on `feedback.opCode` (never parse `feedback.message`). Map every code to a
localized string resource in `localization-strings.md` plus a concrete next step:

| `opCode` | Trigger | User-facing message summary | UI next step |
|---|---|---|---|
| `TOO_FAR` | `POST /api/reports` | You appear more than ~300 m from this route's stops | Offer **Retry location** or **Cancel** only (no stop-list fallback) |
| `LOCATION_INACCURATE` | `POST /api/reports` | GPS accuracy is weaker than 50 m | Offer **Retry location** or **Submit with stop list** |
| `RATE_LIMITED` | `POST /api/reports` | One report per route and type is allowed every 5 minutes | Disable immediate retry; show wait guidance |
| `DAILY_LIMIT` | `POST /api/reports` | Daily limit of 30 reports reached | Inform rider they can report again tomorrow |
| `REPORT_STALE` | `POST /api/reports` or `/responses` | Queued report expired (> 5 min) or target entry is too old | Clear stale queue item; invite fresh report |
| `CONSENT_REQUIRED` | Any write route | Updated privacy notice must be accepted before contributing | Navigate directly to `S5` Consent screen |
| `OWN_REPORT` | `POST /api/reports/{id}/responses` | You cannot confirm or dispute your own report | Hide/disable confirm & dispute on own report with inline note |
| `CONFLICT` | Responses (`err_conflict_response`), favorites (`err_conflict_favorite`), or sign-in (`err_conflict_account`) | Context-specific: already responded to this report / already saved in favorites / email belongs to another Google account | Refresh entry/list or ask rider to switch Google account |
| `SUSPENDED` | Any write route | Account is suspended (shows `data.reason` & `data.appeal_email`) | Disable writes; show restriction banner and link to `S6` |
| `DELETION_PENDING` | Any write route | Account is scheduled for deletion | Disable writes; show deletion notice on `S6`; keep read-only browsing |
| `UNAUTHENTICATED` | Any authenticated route | Session expired (12 h lifetime) | Attempt silent Google re-auth; if needed, open `S5` |
| `UNAVAILABLE` | Any route | Service temporarily unreachable | Show retry button; show cached schedules if available |

---

## Open decisions inherited from `findings.md`

These remain open and are tracked in `Development/handoff/android-acceptance.md`:

| Finding | UI/UX impact | Fallback until decided |
|---|---|---|
| `F-14` (Routes for a stop) | Tapping a stop in `S1` search needs matching routes | Filter loaded corridor routes locally by route name/code and cached stop names |
| `F-15` (Respondable reports list) | Whether `S2` shows only the single current value or a list of recent reports | Show response buttons on the single current value card per stop/type |
| `F-16` (Holiday calendar) | Default selected chip on `S2` Schedules tab (`weekday` / `saturday` / `sunday_holiday`) | Default by local day of week; let rider switch manually to `Sun / Hol` |
| `F-25` (Baseline vs. crowd fare) | Which fare to highlight on `S2` Fares tab when both exist | Display baseline fare and, when a fresh verified crowd fare differs, show both labeled with their age |
