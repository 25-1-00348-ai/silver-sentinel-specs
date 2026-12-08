# Dasaka handoff: specifications

**Audience:** the team and AI agents starting the Android milestones.
**As of:** 2026-12-08. These are planning records. The code wins when they disagree.

## Baseline

| Repository | State audited | Handoff |
|---|---|---|
| `silver-sentinel-specs` | `main` `8cd1853`, plus untracked `Development/development-prompt.md` | this file |
| `silver-sentinel-api` | `main` `e869333` | `silver-sentinel-api/HANDOFF.md` |
| `silver-sentinel-web` | `main` `3755fac` | `silver-sentinel-web/HANDOFF.md` |
| `silver-sentinel-android` | `fix/core-ktx-compile-sdk` at `822548e`, app code uncommitted | `silver-sentinel-android/HANDOFF.md` |

## Read in this order

1. [findings.md](findings.md): defects, drift, gaps and risks. Start with the blockers.
2. [traceability.md](traceability.md): each requirement, where it lives and what tests it.
3. [android-acceptance.md](android-acceptance.md): proposed milestones and pass conditions.

## What the specs repository holds

| Path | Content | State |
|---|---|---|
| `Analysis/business-logic-v1.1.md` | Behavior | Current requirement baseline |
| `Design/api/README.md` | API reference | Mostly matches the code (see F-24) |
| `Design/UI/UX/design-system.md` | Tokens | Draft; web and Android theme follow its colors |
| `Development/migration/v1.0.0`–`v1.0.2.sql` | Schema | All applied to `silver-sentinel-db` on or before 2026-12-08 (F-01 resolved) |
| `db-design-choices.md` | Identity, soft delete, sync | Current |
| `Deployment/git-guidelines.md` | Commits, branches, tags | Still has template placeholders (F-27) |
| `Development/skills/` | Engineering notes | Largely pre-code (F-26) |
| `Planning/`, `Testing/`, `Maintenance/` | Empty | |

## How this was checked

| Check | Result |
|---|---|
| API `pytest` on Python 3.12 and 3.14, clean copy of `HEAD` | 209 passed on each. The database is mocked |
| Web `yarn test`, `yarn typecheck`, clean copy of `HEAD` | 57 passed; typecheck passed |
| Android `assembleDebug`, `testDebugUnitTest`, `compileDebugAndroidTestKotlin`, `lintDebug` | Passed; 1 unit test |
| Android instrumented tests | **Not run**: no device or emulator |
| Migrations on in-memory PostgreSQL 17.5 (PGlite) | v1.0.1 fails as committed. With a two-parenthesis fix in a scratch copy, all three apply twice |
| `GET /api/health`, `/api/routes` on the deployed API and through the web proxy | OK; lists are empty |
| Deployed database `silver-sentinel-db`, read-only queries | At audit time only v1.0.0 was applied. Rechecked later on 2026-12-08: v1.0.1 and v1.0.2 are applied. RLS on, no policies; no routes |

## Decisions (2026-12-08)

| Topic | Decision |
|---|---|
| App name | Sentri |
| Sign-in | Francois-Beltran builds it |
| Route data | Francois-Beltran adds it; dummy data for now |

## Rules for the next person

- v1.0.1 and v1.0.2 are applied; change the schema only with new forward migrations.
- Change an API route, payload or code together with `Design/api/README.md`, the web proxy
  allow-list and the Android client.
- Schema changes are new forward migrations once a script has been applied anywhere.
- Never list an AI agent as author or co-author (git guidelines).
