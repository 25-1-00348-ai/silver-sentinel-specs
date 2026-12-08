# Traceability audit

**As of:** 2026-12-08. Requirements come from `Analysis/business-logic-v1.1.md`.

**Status:** *Built* = server behavior exists. *Partial* = part exists or a finding applies.
*Missing* = nothing exists. **No requirement has an Android implementation yet.**

**Short paths:** `s/` = `silver-sentinel-api/sentinel/`, `t/` = `silver-sentinel-api/tests/`,
`m1`/`m2`/`m3` = `Development/migration/v1.0.0`/`1`/`2.sql`, `web/` = `silver-sentinel-web/`.

**F-01 is resolved:** `m2` and `m3` are applied to the deployed database (2026-12-08).
API tests mock the database, so **none of them tests SQL**.

## System requirements

| ID | Requirement | Implementation | API and data contract | Existing tests | Status |
|---|---|---|---|---|---|
| SR1 | Google Sign-In | `s/auth.py` (stub) | Bearer token; `account` | `t/test_basics.py::test_bad_tokens_are_rejected` | Missing (F-02, F-03) |
| SR2 | Browse without sign-in | `s/catalog.py` | `GET /api/bus-types`, `routes`, `stops`, `routes/{id}/stops\|schedules\|fares` | `t/test_endpoints.py::test_guests_can_browse`, `t/test_basics.py::test_lists_are_paged` | Partial (F-04, F-14) |
| SR3 | Live values with age, confidence, status | `s/catalog.py::live`, `m2::ss_recompute` | `GET routes/{id}/live`; `current_value` | `t/test_basics.py::test_live_entries_carry_status_and_age` | Partial (F-05, F-24) |
| SR4 | Fixed-button reports with bus type | `s/reports.py`, `m2::ss_submit_report` | `POST /api/reports`; `report` | `t/test_writes.py::test_report_is_saved_without_coordinates`, `test_repeated_report_takes_effect_once` | Partial |
| SR5 | Confirm, dispute, flag | `s/responses.py`, `m2::ss_respond` | `POST reports/{id}/responses`; `report_response` | `t/test_writes.py::test_repeated_confirmation` | Partial (F-05, F-15) |
| SR6 | Favorites | `s/account.py`, `m3::ss_sync_push` | `me/favorites`, `sync/favorite`; `favorite` | `t/test_writes.py::test_replayed_favorite_takes_effect_once`, `test_removing_twice_is_already_done` | Built (needs SR1) |
| SR7 | Moderate and suspend | `s/moderation.py`, `m2::ss_moderate`, `ss_set_status` | `moderation/*`; `moderation_item`, `audit_log` | `t/test_endpoints.py::test_endpoint_access`, `t/test_writes.py::test_suspension_passes_the_action_uuid` | Partial (F-06, F-07, F-13) |
| SR8 | Manage data; analytics | `s/admin.py`, `s/registry.py`, `m2::ss_admin_write` | `admin/{resource}`, `admin/analytics`; `analytics_daily` | `t/test_writes.py::test_admin_*`, `t/test_sync.py::test_low_confidence_and_csv_analytics` | Partial (F-08, F-09, F-13) |
| SR9 | Delete own account and data | `s/account.py::request_deletion`, `m2::ss_retention` | `POST me/deletion` | `t/test_endpoints.py::test_endpoint_access` (access only) | Partial: purge untested |

## Behavior rules

| ID | Rule | Where enforced | Tests | Status |
|---|---|---|---|---|
| BR1 | Location accuracy 50 m or better | `s/reports.py::_check_location` | `test_location_and_queue_rules` | Built |
| BR2 | Within about 300 m of stop or route | same (stops only) | same | Partial |
| BR3 | Picked stop: unverified, weight 1 | `s/reports.py`, `m2` | `test_location_and_queue_rules` (flag only) | Built; weight untested |
| BR4 | Coordinates never stored or logged | `s/reports.py::parse_location`; no column in `m1` | `test_report_is_saved_without_coordinates` | Built |
| BR5 | 1 per route and type per 5 min; 30 per day | `m2::ss_submit_report` | `test_database_limits_reach_the_client` (mocked code only) | Built; SQL untested |
| BR6 | Server timestamps; drop if queued over 5 min | `s/reports.py`, `m2` | `test_location_and_queue_rules` | Built (F-19) |
| BR7 | Freshness 15 min, 30 min, 30 days | `s/catalog.py::FRESHNESS_S`, `m2` (two places) | `test_live_entries_carry_status_and_age` (occupancy) | Built |
| BR8 | Confidence Low, Medium, High by weighted riders | `m2::ss_recompute` | none | Untested |
| BR9 | Majority wins; tie shows latest as Low | `m2::ss_recompute` | none | Untested |
| BR10 | Fare current at Medium or by Administrator | `m2::ss_recompute`, `ss_confirm_fare` | none | Untested (F-25) |
| BR11 | Trust +1 after 5, cap 3; 0 on hidden | `m2::ss_respond`, `ss_moderate` | none | Partial (F-06) |
| BR12 | 3 hidden in 30 days suspends | `m2::ss_moderate` | none | Untested |
| BR13 | Queue: flagged, 2+ disputes, low trust | `m2::ss_enqueue`, `ss_respond` | none | Untested |
| BR14 | Staff actions audited | `m2::ss_audit`, `m3` | none for SQL | Untested |
| BR15 | Consent before contributing | `s/reports.py`, `s/responses.py` | `test_consent_is_required` | Partial (F-11) |
| BR16 | Suspended users see reason and appeal email | `s/auth.py::session` | `test_suspended_user_sees_reason_and_appeal_contact` | Built |
| BR17 | Retention: reports 90 days, audit 1 year, accounts 30 days | `m2::ss_retention`, `s/retention.py`, `vercel.json` cron | `test_cron_needs_its_secret` (secret only) | Untested |
| BR18 | Aggregates need 5+ reports | `s/admin.py::_filtered`, `s/registry.py` | `test_analytics_pull_keeps_the_threshold` | Built |
| BR19 | Reporter never shown to other riders | `s/registry.py` scopes, `s/catalog.py` | `test_staff_see_contributors_without_private_columns` | Built |
| BR20 | Poll every 30–60 s; pull to refresh | client | none | Missing (Android) |
| BR21 | Send states; 5-minute offline queue | client | none | Missing (Android) |
| BR22 | "Still true?" past half the window | client | none | Missing (Android) |
| BR23 | About 100 KB per screen; cached data labelled | client; paging in `s/paging.py` | `test_lists_are_paged` | Missing (Android) |
| BR24 | English with Filipino/Bisaya labels | client; `account.locale` | none | Missing |
| BR25 | Report in 15 s or less | client | none | Missing (Android) |

## Security behavior

| Control | Where | Tests |
|---|---|---|
| Role checked from the database on every request | `s/auth.py::session` | `test_roles_are_enforced`, `test_endpoint_access` |
| Web-only moderation and admin | `s/proxy.py`, `web/server/utils/proxy.ts` | `t/test_proxy.py`, `web/tests/proxy.test.ts` |
| Staff sync needs the web key | `s/sync.py::_role` | `test_staff_access_over_sync_needs_the_web_key` |
| Server stamps actor and owner | `s/sync.py::_clean`, `s/admin.py::write` | `test_push_stamps_the_owner_and_drops_unknown_columns` |
| Errors never return exception text | `s/http.py` | `test_exception_text_is_logged_not_returned` |
| CORS allow-list | `s/http.py` | `test_cors_allows_only_listed_origins` |
| Server key only; RLS with no policies | `supabase_client.py`, `m1` | `test_refused_key`; RLS has no test |
| Bounded requests; writes never retried | `supabase_client.py` | `t/test_supabase_client.py` |
| Policies match storage and tables | `web/shared/data-inventory.ts` | `web/tests/policy-guard.test.ts`, `pages.test.ts` (cannot catch F-18) |

## Coverage gaps to close first

1. Apply all migrations to a real PostgreSQL in CI (would have caught F-01).
2. SQL tests for BR5, BR8–BR14 and BR17.
3. Android tests for BR20–BR25.
