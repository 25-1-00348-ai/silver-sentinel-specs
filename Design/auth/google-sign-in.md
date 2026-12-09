# Google Sign-In specification

**Status: decisions D1 to D6 accepted by the project user (2026-12-09).** Team review of this
pull request is still open. It answers findings F-02, F-03, F-10, F-11 and F-21 and the
"Sign-in specification" row in `Development/handoff/android-acceptance.md`.

**Built:** the API route (`silver-sentinel-api`, 242 tests with a faked Google check). **Not yet
built or run:** the Android sign-in, and any real Google sign-in.

**Owner:** Francois-Beltran. **Reviewers:** whoever owns `silver-sentinel-api` and
`silver-sentinel-web`.

## Decisions (accepted)

| ID | Decision | Recommendation | Why |
|---|---|---|---|
| D1 | How the app proves who the rider is | Google ID token, sent once to the API, which verifies it and returns its own session token | The API already trusts only its own signed tokens; clients never touch the database |
| D2 | Where the app keeps the session token | **In memory only.** No token is written to disk. When the app starts or the token expires, it asks Google for a new ID token silently | No token or account file to protect or exclude from backup (AC-34, F-22); nothing to steal from a lost phone |
| D3 | Session lifetime | 12 hours, no refresh token | Keeps the existing stub format; suspension and deletion are already checked on every request |
| D4 | Current privacy notice version (F-11) | `2026-11-30`, the effective date on the web Privacy Policy | A real, visible version that exists today. App and web change it together |
| D5 | Who can sign in | Any Google account with a verified email. A new account is a contributor | Matches the business logic; staff roles stay a database change (F-12) |
| D6 | Replay protection | The API checks Google's signature, audience, issuer, verified email and expiry (`exp`, one hour), and that `iat` is not in the future. It stores nothing and sets no shorter age limit. **Changed 2026-12-09** from "issued within 5 minutes" | A nonce check needs server memory, which the API does not have. The 5-minute limit was wrong: Google Play services gives the app the same cached token for up to an hour, so it rejected real sign-ins (seen on a real phone, token 55 minutes old) |

## Flow

```
App                         Google                   API (silver-sentinel-api)         Database
 |  ask for an ID token ----->|                              |                              |
 |<---- ID token (JWT) -------|                              |                              |
 |  POST /api/auth/google {id_token} ----------------------->|  verify signature, aud,      |
 |                                                           |  iss, exp, iat, email_verified|
 |                                                           |  find or create the account ->|
 |<---- {token, expires_at, profile} ------------------------|                              |
 |  Authorization: Bearer <token> on every later request     |                              |
```

## `POST /api/auth/google` (Guest)

Request: `{"id_token": "<Google ID token>"}`.

| Result | `opCode` | `data` |
|---|---|---|
| Signed in, account found or created | `OK` | `{token, expires_at, new_account, profile}` (`profile` is the `GET /api/me` shape) |
| Token missing or not a string | `INVALID_INPUT` | |
| Token invalid, expired, issued in the future, wrong audience, or email not verified | `UNAUTHENTICATED` | |
| Google's keys could not be fetched | `UNAVAILABLE` | |
| The email belongs to a different Google account | `CONFLICT` | |

Rules:

1. The API accepts a token only if its audience is one of the ids in `GOOGLE_CLIENT_ID`, its
   issuer is `accounts.google.com` or `https://accounts.google.com`, and `email_verified` is
   true.
2. Accounts are matched on `sub` (`account.google_sub`), never on email. One account per Google
   user (AC-30). Signing in twice creates one account.
3. A new account has role `contributor`, status `active`, trust weight 1, locale `en`. `email`
   and `display_name` come from the token. `created_by` is the new account's own uuid.
4. A **suspended** account or one with a **deletion request** still gets a token, so the app can
   read `GET /api/me` and show the reason, the appeal email or the deletion notice (AC-32). Every
   other route keeps refusing it, as it does today.
5. The token is the existing signed `(account uuid, expiry)` value from `sentinel/auth.py`. The
   `SESSION_SECRET` environment variable signs it; changing the secret signs everyone out.
6. The API never logs the ID token or the email.

## Android

| Topic | Rule |
|---|---|
| Library | Android Credential Manager with Google ID (`androidx.credentials`, `googleid`) |
| Button | A visible "Sign in with Google" button on an Account page. Browsing never asks for sign-in |
| At launch | One silent attempt (authorized accounts only, auto-select). If it works the rider is signed in; if not they are a guest |
| Token | Held in memory only (D2). When a request answers `UNAUTHENTICATED`, ask Google again once, then retry once |
| Consent | If `profile.privacy_notice_version` is not the current version, show the consent screen before any contribution (AC-31). Accepting calls `POST /api/me/consent`. A link opens the web Privacy Policy |
| Account page | Signed out: the button. Signed in: name, language, sign out, delete account. Suspended or deletion pending: the message from `GET /api/me` |
| Sign out | Forget the token and clear Google's credential state |
| Delete account | Confirmation first, then `POST /api/me/deletion`. The page then shows the deletion notice |
| Build configuration | The Google **web** client id comes from a Gradle property (`sentri.googleWebClientId`), never hard-coded. It is an identifier, not a secret, but it is kept out of git so each developer uses their own |
| Backup | No token or account data is stored, so nothing needs excluding (F-22 still to close for the later offline cache) |

## Configuration

| Name | Where | Value |
|---|---|---|
| `GOOGLE_CLIENT_ID` | API (Vercel) | The web client id; a comma-separated list is allowed |
| `sentri.googleWebClientId` | Android Gradle property | The same web client id |

Google Cloud, done by a team member in their own Google account:

1. Create a project and configure the OAuth consent screen (app name Sentri; scopes `openid`,
   `email`, `profile`; add team members as test users while it is in Testing).
2. Create an OAuth client of type **Web application**. Its id is the server audience.
3. Create an OAuth client of type **Android** with package `com.dasaka.sentri` and the SHA-1 of
   the signing key. Each keystore needs its own Android client or entry: the debug key for
   development, and the release key once it is created (Learning Task 8, Procedure 5).

Never share passwords, keystores or secrets through chat or the repository.

## Privacy and policy pages

Sign-in adds Google Play services' sign-in on the phone and the API's calls to Google's public
keys. The web `shared/data-inventory.ts` already lists Google as "planned"; its status text and
the four policy pages must change when this ships (web `AGENTS.md`, finding F-18). The Android
app stores no new data on the device.

## Acceptance criteria

| ID | Passes when | Check |
|---|---|---|
| AC-30 | Signing in twice with the same Google user gives one account; a different user gives another | API test with a faked Google check |
| AC-30a | A bad, expired, future-dated, wrong-audience or unverified-email token is refused with `UNAUTHENTICATED` | API test |
| AC-31 | Contribution is blocked until the current notice version is accepted | UI test |
| AC-32 | Suspended and deletion-pending accounts get a token and the app shows their message | API test and UI test |
| AC-34 | No token or account data is written to storage | Code review and a test that the app writes no new file |
| AC-35 | A real Google account signs in on a phone and the account row appears | Manual record |

## Not covered

- Web sign-in (the endpoint accepts a list of audiences, so the web can reuse it later).
- Assigning moderator and admin roles (F-12).
- Revoking one session before it expires (F-21): the 12 hour lifetime is accepted.
- The offline queue, which needs a token when it sends; it signs in silently first.
