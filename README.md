# NaSCon '26 — Multi-Sport League & Club Operations Platform

Backend: Node.js + Express + TypeScript + PostgreSQL + Redis (repository root). Mobile: Flutter Android app in `mobile/`.

## Run the backend

```bash
DAY1_SALT=<s1> DAY2_SALT=<s2> docker compose up -d --build
curl http://localhost:8080/health          # {"status":"ok"} (checks DB, Redis and MediaMTX)
curl http://localhost:4444/status          # Selenium Grid: ready, 3 nodes
```

Services: `api` (8080: REST, `/audit/v1/*`, Guest Web Player at `/web/*`, WebSockets at `/ws/*`, `/metrics`), `worker` (order events), `postgres`, `redis`, `minio`, `mediamtx` (RTMP 1935, HLS 8888, WebRTC 8889) and Selenium Grid 4 (`selenium-hub` on 4444 plus 2 Chrome nodes and 1 Firefox node). The API migrates and seeds on first start; `POST /audit/v1/reset` restores the Day 1 and Day 2 baseline (`match-m1`, QR mappings, `guest_anon_tok_7721`). Browser nodes reach the API at `http://backend:8080`.

## Run the tests

```bash
./run_tests.sh
```

Starts a throwaway PostgreSQL container (requires Docker), runs unit and HTTP integration tests with coverage, and writes per-area line coverage to `COVERAGE.json` (Part I) and `COVERAGE_DAY2.json` (Part II).

QA harness (needs the stack running; Python deps: `selenium pytest pytest-xdist Appium-Python-Client`):

```bash
cd tests/selenium && pytest -n 3 . --junitxml=../reports/selenium-report.xml          # Selenium Grid 4
docker run --rm --network host -u "$(id -u)" -v "$PWD:/work" -w /work grafana/k6:0.54.0 \
  run --summary-export=tests/reports/k6-summary.json tests/k6_load.js                  # NFR-2 load
appium --port 4723 &                                                                     # Appium 2 + uiautomator2
cd tests/appium && ANDROID_UDID=<serial> GRID_URL=http://localhost:4444 pytest . --junitxml=../reports/appium-report.xml
```

Latest results are in `tests/reports/` and summarised in `TRACEABILITY.md`.

## Mobile app

- APK: `mobile/release/app-release.apk` (Android 10+).
- Server address: on the sign-in screen tap the gear icon. Emulator: `http://10.0.2.2:8080`. Phone: `http://<laptop LAN IP>:8080`.
- Build: `cd mobile && flutter build apk --release`.

App live features: Profile → **Creator studio** (players: Go live, stream key rotate/revoke, Start a co-stream with host controls), **Scan** icon in the top bar (QR scanner), **Watch live** on match detail, in-app banners for order status and co-stream invites.

Deep links: `adb shell am start -W -a android.intent.action.VIEW -d "nascon://entity/match-m1"` opens Match Live, and `nascon://stream/cs-session-101` opens the Co-Stream screen, both without signing in.

Offline: fixtures, standings, match detail, club profiles and the catalogue are cached in SQLite. Scoring and roster actions are stored in a persistent SQLite queue (contract 5.14 format), shown as pending, and synced automatically on reconnect or via the Sync queue screen.

## Demo accounts

| Role | Email | Password |
|---|---|---|
| Platform Super-Admin | admin@nascon.test | Nascon@26 |
| League Organizer (owns league-alpha-1) | organizer@nascon.test | Nascon@26 |
| Club Manager (owns club-alpha-1) | manager@nascon.test | Nascon@26 |
| Player (player-alpha-1) | player@nascon.test | Nascon@26 |
| General Viewer | viewer@nascon.test | Nascon@26 |

## Demo path

1. Viewer: Standings tab → Fixtures tab → open the live match `Alpha United vs Alpha Falcons` (pinned jersey).
2. Store → scarf → add to cart → `WELCOME10` → Buy now → Download PDF receipt.
3. Manager: Club tab → swap icon on a player → transfer. Airplane mode → repeat → reopen app → network on → Sync queue shows results.
4. Organizer: open the live match → scoring buttons; "Correct" on a timeline event appends a compensation.
5. Guest web: open `http://localhost:8080/q/m1-live` → live player with score overlay → add the jersey to the guest cart → "Send" in chat opens the sign-in modal → sign in as `player@nascon.test` → the cart moves to the account and the message posts (moderated).
6. Post a goal (`POST /audit/v1/events` on `match-m1`) → the web banner and the phone's Match Live screen update within 500 ms.

## Environment

See `.env.example`. `DAY1_SALT` and `DAY2_SALT` are read only from the environment and never committed. `PUBLIC_HOST` (default `localhost`) controls the host used in short URLs and ingest/playback links.

## Known limitations

See the Partial rows in `TRACEABILITY.md`. Part I: multi-division, promotion/relegation and hybrid leagues; downstream bracket re-evaluation after a postponement; the tenant logo is a placeholder. Part II: no server-side FFmpeg/SFU composite for co-streams (each tile plays its broadcaster's own stream). Phone broadcasting (Profile → Creator studio → Go live) and in-app WebRTC playback need the phone to be a Wi-Fi client on the same LAN as the server (set `MEDIA_LAN_HOST` to the server's LAN IP); they cannot work when the phone is the laptop's hotspot. RTMP/OBS ingest and the web player (HLS) work on any network. Phone broadcasts are VP8, so they play in the app but not in the web player or recordings (use OBS/FFmpeg with H.264 for those).
