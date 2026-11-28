# Design notes and feature code map

## Architecture (live streaming, QR and guest web)

```
 Phone (Flutter)             Browser (Guest Web Player /web/*)        OBS / FFmpeg
   │ REST + WS                 │ REST + WS + HLS                          │ RTMP :1935 / WHIP :8889
   ▼                           ▼                                          ▼
 ┌──────────────────────── api :8080 (Express) ────────────────┐   ┌── mediamtx ─────────────────┐
 │ /audit/v1/*  /api/v1/*  /web/*  /q/:code  /metrics  /vod/:id │◄──┤ auth hook  POST /media/auth  │
 │ /ws/matches  /ws/chat  /ws/costream (presence)  /ws/notif.   │◄──┤ segment hook /media/recordings│
 │ guestGuard → routes → controllers → services → PostgreSQL   │──►│ control API :9997 (kick)     │
 └──────┬───────────────────────┬──────────────────────────────┘   └──────┬──────────────────────┘
        │                       │ SigV4 PUT/GET                           │ fMP4 segments (shared volume)
   PostgreSQL              MinIO (nascon-vod)                        HLS :8888 → players
   Redis (order stream → worker)          Selenium Grid 4 hub :4444 + 3 nodes (reach api as http://backend:8080)
```

## Feature code map: live and fan features

| Requirement | Entry point | Main files / symbols | Rule owner | Test | Typical change point |
|---|---|---|---|---|---|
| Signatures | every signed response | `signatureService.ts` `signLive` / `canonicalJson` | same | `signatureService.test.ts` | add a signed field → the endpoint's `sig_payload` object |
| Stream keys | `POST /audit/v1/stream/key` | `streamController.postStreamKey` → `streamKeyService.manageStreamKey` | partial unique index `stream_keys_one_active`, `FOR UPDATE` on the player | `day2Integration › stream keys`, `scripts/mediaSmoke.sh` | key format → `newStreamKey` |
| Publish auth / revoke kick | MediaMTX → `POST /media/auth` | `streamController.postMediaAuth`, `mediaService.disconnectPublisher` | `streamKeyStatus` | media smoke (33 ms cut) | kick timing → `disconnectPublisher` |
| Recording / VOD | MediaMTX segment hook → `POST /media/recordings`, `GET /vod/:id` | `recordingService.indexRecording`, `objectStorage.signV4` | path must stay inside `RECORDINGS_DIR` | `objectStorage.test.ts`, `day2Integration › recording` | bucket name → `vodBucket` |
| Co-stream | `POST /audit/v1/costream/session` | `costreamService.checkSessionRules` / `planSession` / `startCostream` | rule order in `checkSessionRules` | `costreamRules.test.ts` | capacity → `maxBroadcasters` |
| Live handoff / host controls | `/ws/costream/:id?token=`, `POST /api/v1/costream/:id/{invites,join,moderate}` | `liveSocketService.joinPresence`, `costreamControlService` | `withoutParticipant`, `requireHost`, `verifyInvite` | `day2Integration › co-stream controls` | heartbeat → `presenceHeartbeatMs` |
| Dynamic QR | `GET /audit/v1/qr/:id`, `/q/:code`, `/export.:fmt` | `qrService.resolveQr` / `targetRoute`, `qrExportService.exportQr` | `targetRoute` (state → route) | `day2Integration › dynamic QR` | new entity type → `lookupEntity` + `targetRoute` |
| Guest boundary (FR-4.3) | any non-GET with `Bearer guest_*` | `middleware/guestGuard.ts` `rejectGuestWrites` | allow-list `guestStagingPaths` | `day2Integration › guest boundary`, Selenium test 2 | new guest-allowed path → `guestStagingPaths` |
| Cart merge | `POST /audit/v1/guest/cart-merge`, `POST /api/v1/cart/merge` | `guestCartService.mergeGuestCart` | token row `FOR UPDATE` + stored `merge_response` | concurrent replay test | stock rule → `checkStock` |
| Moderation + DLQ | `POST /audit/v1/moderation/test`, `POST /api/v1/chat` | `chatModeration.moderateBatch` (pure), `moderationService`, `notificationService.dispatch` | `profanityDictionary`, `isFlood`, `maxDeliveryAttempts` | `chatModeration.test.ts` | new banned word → `profanityDictionary` |
| Metrics (NFR-6) | `GET /metrics` | `observabilityService.renderMetrics` | — | `day2Integration › metrics` | new gauge → `renderMetrics` |
| Privacy (NFR-9) | `DELETE /audit/v1/privacy/user/:id` | `privacyService.eraseUser` | one transaction | `day2Integration › privacy` | new PII column → `eraseUser` |
| Follows / athlete (FR-3.1) | `POST/DELETE /api/v1/athletes/:id/follow`, `GET /api/v1/guest/players/:id` | `athleteService` | PK `(follower_id, athlete_id)` | follow burst test | career rules → `athleteProfile` |
| Live score (NFR-1) | `ws://…/ws/matches/:id` | `liveSocketService.joinMatch` (one projection per change) | `liveHub.notifyMatchChanged` | 25-client test, Selenium test 3 | payload → `scoreMessage` |
| Guest Web Player | `/web/*` | `web/index.html` (9 `data-testid`s), `web/assets/app.js` | server endpoints above | `tests/selenium/test_guest_grid.py` | testids live in `index.html` only |
| Deep links | `arenaos://entity/{id}`, `arenaos://stream/{id}` | `MainActivity.kt` channel → `deepLinkService.dart` → `main.dart _open` → `screens/live/*` | `DeepLinkTarget.parse` | `tests/appium/test_mobile_deeplink.py` | new link kind → `DeepLinkTarget.parse` + `_open` |

## Key decisions and the reasoning behind them
- **The guest guard runs before body parsing.** An anonymous guest must always get 403 `GUEST_WRITE_FORBIDDEN`, never a 400 caused by a junk body. The boundary is enforced on the server. Hiding a button in the UI is not a security control.
- **QR status is cached in memory.** 500 concurrent viewers send about 3,500 requests per second at a single QR code. The cache entry is dropped on the same match-changed event that drives the WebSockets, so `target_route` is correct right after `match_end`.
- **Idempotency wherever a client can retry.** Cart merge uses a row lock and a stored response, so a phone switching from 4G to Wi-Fi never adds items twice. Moderation sanctions use `ON CONFLICT DO NOTHING`, so concurrent moderators never create duplicate kicks. Co-stream sessions replay by request key, and follows are a primary key.
- **Choices made where the contract was ambiguous.** `flagged_count` includes flood messages that were dropped. Cart merge always runs and reports the guest-write check. The chat flood rules of the moderation endpoint take precedence over the general moderation requirement. See the "Status / gaps" column in `TRACEABILITY.md`.
- **Known gap.** There is no server-side video mixing for the co-stream composite. The URL is returned and the session state is correct, but each tile plays its broadcaster's own stream.
