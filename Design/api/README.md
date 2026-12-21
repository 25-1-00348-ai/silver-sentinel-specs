# Dasaka API reference

For developers of the web and Android clients. Describes `silver-sentinel-api` with schema
v1.0.0 plus migrations v1.0.1 and v1.0.2. The Android app uses the guest routes for bus types,
routes, route stops, schedules and fares. It follows `next_cursor`, keeps a repeated `uuid` once,
and treats a repeated cursor or a `null` required field as an unreadable reply.

## Basics

- Every response is `{"data": ..., "feedback": {"opCode": "...", "message": "..."}}`. Branch on
  `opCode`; `message` is plain text for people. The only exception is the empty CORS preflight.
- Request bodies are JSON (admin batches also accept CSV). Maximum body 256 KB.
- Records are identified by `uuid`. Clients mint uuids. Server ids are never sent or returned.
- Times are ISO-8601 with a zone.
- Every request is bounded to stay under 10 seconds.

## Authentication and access

`Authorization: Bearer <token>`. Tokens come from `POST /api/auth/google` (below). The whole
design is in `Design/auth/google-sign-in.md`. A token lasts 12 hours and has no refresh: the
client signs in with Google again. Developers can also mint one with
`python -m sentinel.auth <account_uuid>`.

| Short | Meaning |
|---|---|
| Guest | no token |
| C | any signed-in account (contributor and above) |
| M | moderator, admin, system_admin |
| A | admin, system_admin |
| S | system_admin |

The role and status are read from the database on every request. Suspended accounts
(`SUSPENDED`, with `data.reason` and `data.appeal_email`) and accounts awaiting deletion
(`DELETION_PENDING`) are refused everywhere except `GET /api/me` and `POST /api/me/deletion`.

**Web-only access.** `/api/moderation/*`, `/api/admin/*`, and staff-level sync need the
`X-Silver-Sentinel-Web-Proxy-Key` header, which only the web app's server proxy adds. Without
it: `WEB_ONLY` (403, not a sign-in failure).

## Lists

`?limit=` 1 to 100 (default 50) and `?cursor=` (the previous `next_cursor`; `null` means done).
Lists return `{"items": [...], "next_cursor": ...}`. Treat cursors as opaque.

## Browsing (Guest)

| Route | Query | Item fields |
|---|---|---|
| `GET /api/health` | | `status`, `database` (not a list) |
| `GET /api/bus-types` | | uuid, name |
| `GET /api/routes` | `q` | uuid, code, name, origin_name, destination_name |
| `GET /api/stops` | `q` | uuid, name, latitude, longitude |
| `GET /api/routes/{route}/stops` | | uuid, name, latitude, longitude, rank |
| `GET /api/routes/{route}/schedules` | `day_type` = weekday, saturday, sunday_holiday | uuid, stop_uuid, bus_type_uuid, day_type, departure_time, updated_at |
| `GET /api/routes/{route}/fares` | | uuid, bus_type_uuid, origin_stop_uuid, destination_stop_uuid, regular_amount, discounted_amount, updated_at |
| `GET /api/routes/{route}/live` | `stop_uuid` | uuid, type, values, confidence, `status` (Unconfirmed/Verified), source, report_uuid, last_reported_at, age_seconds, freshness_seconds, stale |

Money is a string with two decimals here. For a stale or absent live entry, show the schedule
or fare lists as the fallback.

## Sign-in (Guest)

### `POST /api/auth/google`

Body `{"id_token": "<Google ID token>"}`. The token must be issued for a client id in the API's
`GOOGLE_CLIENT_ID`, by Google, not yet expired (Google tokens last one hour), for a verified email.

| Result | `opCode` | `data` |
|---|---|---|
| Signed in; the account was found or created | `OK` | `token`, `expires_at`, `new_account`, `profile` (same fields as `GET /api/me`) |
| `id_token` missing, empty, not text or over 4096 characters | `INVALID_INPUT` | `field` |
| Token invalid, expired, too old, wrong audience or unverified email | `UNAUTHENTICATED` | |
| Google's keys unreachable, or the API has no `GOOGLE_CLIENT_ID` or `SESSION_SECRET` | `UNAVAILABLE` | |
| The email belongs to a different Google account | `CONFLICT` | |

A suspended account or one awaiting deletion still receives a token, so the client can read
`GET /api/me` and show the reason. The reply never includes the Google id or the email.

## Account (C)

| Route | Body | Result |
|---|---|---|
| `GET /api/me` | | profile |
| `PATCH /api/me` | `{locale: en\|fil\|ceb}` | `SAVED`, `ALREADY_DONE` |
| `POST /api/me/consent` | `{privacy_notice_version}` | `SAVED`, `ALREADY_DONE` |
| `POST /api/me/deletion` | | `SAVED`, `ALREADY_DONE` |
| `GET /api/me/favorites` | | list: uuid, target_type, route_uuid, stop_uuid |
| `POST /api/me/favorites` | `{uuid, target_type: route\|stop, target_uuid}` | `SAVED`, `ALREADY_DONE`, `NOT_FOUND`, `CONFLICT` |
| `DELETE /api/me/favorites/{uuid}` | | `SAVED`, `ALREADY_DONE` |

## Contributing (C, consent required)

### `POST /api/reports`

```json
{"uuid": "...", "type": "arrival|occupancy|fare", "route_uuid": "...", "stop_uuid": "...",
 "bus_type_uuid": "...",
 "arrival_status": "arrived_now|delayed|not_coming",
 "occupancy_level": "seats_available|standing_room_only|full",
 "fare_origin_stop_uuid": "...", "fare_destination_stop_uuid": "...",
 "fare_amount": "25.00", "fare_class": "regular|discounted",
 "location": {"latitude": 0, "longitude": 0, "accuracy_m": 10},
 "queued_seconds": 0}
```

Send only the value fields for the type. `stop_uuid` is optional for fares. Omit `location`
when the rider picked the stop (saved as location not verified). Coordinates are never stored.
Retry with the same `uuid`.

Codes: `SAVED`, `ALREADY_DONE`, `CONFLICT`, `CONSENT_REQUIRED`, `REPORT_STALE` (queued over
300 s), `LOCATION_INACCURATE` (over 50 m), `TOO_FAR` (over about 300 m from every stop on the
route), `RATE_LIMITED` (one per route and type per 5 min), `DAILY_LIMIT` (30 in 24 h).

### `POST /api/reports/{report}/responses`

`{"kind": "confirm|dispute|flag"}`. Codes: `SAVED`, `ALREADY_DONE`, `NOT_FOUND`, `OWN_REPORT`,
`REPORT_STALE`, `CONFLICT` (confirm and dispute are exclusive).

## Moderation (M, web only)

`action_uuid` is a new uuid per user action; reuse it only to retry that action.

| Route | Body or query | Result |
|---|---|---|
| `GET /api/moderation/queue` | `decision` = pending (default), kept, edited, hidden | list with report fields and `contributor_uuid` |
| `POST /api/moderation/queue/{item}/decision` | `{action_uuid, decision: keep\|edit\|hide}`; edit adds `arrival_status`, `occupancy_level` or `fare_amount` | `SAVED`, `ALREADY_DONE`, `CONFLICT`, `NOT_FOUND` |
| `GET /api/moderation/low-confidence` | | list of fresh unconfirmed values |
| `GET /api/moderation/contributors` | `status` = active, suspended | list |
| `POST /api/moderation/contributors/{account}/suspend` | `{action_uuid, reason}` | `SAVED`, `ALREADY_DONE`, `FORBIDDEN`, `NOT_FOUND` |
| `POST /api/moderation/contributors/{account}/reinstate` | `{action_uuid}` | same |
| `GET /api/moderation/audit-log` | | list |

To remove a report that is not queued, flag it, then decide on the queued item.

## Administration (A, web only)

| Route | Notes |
|---|---|
| `GET /api/admin/{resource}` | list, including archived rows |
| `POST /api/admin/{resource}` | batch of 1 to 200: `{"items": [...]}` or `text/csv` with a header row. `data`: `received`, `written`. The whole batch fails on one bad row. |
| `GET /api/admin/analytics` | `from`, `to` (dates), `format` = json (default) or csv. Rows backed by 5+ reports; csv returns `data.csv`; plus `fresh_route_share_now` |
| `POST /api/admin/reports/{report}/confirm-fare` | `{action_uuid}`: makes the reported fare current as an Administrator value |
| `GET /api/admin/sync/full` | see below |

Resources: `bus-types`, `routes`, `stops`, `route-stops`, `schedules`, `fares`, and `settings`
(S only). Item fields are the writable columns below plus `uuid`, `updated_at`, `archived_at`.

## Synchronization

### Tables

| Table | Read | Push | Writable columns | Parents |
|---|---|---|---|---|
| account | C: self; M: contributors and self | no | | |
| bus_type | C | A | name, rank? | |
| route | C | A | code, name, origin_name, destination_name, is_active, rank? | |
| stop | C | A | name, latitude, longitude | |
| route_stop | C | A | route_uuid, stop_uuid, rank | route, stop |
| baseline_schedule | C | A | route_uuid, stop_uuid?, bus_type_uuid?, day_type, departure_time | route, stop, bus_type |
| baseline_fare | C | A | route_uuid, bus_type_uuid, origin_stop_uuid, destination_stop_uuid, regular_amount, discounted_amount? | route, bus_type, stop |
| report | C: own; M: all | no | | |
| report_response | C: own; M: all | no | | |
| current_value | C | no | | |
| moderation_item | M | no | | |
| favorite | own only, every role | C (own) | target_type, route_uuid?, stop_uuid? | route, stop |
| audit_log | M | no | | |
| app_setting | S | S | feature, name, value | |
| analytics_daily | A (5+ reports) | no | | |

`?` marks optional columns. Guests cannot sync; they use the browsing routes. Other riders'
email, name, locale, consent and deletion fields are never returned, nor is `google_sub`.
`created_by` is returned only to A.

Staff-level access (anything a contributor lacks) needs the web key. Without it a staff
account syncs as a contributor, and staff-only tables answer `WEB_ONLY`.

### Pull: `GET /api/sync/{table}`

Query: `since`, `limit`, `cursor`. Returns
`{"table", "items", "next_cursor", "server_time"}`, ordered by change.

1. First sync: no `since`. Follow `next_cursor` until `null`.
2. Keep `server_time` **from the first page** and send it as `since` next time.
3. Windows overlap by 30 s, so apply rows by `uuid`; repeats are normal.
4. A row with `archived_at` set was deleted.

**Rows can also disappear without a tombstone** (retention purge, account deletion). Compare
the count and, if it differs, pull again without `since` and drop what is missing.

### Count: `GET /api/sync/{table}/count`

`{"table", "count"}`: rows in your scope that are not archived. `since` limits it to changes.

### Push: `POST /api/sync/{table}`

```json
{"rows": [{"uuid": "...", "updated_at": "...", "created_at": "...", "archived_at": null,
           "target_type": "route", "route_uuid": "..."}]}
```

- 1 to 100 rows. Send the whole row: every required column, each time.
- Delete by setting `archived_at` and a new `updated_at`.
- The server stamps `created_by` and the owner. Other columns are ignored and listed in
  `data.ignored_columns`.
- Last write wins on `updated_at`. A delete wins a tie. `updated_at` may be at most 5 minutes
  in the future.
- Rows are independent. Push parents first; a row whose parent is unknown is skipped.

`data.results` has one entry per row, in order: `{uuid, opCode, message, ...}`.

| Row `opCode` | Meaning | Client action |
|---|---|---|
| `SAVED` | written | mark clean |
| `ALREADY_DONE` | already stored | mark clean |
| `STALE_WRITE` | the stored row is newer (or tied); it is in `row` | take `row` |
| `PARENT_MISSING` | `missing` lists the columns | push the parent, retry |
| `CONFLICT` | another live row has the same natural key, or the uuid clashed | pull, adopt that row |
| `FORBIDDEN` | the row belongs to someone else | discard |
| `INVALID_INPUT` | `field` may name the problem | fix |

Request `opCode`: `SAVED` (all written or already there), `ALREADY_DONE` (nothing new),
`PARTLY_SAVED` (read each row). Whole-request refusals: `NOT_PUSHABLE`, `FORBIDDEN`,
`WEB_ONLY`, `INVALID_INPUT` (not 1 to 100 rows).

### Full sync: `GET /api/admin/sync/full` (A, web only)

Walks every table the role may read, parents first, one page of one table per request:
`{"table", "items", "next_cursor"}`. Same column rules as pull. It does not include other
people's favorites, and `app_setting` only for S.

## Scheduled job

`GET /api/cron/retention` with `Authorization: Bearer <CRON_SECRET>`. Vercel runs it daily.
Not for clients.

## Operation codes

The registry is `sentinel/codes.py`.

| opCode | HTTP | Meaning |
|---|---|---|
| OK, SAVED, ALREADY_DONE, PARTLY_SAVED | 200 | success |
| INVALID_INPUT | 400 | `data.field` names the problem |
| UNAUTHENTICATED | 401 | sign in |
| FORBIDDEN, WEB_ONLY, NOT_PUSHABLE | 403 | not allowed |
| SUSPENDED, CONSENT_REQUIRED, DELETION_PENDING | 403 | account state |
| NOT_FOUND | 404 | |
| METHOD_NOT_ALLOWED | 405 | |
| CONFLICT, STALE_WRITE, PARENT_MISSING | 409 | the last two appear only per row |
| TOO_LARGE | 413 | |
| OWN_REPORT, REPORT_STALE, LOCATION_INACCURATE, TOO_FAR | 422 | report rules |
| RATE_LIMITED, DAILY_LIMIT | 429 | report limits |
| SERVER_ERROR | 500 | |
| UNAVAILABLE, TIMEOUT | 503 | retry later; writes are safe to repeat |

The web proxy answers `UNAVAILABLE` with status 502 when it cannot reach this API.
