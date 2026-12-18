# API contract (app <-> Flask)

The Flutter app talks **only** to the Flask backend. Flask talks to Gemini, Supabase Postgres and Firebase
(token check, FCM push). This file is the contract between the backend and Flutter devs: change it only
when both sides agree (see `AGENTS.md`), in its own small PR.

Status: v1 draft, 2026-12-17. Numbers marked *(tunable)* live in Flask settings and may change without a
contract change.

## Basics

- **Base URL:** the app reads it from `BASE_URL` (`--dart-define`, see `lib/core/config/app_config.dart`).
  Local Flask on the emulator: `http://10.0.2.2:5000`; on a real phone: `http://<PC LAN IP>:5000`; shared
  test backend: ask the team. Production needs `https`.
- **Prefix:** every endpoint below starts with `/v1`, except `GET /health`.
- **Auth:** every `/v1` request sends `Authorization: Bearer <Firebase ID token>`. Flask verifies it with
  `firebase-admin` and uses the token's `uid` as the user id. The app refreshes the token through
  `firebase_auth` (a Dio interceptor adds it). No token or a bad token: `401 unauthorized`.
- **Format:** JSON in and out (`Content-Type: application/json`), except uploads (`multipart/form-data`),
  the PDF (`application/pdf`) and job streams (`text/event-stream`). Times are ISO 8601 UTC
  (`2026-12-17T10:00:00Z`), dates `YYYY-MM-DD`. Ids are UUID strings.
- **Language:** the app sends `Accept-Language: en` or `ar`. Flask uses it for push notification text only;
  analysis text follows the contract's language.
- **Lists** are paged with `?limit=` (default 20, max 50) and `?cursor=`; responses carry
  `next_cursor` (null on the last page).

### Errors

Every error has this body:

```json
{ "error": { "code": "invalid_file_type", "message": "Only JPG, PNG, HEIC and PDF files are accepted." } }
```

`message` is for logs and developers. The app shows its own l10n text chosen by `code`.

| HTTP | `code` | When |
|---|---|---|
| 400 | `validation_failed` | missing or wrong fields |
| 401 | `unauthorized` | no token, bad or expired token |
| 403 | `plan_limit_reached` | monthly scan or export limit of the user's plan used up |
| 404 | `not_found` | id does not exist or belongs to another user |
| 413 | `file_too_large` | upload over the size limit |
| 415 | `invalid_file_type` | file is not JPG, PNG, HEIC or PDF (checked by content, not only by name) |
| 429 | `rate_limited` | too many requests, or the Gemini free tier is busy; retry later |
| 500 | `internal` | anything else (details only in server logs, never contract text) |

Job failures arrive as an `error` event on the job stream (below), with the same codes plus `ai_failed`
(Gemini failed or returned invalid JSON twice).

## Health

`GET /health` (no auth) -> `200 {"status": "ok"}`. Used to check that a backend is up.

## Profile

### `GET /v1/me`

```json
{
  "uid": "firebase-uid",
  "email": "user@example.com",
  "full_name": "string",
  "gender": "male | female | null",
  "age": 30,
  "locale": "en | ar",
  "plan": "standard | pro",
  "usage": { "period": "2026-12", "scans": 3, "scans_limit": 10, "exports": 1, "exports_limit": 5 }
}
```

`scans_limit` / `exports_limit` are `null` when unlimited (Pro). Limits per plan *(tunable)*.

The first call by a new Firebase user creates their row (email from the token, other fields null), so the
app can call `GET /v1/me` right after sign-up or Google sign-in.

### `PUT /v1/me`

Body: any of `full_name`, `gender`, `age`, `locale`. Sign-up sends the form fields here. Returns the
profile. `age`: integer 13-120.

### `DELETE /v1/me`

Deletes the user's data (chats, analyses, reminders, notifications, devices). The app then deletes the Firebase
account. `204`.

## Chats and messages

A **chat** is one conversation. Its messages are the user's messages and the assistant's answers. A user
message with files produces an **analysis**; a user message without files produces a **follow-up** answer
(see [`analysis-schema.md`](analysis-schema.md), "Two kinds of AI calls").

### `POST /v1/chats` (new chat, first message) and `POST /v1/chats/{chat_id}/messages`

`multipart/form-data`:

| Field | Required | Notes |
|---|---|---|
| `text` | no* | the user's question or context, max 4,000 chars |
| `files` | no* | repeat the field per file; JPG, PNG, HEIC or PDF; max 10 files, 20 MB in total *(tunable)* |

\* At least one of them. A new chat must start with files (a follow-up needs an analysis to talk about):
otherwise `400 validation_failed`.

Response `202`:

```json
{ "chat_id": "uuid", "message_id": "uuid", "job_id": "uuid", "kind": "analysis | follow_up" }
```

Flask checks files and plan limits before answering `202`; the work itself runs as a background **job**.
Uploaded files live only in a temp folder until the job ends, then they are deleted. They are never
stored in the database or in file storage.

### `GET /v1/jobs/{job_id}/events` (SSE)

`text/event-stream`. Each event is `event: <name>` + `data: <JSON>`.

Analysis job:

| Event | `data` |
|---|---|
| `risk` | `{contract_title, contract_type, contract_language, user_side, risk_level, summary, parties, party_balance}` |
| `clause` | one flagged clause `{title, quote, issue, suggestion, severity, category}` (0..n events) |
| `key_dates` | `{"key_dates": [...]}` |
| `explanation` | `{"md": "next Markdown chunk"}` (append in order) |
| `done` | `{"analysis_id": "uuid", "message_id": "uuid"}` |
| `error` | `{"code": "...", "message": "..."}` |

Follow-up job: `answer` events `{"md": "next chunk"}`, then `done` `{"message_id": "uuid"}` or `error`.

Rules:

- The job keeps running if the app disconnects (backgrounded, network lost). Reconnecting to the same URL
  after the job ended sends the whole result again as the same events, then `done` (or the `error`).
- If no app is connected to the stream when an **analysis** job ends, Flask sends an FCM push and adds a
  notification (below). Follow-up jobs do not notify.
- In the testing phase the backend runs on a dev's PC: if it stops during a job, the stream ends (or the
  connection drops) and the user uploads again.

### `GET /v1/chats`

History list, newest first. Query (all optional): `q` (search in title and content), `risk`
(`safe|caution|danger`, repeatable), `type` (contract type, repeatable), `from`, `to` (dates), `limit`,
`cursor`.

```json
{
  "items": [
    {
      "chat_id": "uuid",
      "title": "string",
      "risk_level": "safe | caution | danger | null",
      "contract_type": "rental | ... | null",
      "updated_at": "2026-12-17T10:00:00Z"
    }
  ],
  "next_cursor": null
}
```

`title`, `risk_level` and `contract_type` come from the chat's latest analysis (null while the first
analysis is still running or failed).

### `GET /v1/chats/{chat_id}`

```json
{
  "chat_id": "uuid",
  "title": "string",
  "created_at": "...",
  "messages": [
    { "message_id": "uuid", "role": "user", "text": "string | null", "file_count": 2, "created_at": "..." },
    { "message_id": "uuid", "role": "assistant", "kind": "analysis", "analysis_id": "uuid", "created_at": "..." },
    { "message_id": "uuid", "role": "assistant", "kind": "follow_up", "md": "string", "created_at": "..." }
  ],
  "pending_job_id": "uuid | null"
}
```

`pending_job_id` is set while a job of this chat is still running: open its stream to follow it. File
names and contents are not kept; only `file_count`.

### `DELETE /v1/chats/{chat_id}`

Deletes the chat, its messages, analyses, reminders and notifications. `204`.

## Analyses and PDF

### `GET /v1/analyses/{analysis_id}`

Returns the stored analysis JSON exactly as in [`analysis-schema.md`](analysis-schema.md), plus
`analysis_id`, `chat_id`, `created_at`.

### `GET /v1/analyses/{analysis_id}/pdf`

Returns `application/pdf`: the analysis report (title, risk level, summary, parties, flagged clauses, key
dates, explanation) in the analysis language, Arabic right-to-left. The PDF is **flattened and read-only**:
no form fields, no annotations to fill, editing not allowed. Each download counts as one export for plan
limits (`403 plan_limit_reached` when used up). Labels in the PDF follow `Accept-Language`.

## Notifications

### `GET /v1/notifications`

```json
{
  "items": [
    { "notification_id": "uuid", "type": "analysis_done", "chat_id": "uuid", "title": "string", "read": false, "created_at": "..." }
  ],
  "unread_count": 1,
  "next_cursor": null
}
```

`type`: `analysis_done`, `analysis_failed` or `reminder_due`. `title` is the contract title (or null on
failure); for `reminder_due` it is the reminder's name, and the item also carries `reminder_id`. The app
builds the visible text from `type` with l10n.

### `POST /v1/notifications/{notification_id}/read` -> `204`. `POST /v1/notifications/read-all` -> `204`.

### Push (FCM)

- `POST /v1/devices` body `{"token": "fcm-token", "platform": "android | ios"}` -> `204`. Call after login
  and whenever FCM gives a new token. `DELETE /v1/devices/{token}` on logout -> `204`.
- Push payload: a visible notification (text in the user's `locale`) plus data
  `{"type": "analysis_done", "chat_id": "uuid", "notification_id": "uuid"}`. Tapping it opens that chat.
  Reminder pushes: see Reminders.

## Reminders

Reminders are **stored by Flask** and sent as FCM pushes, so they follow the user to every device they
log in on. The app schedules no local alarms. "Select contract" lists chats from `GET /v1/chats`, and the
create form can suggest name and date from the analysis's `key_dates`.

A reminder:

```json
{
  "reminder_id": "uuid",
  "name": "string",
  "chat_id": "uuid",
  "chat_title": "string | null",
  "remind_at": "2027-01-15T09:00:00Z",
  "sent": false,
  "created_at": "..."
}
```

`remind_at` is UTC: the app converts the user's local date and time before sending. `chat_title` is the
chat's current title (null while its first analysis has no title).

### `GET /v1/reminders`

Query: `status` = `upcoming` (not sent yet, soonest first, the default) or `past` (sent, newest first),
`limit`, `cursor`. Returns `{"items": [reminder, ...], "next_cursor": null}`.

### `POST /v1/reminders`

Body `{"name": "...", "chat_id": "uuid", "remind_at": "..."}` -> `201` the reminder. `name`: 1-100 chars.
`remind_at` must be in the future (`400 validation_failed`). `chat_id` of another user: `404 not_found`.

### `PATCH /v1/reminders/{reminder_id}`

Body: any of `name`, `remind_at` (same rules). Returns the reminder. Changing `remind_at` of a sent
reminder makes it upcoming again.

### `DELETE /v1/reminders/{reminder_id}` -> `204`.

### Sending

- When `remind_at` arrives, Flask sends an FCM push to every device of the user and adds a notification of
  type `reminder_due` (see Notifications). Push data:
  `{"type": "reminder_due", "chat_id": "uuid", "reminder_id": "uuid", "notification_id": "uuid"}`.
  Tapping it opens that chat. Then the reminder is `sent: true`.
- Flask checks for due reminders when an outside scheduler calls `POST /internal/reminders/dispatch`
  with the header `X-Dispatch-Secret` (a Flask setting), every few minutes *(tunable)*. This is not an app
  endpoint. In the testing phase the scheduler runs on the dev's PC next to their backend. So a push can
  arrive a few minutes after `remind_at`.
- Deleting a chat deletes its reminders.

## Subscription

Payments are stubbed in v1: no real billing and no card data reaches the server.

`PUT /v1/me/plan` body `{"plan": "standard | pro"}` -> the profile. Testing phase only: switches the plan
without payment so limits can be tested. Real billing replaces it before launch.
