<p align="center">
  <img src="docs/arenaos-banner.jpg" alt="ArenaOS: multi-sport league management and live sports streaming platform" width="100%">
</p>

<h1 align="center">ArenaOS</h1>

<p align="center">
  <b>One platform for every league, club and live match.</b><br>
  Multi-sport league management, club operations, a merchandise store, live streaming and QR-based guest access, with a Node.js backend and a Flutter app.
</p>

<p align="center">
  <img alt="Node.js" src="https://img.shields.io/badge/Node.js-20-339933?logo=node.js&logoColor=white">
  <img alt="TypeScript" src="https://img.shields.io/badge/TypeScript-5-3178C6?logo=typescript&logoColor=white">
  <img alt="Express" src="https://img.shields.io/badge/Express-5-000000?logo=express&logoColor=white">
  <img alt="PostgreSQL" src="https://img.shields.io/badge/PostgreSQL-16-4169E1?logo=postgresql&logoColor=white">
  <img alt="Redis" src="https://img.shields.io/badge/Redis-7-DC382D?logo=redis&logoColor=white">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-Android-02569B?logo=flutter&logoColor=white">
  <img alt="Docker Compose" src="https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white">
  <img alt="Selenium Grid 4" src="https://img.shields.io/badge/Selenium-Grid%204-43B02A?logo=selenium&logoColor=white">
  <img alt="k6" src="https://img.shields.io/badge/k6-load%20tested-7D64FF?logo=k6&logoColor=white">
</p>

---

ArenaOS is a self-hosted, multi-tenant platform for sports organizations. It covers the whole matchday: scheduling a league, scoring a game, managing club rosters, selling the jersey, streaming the match, and letting a fan join by scanning a QR code without creating an account.

I built it at the **NaSCon '26 App Dev Competition** in two timed sprints, about eight hours of coding in total. An automated grader checked every endpoint against a strict API contract, field for field. This README explains what I built, the decisions behind it, and what I would do with more time.

## Contents

- [Why ArenaOS](#why-arenaos)
- [How I approached it](#how-i-approached-it)
- [Design principles](#design-principles)
- [Architecture](#architecture)
- [Features](#features)
- [Tech stack](#tech-stack)
- [Quick start](#quick-start)
- [Testing and evidence](#testing-and-evidence)
- [Project structure](#project-structure)
- [Trade-offs and known limitations](#trade-offs-and-known-limitations)
- [About the author](#about-the-author)

## Why ArenaOS

Local sports leagues usually run on a spreadsheet for fixtures, a chat group for scores, a separate shop for merchandise, and a phone camera for streaming. ArenaOS puts all of that behind one API and two front ends:

- **Organizers and clubs** use the Flutter Android app. It handles fixtures, standings, scoring, rosters, the store and live broadcasting, and it keeps working offline.
- **Fans** scan a QR code and land in a zero-install **Guest Web Player**. It shows the live video, the live score and the pinned merchandise. They only need to sign in when they want to chat or check out.

It is called an "OS" because no sport is built into the code. Football, basketball, cricket and esports are rows in a database. A new sport can be added at runtime by posting one JSON document.

## How I approached it

The work came in two parts, each released on the morning it was due:

| Sprint | Time box | Scope |
|---|---|---|
| Part I | ~4 h 15 min | Sport engine, fixture algorithms, event-sourced scoring, standings, rosters, store, RBAC, offline mobile app |
| Part II | ~3 h 45 min | Streaming keys and media server, 4-way co-streaming, dynamic QR deep links, guest web player, cart merge, chat moderation, DLQ, metrics, Selenium Grid, Appium, k6 |

With that little time, I worked in this order:

1. **Read the contract before writing any code.** The grader compared status codes, error codes, field names and HMAC signatures literally. So my first commits set up the error envelope, the validation order (400 → 404 → 409) and the signing function, and checked them against the published test vectors. Every endpoint after that reused them.
2. **Write the risky algorithms as pure functions first.** Swiss pairing with backtracking, double-elimination routing and three-way head-to-head tie-breaks are where hidden test vectors fail. I wrote each one as a pure module with property tests before connecting it to HTTP.
3. **Let the database handle concurrency.** Twenty buyers competing for one jersey is a race condition. I didn't write locking code for it. A conditional `UPDATE` and a `CHECK (stock >= 0)` constraint guarantee the result.
4. **Pick the smallest stack that covers the requirement.** One Express service, one worker, plain SQL, and one media server container. Fewer moving parts meant fewer ways to fail a `docker compose up` on someone else's machine.
5. **Commit small and often.** The project has 93 commits across eight hours, each tied to a requirement ID in [TRACEABILITY.md](TRACEABILITY.md).

The rule throughout was to do the simplest thing that meets the contract, and to keep evidence that it does.

## Design principles

Each principle maps to a concrete decision. The full records are in [ADR.md](ADR.md).

1. **Configuration over code.** A sport's rules (periods, scoring events, draw policy, overtime, roster limits) live in a JSONB column. Scoring depends only on `scoring_model` (event, innings or round) and that config. There is no `if (sport === "football")` anywhere.
2. **History is append-only.** Match events are insert-only. A disallowed goal is undone by a signed *compensating* event, never by editing a row. Scores and standings are rebuilt from the log on every read, so a correction made after qualification is settled still changes the table immediately.
3. **Correctness comes from the database.** Stock reservation, idempotency keys, one active stream key per player, deduplicated moderation sanctions and cart-merge replays all depend on constraints, primary keys and row locks rather than in-memory mutexes.
4. **Idempotency at every client boundary.** Requests that carry a client id (`event_id`, `order_id`, `request_id`, `action_id`, guest token) store their first response. A replay returns that same response. This lets a phone switching from 4G to Wi-Fi resend a request safely.
5. **Security is enforced on the server.** Five-tier RBAC is a declarative policy matrix with strict tenant isolation. JWTs are pinned to HS256, so `alg:none` and tampered tokens are rejected. The guest-write guard runs before body parsing, so an anonymous token always gets `403 GUEST_WRITE_FORBIDDEN`. Hiding a button in the UI does not count as security.
6. **Offline first on mobile.** Fixtures, standings, clubs and the catalogue are cached in SQLite. Scoring and roster actions go into a persistent queue that survives a force-close, then sync with per-action conflict resolution (`appended`, `rebased_append`, `skipped_duplicate`, `server_wins`).
7. **Privacy by design.** QR scan telemetry keeps only a device family and a UTC hour bucket, with no IP addresses, cookies or full User-Agent strings. A single transactional erasure call anonymizes a user and their guest tokens.
8. **Evidence over claims.** Each requirement row in [TRACEABILITY.md](TRACEABILITY.md) is marked Done, Partial or Not done, with the test that proves it. The gaps are listed below.

## Architecture

```
 Flutter app (Android)        Guest Web Player (/web/*)            OBS / FFmpeg / phone
   │ REST + WebSocket           │ REST + WebSocket + HLS               │ RTMP :1935 / WHIP :8889
   ▼                            ▼                                      ▼
 ┌──────────────────────── api :8080 (Express + TypeScript) ───────┐   ┌──── MediaMTX ───────────────┐
 │ /audit/v1/*  /api/v1/*  /web/*  /q/:code  /metrics  /vod/:id    │◄──┤ publish auth hook            │
 │ /ws/matches  /ws/chat  /ws/costream  /ws/notifications          │◄──┤ recording segment hook       │
 │ guestGuard → routes → controllers → services → PostgreSQL       │──►│ control API (kick on revoke) │
 └──────┬──────────────────────────┬───────────────────────────────┘   └──────┬───────────────────────┘
        │                          │ SigV4 upload                             │ HLS :8888 / WebRTC :8889
   PostgreSQL 16              MinIO (VOD archive)                          players
   Redis 7 stream ──► worker (order domain events)
   Selenium Grid 4: hub :4444 + 2 Chrome nodes + 1 Firefox node (reach the API as http://backend:8080)
```

- **One API process, layered as routes → controllers → services → SQL.** It serves the REST API, the WebSockets, the guest web player and the Prometheus metrics. A worker built from the same image consumes order events from a Redis stream.
- **MediaMTX is the only media server.** It handles RTMP ingest, WebRTC (WHIP and WHEP) and HLS playback in a single container. Its auth hook calls back into the API, so revoking a stream key cuts a live publisher in about 33 ms.
- **The whole stack starts with one command**, including the Selenium Grid that tests it.

## Features

### League management and scoring
- **Data-driven multi-sport engine:** sports are created from JSON at runtime using three scoring models: event-based, innings-based (runs, wickets, overs) and round-based (best-of-N).
- **Fixture generation written from scratch:** round-robin with the circle method (byes, withdrawals, forfeits), Swiss pairing with backtracking and Buchholz tie-breaks, single elimination with seeded byes, and double elimination with a losers bracket and an optional grand-final reset.
- **Event-sourced scoring** with signed events (HMAC-SHA256), compensating rollbacks and a match state machine that rejects illegal transitions.
- **Standings engine** with configurable points, ordered tie-breakers that recurse into head-to-head mini-leagues, net run rate for innings sports, and clinched, eliminated or still-possible qualification status.
- **Schedule conflict detection** for venue double-booking, team overlap, player overlap, rest periods and venue availability windows.

### Clubs, rosters and store
- **White-label clubs** under tenants, with strict tenant isolation, a home venue, staff, roster and season history.
- **Roster rules** applied in contract order: transfer windows, squad size, position minimums, loans with automatic return, and edge cases such as a transfer deferred until an in-progress match ends. Every change writes an immutable audit trail.
- **Concurrency-safe merchandise store:** variants, scheduled price changes, discount codes, a mock payment gateway (authorize, capture, decline, refund), order states that emit domain events, and **server-side PDF receipts**. In the 20-buyer race for the last unit, exactly one buyer succeeds and stock never goes negative.

### Live streaming and co-streaming
- **Stream key lifecycle** (generate, rotate, revoke) with `LIVE_SIGNING_SALT` signatures. Revoking a key cuts the active ingest.
- **RTMP and WebRTC ingest, HLS and WebRTC playback**, with automatic recording to MinIO and a VOD archive.
- **4-way co-streaming** with signed invites, host mute, spotlight and kick controls, one ordered chat room per session, and **automatic host handoff** in under 1.5 seconds when the host's presence socket drops.
- **Live overlays:** the score and the pinned merchandise update over WebSockets without restarting the video.

### Fan access and engagement
- **Dynamic QR codes:** the printed short URL never changes, but where it redirects depends on the match state at scan time (preview, live, VOD or a notice page). Each code exports as SVG, PNG or a print-ready PDF.
- **Deep links:** `arenaos://entity/{id}` and `arenaos://stream/{id}` open the right screen in the native app, even when the user is signed out.
- **Guest Web Player:** no install, no login wall, WCAG 2.1 AA-minded styling, a guest cart, and progressive registration. On sign-in the guest cart merges atomically and idempotently into the member's cart.
- **Chat moderation:** leetspeak normalization (`b@d_w0rd` is caught as `badword`), profanity masking, flood detection, and deduplicated kick and mute under concurrent moderators.
- **Notification bus** with bounded exponential retry and a persistent dead-letter queue (DLQ).
- **Observability:** a Prometheus `/metrics` endpoint reports active WebSockets, streams, bitrate, DLQ depth and QR scans.

### Mobile app (Flutter)
- Role-aware home screens for five roles: super-admin, league organizer, club manager, player and viewer.
- Fixtures, match detail with a live timeline, standings, club profiles, store with checkout and receipt download, roster management and scoring entry.
- Creator studio: go live from the phone camera over WHIP, rotate or revoke stream keys, start a co-stream, and scan QR codes.
- Always-visible online, offline or syncing indicator with a visible pending-action queue. Tokens are stored in the Android Keystore through `flutter_secure_storage`.

## Tech stack

| Layer | Technology | Why |
|---|---|---|
| API | Node.js 20, Express 5, TypeScript | Fast to write and type-safe, and handles REST and WebSockets in one process |
| Validation | zod | One schema produces both the types and the literal `VALIDATION_ERROR.details.fields` responses |
| Database | PostgreSQL 16, `pg`, plain parameterised SQL | JSONB for sport configs, and constraints and row locks for concurrency. No ORM to fight with |
| Cache and queue | Redis 7 (streams), ioredis | Order domain events flow to a separate worker |
| Media | MediaMTX | RTMP, WebRTC (WHIP and WHEP) and HLS from one self-hosted container |
| Object storage | MinIO (S3 API, SigV4) | Self-hosted VOD archive |
| Realtime | `ws` WebSockets and Server-Sent Events | Live scores, chat, co-stream presence and notifications |
| Auth | Custom HS256 JWTs, policy-as-code RBAC, opaque guest tokens | No external identity provider to deploy |
| Documents | pdfkit, qrcode | PDF receipts, plus QR codes in SVG, PNG and PDF |
| Mobile | Flutter, sqflite, flutter_secure_storage, flutter_webrtc, mobile_scanner | Offline cache and queue, Keystore tokens, in-app broadcasting, QR scanning |
| Guest web | Plain HTML, CSS and JavaScript with hls.js | Zero build step, served by the API itself |
| Testing | Vitest and Supertest on real PostgreSQL, pytest with Selenium Grid 4, Appium 2 (UiAutomator2), grafana/k6 | Unit, integration, browser, device and load testing |
| Delivery | Docker Compose, GitHub Actions | One-command stack, with the full suite re-run on every push |

Everything is open source and self-hosted. There is no Firebase, Supabase or other managed backend service.

## Quick start

**Requirements:** Docker Engine 24+ with Compose v2.

```bash
git clone https://github.com/labibkamran/ArenaOS.git && cd ArenaOS
cp .env.example .env   # set your own salts; never commit real ones

SIGNING_SALT=<s1> LIVE_SIGNING_SALT=<s2> docker compose up -d --build
curl http://localhost:8080/health   # {"status":"ok"}: DB, Redis and media server reachable, baseline seeded
curl http://localhost:4444/status   # Selenium Grid ready with 3 nodes
```

| Service | Port | Purpose |
|---|---|---|
| `api` | 8080 | REST, `/audit/v1/*` contract, Guest Web Player `/web/*`, WebSockets `/ws/*`, `/metrics` |
| `mediamtx` | 1935 / 8888 / 8889 | RTMP ingest / HLS playback / WebRTC WHIP and WHEP |
| `selenium-hub` | 4444 | Selenium Grid 4 (2 Chrome nodes and 1 Firefox node) |
| `postgres`, `redis`, `minio`, `worker` | internal | Storage, event stream, VOD archive, order events |

The API migrates and seeds itself on first start. `POST /audit/v1/reset` restores the baseline data, including the live demo match `match-m1`, its QR mapping and a guest token.

**Try the fan flow:** open `http://localhost:8080/q/m1-live`. Add the jersey to the guest cart, then press **Send** in the chat. The sign-in modal opens. Sign in as `player@arenaos.test` and the cart moves to the account.

### Environment

All variables are listed in [`.env.example`](.env.example). `SIGNING_SALT` and `LIVE_SIGNING_SALT` are read only from the environment and never committed. `PUBLIC_HOST` sets the host used in short URLs and ingest links. `MEDIA_LAN_HOST` sets the server's LAN IP for phone WebRTC.

### Demo accounts

| Role | Email | Password |
|---|---|---|
| Platform Super-Admin | admin@arenaos.test | ArenaOS@26 |
| League Organizer (owns `league-alpha-1`) | organizer@arenaos.test | ArenaOS@26 |
| Club Manager (owns `club-alpha-1`) | manager@arenaos.test | ArenaOS@26 |
| Player (`player-alpha-1`) | player@arenaos.test | ArenaOS@26 |
| General Viewer | viewer@arenaos.test | ArenaOS@26 |

### Mobile app

- Install `mobile/release/app-release.apk` (Android 10 or later, ARM).
- To set the server address, tap the gear icon on the sign-in screen. On an emulator use `http://10.0.2.2:8080`. On a phone use `http://<laptop LAN IP>:8080`.
- To build it yourself: `cd mobile && flutter build apk --release`.
- Test the deep link with `adb shell am start -W -a android.intent.action.VIEW -d "arenaos://entity/match-m1"`.

## Testing and evidence

```bash
./run_tests.sh   # throwaway PostgreSQL container, unit + HTTP integration tests, per-area coverage → coverage/by-area.json
```

| Check | Result |
|---|---|
| Unit and integration tests (Vitest and Supertest on real PostgreSQL) | 133 test cases, all passing |
| Line coverage, core platform | fixtures 99.6 · scoring 98.4 · standings 97.2 · store 98.9 · roster 98.8 · rbac 100 |
| Line coverage, live and fan features | streaming 93.4 · costream 97.5 · qr_guest 99.1 · moderation_dlq 98.9 · observability 100 |
| Last-unit race: 20 concurrent buyers | 1 × 201, 19 × 409, stock 0, reserved 0 |
| Live score push to 25 WebSocket clients | p95 under 500 ms |
| k6: 500 guest viewers and 50 chat posters for 15 s | 53,370 requests, **0% failed, p95 89 ms** (local laptop) |
| Selenium Grid 4, run in parallel on Chrome and Firefox | 6 / 6 passed |
| Appium 2 on a physical Android 15 device | 3 / 3 passed (deep links, cross-surface chat in under 3 s) |
| Media smoke test (real RTMP publish) | HLS served, revoke cut in 33 ms, recording served from MinIO |
| Two-phone end-to-end run | All scenarios passed: broadcast, co-stream invite and join, handoff, QR, guest web |

Reports are stored in [`tests/reports/`](tests/reports). The QA harness needs the stack running:

```bash
cd tests/selenium && pytest -n 3 . --junitxml=../reports/selenium-report.xml
docker run --rm --network host -u "$(id -u)" -v "$PWD:/work" -w /work grafana/k6:0.54.0 \
  run --summary-export=tests/reports/k6-summary.json tests/k6_load.js
appium --port 4723 &
cd tests/appium && ANDROID_UDID=<serial> GRID_URL=http://localhost:4444 pytest . --junitxml=../reports/appium-report.xml
```

[`.github/workflows/ci.yml`](.github/workflows/ci.yml) re-runs all of it on every push: tests, the full stack, contract probes, the Grid node check, Selenium and a k6 smoke test.

## Project structure

```
src/
  routes/ controllers/ services/   layered API: HTTP → orchestration → domain logic
  middleware/                      auth, guest write guard, rate limiter, error envelope
  validators/                      zod schemas
  migrations/                      schema and baseline seed data
  worker.ts                        order domain-event consumer
web/                               Guest Web Player (HTML, CSS, JS)
mobile/                            Flutter app (screens, state, services, offline storage)
tests/                             Vitest suites, selenium/, appium/, k6_load.js, reports/
scripts/                           coverage per area, media smoke test
ADR.md  DESIGN.md  TRACEABILITY.md architecture decisions, feature code map, requirement matrix
```

## Trade-offs and known limitations

A time-boxed build means making cuts on purpose. These are the ones I made:

- **No server-side co-stream composite.** Session state, handoff and chat are complete, and each tile plays its broadcaster's own stream. FFmpeg or SFU mixing into one feed is the next step.
- **Phone broadcasts use VP8.** They play in the app over WHEP, but not in the HLS web player or recordings. OBS or FFmpeg with H.264 plays everywhere. Phone WebRTC also needs the phone and server on the same Wi-Fi LAN.
- **Some league formats are missing.** Single-stage leagues are done. Multi-division promotion and relegation and hybrid group-to-knockout leagues are not.
- **Brackets are generated without stored state**, so postponing a match does not re-evaluate downstream bracket slots.
- The tenant logo is a placeholder, and no formal WCAG or OWASP audit tool was run.
- The k6 numbers come from a local laptop and do not predict other hardware.

[TRACEABILITY.md](TRACEABILITY.md) lists the status of every requirement in detail.

## About the author

<img src="https://github.com/labibkamran.png?size=120" alt="Labib Kamran" width="72" align="left">

**Labib Kamran**, DevOps and full-stack engineer based in Islamabad, Pakistan. I build backend systems, cloud infrastructure and AI/LLM integrations that run in production, using Node.js, TypeScript, Go, Python, Docker, Kubernetes and Google Cloud.

[labibkamran.com](https://labibkamran.com) · [GitHub](https://github.com/labibkamran) · [LinkedIn](https://www.linkedin.com/in/labibkamran/)

<br clear="left">

---

<sub>Keywords: sports league management software, multi-sport tournament platform, fixture generator, round-robin scheduler, Swiss pairing algorithm, double elimination bracket, event sourcing, live sports streaming, WebRTC, HLS, MediaMTX, co-streaming, dynamic QR code, guest checkout, multi-tenant RBAC, offline-first Flutter app, Node.js TypeScript backend, PostgreSQL, Docker Compose, Selenium Grid, k6 load testing. Built for the NaSCon '26 App Dev Competition.</sub>
