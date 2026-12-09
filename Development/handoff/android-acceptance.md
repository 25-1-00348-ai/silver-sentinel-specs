# Android milestones: acceptance criteria

**Status: proposed.** The approved procedures define the real milestones; these are a starting
point. This file does not authorize implementation.

A milestone passes only when every row passes and the evidence is recorded. "Test" means an
automated test in the repository.

## M0 — Foundation

| ID | Passes when | Check |
|---|---|---|
| AC-01 | A fresh clone runs `gradlew assembleDebug testDebugUnitTest lintDebug` with exit code 0 | Command output |
| AC-02 | `connectedDebugAndroidTest` passes on API 26 and API 36 | Test report |
| AC-03 | Application ID, app name and signing plan are decided in writing | Spec change |
| AC-04 | API base URL comes from build configuration; no secret is in the repository or APK | Review and APK scan |

## M1 — Guest browsing

Needs: F-04 (dummy route data for now).

| ID | Passes when | Check |
|---|---|---|
| AC-10 | A guest opens both directions and sees stops in rank order, schedules and fares | UI test |
| AC-11 | Search by route returns matches; search by stop follows the decision on F-14 | UI test |
| AC-12 | Lists with more than 50 items load every page | Unit test |
| AC-13 | Loading, empty, failure and retry states each appear | UI test |

## M2 — Live information and offline

| ID | Passes when | Check |
|---|---|---|
| AC-20 | Each entry shows age, Unconfirmed or Verified, and bus type | UI test |
| AC-21 | An expired entry shows Stale with the schedule or last fare and its age | UI test |
| AC-22 | Polling is every 30–60 s in the foreground and stops in the background | Unit test with a fake clock |
| AC-23 | Offline, cached routes, stops and schedules appear with "last updated" | Airplane-mode test |
| AC-24 | Each key screen transfers 100 KB of API payload or less; median load is under 3 s on throttled 3G | Network profiler |

## M3 — Sign-in, consent, account

Needs: F-02, F-03, F-11 and F-22.

| ID | Passes when | Check |
|---|---|---|
| AC-30 | Google Sign-In creates or finds one account per user | Integration test |
| AC-31 | Contribution is blocked until the current notice version is accepted | UI test |
| AC-32 | Suspended and deletion-pending states show their message; suspension shows reason and appeal email | UI test |
| AC-33 | Favorites survive offline edits and sync without duplicates | Integration test |
| AC-34 | No token or account data is written to storage (the token is kept in memory only) | Code review and test |
| AC-35 | A real Google account signs in on a phone and the account row appears | Manual record |

## M4 — Reporting

Needs: nothing further for F-01 (resolved 2026-12-08).

| ID | Passes when | Check |
|---|---|---|
| AC-40 | All three report types submit with a required bus type | Integration test |
| AC-41 | Location is read only at submit; coordinates are in no log, file or database | Test and log capture |
| AC-42 | Denied or poor location offers the stop list | UI test |
| AC-43 | A retry reuses the `uuid` and stores one report | Integration test |
| AC-44 | A report queued over 5 minutes is discarded and the rider is told | Unit test |
| AC-45 | Sending, Sent, Not sent and Waiting for signal each appear; Sent only after server acceptance | UI test |
| AC-46 | `TOO_FAR`, `LOCATION_INACCURATE`, `RATE_LIMITED`, `DAILY_LIMIT`, `REPORT_STALE`, `CONSENT_REQUIRED` each have a message and next step | UI test |
| AC-47 | Median time to submit is 15 s or less over at least 10 timed runs | Usability record |

## M5 — Responses and release readiness

Needs: F-05, F-15 decision.

| ID | Passes when | Check |
|---|---|---|
| AC-50 | "Still true?" appears past half the window and a response on a fresh entry succeeds | Integration test |
| AC-51 | `OWN_REPORT` and `CONFLICT` are handled | UI test |
| AC-52 | English and Filipino/Bisaya labels switch with no missing strings | Lint and UI test |
| AC-53 | Screen reader labels, 200% font size, 48 dp touch targets and WCAG AA contrast pass | Accessibility check |
| AC-54 | Small and large screens, and a physical device if available, pass | Test record |
| AC-55 | The app calls no `/api/moderation/*` or `/api/admin/*` route | Code search test |
| AC-56 | Privacy, Terms, Cookie and Data Deletion pages match the app's storage, SDKs and permissions | Review |

The 48 dp target is Android's Material guidance; the web design system uses 44 px.

## Decisions still open

| Decision | Blocks |
|---|---|
| ~~Sign-in specification~~ Decided 2026-12-09 in `Design/auth/google-sign-in.md`; the API route is built, the Android side is not | M3 |
| Application ID (the app name is Sentri) | M0 |
| Routes for a stop (F-14) | M1 |
| Fare shown when baseline and crowd differ (F-25) | M2 |
| Which reports riders can respond to (F-15) | M5 |

**Decided (2026-12-08, project user):** the Android UI uses Jetpack Compose; the app name is Sentri; Francois-Beltran builds sign-in and adds route data (dummy for now).

## Progress (2026-12-08)

The criteria above are still proposed. Evidence is in `silver-sentinel-android/docs/`.

| ID | State |
|---|---|
| AC-02 | Met: 21 instrumented tests passed on API 26 and API 36 emulators (2026-12-09) |
| AC-10 | Partly: stops, departures and fares pass with fake data; not seen with live data |
| AC-11 | Partly: search by route; search by stop waits for F-14 |
| AC-12 | Met by unit tests |
| AC-13 | Met by UI tests |
| AC-53 | Partly: labels, 48 dp height and 200% text tested; TalkBack and contrast not checked |
