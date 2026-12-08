# Findings register

**As of:** 2026-12-08. Baseline commits are in [README.md](README.md).

**Evidence:** *Reproduced* = observed by running it. *Code* = read in source. *Inferred* = follows
from the code or tool behavior but was not observed.

**Severity:** *Blocker* stops a milestone. *High* breaks a stated requirement. *Medium* causes
wrong or confusing behavior. *Low* is drift or hygiene.

## Blockers

| ID | Finding | Evidence | Effect and next step |
|---|---|---|---|
| F-01 | **Resolved 2026-12-08.** `v1.0.1.sql` failed to apply: in `ss_respond`, an `IF` condition held a `CASE ... THEN` without parentheses | Reproduced on PostgreSQL 17.5 before the fix. Read-only query of `silver-sentinel-db` after it: v1.0.1 and v1.0.2 recorded (2026-12-08 07:20 UTC), `ss_` functions and `server_updated_at` columns present | The `CASE` is now in parentheses. Both scripts are applied, so do not edit them again; use new forward migrations |
| F-02 | No sign-in. Tokens are a stub, no route issues them | Code: `sentinel/auth.py` | No real user can use any signed-in feature. Specify Google Sign-In. Owner: Francois-Beltran |
| F-03 | Nothing creates an `account` row | Code: no insert in the API or migrations | Sign-in needs account creation as well as tokens |
| F-04 | No transit data deployed | Reproduced: `routes`, `stops`, `bus-types` return empty lists; `route` still has no rows after the migrations | Clients cannot be tested end to end. Francois-Beltran will add dummy route data for now (decided 2026-12-08) |

## Defects

| ID | Sev | Finding | Evidence | Next step |
|---|---|---|---|---|
| F-05 | High | A confirmation keeps a value fresh while `report_uuid` still points at the old report. The next "Still true" returns `REPORT_STALE` | Reproduced (patched copy) | Judge staleness by the value's expiry, or point to a respondable report |
| F-06 | High | After one hidden report, trust stays 0 for an active contributor. `reinstate` returns `ALREADY_DONE` and trust cannot be earned back at 0 | Reproduced (patched copy) | Decide the recovery rule; the specs do not give one |
| F-07 | High | Moderators cannot flag from the web: the proxy does not allow `POST /api/reports/{id}/responses`, yet the API reference says to flag, then decide | Code: `server/utils/proxy.ts` | Add a moderator removal route, or allow the response route |
| F-08 | Medium | `confirmation_rate` and `hidden_report_rate` are frozen at the first daily run; later confirmations and hides are ignored | Reproduced (patched copy) | Update on conflict, or aggregate after responses close |
| F-09 | Medium | `fresh_route_share` is never stored; only the current value is returned | Reproduced (patched copy) and code | Required analytics history is missing |

## Missing endpoints and capabilities

| ID | Sev | Missing | Effect |
|---|---|---|---|
| F-10 | High | Sign-in, token issue and refresh, account creation | See F-02, F-03 |
| F-11 | High | Current privacy notice version | The app cannot know what to send to `POST /api/me/consent`, which accepts any string |
| F-12 | High | Role assignment | Moderators and admins can only be made by editing the database |
| F-13 | High | Web screens for browsing, live info, moderation and administration | The web app is policy pages and an API proxy. Features 1, 2, 6, 7 have no UI |
| F-14 | Medium | Routes for a stop | Searching by stop cannot lead to a route without checking each route |
| F-15 | Medium | A list of recent reports for riders | Only the report behind a current value can be confirmed or flagged |
| F-16 | Medium | Holiday calendar | The client cannot tell when `sunday_holiday` applies |
| F-17 | Low | Anything that reads `app_setting` | Settings can be edited but change nothing |

## Security and privacy

| ID | Sev | Finding | Evidence | Next step |
|---|---|---|---|---|
| F-18 | High | Published policies call the database "planned", and speak of the server in the future tense, while the website's `/api/health` reports a live database | Reproduced and code: `shared/data-inventory.ts`, `app/pages/privacy.vue` | Review all four pages (web `AGENTS.md` requires it) |
| F-19 | Medium | Location and `queued_seconds` come from the client and can be falsified | Code | Accept and record the risk, or add checks |
| F-20 | Medium | Only report submission is rate limited; responses and reads are not | Code | Decide limits before launch |
| F-21 | Medium | Stub tokens last 12 hours and cannot be revoked individually. Suspension and deletion are re-checked on every request | Code | Cover in the sign-in specification |
| F-22 | Medium | Android `allowBackup="true"` with empty backup rules | Code | Exclude tokens and the database before storing either |
| F-23 | Low | `/api/health` only reads `schema_version`, so it passes without v1.0.1 or v1.0.2. The API notes document this | Code | Check the expected versions, so a failed migration like F-01 is visible |

## Contract and documentation drift

| ID | Sev | Finding |
|---|---|---|
| F-24 | Medium | `Design/api/README.md` lists live fields as `values`. The code returns `stop_uuid`, `bus_type_uuid`, `arrival_status`, `occupancy_level`, `fare_origin_stop_uuid`, `fare_destination_stop_uuid`, `fare_regular_amount`, `fare_discounted_amount` (`sentinel/catalog.py`). It also says no client uses the API, though the web proxy forwards to it |
| F-25 | Medium | "An Administrator value always overrides", but `baseline_fare` rows and an admin-confirmed `current_value` are separate. Which fare a client shows when a fresh crowd value differs from the baseline is not specified |
| F-26 | Medium | Skills documents dated 2026-11-12 say no code exists; `08_API` lists routes that were never built; `09` says Android has no `.gitignore` |
| F-27 | Low | Git guidelines still say `code-name`, `code-name-app` and `*CN` tag prefixes; skills record `silver-sentinel`, `silver-sentinel-android` and `*SS` |
| F-28 | Low | `development-prompt.md` points to `planning/business-logic.md`; the file is `Analysis/business-logic-v1.1.md`. Root `CLAUDE.md` points to `*-specs/skills/` and `*-specs/git-guidelines.md`. No access-rules document was found |
| F-29 | Low | Root `CLAUDE.md` and `handoff.md` are outside any repository |
| F-35 | Low | API `CLAUDE.md` says clients build the analytics CSV; `sentinel/admin.py` returns CSV for `format=csv`, as the API reference says |

## Schema notes

- RLS is on for every table (reproduced), with no policies: only the server key has access.
- No foreign key constraints, by design. Admin writes do not check that parents exist, so orphans
  are possible (code).
- `report_response`, `favorite`, `moderation_item` and `current_value` have no stated retention
  period.
- Proximity is measured to stops, not the road between them. A rider more than about 300 m from
  every stop gets `TOO_FAR`, although the requirement says "stop or route".

## Environment variables

Names only. Whether each is set in Vercel was not checked.

| Name | Used by | In `.env.example` | Documented |
|---|---|---|---|
| `SUPABASE_URL`, `SUPABASE_KEY` | API | Yes | Yes |
| `SESSION_SECRET`, `CRON_SECRET`, `APPEAL_EMAIL`, `ALLOWED_ORIGINS`, `LOG_LEVEL` | API | Yes | Yes |
| `SILVER_SENTINEL_WEB_PROXY_KEY`, `SILVER_SENTINEL_API_PROXY_KEY` | API, web | Yes | Yes, outside the API's variable table |
| `SILVER_SENTINEL_API_BASE` | Web | Yes | Yes |
| `VERCEL_ENV` | API, web | No (set by Vercel) | **Partly**: the API notes mention it; the web notes do not say it decides whether the proxy fails closed |
| Android API base URL | Android | n/a | **Not defined** |
| `JAVA_HOME`, `sdk.dir` in `local.properties` | Android build | n/a | **Not documented** |

Inferred: the web reads its three variables in `nuxt.config.ts` at build time, so changing one in
Vercel likely needs a redeploy.

## Process and delivery risks

| ID | Sev | Risk |
|---|---|---|
| F-30 | Low | The Android app is committed on `feature/project-foundation` (2026-12-08) but not yet merged into `main` |
| F-31 | High | No test runs the SQL and no CI exists, which is how F-01 reached `main` |
| F-32 | Medium | Only `main` exists; the `beta` and `release` gates cannot be followed yet |
| F-33 | Low | `gradle-daemon-jvm.properties` requests JDK 25 with download links and no vendor; another machine may get a JDK other than Oracle's |
| F-34 | Low | No release signing configuration. The app name is **Sentri** (decided 2026-12-08); `applicationId` `com.dasaka.sentri` is unconfirmed |
