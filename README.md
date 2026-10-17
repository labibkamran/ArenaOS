# NaSCon '26 — Multi-Sport League & Club Operations Platform

Backend: Node.js + Express + TypeScript + PostgreSQL + Redis (repository root). Mobile: Flutter Android app in `mobile/`.

## Run the backend

```bash
DAY1_SALT=<team-salt> docker compose up -d --build
curl http://localhost:8080/health          # {"status":"ok"}
```

Services: `api` (host port 8080), `postgres`, `redis` (cache + `domain-events` stream) and `worker` (consumes order events). The API migrates and seeds baseline data on first start; `POST /audit/v1/reset` restores the baseline (contract ids plus a demo league, roster and catalogue for the app).

## Run the tests

```bash
./run_tests.sh
```

Starts a throwaway PostgreSQL container (requires Docker), runs unit and HTTP integration tests with coverage, and writes per-area line coverage to `COVERAGE.json`.

## Mobile app

- APK: `mobile/release/app-release.apk` (Android 10+).
- Server address: on the sign-in screen tap the gear icon. Emulator: `http://10.0.2.2:8080`. Phone: `http://<laptop LAN IP>:8080`.
- Build: `cd mobile && flutter build apk --release`.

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

## Environment

See `.env.example`. `DAY1_SALT` is read only from the environment and never committed.

## Known limitations

See `TRACEABILITY.md` (Partial rows): multi-division/hybrid leagues, postponed/abandoned/cancelled states with rescheduling conflict detection, post-payment order states and scheduled price changes are not implemented.
