# Sentri (Dasaka) Android app framework (draft)

**Status:** draft, 2026-12-13. Starting UX structure and UI component blueprint for the Android app
(**Sentri**, Jetpack Compose + Material 3, API 26–36). Not yet checked against a Figma design.

**Related specs:**
- UI/UX index: `Design/UI/UX/README.md`
- Visual tokens: `Design/UI/UX/design-system.md`
- Interaction decisions & Compose components: `Design/UI/UX/ui-ux-decisions.md`
- Localization labels (`en`/`fil`/`ceb`): `Design/UI/UX/localization-strings.md`
- Figma-importable wireframes: `Design/UI/UX/wireframes/sentri-wireframes.svg`
- Interactive clickable prototype: `Design/UI/UX/wireframes/sentri-prototype.html`
- Business rules: `Analysis/business-logic-v1.1.md`
- API contract: `Design/api/README.md`
- Sign-in & consent: `Design/auth/google-sign-in.md`
- Acceptance criteria: `Development/handoff/android-acceptance.md`

**Scope:** Commuter and Contributor flows for the Ormoc–Baybay corridor (both directions).
Moderation and Admin screens are web-only and must not appear in the Android app (AC-55).

---


## 1. Android UI foundations (from `design-system.md`)

All screens inherit color, typography, spacing, and shape values from `design-system.md`, mapped
to Material 3 theme tokens:

| Token group | Design system rule | Android / Compose mapping |
|---|---|---|
| Colors | Light & dark tokens (`--color-bg`, `--color-surface`, `--color-brand`, etc.) | `lightColorScheme` / `darkColorScheme` following `isSystemInDarkTheme()` |
| Typography | System UI sans & mono; 14–32 px scale | `FontFamily.Default` / `FontFamily.Monospace`; `sp` scale tested up to 200% font size (AC-53) |
| Spacing | 4 px base (`4, 8, 12, 16, 24, 32, 48`) | `4.dp` base (`4.dp` through `48.dp`) |
| Shape | `6 px` buttons, `12 px` cards/dialogs, `1 px` borders | `RoundedCornerShape(6.dp)` / `RoundedCornerShape(12.dp)`, `1.dp` hairline borders |
| Touch targets | Web uses `44 px` | **Minimum `48.dp` height/width** on all interactive controls (Material guidance, AC-53) |
| Accessibility | WCAG AA (4.5:1) contrast | Verified contrast pairs + explicit `contentDescription` / semantics for TalkBack |
| Bandwidth | Low-end phone, 3G friendly | <= 100 KB API payload per key screen; < 3 s median load; no web-font downloads |

---

## 2. Information architecture & navigation

Keep navigation shallow so a rider can check a bus or submit a report in a few taps.

```
Bottom Navigation (3 tabs)
├── 1. Routes (Home — Guest & Signed-in)
│     ├── Search bar (route name/code; stop search pending F-14)
│     └── Route Detail (Ormoc -> Baybay / Baybay -> Ormoc)
│           ├── Tab: Live & Stops (polls every 30–60 s in foreground)
│           │     └── Inline responses: Still true / Wrong / Flag
│           ├── Tab: Schedules (Weekday / Saturday / Sunday & Holiday)
│           ├── Tab: Fares (per bus type: Regular & Discounted)
│           └── Action: Submit Report (modal sheet or dedicated screen)
│                 └── Gate: Sign-In + Privacy Consent (if not yet signed in / consented)
│
├── 2. Saved (Favorites — Signed-in; Guests see sign-in prompt)
│     └── Favorite routes & stops -> opens Route Detail
│
└── 3. Account (Profile, Language, Theme & Status)
      ├── Guest state: Sign in with Google button + app info
      ├── Signed-in state: Display name, account status banners (Suspended / Deletion pending)
      ├── Language switcher: English / Filipino / Bisaya (labels only)
      ├── Theme switcher: System (default) / Light / Dark
      ├── Legal links: Privacy Policy, Terms, Cookies, Data Deletion
      └── Account deletion flow
```

> **Note:** The Android MVP may surface **About** either inside **Account** or as an optional 4th bottom tab (`Home`, `Saved`, `Account`, `About`) while keeping the core 3-tab commuter mental model intact.

---

## 3. Core screens & layout skeletons

### S1. Routes & Search (Home)
- **Access:** Guest and Signed-in.
- **API:** `GET /api/routes?q=`, `GET /api/bus-types` (paginated via `next_cursor`).
- **Layout:**
  1. Top bar: App title (`Sentri`) + subtle offline indicator chip when showing cached data.
  2. Search field: Filter routes by name or stop (stop-to-route linking pending `F-14`).
  3. Route cards: Direction label (e.g., *Ormoc to Baybay*, *Baybay to Ormoc*), route code, and quick tap into Route Detail.
  4. Offline footer/banner (when offline): `"Last updated <time>"` over cached routes.
- **States:** Loading skeleton, Content, Empty search result, Error with Retry button, Offline cached.

### S2. Route Detail (Live, Stops, Schedules, Fares)
- **Access:** Guest (read-only) and Signed-in (can favorite, report, and respond).
- **API:**
  - `GET /api/routes/{route}/stops`
  - `GET /api/routes/{route}/live` (fetched on open, pull-to-refresh, and polled every 30–60 s while in foreground; stops in background — AC-22)
  - `GET /api/routes/{route}/schedules?day_type=`
  - `GET /api/routes/{route}/fares`
  - `POST /api/reports/{report}/responses`
- **Layout:**
  1. **Header:** Route title, direction subtitle, Favorite icon button (`48.dp`), and primary **Report** CTA (pre-fills this route).
  2. **Segmented tabs:** `Live` | `Schedules` | `Fares`.
  3. **Live tab (default):**
     - Ordered stop list (`rank` order).
     - Each reported value (Arrival or Occupancy) has its own live card (or dedicated response row) so responses always target one report unambiguously:
       - Report value (Arrival status or Occupancy level)
       - **Bus type** label (e.g., `Ordinary`, `Air-conditioned`)
       - **Status badge:** `Unconfirmed` (Low confidence) or `Verified` (Medium/High confidence), or `Stale` (expired)
       - **Age:** e.g., `"Reported 3 min ago"`
       - **Stale / empty fallback:** Shows `Stale` label + baseline schedule or last known fare with its age (AC-21).
       - **Update prompt (Signed-in active Contributors only):** When an arrival or occupancy entry is past half its freshness window (7.5 min occupancy / 15 min arrival), show inline `"Still true?"` prompt with `Still true` and `Wrong` buttons (AC-50).
       - **Response row (Signed-in active Contributors only; hidden/disabled when suspended or deletion pending):** `Still true` (`confirm`), `Wrong` (`dispute`), and secondary `Flag` (`flag`).
  4. **Schedules tab:** Day-type chips (`Weekday`, `Saturday`, `Sunday / Holiday`) + stop-ordered departure times grouped or tagged by bus type.
  5. **Fares tab:** Bus-type filter/groups showing Origin → Destination with both **Regular** and **Discounted** (student/senior/PWD) amounts.
- **States:** Loading, Content, Pull-to-refresh, Stale fallback, Offline cached (`"Last updated ..."`), Error + Retry.

### S3. Submit Report (target: <= 15 seconds)
- **Access:** Signed-in Contributor with accepted privacy consent (AC-31).
- **API:** `POST /api/reports` (client-generated `uuid`; reused on retry — AC-43).
- **Layout (no free-text inputs; fixed buttons only):**
  1. **Send-status banner (above the fold near the top of the screen):** Surfaces `Sending`, `Sent`, `Not sent`, `Waiting for signal`, or `Discarded` immediately without scrolling.
  2. **Route:** Pre-selected from Route Detail (changeable via selector).
  3. **Bus type (required, immediately after Route):** Single-select chip group (e.g., `Ordinary`, `Air-conditioned`).
  4. **Report type:** 3-way segmented control — `Arrival` | `Occupancy` | `Fare`.
  5. **Type-specific inputs:**
     - **Arrival:** Stop picker + fixed buttons: `Arrived now`, `Delayed`, `Not coming`.
     - **Occupancy:** Stop picker + fixed buttons: `Seats available`, `Standing room only`, `Full`.
     - **Fare:** Origin stop picker, Destination stop picker, Fare class toggle (`Regular` / `Discounted`), fixed fare amount choices / steppers.
  6. **Location check (on Submit tap and when a queued offline report is sent):**
     - Reads phone location once at send time (never tracked continuously, never logged or saved — AC-41).
     - Only if GPS is denied, off, or accuracy > 50 m: prompts rider to retry or pick their stop from the list (submitted without coordinates, tagged `"Location not verified"` — AC-42).
     - If GPS succeeds and the server returns `TOO_FAR`: offers only **Retry location** or **Cancel** (never the stop-list fallback).
  7. **Primary Submit button (`48.dp`):** Full-width brand button.
- **Send states (AC-45):**
  - `Sending` — spinner / disabled submit.
  - `Sent` — shown **only** after server returns `SAVED` / `ALREADY_DONE`.
  - `Not sent` — actionable error message + **Retry** button (reuses same `uuid`).
  - `Waiting for signal` — offline queue status; when signal returns within 5 minutes, runs the single-shot proximity check before sending; otherwise discarded with a clear notice to the rider (AC-44).

### S4. Saved (Favorites)
- **Access:** Signed-in (Guests see a simple card explaining that sign-in lets them save routes and stops).
- **API:** `GET /api/me/favorites`, `POST /api/me/favorites`, `DELETE /api/me/favorites/{uuid}`.
- **Layout:** Pinned favorite routes and stops with 1-tap navigation to Route Detail and remove action. Supports offline edits that sync without duplicates (AC-33).

### S5. Sign-In & Privacy Consent Gate
- **Access:** Guest upgrading to Contributor.
- **API:** `POST /api/auth/google`, `POST /api/me/consent`.
- **Flow:**
  1. **Google Sign-In:** Requests Google ID token → exchanges for API session token (kept **in memory only**, never written to disk — AC-34).
  2. **Consent screen (first sign-in or updated notice version):** Plain-language summary of what is collected (no continuous location tracking, no public reporter identity, 90-day raw report retention) + link to full Privacy Policy + **Accept & Continue** button sending `privacy_notice_version` (`2026-11-30`).
  3. Blocking rule: Cannot submit reports or responses until consent is accepted (AC-31).

### S6. Account & Settings
- **Access:** Guest (limited) and Signed-in.
- **API:** `GET /api/me`, `PATCH /api/me`, `POST /api/me/deletion`.
- **Layout:**
  1. **Account status banner (when applicable, AC-32):**
     - `SUSPENDED`: Clearly displays suspension `reason` and `appeal_email`.
     - `DELETION_PENDING`: Displays pending deletion notice (account deleted within 30 days).
  2. **Profile section:** Display name (or Sign in with Google button for Guests).
  3. **Language selector:** `English` (`en`) | `Filipino` (`fil`) | `Bisaya` (`ceb`) — switches UI labels immediately with no missing strings (AC-52).
  4. **About & Legal:** Links to Privacy Policy, Terms of Use, Cookie Notice, and Data Deletion info.
  5. **Danger zone (Signed-in):** `Delete my account` with confirmation dialog.

---

## 4. Shared UI components to add to the design system

These cover the items listed under *"Not covered yet"* in `Design/UI/UX/design-system.md`:

| Component | Variants / States | Notes |
|---|---|---|
| **Status badge** | `Unconfirmed`, `Verified`, `Stale`, `Location not verified` | Must not rely on color alone (include text label + optional icon for accessibility) |
| **Confidence indicator** | `Low (1)`, `Medium (2)`, `High (3+)` | Paired with status badge and `"Reported X min ago"` timestamp |
| **Choice chips / fixed buttons** | Selected, Unselected, Disabled | Minimum `48.dp` height; wraps cleanly on narrow screens and at 200% font scale |
| **Send-status banner** | `Sending`, `Sent`, `Not sent`, `Waiting for signal`, `Discarded (>5 min)` | Never shows `Sent` optimistically before server confirmation |
| **State views** | Loading, Empty, Offline cached, Error + Retry | Consistent across S1, S2, and S4 (AC-13) |
| **Inline update prompt** | `"Still true?"` + `Still true` / `Wrong` | Shown in-app only when entry age > 50% of freshness window |

### Error feedback mapping (AC-46, AC-51)

Every API `opCode` maps to plain-language guidance and a clear next step:

| `opCode` | Rider-facing meaning & next step |
|---|---|
| `TOO_FAR` | You appear more than ~300 m from this route's stops. Move closer to retry, or cancel (no stop-list bypass). |
| `LOCATION_INACCURATE` | GPS accuracy is weak (> 50 m). Retry location or pick your stop from the list. |
| `RATE_LIMITED` | You already submitted this report type for this route in the last 5 minutes. Try again shortly. |
| `DAILY_LIMIT` | You reached today's 30-report limit. You can report again tomorrow. |
| `REPORT_STALE` | Queued report expired (> 5 min) or target report is too old to confirm. Submit a fresh report instead. |
| `CONSENT_REQUIRED` | Accept the updated privacy notice to continue contributing. Opens Consent screen. |
| `OWN_REPORT` | You cannot confirm or dispute your own report. |
| `CONFLICT` | Context-specific: already responded to this report (`responses`), already saved (`favorites`), or email belongs to another Google account (`sign-in`). |
| `SUSPENDED` | Account is suspended (shows `reason` and `appeal_email`); write actions remain disabled. |
| `DELETION_PENDING` | Account is scheduled for deletion within 30 days; write actions remain disabled. |
| `UNAUTHENTICATED` | Session expired; attempt silent Google sign-in or prompt the rider to sign in again. |
| `UNAVAILABLE` | Service temporarily unreachable; retry or view cached schedules offline. |

---

## 5. Requirement & milestone traceability

| Screen | System Req | Behavior Rules | Acceptance IDs | Milestone |
|---|---|---|---|---|
| **S1 — Routes & Search** | `SR2` | `BR23` | `AC-10`, `AC-11`, `AC-12`, `AC-13`, `AC-23`, `AC-24` | M1, M2 |
| **S2 — Route Detail** | `SR2`, `SR3`, `SR5` | `BR7`–`BR10`, `BR19`, `BR20`, `BR22`, `BR23` | `AC-10`, `AC-13`, `AC-20`–`AC-24`, `AC-50`, `AC-51` | M1, M2, M5 |
| **S3 — Submit Report** | `SR4` | `BR1`–`BR6`, `BR15`, `BR21`, `BR25` | `AC-31`, `AC-40`–`AC-47` | M4 |
| **S4 — Saved Favorites** | `SR6` | `BR23` | `AC-13`, `AC-33` | M3 |
| **S5 — Sign-In & Consent** | `SR1` | `BR15` | `AC-30`, `AC-31`, `AC-34`, `AC-35`, `AC-56` | M3 |
| **S6 — Account & Settings** | `SR1`, `SR9` | `BR16`, `BR17`, `BR24` | `AC-32`, `AC-52`, `AC-56` | M3, M5 |
| **Global (all screens)** | — | `BR24` | `AC-52`, `AC-53`, `AC-54`, `AC-55` | M1–M5 |

---

## 6. Open UX/UI decisions to resolve with the team

1. **Stop-to-route search (`F-14`):** How tapping a searched stop navigates to matching routes once the API supports routes-for-stop.
2. **Baseline vs. crowd fare display (`F-25`):** Whether to show both baseline and fresh crowd fare side-by-side or only the overriding value when they differ.
3. **Respondable reports (`F-15`):** Whether riders respond only to the single current value per stop/type or also view a short list of recent reports.
4. **Holiday schedule detection (`F-16`):** Whether the Schedules tab defaults to `Weekday`/`Saturday`/`Sunday & Holiday` based on device date only (manual toggle for holidays).
5. **Regional phrasing review (`BR24` / `AC-52`):** Native-speaker check of the draft Filipino and Bisaya labels in `Design/UI/UX/localization-strings.md` before M5.
