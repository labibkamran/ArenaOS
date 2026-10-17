# NaSCon '26 — Multi-Sport League & Club Operations Platform

Backend (Node.js + Express + TypeScript + PostgreSQL) at the repository root; Flutter Android app in `mobile/`.

## Run the backend

```bash
DAY1_SALT=<team-salt> docker compose up -d --build
curl http://localhost:8080/health   # {"status":"ok"}
```

The API listens on host port 8080 and seeds baseline data on first start. `POST /audit/v1/reset` restores the baseline at any time.

## Run the tests

```bash
./run_tests.sh
```

## Demo accounts

| Role | Email | Password |
|---|---|---|
| Platform Super-Admin | admin@nascon.test | Nascon@26 |
| League Organizer (owns league-alpha-1) | organizer@nascon.test | Nascon@26 |
| Club Manager (owns club-alpha-1) | manager@nascon.test | Nascon@26 |
| Player (player-alpha-1) | player@nascon.test | Nascon@26 |
| General Viewer | viewer@nascon.test | Nascon@26 |

## Environment

See `.env.example`. `DAY1_SALT` is read only from the environment and is never committed.
