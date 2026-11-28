// End-to-end HTTP checks against a real PostgreSQL for every graded area plus the mobile API
import request from "supertest";
import { afterAll, beforeAll, beforeEach, describe, expect, it } from "vitest";
import { app } from "../src/app";
import { pool } from "../src/config/db";
import { migrate, resetBaseline } from "../src/services/resetService";
import { signRecord } from "../src/services/signatureService";

const hasDatabase = Boolean(process.env.DATABASE_URL);
const api = request(app);
const post = (path: string, body: unknown) => api.post(path).send(body as object);
const event = (event_id: string, match_id: string, type: string, payload: Record<string, unknown> = {}) =>
  post("/audit/v1/events", { event_id, match_id, type, payload });

describe.skipIf(!hasDatabase)("API integration", () => {
  beforeAll(async () => {
    await migrate();
  });
  beforeEach(async () => {
    await resetBaseline({ seed: 42, stock: {} });
  });
  afterAll(async () => {
    await pool.end();
  });

  describe("system", () => {
    it("reports health, resets repeatably and rejects bad bodies", async () => {
      expect((await api.get("/health")).body).toEqual({ status: "ok" });
      const reset = await post("/audit/v1/reset", { seed: 7, stock: { "var-jersey-001-M": 3 } });
      expect(reset.body).toMatchObject({ status: "reset_complete", seed: 7, stock: { "var-jersey-001-M": 3, "var-jersey-001-L": 5 } });
      expect((await post("/audit/v1/reset", { seed: "x" })).status).toBe(400);
      const malformed = await api.post("/audit/v1/reset").set("Content-Type", "application/json").send("{bad");
      expect(malformed.body.error.code).toBe("VALIDATION_ERROR");
      const large = await post("/audit/v1/sports", { blob: "x".repeat(1_100_000) });
      expect(large.status).toBe(413);
      expect((await api.get("/nope")).status).toBe(404);
    });
  });

  describe("scoring", () => {
    const kabaddi = {
      sport_id: "kabaddi",
      name: "Kabaddi",
      scoring_model: "event",
      periods: { count: 2, duration_minutes: 20 },
      scoring_events: { raid_point: { points: 1 }, all_out: { points: 2 } },
      draw_allowed: false,
      overtime: { policy: "golden_score", duration_minutes: 5 },
      roster: { min_squad_size: 7, max_squad_size: 12, required_positions: { raider: 2 } },
    };

    it("creates a mystery sport, rejects duplicates and invalid ids", async () => {
      const created = await post("/audit/v1/sports", kabaddi);
      expect(created.status).toBe(201);
      expect(created.body.config.tie_break_order).toHaveLength(6);
      expect((await post("/audit/v1/sports", kabaddi)).body.error.code).toBe("SPORT_EXISTS");
      const bad = await post("/audit/v1/sports", { ...kabaddi, sport_id: "x'; DROP TABLE sports;--", scoring_events: { "Bad Key": { points: 1 } } });
      expect(bad.status).toBe(400);
      expect(bad.body.error.details.fields).toEqual(expect.arrayContaining(["sport_id", "scoring_events"]));
      const innings = await post("/audit/v1/sports", { ...kabaddi, sport_id: "gully", scoring_model: "innings", periods: { innings_per_team: 1 } });
      expect(innings.body.error.details.fields).toContain("periods");
    });

    it("appends signed events, replays idempotently and enforces the state machine", async () => {
      await post("/audit/v1/sports", kabaddi);
      const init = await event("e1", "m1", "match_init", { sport_id: "kabaddi", home_team_id: "t1", away_team_id: "t2" });
      expect(init.status).toBe(201);
      expect(init.body.signature).toBe(signRecord("e1", { sport_id: "kabaddi", home_team_id: "t1", away_team_id: "t2" }));
      expect((await event("e1b", "m1", "match_init", { sport_id: "kabaddi", home_team_id: "t1", away_team_id: "t2" })).body.error.code).toBe("MATCH_EXISTS");
      expect((await event("e1c", "m9", "match_init", { sport_id: "nope", home_team_id: "t1", away_team_id: "t2" })).body.error.code).toBe("SPORT_NOT_FOUND");
      expect((await event("e1d", "m9", "match_init", { sport_id: "kabaddi", home_team_id: "t1", away_team_id: "t1" })).status).toBe(400);
      expect((await event("x", "m404", "match_start")).body.error.code).toBe("MATCH_NOT_FOUND");
      expect((await event("e2", "m1", "score", { team_id: "t1", event_type: "raid_point" })).body.error.code).toBe("MATCH_NOT_IN_PROGRESS");
      expect((await event("e3", "m1", "match_end")).body.error.code).toBe("ILLEGAL_TRANSITION");
      expect((await event("e4", "m1", "match_start")).status).toBe(201);
      expect((await event("e4x", "m1", "match_start")).body.error.code).toBe("ILLEGAL_TRANSITION");
      expect((await event("e5", "m1", "score", { team_id: "t3", event_type: "raid_point" })).status).toBe(400);
      expect((await event("e6", "m1", "score", { team_id: "t1", event_type: "goal" })).body.error.code).toBe("UNKNOWN_EVENT_TYPE");
      const score = await event("e7", "m1", "score", { team_id: "t1", event_type: "all_out" });
      expect(score.body).toMatchObject({ sequence: 3, match_version: 3 });
      expect((await event("e7", "m1", "score", { team_id: "t1", event_type: "all_out" })).status).toBe(200);
      expect((await event("e7", "m1", "score", { team_id: "t2", event_type: "all_out" })).body.error.code).toBe("DUPLICATE_EVENT_ID");
      await event("e8", "m1", "discipline", { team_id: "t2", points: -2 });
      expect((await event("c0", "m1", "compensation", { compensates: "nope", reason: "x" })).body.error.code).toBe("EVENT_NOT_FOUND");
      expect((await event("c1", "m1", "compensation", { compensates: "e4", reason: "x" })).body.error.code).toBe("INVALID_COMPENSATION");
      expect((await event("c2", "m1", "compensation", { compensates: "e7", reason: "disallowed" })).status).toBe(201);
      expect((await event("c3", "m1", "compensation", { compensates: "e7", reason: "again" })).body.error.code).toBe("INVALID_COMPENSATION");
      expect((await event("e9", "m1", "match_end")).body.error.code).toBe("TIE_NOT_ALLOWED");
      await event("e10", "m1", "tiebreak_winner", { team_id: "t2" });
      expect((await event("e11", "m1", "match_end")).status).toBe(201);
      const projection = await api.get("/audit/v1/score/m1");
      expect(projection.body).toMatchObject({ status: "completed", outcome: "away_win", winner_team_id: "t2", version: 7 });
      expect(projection.body.away.fair_play).toBe(-2);
      expect(projection.body.events.find((e: { event_id: string }) => e.event_id === "e7")).toMatchObject({ compensated: true, compensated_by: "c2" });
      expect((await api.get("/audit/v1/score/none")).status).toBe(404);
    });

    it("postpones, reschedules with conflict detection, abandons and cancels per the status machine", async () => {
      expect((await event("p1", "fx-alpha-04", "match_postpone", { reason: "Rain" })).status).toBe(201);
      expect((await event("p2", "fx-alpha-04", "match_start")).body.error.code).toBe("ILLEGAL_TRANSITION");
      const clash = await event("p3", "fx-alpha-04", "match_reschedule", { scheduled_at: "2026-10-24T14:30:00Z" });
      expect(clash.body.error.code).toBe("SCHEDULE_CONFLICT");
      expect(clash.body.error.details.conflicts).toEqual(expect.arrayContaining([{ type: "team_overlap", match_id: "fx-alpha-05", team_id: "club-alpha-4" }]));
      expect((await event("p4", "fx-alpha-04", "match_reschedule", { scheduled_at: "2026-11-02T14:00:00Z" })).status).toBe(201);
      expect((await api.get("/audit/v1/score/fx-alpha-04")).body.status).toBe("upcoming");
      expect((await event("p5", "fx-alpha-03", "match_abandon", { reason: "Floodlights" })).status).toBe(201);
      expect((await api.get("/audit/v1/score/fx-alpha-03")).body.status).toBe("abandoned");
      expect((await event("p6", "fx-alpha-01", "match_cancel")).body.error.code).toBe("ILLEGAL_TRANSITION");
      expect((await event("p7", "fx-alpha-06", "match_cancel")).status).toBe(201);
    });

    it("applies innings and round model limits from config", async () => {
      await event("i1", "c1", "match_init", { sport_id: "cricket", home_team_id: "a", away_team_id: "b" });
      await event("i2", "c1", "match_start");
      for (let i = 0; i < 10; i++) await event(`w${i}`, "c1", "score", { team_id: "a", event_type: "wicket" });
      expect((await event("w11", "c1", "score", { team_id: "a", event_type: "six" })).body.error.code).toBe("INNINGS_COMPLETE");
      const cricket = await api.get("/audit/v1/score/c1");
      expect(cricket.body.home).toMatchObject({ wickets: 10, balls: 10, overs: "1.4" });
      await event("r1", "g1", "match_init", { sport_id: "esports", home_team_id: "a", away_team_id: "b" });
      await event("r2", "g1", "match_start");
      await event("r3", "g1", "score", { team_id: "a", event_type: "round_win" });
      await event("r4", "g1", "score", { team_id: "a", event_type: "round_win" });
      expect((await event("r5", "g1", "score", { team_id: "b", event_type: "round_win" })).body.error.code).toBe("SERIES_ALREADY_DECIDED");
    });
  });

  describe("standings", () => {
    it("registers a league and recomputes standings after a compensation", async () => {
      const league = {
        league_id: "lg-1",
        sport_id: "football",
        teams: ["t1", "t2", "t3"],
        fixtures: [
          { match_id: "f1", home: "t1", away: "t2" },
          { match_id: "f2", home: "t2", away: "t3" },
        ],
        qualification: { spots: 1 },
      };
      expect((await post("/audit/v1/leagues", league)).status).toBe(201);
      expect((await post("/audit/v1/leagues", league)).body.error.code).toBe("LEAGUE_EXISTS");
      expect((await post("/audit/v1/leagues", { ...league, league_id: "lg-2" })).body.error.code).toBe("MATCH_EXISTS");
      expect((await post("/audit/v1/leagues", { ...league, league_id: "lg-3", sport_id: "nope" })).body.error.code).toBe("SPORT_NOT_FOUND");
      expect((await post("/audit/v1/leagues", { ...league, league_id: "lg-4", qualification: { spots: 9 } })).status).toBe(400);
      await event("a1", "f1", "match_start");
      await event("a2", "f1", "score", { team_id: "t1", event_type: "goal" });
      await event("a3", "f1", "match_end");
      let standings = await api.get("/audit/v1/standings/lg-1");
      expect(standings.body.table[0]).toMatchObject({ team_id: "t1", points: 3 });
      await event("a4", "f1", "compensation", { compensates: "a2", reason: "offside" });
      standings = await api.get("/audit/v1/standings/lg-1");
      expect(standings.body.table.find((row: { team_id: string }) => row.team_id === "t1")).toMatchObject({ points: 1, drawn: 1 });
      expect(standings.body.h2h.t1.t2).toEqual({ played: 1, points: 1, scored: 0, conceded: 0 });
      expect((await api.get("/audit/v1/standings/none")).body.error.code).toBe("LEAGUE_NOT_FOUND");
    });
  });

  describe("store", () => {
    const order = (order_id: string, overrides: Record<string, unknown> = {}) => ({
      order_id,
      customer_id: "cust-<script>",
      items: [{ variant_id: "var-jersey-001-M", quantity: 1 }],
      discount_code: null,
      payment: { token: "tok_success" },
      ...overrides,
    });

    it("sells the last unit to exactly one of 20 concurrent buyers", async () => {
      const responses = await Promise.all(Array.from({ length: 20 }, (_, i) => post("/audit/v1/checkout", order(`ord-${i}`))));
      expect(responses.filter((r) => r.status === 201)).toHaveLength(1);
      expect(responses.filter((r) => r.status === 409 && r.body.error.code === "OUT_OF_STOCK")).toHaveLength(19);
      expect((await api.get("/audit/v1/inventory/var-jersey-001-M")).body).toEqual({ variant_id: "var-jersey-001-M", stock: 0, reserved: 0 });
    });

    it("signs the receipt, replays idempotently and handles payment failures and discounts", async () => {
      const paid = await post("/audit/v1/checkout", order("ord-a", { items: [{ variant_id: "var-jersey-001-L", quantity: 2 }], discount_code: "WELCOME10" }));
      expect(paid.status).toBe(201);
      expect(paid.body).toMatchObject({ subtotal_minor: 900000, discount_minor: 90000, total_minor: 810000, status: "paid" });
      expect(paid.body.receipt.signature).toBe(signRecord("ord-a", paid.body.receipt.payload));
      expect(Buffer.from(paid.body.receipt.pdf_base64, "base64").subarray(0, 4).toString()).toBe("%PDF");
      const replay = await post("/audit/v1/checkout", order("ord-a", { items: [{ variant_id: "var-jersey-001-L", quantity: 2 }], discount_code: "WELCOME10" }));
      expect(replay.status).toBe(200);
      expect(replay.body.receipt.signature).toBe(paid.body.receipt.signature);
      expect((await post("/audit/v1/checkout", order("ord-a"))).body.error.code).toBe("DUPLICATE_ORDER_ID");
      expect((await post("/audit/v1/checkout", order("ord-b", { payment: { token: "tok_declined" } }))).status).toBe(402);
      const capture = await post("/audit/v1/checkout", order("ord-c", { payment: { token: "tok_capture_fail" } }));
      expect(capture.body.error.code).toBe("PAYMENT_CAPTURE_FAILED");
      expect((await api.get("/audit/v1/inventory/var-jersey-001-M")).body.stock).toBe(1);
      expect((await post("/audit/v1/checkout", order("ord-d", { discount_code: "NOPE" }))).body.error.code).toBe("INVALID_DISCOUNT_CODE");
      expect((await post("/audit/v1/checkout", order("ord-e", { items: [{ variant_id: "var-none", quantity: 1 }] }))).body.error.code).toBe("VARIANT_NOT_FOUND");
      expect((await post("/audit/v1/checkout", order("ord-f", { items: [] }))).status).toBe(400);
      expect((await api.get("/audit/v1/inventory/var-none")).status).toBe(404);
    });
  });

  describe("roster", () => {
    const setup = {
      league: {
        league_id: "lg-r1",
        tenant_id: "tenant-alpha",
        sport_id: "football",
        transfer_window: { open: "2026-09-01", close: "2026-09-30" },
        max_squad_size: 3,
        required_positions: { gk: 1 },
      },
      squads: [
        { squad_id: "sq-a", club_id: "club-a", tenant_id: "tenant-alpha", name: "A" },
        { squad_id: "sq-b", club_id: "club-b", tenant_id: "tenant-alpha", name: "B" },
        { squad_id: "sq-x", club_id: "club-x", tenant_id: "tenant-beta", name: "X" },
      ],
      players: [
        { player_id: "p1", name: "Ali", position: "gk", squad_id: "sq-a", role: "captain" },
        { player_id: "p2", name: "Bilal", position: "df", squad_id: "sq-a", role: "starter" },
      ],
      matches_in_progress: [{ match_id: "m-live", home_squad_id: "sq-a", away_squad_id: "sq-b" }],
    };
    const transfer = (request_id: string, overrides: Record<string, unknown> = {}) => ({
      request_id,
      league_id: "lg-r1",
      player_id: "p2",
      type: "loan",
      from_squad_id: "sq-a",
      to_squad_id: "sq-b",
      effective_date: "2026-09-30",
      loan_end_date: "2026-12-31",
      reason: "Loan",
      requested_by: "user-77",
      ...overrides,
    });

    it("loans on the last window day with deferral, writes audit entries and auto-returns once", async () => {
      expect((await post("/audit/v1/roster/setup", setup)).body).toMatchObject({ squad_counts: { "sq-a": 2, "sq-b": 0 } });
      const loan = await post("/audit/v1/roster/transfer", transfer("tr-1"));
      expect(loan.status).toBe(201);
      expect(loan.body).toMatchObject({ state: "deferred_until_match_end", blocking_match_id: "m-live", registration: { parent_squad_id: "sq-a" } });
      expect((await post("/audit/v1/roster/transfer", transfer("tr-1"))).status).toBe(200);
      expect((await post("/audit/v1/roster/transfer", transfer("tr-2", { from_squad_id: "sq-b", to_squad_id: "sq-a", type: "transfer" }))).body.error.code).toBe("PLAYER_ON_LOAN");
      const before = await api.get("/audit/v1/roster/history/p2?as_of=2026-10-15");
      expect(before.body).toMatchObject({ current_squad_id: "sq-b", parent_squad_id: "sq-a" });
      await api.get("/audit/v1/roster/history/p2?as_of=2027-01-05");
      const after = await api.get("/audit/v1/roster/history/p2?as_of=2027-01-05");
      expect(after.body.current_squad_id).toBe("sq-a");
      expect(after.body.history.map((entry: { action: string }) => entry.action)).toEqual(["loan", "loan_return"]);
      expect((await api.get("/audit/v1/roster/history/p2?as_of=bad")).status).toBe(400);
      expect((await api.get("/audit/v1/roster/history/nobody")).status).toBe(404);
    });

    it("rejects transfers in contract order and releases outside the window", async () => {
      await post("/audit/v1/roster/setup", setup);
      const code = async (overrides: Record<string, unknown>) => (await post("/audit/v1/roster/transfer", transfer(`tr-${Math.random()}`, overrides))).body.error?.code;
      expect(await code({ loan_end_date: "2026-09-01" })).toBe("VALIDATION_ERROR");
      expect(await code({ league_id: "nope" })).toBe("LEAGUE_NOT_FOUND");
      expect(await code({ to_squad_id: "sq-x" })).toBe("CROSS_TENANT_TRANSFER");
      expect(await code({ from_squad_id: "sq-b", to_squad_id: "sq-a" })).toBe("NOT_IN_SQUAD");
      expect(await code({ effective_date: "2026-10-01", loan_end_date: "2026-12-01" })).toBe("TRANSFER_WINDOW_CLOSED");
      expect(await code({ player_id: "p1", type: "transfer", loan_end_date: null })).toBe("MIN_POSITION_VIOLATION");
      const release = await post("/audit/v1/roster/transfer", transfer("tr-r", { type: "release", to_squad_id: null, loan_end_date: null, effective_date: "2027-02-01" }));
      expect(release.body).toMatchObject({ registration: null, audit_entry: { action: "release", to_squad_id: null } });
    });
  });

  describe("rbac and security", () => {
    it("enforces the probe matrix and token validation", async () => {
      const { tokens } = (await post("/audit/v1/rbac-matrix", {})).body;
      const probe = (method: "get" | "post" | "patch", path: string, token?: string) => {
        const call = api[method](path);
        return token ? call.set("Authorization", `Bearer ${token}`) : call;
      };
      expect((await probe("get", "/audit/v1/rbac/platform/config", tokens.super_admin)).status).toBe(200);
      expect((await probe("get", "/audit/v1/rbac/platform/config", tokens.viewer)).body.error.code).toBe("FORBIDDEN");
      expect((await probe("get", "/audit/v1/rbac/platform/config")).status).toBe(401);
      expect((await probe("get", "/audit/v1/rbac/platform/config", `${tokens.super_admin}x`)).status).toBe(401);
      expect((await probe("post", "/audit/v1/rbac/leagues/league-alpha-1/fixtures", tokens.league_organizer)).status).toBe(200);
      expect((await probe("post", "/audit/v1/rbac/leagues/league-alpha-2/fixtures", tokens.league_organizer)).status).toBe(403);
      expect((await probe("post", "/audit/v1/rbac/clubs/club-alpha-1/roster", tokens.club_manager)).status).toBe(200);
      expect((await probe("post", "/audit/v1/rbac/clubs/club-beta-1/products", tokens.club_manager)).status).toBe(403);
      expect((await probe("patch", "/audit/v1/rbac/players/player-alpha-1", tokens.player)).status).toBe(200);
      expect((await probe("get", "/audit/v1/rbac/clubs/club-beta-1", tokens.viewer)).status).toBe(403);
      expect((await probe("post", "/audit/v1/rbac/tenants", tokens.super_admin)).status).toBe(200);
      expect((await probe("get", "/audit/v1/rbac/clubs/club-none", tokens.super_admin)).status).toBe(404);
      expect((await api.get("/api/v1/ping")).body).toEqual({ pong: true });
    });
  });

  describe("offline sync", () => {
    it("applies, rebases, rejects and deduplicates queued actions", async () => {
      await post("/audit/v1/roster/setup", {
        league: { league_id: "lg-o", tenant_id: "tenant-alpha", sport_id: "football", transfer_window: { open: "2026-01-01", close: "2026-12-31" } },
        squads: [
          { squad_id: "oa", club_id: "c", tenant_id: "tenant-alpha", name: "A" },
          { squad_id: "ob", club_id: "d", tenant_id: "tenant-alpha", name: "B" },
        ],
        players: [{ player_id: "op", name: "O", position: "df", squad_id: "oa", role: "starter" }],
      });
      await event("s1", "sm", "match_init", { sport_id: "football", home_team_id: "t1", away_team_id: "t2" });
      await event("s2", "sm", "match_start");
      const body = {
        device_id: "dev-1",
        actions: [
          { action_id: "a2", type: "score_event", queued_at: "2026-10-17T11:01:00Z", base_version: 1, payload: { event_id: "s4", match_id: "sm", type: "score", payload: { team_id: "t2", event_type: "goal" } } },
          { action_id: "a1", type: "score_event", queued_at: "2026-10-17T11:00:00Z", base_version: 2, payload: { event_id: "s3", match_id: "sm", type: "score", payload: { team_id: "t1", event_type: "goal" } } },
          { action_id: "a3", type: "score_event", queued_at: "2026-10-17T11:02:00Z", base_version: 99, payload: { event_id: "s5", match_id: "sm", type: "score", payload: { team_id: "t1", event_type: "goal" } } },
          { action_id: "a4", type: "score_event", queued_at: "2026-10-17T11:03:00Z", base_version: 0, payload: { event_id: "s6", match_id: "none", type: "score", payload: { team_id: "t1", event_type: "goal" } } },
          { action_id: "a5", type: "roster_transfer", queued_at: "2026-10-17T11:04:00Z", base_version: 0, payload: { request_id: "otr", league_id: "lg-o", player_id: "op", type: "transfer", from_squad_id: "oa", to_squad_id: "ob", effective_date: "2026-10-17", loan_end_date: null, reason: "x", requested_by: "u" } },
          { action_id: "a6", type: "roster_transfer", queued_at: "2026-10-17T11:05:00Z", base_version: 0, payload: { request_id: "otr2", league_id: "lg-o", player_id: "op", type: "transfer", from_squad_id: "oa", to_squad_id: "ob", effective_date: "2026-10-17", loan_end_date: null, reason: "x", requested_by: "u" } },
          { action_id: "a7", type: "score_event", queued_at: "2026-10-17T11:06:00Z", base_version: 0, payload: { event_id: "bad" } },
        ],
      };
      const first = await post("/audit/v1/offline-sync", body);
      const byId = Object.fromEntries(first.body.results.map((r: { action_id: string }) => [r.action_id, r]));
      expect(byId.a1).toMatchObject({ status: "applied", resolution: "appended", processed_order: 1, server_version: 3 });
      expect(byId.a2).toMatchObject({ status: "applied", resolution: "rebased_append", processed_order: 2, server_version: 4 });
      expect(byId.a3).toMatchObject({ status: "rejected", error_code: "INVALID_BASE_VERSION" });
      expect(byId.a4).toMatchObject({ status: "rejected", error_code: "MATCH_NOT_FOUND" });
      expect(byId.a5).toMatchObject({ status: "applied", server_version: 1 });
      expect(byId.a6).toMatchObject({ status: "rejected", error_code: "NOT_IN_SQUAD" });
      expect(byId.a7).toMatchObject({ status: "rejected", error_code: "VALIDATION_ERROR" });
      expect(first.body.results[0].action_id).toBe("a2");
      const again = await post("/audit/v1/offline-sync", body);
      expect(again.body.summary).toEqual({ applied: 0, rejected: 0, duplicate: 7 });
      expect((await post("/audit/v1/offline-sync", { device_id: "d", actions: [] })).status).toBe(400);
    });
  });

  describe("mobile api", () => {
    it("serves the signed-in role views, checkout and guarded sync", async () => {
      expect((await post("/api/v1/auth/login", { email: "viewer@arenaos.test", password: "wrong" })).status).toBe(401);
      const login = async (email: string) => (await post("/api/v1/auth/login", { email, password: "ArenaOS@26" })).body.token as string;
      const viewer = await login("viewer@arenaos.test");
      const manager = await login("manager@arenaos.test");
      const organizer = await login("organizer@arenaos.test");
      const get = (path: string, token: string) => api.get(path).set("Authorization", `Bearer ${token}`);
      expect((await get("/api/v1/auth/me", viewer)).body.user.role).toBe("viewer");
      const home = await get("/api/v1/home", viewer);
      expect(home.body.tenant.name).toBe("Alpha Sports");
      expect((await get("/api/v1/leagues/league-alpha-1/fixtures", viewer)).body.fixtures).toHaveLength(7);
      expect((await get("/api/v1/leagues/league-beta-1/fixtures", viewer)).status).toBe(403);
      expect((await get("/api/v1/leagues/league-alpha-1/standings", viewer)).body.team_names["club-alpha-1"]).toBe("Alpha United");
      const match = await get("/api/v1/matches/fx-alpha-03", organizer);
      expect(match.body).toMatchObject({ status: "in_progress", can_score: true, pinned_product: { product_id: "prod-jersey-001" } });
      expect((await get("/api/v1/clubs/club-alpha-1", viewer)).body.roster.length).toBeGreaterThan(0);
      expect((await get("/api/v1/roster/squads", manager)).body.squads).toHaveLength(4);
      expect((await get("/api/v1/products", viewer)).body.products).toHaveLength(3);
      const pin = await api.post("/api/v1/matches/fx-alpha-04/pin").set("Authorization", `Bearer ${manager}`).send({ product_id: "prod-scarf-001" });
      expect(pin.body.pinned_product.product_id).toBe("prod-scarf-001");
      const bought = await api
        .post("/api/v1/checkout")
        .set("Authorization", `Bearer ${viewer}`)
        .send({ order_id: "mob-1", items: [{ variant_id: "var-scarf-001-OS", quantity: 1 }], discount_code: null, payment_token: "tok_success" });
      expect(bought.status).toBe(201);
      const auth = (token: string) => ({ Authorization: `Bearer ${token}` });
      expect((await api.get("/api/v1/orders").set(auth(viewer))).body.orders[0]).toMatchObject({ order_id: "mob-1", is_mine: true, next_statuses: [] });
      expect((await api.get("/api/v1/orders").set(auth(manager))).body.orders[0].next_statuses).toEqual(["packed", "cancelled"]);
      expect((await api.post("/api/v1/orders/mob-1/status").set(auth(viewer)).send({ status: "packed" })).status).toBe(403);
      expect((await api.post("/api/v1/orders/mob-1/status").set(auth(manager)).send({ status: "delivered" })).body.error.code).toBe("ILLEGAL_TRANSITION");
      const stockBefore = (await get("/api/v1/products", viewer)).body.products.find((p: { product_id: string }) => p.product_id === "prod-scarf-001").variants[0].stock;
      const cancelled = await api.post("/api/v1/orders/mob-1/status").set(auth(manager)).send({ status: "cancelled" });
      expect(cancelled.body).toMatchObject({ status: "cancelled", history: [{ from_status: "paid", to_status: "cancelled" }] });
      expect(cancelled.body.refund_id).toMatch(/^ref_/);
      const stockAfter = (await get("/api/v1/products", viewer)).body.products.find((p: { product_id: string }) => p.product_id === "prod-scarf-001").variants[0].stock;
      expect(stockAfter).toBe(stockBefore + 1);
      expect((await api.post("/api/v1/orders/none/status").set(auth(manager)).send({ status: "packed" })).status).toBe(404);
      const scheduled = await api
        .post("/api/v1/variants/var-scarf-001-OS/price-schedule")
        .set(auth(manager))
        .send({ price_minor: 99000, effective_from: "2026-01-01T00:00:00Z" });
      expect(scheduled.status).toBe(201);
      const repriced = (await get("/api/v1/products", viewer)).body.products.find((p: { product_id: string }) => p.product_id === "prod-scarf-001");
      expect(repriced.variants[0].price_minor).toBe(99000);
      expect((await api.post("/api/v1/variants/var-scarf-001-OS/price-schedule").set(auth(viewer)).send({ price_minor: 1, effective_from: "2026-01-01T00:00:00Z" })).status).toBe(403);
      const sync = await api
        .post("/api/v1/sync")
        .set("Authorization", `Bearer ${viewer}`)
        .send({
          device_id: "phone",
          actions: [{ action_id: "v1", type: "score_event", queued_at: "2026-10-17T11:00:00Z", base_version: 2, payload: { event_id: "vx", match_id: "fx-alpha-03", type: "score", payload: { team_id: "club-alpha-1", event_type: "goal" } } }],
        });
      expect(sync.body.results[0]).toMatchObject({ status: "rejected", error_code: "FORBIDDEN" });
    });
  });
});
