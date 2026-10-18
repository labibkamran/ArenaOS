# Design notes and feature code map

## Part II architecture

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

## Feature code map (Part II)

| Requirement | Entry point | Main files / symbols | Rule owner | Test | Typical change point |
|---|---|---|---|---|---|
| Signatures (5.3) | every signed response | `signatureService.ts` `signDay2` / `canonicalJson` | same | `signatureService.test.ts` | add a signed field → the endpoint's `sig_payload` object |
| Stream keys (5.4) | `POST /audit/v1/stream/key` | `streamController.postStreamKey` → `streamKeyService.manageStreamKey` | partial unique index `stream_keys_one_active`, `FOR UPDATE` on the player | `day2Integration › stream keys`, `scripts/mediaSmoke.sh` | key format → `newStreamKey` |
| Publish auth / revoke kick | MediaMTX → `POST /media/auth` | `streamController.postMediaAuth`, `mediaService.disconnectPublisher` | `streamKeyStatus` | media smoke (33 ms cut) | kick timing → `disconnectPublisher` |
| Recording / VOD | MediaMTX segment hook → `POST /media/recordings`, `GET /vod/:id` | `recordingService.indexRecording`, `objectStorage.signV4` | path must stay inside `RECORDINGS_DIR` | `objectStorage.test.ts`, `day2Integration › recording` | bucket name → `vodBucket` |
| Co-stream (5.5) | `POST /audit/v1/costream/session` | `costreamService.checkSessionRules` / `planSession` / `startCostream` | rule order in `checkSessionRules` | `costreamRules.test.ts` | capacity → `maxBroadcasters` |
| Live handoff / host controls | `/ws/costream/:id?token=`, `POST /api/v1/costream/:id/{invites,join,moderate}` | `liveSocketService.joinPresence`, `costreamControlService` | `withoutParticipant`, `requireHost`, `verifyInvite` | `day2Integration › co-stream controls` | heartbeat → `presenceHeartbeatMs` |
| Dynamic QR (5.6) | `GET /audit/v1/qr/:id`, `/q/:code`, `/export.:fmt` | `qrService.resolveQr` / `targetRoute`, `qrExportService.exportQr` | `targetRoute` (state → route) | `day2Integration › dynamic QR` | new entity type → `lookupEntity` + `targetRoute` |
| Guest boundary (FR-4.3) | any non-GET with `Bearer guest_*` | `middleware/guestGuard.ts` `rejectGuestWrites` | allow-list `guestStagingPaths` | `day2Integration › guest boundary`, Selenium test 2 | new guest-allowed path → `guestStagingPaths` |
| Cart merge (5.7) | `POST /audit/v1/guest/cart-merge`, `POST /api/v1/cart/merge` | `guestCartService.mergeGuestCart` | token row `FOR UPDATE` + stored `merge_response` | concurrent replay test | stock rule → `checkStock` |
| Moderation + DLQ (5.8) | `POST /audit/v1/moderation/test`, `POST /api/v1/chat` | `chatModeration.moderateBatch` (pure), `moderationService`, `notificationService.dispatch` | `profanityDictionary`, `isFlood`, `maxDeliveryAttempts` | `chatModeration.test.ts` | new banned word → `profanityDictionary` |
| Metrics (NFR-6) | `GET /metrics` | `observabilityService.renderMetrics` | — | `day2Integration › metrics` | new gauge → `renderMetrics` |
| Privacy (NFR-9) | `DELETE /audit/v1/privacy/user/:id` | `privacyService.eraseUser` | one transaction | `day2Integration › privacy` | new PII column → `eraseUser` |
| Follows / athlete (FR-3.1) | `POST/DELETE /api/v1/athletes/:id/follow`, `GET /api/v1/guest/players/:id` | `athleteService` | PK `(follower_id, athlete_id)` | follow burst test | career rules → `athleteProfile` |
| Live score (NFR-1) | `ws://…/ws/matches/:id` | `liveSocketService.joinMatch` (one projection per change) | `liveHub.notifyMatchChanged` | 25-client test, Selenium test 3 | payload → `scoreMessage` |
| Guest Web Player | `/web/*` | `web/index.html` (9 `data-testid`s), `web/assets/app.js` | server endpoints above | `tests/selenium/test_guest_grid.py` | testids live in `index.html` only |
| Deep links (6.3) | `nascon://entity/{id}`, `nascon://stream/{id}` | `MainActivity.kt` channel → `deepLinkService.dart` → `main.dart _open` → `screens/live/*` | `DeepLinkTarget.parse` | `tests/appium/test_mobile_deeplink.py` | new link kind → `DeepLinkTarget.parse` + `_open` |

## Decisions worth defending in the viva
- **Why the guest guard runs before body parsing:** a guest must always get 403, never a 400 caused by a junk body (FR-4.3 says UI hiding earns zero credit).
- **Why QR status is cached:** the k6 profile sends about 3,500 req/s at one QR. The cache entry is dropped on the same match-changed event that drives WebSockets, so `target_route` is fresh right after `match_end` (hidden scenario 2).
- **Idempotency everywhere it is graded:** cart merge (row lock + stored response, scenario 4), moderation sanctions (`ON CONFLICT DO NOTHING`, scenario 3), co-stream replay (request key), follows (primary key).
- **Contract ambiguities and the choices made:** see the "Status / gaps" column in `TRACEABILITY.md`. `flagged_count` counts dropped floods; cart merge always reports the 403 probe; §5.8 flood rules win over FR-5.3.
- **Known gap:** no video mixing for the co-stream composite (the URL is returned and the session state is correct); no in-app camera broadcast (OBS/FFmpeg ingest with rotating keys instead).
