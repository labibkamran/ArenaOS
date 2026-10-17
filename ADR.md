# Architecture Decision Records — Part I

## ADR-001 — One Express/TypeScript service with layered modules
Status: accepted (Phase I). Context: solo team, 4-hour sprint, one graded HTTP contract. Decision: a single API process with routes → controllers → services → PostgreSQL, plus a worker process from the same image. Alternative: microservices per domain. Trade-off: less isolation, much less integration risk. Refs: `src/app.ts`, `src/routes/`, `docker-compose.yml`.

## ADR-002 — PostgreSQL with plain SQL; sport rules and configs as JSONB
Status: accepted. Context: mystery sports must work without code changes; penalty for sport-specific branches. Decision: store each sport's full rule set as JSONB and drive scoring only by `scoring_model` + config; use `pg` with parameterised SQL, no ORM. Alternative: one table per sport/model. Trade-off: fewer DB-level checks on config shape, so validation lives in zod (`sportValidator.ts`). Refs: `src/migrations/schema.ts`, `src/services/scoreProjection.ts`.

## ADR-003 — Append-only event log, projection rebuilt on every read
Status: accepted. Context: corrections must never mutate history; standings must recompute after compensations. Decision: `match_events` is insert-only with `(match_id, sequence)` unique; score and standings are pure functions over the log. Alternative: mutable score counters. Trade-off: reads replay the log (cheap at league scale). Refs: `eventService.ts`, `standingsEngine.ts`; tests `scoreProjection.test.ts`, `apiIntegration.test.ts`.

## ADR-004 — Validation order and error contract centralised
Status: accepted. Context: graders compare status and error codes literally with 400 → 404 → 409 precedence. Decision: zod schemas map to `VALIDATION_ERROR` with `details.fields`; `ApiError` + one error middleware renders every non-2xx body; services check existence before business rules. Alternative: ad-hoc checks per handler. Refs: `src/middleware/errorHandler.ts`, `src/validators/`.

## ADR-005 — Policy-as-code RBAC with HS256 JWTs
Status: accepted. Context: 5 roles, scoped ownership, absolute tenant isolation, tamper/alg:none rejection. Decision: a declarative `policyMatrix` (action → role → scope) evaluated against the target resource's tenant/league/club; JWT verification pinned to HS256. Alternative: Keycloak. Trade-off: no external IdP; secret is random per process unless `JWT_SECRET` is set. Refs: `src/services/rbacPolicy.ts`, `tokenService.ts`; tests `rbacPolicy.test.ts`.

## ADR-006 — Concurrency and idempotency via database guarantees
Status: accepted. Context: 20 simultaneous buyers for one unit; replays by client ids. Decision: two-phase stock reservation with a conditional `UPDATE … WHERE stock >= qty` and `CHECK (stock >= 0)`; primary keys on `event_id`, `order_id`, `request_id`, `(device_id, action_id)` store the original response; per-match row lock and a roster advisory lock serialise appends. Alternative: in-process mutex or Redis locks. Refs: `checkoutService.ts`, `eventService.ts`, `rosterService.ts`.

## ADR-007 — Mobile: services + ChangeNotifier state, SQLite cache and queue, Keystore tokens
Status: accepted. Context: offline desk check, secure token storage, presentation/data separation. Decision: Flutter with `http`, `sqflite` (cache + persistent action queue in the 5.14 format) and `flutter_secure_storage`; one controller per feature; screens never call services. The app syncs through `/api/v1/sync`, which reuses the graded offline-sync code with a per-action RBAC guard. Alternative: Hive / provider packages. Refs: `mobile/lib/state/`, `mobile/lib/services/`.

## ADR-008 — Testing: pure-function unit tests plus HTTP integration on real PostgreSQL
Status: accepted. Context: hidden vectors per area and a coverage bonus verified by re-running `run_tests.sh`. Decision: algorithms are pure modules with property tests; every endpoint group is exercised over HTTP against a throwaway Postgres container; per-area coverage is computed from the coverage report and written to `COVERAGE.json`. Alternative: mocks for the database. Trade-off: tests need Docker. Refs: `run_tests.sh`, `scripts/coverageByArea.js`, `TRACEABILITY.md`.
