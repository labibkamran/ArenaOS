// Part II contract checks against a real PostgreSQL: reset seed, stream keys and the media publish hook
import request from "supertest";
import { mkdtemp, mkdir, writeFile } from "fs/promises";
import { tmpdir } from "os";
import path from "path";
import { afterAll, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";
import { app } from "../src/app";
import { pool } from "../src/config/db";
import { env } from "../src/config/env";
import { migrate, resetBaseline } from "../src/services/resetService";
import { signRecord } from "../src/services/signatureService";
import { attachLiveSockets } from "../src/services/liveSocketService";
import { AddressInfo } from "net";
import { WebSocket } from "ws";

const hasDatabase = Boolean(process.env.DATABASE_URL);
const api = request(app);
const post = (path: string, body: unknown) => api.post(path).send(body as object);
const sign = (id: string, payload: unknown) => signRecord(id, payload, env.liveSigningSalt);

describe.skipIf(!hasDatabase)("Part II integration", () => {
  beforeAll(async () => {
    await migrate();
  });
  beforeEach(async () => {
    await resetBaseline({ seed: 42, stock: {} });
  });
  afterAll(async () => {
    await pool.end();
  });

  describe("reset seed", () => {
    it("seeds match-m1 live at 1-0, player-beta-2, QR mappings and the guest token", async () => {
      const score = await api.get("/audit/v1/score/match-m1");
      expect(score.body).toMatchObject({ status: "in_progress" });
      const players = await pool.query("SELECT club_id FROM players WHERE player_id = 'player-beta-2'");
      expect(players.rows[0].club_id).toBe("club-beta-1");
      const qr = await pool.query("SELECT entity_id, short_code, scan_count FROM qr_codes ORDER BY entity_id");
      expect(qr.rows).toEqual([
        { entity_id: "club-alpha-1", short_code: "c-alpha-1", scan_count: 0 },
        { entity_id: "match-m1", short_code: "m1-live", scan_count: 0 },
        { entity_id: "player-alpha-1", short_code: "p-alpha-1", scan_count: 0 },
      ]);
      const guest = await pool.query("SELECT status FROM guest_tokens WHERE guest_token = 'guest_anon_tok_7721'");
      expect(guest.rows[0].status).toBe("active");
    });
  });

  describe("stream keys", () => {
    const rotate = { action: "rotate", player_id: "player-alpha-1", label: "OBS-Main-Desk", stream_key_override: "sk_live_9f83a1b2c3d4e5f6" };

    it("rotates with the override and signs the four-key payload", async () => {
      const response = await post("/audit/v1/stream/key", rotate);
      expect(response.status).toBe(200);
      expect(response.body).toEqual({
        player_id: "player-alpha-1",
        label: "OBS-Main-Desk",
        stream_key: "sk_live_9f83a1b2c3d4e5f6",
        status: "active",
        ingest_endpoints: {
          rtmp: "rtmp://localhost:1935/live/sk_live_9f83a1b2c3d4e5f6",
          webrtc: "http://localhost:8889/live/sk_live_9f83a1b2c3d4e5f6/whip",
        },
        playback_url: "http://localhost:8888/live/sk_live_9f83a1b2c3d4e5f6/index.m3u8",
        signature: sign("sk_live_9f83a1b2c3d4e5f6", {
          action: "rotate",
          player_id: "player-alpha-1",
          status: "active",
          stream_key: "sk_live_9f83a1b2c3d4e5f6",
        }),
      });
    });

    it("generates a fresh key with 201, replaces the old one and revokes with nulls", async () => {
      const first = await post("/audit/v1/stream/key", { action: "generate", player_id: "player-alpha-2" });
      expect(first.status).toBe(201);
      expect(first.body.stream_key).toMatch(/^sk_live_[a-f0-9]{16}$/);
      expect(first.body.label).toBe("default");
      const second = await post("/audit/v1/stream/key", { action: "generate", player_id: "player-alpha-2" });
      expect(second.body.stream_key).not.toBe(first.body.stream_key);
      expect((await post("/media/auth", { action: "publish", path: `live/${first.body.stream_key}` })).body.error.code).toBe("KEY_REVOKED");

      const revoked = await post("/audit/v1/stream/key", { action: "revoke", player_id: "player-alpha-2" });
      expect(revoked.status).toBe(200);
      expect(revoked.body).toMatchObject({ stream_key: second.body.stream_key, status: "revoked", ingest_endpoints: null, playback_url: null });
      expect(revoked.body.signature).toBe(
        sign(second.body.stream_key, { action: "revoke", player_id: "player-alpha-2", status: "revoked", stream_key: second.body.stream_key }),
      );
      const publish = await post("/media/auth", { action: "publish", path: `live/${second.body.stream_key}` });
      expect(publish.status).toBe(409);
      expect((await post("/media/auth", { action: "read", path: "live/anything" })).status).toBe(200);
    });

    it("authorizes publishing only for an active key", async () => {
      await post("/audit/v1/stream/key", rotate);
      expect((await post("/media/auth", { action: "publish", path: "live/sk_live_9f83a1b2c3d4e5f6" })).status).toBe(200);
      expect((await post("/media/auth", { action: "publish", path: "live/sk_live_unknown" })).status).toBe(404);
    });

    it("applies validation, then not-found ordering", async () => {
      const invalid = await post("/audit/v1/stream/key", { action: "pause", player_id: "player-alpha-1" });
      expect(invalid.status).toBe(400);
      expect(invalid.body.error.details.fields).toContain("action");
      const missing = await post("/audit/v1/stream/key", { action: "rotate", player_id: "player-zz" });
      expect(missing.body.error.code).toBe("PLAYER_NOT_FOUND");
      const noKey = await post("/audit/v1/stream/key", { action: "revoke", player_id: "player-beta-1" });
      expect(noKey.status).toBe(404);
      expect(noKey.body.error.code).toBe("STREAM_NOT_FOUND");
      expect((await post("/audit/v1/stream/key", { action: "rotate", player_id: "player-alpha-1", label: "" })).status).toBe(400);
    });
  });

  describe("dynamic QR", () => {
    it("resolves match-m1, counts scans unless inspected and signs the live route", async () => {
      const first = await api.get("/audit/v1/qr/match-m1");
      expect(first.status).toBe(200);
      expect(first.body).toEqual({
        entity_id: "match-m1",
        entity_type: "match",
        entity_status: "in_progress",
        short_url: "http://localhost:8080/q/m1-live",
        target_route: "/web/matches/match-m1/live",
        deep_link_uri: "arenaos://entity/match-m1",
        scan_count: 1,
        export_formats: {
          svg: "http://localhost:8080/audit/v1/qr/match-m1/export.svg",
          png: "http://localhost:8080/audit/v1/qr/match-m1/export.png",
          pdf: "http://localhost:8080/audit/v1/qr/match-m1/export.pdf",
        },
        signature: sign("match-m1", { entity_id: "match-m1", short_url: "http://localhost:8080/q/m1-live", target_route: "/web/matches/match-m1/live" }),
      });
      expect((await api.get("/audit/v1/qr/match-m1?inspect=true")).body.scan_count).toBe(1);
      const redirect = await api.get("/q/m1-live").set("User-Agent", "Mozilla/5.0 (Linux; Android 15) Mobile");
      expect(redirect.status).toBe(302);
      expect(redirect.headers.location).toBe("/web/matches/match-m1/live");
      expect((await api.get("/audit/v1/qr/match-m1?inspect=true")).body.scan_count).toBe(2);
      const buckets = await pool.query("SELECT device_family, scans FROM qr_scan_buckets WHERE entity_id = 'match-m1' ORDER BY device_family");
      expect(buckets.rows).toEqual([
        { device_family: "desktop", scans: 1 },
        { device_family: "mobile", scans: 1 },
      ]);
    });

    it("keeps the short URL but mutates the target route and signature as the match state changes", async () => {
      const live = (await api.get("/audit/v1/qr/match-m1?inspect=true")).body;
      await post("/audit/v1/events", { event_id: "m1-end", match_id: "match-m1", type: "match_end", payload: {} });
      const done = (await api.get("/audit/v1/qr/match-m1?inspect=true")).body;
      expect(done.short_url).toBe(live.short_url);
      expect(done.target_route).toBe("/web/matches/match-m1/vod");
      expect(done.signature).not.toBe(live.signature);
      expect((await api.get("/audit/v1/qr/fx-alpha-04?inspect=true")).body.target_route).toBe("/web/matches/fx-alpha-04/preview");
      await post("/audit/v1/events", { event_id: "fx4-pp", match_id: "fx-alpha-04", type: "match_postpone", payload: {} });
      expect((await api.get("/audit/v1/qr/fx-alpha-04")).body.target_route).toBe("/web/matches/fx-alpha-04/notice?state=postponed");
    });

    it("routes players, clubs and co-streams, exports three formats and 404s unknown ids", async () => {
      expect((await api.get("/audit/v1/qr/player-alpha-1")).body).toMatchObject({ short_url: "http://localhost:8080/q/p-alpha-1", target_route: "/web/players/player-alpha-1" });
      expect((await api.get("/audit/v1/qr/club-alpha-1")).body.target_route).toBe("/web/clubs/club-alpha-1");
      const generated = (await api.get("/audit/v1/qr/player-beta-2")).body;
      expect(generated.short_url).toMatch(/^http:\/\/localhost:8080\/q\/q-[a-f0-9]{10}$/);
      expect((await api.get(generated.short_url.replace("http://localhost:8080", ""))).headers.location).toBe("/web/players/player-beta-2");
      const missing = await api.get("/audit/v1/qr/match-nope");
      expect(missing.status).toBe(404);
      expect(missing.body.error.code).toBe("QR_NOT_FOUND");
      expect((await api.get("/q/unknown")).body.error.code).toBe("QR_NOT_FOUND");

      const svg = await api.get("/audit/v1/qr/match-m1/export.svg").buffer(true);
      expect(svg.headers["content-type"]).toBe("image/svg+xml");
      expect(String(svg.body)).toMatch(/^<svg|^<\?xml/);
      const png = await api.get("/audit/v1/qr/match-m1/export.png").buffer(true);
      expect(png.headers["content-type"]).toBe("image/png");
      expect(Buffer.from(png.body).subarray(0, 8).toString("hex")).toBe("89504e470d0a1a0a");
      const pdf = await api.get("/audit/v1/qr/match-m1/export.pdf").buffer(true);
      expect(pdf.headers["content-type"]).toBe("application/pdf");
      expect(Buffer.from(pdf.body).subarray(0, 5).toString()).toBe("%PDF-");
      expect((await api.get("/audit/v1/qr/match-m1/export.gif")).status).toBe(400);
      expect((await api.get("/audit/v1/qr/nope/export.svg")).status).toBe(404);
    });
  });

  describe("guest boundary and cart merge", () => {
    const guest = { Authorization: "Bearer guest_anon_tok_7721" };
    const merge = { guest_token: "guest_anon_tok_7721", registered_user_id: "player-alpha-1", guest_cart: [{ variant_id: "var-jersey-001-L", quantity: 1 }], test_write_block: true };

    it("rejects guest writes on chat, checkout and events with GUEST_WRITE_FORBIDDEN", async () => {
      for (const path of ["/api/v1/chat", "/audit/v1/checkout", "/audit/v1/events", "/api/v1/checkout", "/audit/v1/stream/key"]) {
        const response = await api.post(path).set(guest).send({});
        expect(response.status, path).toBe(403);
        expect(response.body.error).toEqual({
          code: "GUEST_WRITE_FORBIDDEN",
          message: "Anonymous guest tokens cannot perform write mutations.",
          details: { guest_token: "guest_anon_tok_7721" },
        });
      }
      expect((await api.get("/audit/v1/qr/match-m1?inspect=true").set(guest)).status).toBe(200);
      expect((await post("/api/v1/chat", { chat_room_id: "chat-x", text: "hi" })).status).toBe(401);
      const login = await api.post("/api/v1/auth/login").set(guest).send({ email: "player@arenaos.test", password: "ArenaOS@26" });
      expect(login.status).toBe(200);
    });

    it("merges atomically, signs the result and replays idempotently", async () => {
      const first = await post("/audit/v1/guest/cart-merge", merge);
      expect(first.status).toBe(200);
      expect(first.body).toEqual({
        guest_token: "guest_anon_tok_7721",
        write_block_verified: true,
        write_rejection_code: 403,
        cart_merged: true,
        active_cart: {
          user_id: "player-alpha-1",
          currency: "PKR",
          total_items: 1,
          subtotal_minor: 450000,
          items: [{ variant_id: "var-jersey-001-L", quantity: 1, unit_price_minor: 450000 }],
        },
        signature: sign("guest_anon_tok_7721", {
          cart_merged: true,
          guest_token: "guest_anon_tok_7721",
          registered_user_id: "player-alpha-1",
          total_items: 1,
          write_rejection_code: 403,
        }),
      });
      const replays = await Promise.all([post("/audit/v1/guest/cart-merge", merge), post("/audit/v1/guest/cart-merge", merge)]);
      for (const replay of replays) {
        expect(replay.status).toBe(200);
        expect(replay.body.active_cart.total_items).toBe(1);
        expect(replay.body.signature).toBe(first.body.signature);
      }
      const other = await post("/audit/v1/guest/cart-merge", { ...merge, registered_user_id: "player-alpha-2" });
      expect(other.status).toBe(409);
      expect(other.body.error.code).toBe("GUEST_TOKEN_ALREADY_MERGED");
      expect((await api.get("/audit/v1/inventory/var-jersey-001-L")).body.stock).toBe(5);
    });

    it("sums into an existing cart line and enforces 400, 404 and stock order", async () => {
      await post("/audit/v1/guest/cart-merge", { ...merge, guest_token: "guest_a", guest_cart: [{ variant_id: "var-jersey-001-L", quantity: 2 }] });
      const summed = await post("/audit/v1/guest/cart-merge", { ...merge, guest_token: "guest_b", guest_cart: [{ variant_id: "var-jersey-001-L", quantity: 3 }] });
      expect(summed.body.active_cart).toMatchObject({ total_items: 5, subtotal_minor: 2250000 });
      const over = await post("/audit/v1/guest/cart-merge", { ...merge, guest_token: "guest_c" });
      expect(over.status).toBe(409);
      expect(over.body.error).toMatchObject({ code: "OUT_OF_STOCK", details: { variant_id: "var-jersey-001-L" } });
      expect((await post("/audit/v1/guest/cart-merge", { ...merge, guest_token: "anon_1" })).status).toBe(400);
      expect((await post("/audit/v1/guest/cart-merge", { ...merge, guest_cart: [] })).status).toBe(400);
      expect((await post("/audit/v1/guest/cart-merge", { ...merge, registered_user_id: "player-zz" })).body.error.code).toBe("PLAYER_NOT_FOUND");
      const variant = await post("/audit/v1/guest/cart-merge", { ...merge, guest_cart: [{ variant_id: "var-nope", quantity: 1 }] });
      expect(variant.body.error.code).toBe("VARIANT_NOT_FOUND");
      const noBlock = await post("/audit/v1/guest/cart-merge", { ...merge, guest_token: "guest_d", registered_user_id: "player-beta-1", test_write_block: false });
      expect(noBlock.body).toMatchObject({ write_block_verified: true, write_rejection_code: 403 });
    });

    it("issues guest tokens and stages guest cart items", async () => {
      const issued = await post("/api/v1/guest/token", {});
      expect(issued.status).toBe(201);
      expect(issued.body.guest_token).toMatch(/^guest_anon_tok_[a-f0-9]{12}$/);
      const auth = { Authorization: `Bearer ${issued.body.guest_token}` };
      const staged = await api.post("/api/v1/guest/cart").set(auth).send({ variant_id: "var-jersey-001-L", quantity: 1 });
      expect(staged.body).toEqual({ guest_token: issued.body.guest_token, total_items: 1 });
      expect((await api.get("/api/v1/guest/cart").set(auth)).body.total_items).toBe(1);
      expect((await api.get("/api/v1/guest/cart")).status).toBe(401);
    });
  });

  describe("co-stream sessions", () => {
    const body = {
      session_id: "cs-session-101",
      host_player_id: "player-alpha-1",
      participants: ["player-alpha-1", "player-alpha-2", "player-beta-1", "player-beta-2"],
      layout: "grid_4",
      simulate_host_drop: true,
    };

    it("creates with 201, replays with 200 and signs the six-key payload", async () => {
      const created = await post("/audit/v1/costream/session", body);
      expect(created.status).toBe(201);
      expect(created.body).toMatchObject({ session_id: "cs-session-101", status: "active", active_host: "player-alpha-2", participant_count: 3 });
      expect(created.body.signature).toBe(
        sign("cs-session-101", {
          active_host: "player-alpha-2",
          handoff_occurred: true,
          layout: "grid_4",
          participant_count: 3,
          session_id: "cs-session-101",
          status: "active",
        }),
      );
      const replay = await post("/audit/v1/costream/session", body);
      expect(replay.status).toBe(200);
      expect(replay.body.signature).toBe(created.body.signature);
      expect((await api.get("/audit/v1/qr/cs-session-101")).body.target_route).toBe("/web/costream/cs-session-101");
      const full = await post("/audit/v1/costream/session", { ...body, session_id: "cs-2", participants: [...body.participants, "player-alpha-1x"] });
      expect(full.body.error.code).toBe("PLAYER_NOT_FOUND");
      expect((await post("/audit/v1/costream/session", { ...body, participants: "x" })).status).toBe(400);
    });
  });

  describe("moderation, DLQ, metrics and privacy", () => {
    const probe = {
      chat_room_id: "chat-cs-session-101",
      incoming_messages: [
        { message_id: "msg-1", sender: "user-guest-1", text: "Clean sports commentary" },
        { message_id: "msg-2", sender: "user-spammer", text: "Watch this illegal stream b@d_w0rd now!" },
        { message_id: "msg-3", sender: "user-flooder", text: "GOAL! AAAA!!!" },
      ],
      check_dlq: true,
      simulate_failed_notifications: 0,
    };

    it("matches the contract example and survives ten concurrent moderators", async () => {
      const responses = await Promise.all(Array.from({ length: 10 }, () => post("/audit/v1/moderation/test", probe)));
      for (const response of responses) {
        expect(response.status).toBe(200);
        expect(response.body).toMatchObject({
          chat_room_id: "chat-cs-session-101",
          kicked_users: ["user-spammer"],
          muted_users: ["user-flooder"],
          dlq_status: { queue_depth: 0, undelivered_events: [] },
        });
        expect(response.body.filtered_messages[1].text).toBe("Watch this illegal stream *** now!");
      }
      const sanctions = await pool.query("SELECT user_id, kind FROM chat_sanctions ORDER BY user_id");
      expect(sanctions.rows).toEqual([
        { user_id: "user-flooder", kind: "muted" },
        { user_id: "user-spammer", kind: "kicked" },
      ]);
      const history = await api.get("/api/v1/chat/chat-cs-session-101");
      expect(history.body.messages.map((message: { message_id: string }) => message.message_id)).toEqual(["msg-1", "msg-2"]);
    });

    it("retries failed notifications into the DLQ and exposes Prometheus metrics", async () => {
      const failed = await post("/audit/v1/moderation/test", { ...probe, incoming_messages: [], simulate_failed_notifications: 2 });
      expect(failed.body.dlq_status.queue_depth).toBe(2);
      expect(failed.body.dlq_status.undelivered_events[0]).toMatchObject({ attempts: 3 });
      expect(failed.body.signature).toBe(sign("chat-cs-session-101", { chat_room_id: "chat-cs-session-101", flagged_count: 0, kicked_users: [], queue_depth: 2 }));
      await api.get("/audit/v1/qr/match-m1");
      const metrics = await api.get("/metrics");
      expect(metrics.headers["content-type"]).toBe("text/plain; version=0.0.4");
      for (const name of ["nascon_active_ws_connections", "nascon_active_streams_total", "nascon_stream_bitrate_kbps", "nascon_dlq_depth 2", "nascon_qr_scans_total 1"]) {
        expect(metrics.text).toContain(name);
      }
    });

    it("anonymizes a user and wipes linked guest tokens", async () => {
      await post("/audit/v1/guest/cart-merge", { guest_token: "guest_anon_tok_7721", registered_user_id: "player-alpha-1", guest_cart: [{ variant_id: "var-jersey-001-L", quantity: 1 }] });
      const erased = await api.delete("/audit/v1/privacy/user/player-alpha-1");
      expect(erased.body).toEqual({ user_id: "player-alpha-1", status: "anonymized", pii_retained: false, tokens_wiped: true });
      const player = await pool.query("SELECT name FROM players WHERE player_id = 'player-alpha-1'");
      expect(player.rows[0].name).toBe("Anonymized player");
      const user = await pool.query("SELECT email FROM users WHERE player_id = 'player-alpha-1'");
      expect(user.rows[0].email).toMatch(/@anonymized\.invalid$/);
      const token = await pool.query("SELECT status, merged_user_id FROM guest_tokens WHERE guest_token = 'guest_anon_tok_7721'");
      expect(token.rows[0]).toEqual({ status: "wiped", merged_user_id: null });
      expect((await api.delete("/audit/v1/privacy/user/nobody")).status).toBe(404);
    });
  });

  describe("guest web player and live sockets", () => {
    const testIds = [
      "guest-video-player",
      "live-score-banner",
      "pinned-merch-card",
      "add-to-guest-cart-btn",
      "guest-cart-count",
      "chat-message-list",
      "chat-input-field",
      "chat-send-btn",
      "progressive-auth-modal",
    ];

    it("serves the shell with all nine data-testid hooks on live and co-stream routes", async () => {
      for (const path of ["/web/matches/match-m1/live", "/web/costream/cs-session-101"]) {
        const page = await api.get(path);
        expect(page.status).toBe(200);
        expect(page.headers["content-type"]).toContain("text/html");
        for (const id of testIds) expect(page.text, `${path} ${id}`).toContain(`data-testid="${id}"`);
        expect(page.text).toMatch(/data-testid="progressive-auth-modal"[^>]*hidden/);
      }
      expect((await api.get("/web/assets/app.js")).status).toBe(200);
      expect((await api.get("/web/vendor/hls.min.js")).status).toBe(200);
    });

    it("exposes read-only guest views for match, co-stream, player and club", async () => {
      const match = await api.get("/api/v1/guest/matches/match-m1");
      expect(match.body).toMatchObject({ status: "in_progress", score_text: "1 - 0", chat_room_id: "chat-match-m1" });
      expect(match.body.pinned_merch.variants.map((variant: { variant_id: string }) => variant.variant_id)).toEqual(["var-jersey-001-L", "var-jersey-001-M"]);
      expect((await api.get("/api/v1/guest/costream/cs-none")).status).toBe(404);
      await post("/audit/v1/costream/session", { session_id: "cs-session-101", host_player_id: "player-alpha-1", participants: ["player-alpha-1", "player-alpha-2"] });
      expect((await api.get("/api/v1/guest/costream/cs-session-101")).body).toMatchObject({ chat_room_id: "chat-cs-session-101", participant_count: 2 });
      expect((await api.get("/api/v1/guest/players/player-alpha-1")).body).toMatchObject({ club_name: "Alpha United", followers: 0 });
      expect((await api.get("/api/v1/guest/clubs/club-beta-1")).body.players).toHaveLength(2);
    });

    it("lets a signed-in member chat and merges the staged guest cart once", async () => {
      const issued = (await post("/api/v1/guest/token", {})).body.guest_token;
      await api.post("/api/v1/guest/cart").set({ Authorization: `Bearer ${issued}` }).send({ variant_id: "var-jersey-001-L", quantity: 2 });
      const login = await post("/api/v1/auth/login", { email: "player@arenaos.test", password: "ArenaOS@26" });
      const member = { Authorization: `Bearer ${login.body.token}` };
      const merged = await api.post("/api/v1/cart/merge").set(member).send({ guest_token: issued });
      expect(merged.body.active_cart).toMatchObject({ user_id: "player-alpha-1", total_items: 2 });
      expect((await api.post("/api/v1/cart/merge").set(member).send({ guest_token: issued })).body.active_cart.total_items).toBe(2);
      const chat = await api.post("/api/v1/chat").set(member).send({ chat_room_id: "chat-match-m1", text: "what a sc@m" });
      expect(chat.status).toBe(201);
      expect(chat.body.message).toMatchObject({ text: "what a ***", flagged: true });
      const blocked = await api.post("/api/v1/chat").set(member).send({ chat_room_id: "chat-match-m1", text: "again" });
      expect(blocked.status).toBe(403);
    });

    it("pushes a new score to 25 WebSocket clients within 500 ms", async () => {
      const server = app.listen(0);
      attachLiveSockets(server);
      const port = (server.address() as AddressInfo).port;
      const clients = await Promise.all(
        Array.from({ length: 25 }, () => new Promise<{ socket: WebSocket; messages: string[] }>((resolve) => {
          const socket = new WebSocket(`ws://127.0.0.1:${port}/ws/matches/match-m1`);
          const messages: string[] = [];
          socket.on("message", (data) => {
            messages.push(String(data));
            if (messages.length === 1) resolve({ socket, messages });
          });
        })),
      );
      expect(JSON.parse(clients[0].messages[0]).score_text).toBe("1 - 0");
      const started = Date.now();
      await post("/audit/v1/events", { event_id: "m1-goal-2", match_id: "match-m1", type: "score", payload: { team_id: "club-alpha-1", event_type: "goal" } });
      await Promise.all(clients.map(({ messages }) => new Promise<void>((resolve) => {
        const check = () => (messages.length > 1 ? resolve() : setTimeout(check, 5));
        check();
      })));
      expect(Date.now() - started).toBeLessThan(500);
      for (const { messages } of clients) expect(JSON.parse(messages[1]).score_text).toBe("2 - 0");
      expect((await api.get("/metrics")).text).toContain("nascon_active_ws_connections 25");
      clients.forEach(({ socket }) => socket.close());
      await new Promise((resolve) => server.close(resolve));
    });
  });

  describe("co-stream controls, follow graph and notifications", () => {
    const loginAs = async (email: string) => (await post("/api/v1/auth/login", { email, password: "ArenaOS@26" })).body.token as string;
    const startSession = () =>
      post("/audit/v1/costream/session", { session_id: "cs-session-101", host_player_id: "player-alpha-1", participants: ["player-alpha-1", "player-alpha-2", "player-beta-1"], layout: "grid_4" });

    it("hands hosting to the next participant within 1.5 s when the host's presence socket drops", async () => {
      await startSession();
      const server = app.listen(0);
      attachLiveSockets(server);
      const port = (server.address() as AddressInfo).port;
      const token = await loginAs("player@arenaos.test");
      const presence = new WebSocket(`ws://127.0.0.1:${port}/ws/costream/cs-session-101?token=${token}`);
      await new Promise((resolve) => presence.once("message", resolve));
      const dropped = Date.now();
      presence.terminate();
      let session: Record<string, unknown> = {};
      for (let i = 0; i < 30 && session.active_host !== "player-alpha-2"; i++) {
        await new Promise((resolve) => setTimeout(resolve, 50));
        session = (await api.get("/api/v1/guest/costream/cs-session-101")).body;
      }
      expect(Date.now() - dropped).toBeLessThan(1500);
      expect(session).toMatchObject({ active_host: "player-alpha-2", handoff_occurred: true, participant_count: 2, chat_room_id: "chat-cs-session-101" });
      const rejected = new WebSocket(`ws://127.0.0.1:${port}/ws/costream/cs-session-101?token=bad`);
      await new Promise((resolve) => rejected.once("error", resolve));
      await new Promise((resolve) => server.close(resolve));
    });

    it("lets only the host invite, mute, spotlight and kick, with signed single-player invites", async () => {
      await post("/audit/v1/costream/session", { session_id: "cs-session-101", host_player_id: "player-alpha-1", participants: ["player-alpha-1", "player-alpha-2"], layout: "grid_4" });
      const host = { Authorization: `Bearer ${await loginAs("player@arenaos.test")}` };
      const manager = { Authorization: `Bearer ${await loginAs("manager@arenaos.test")}` };
      expect((await api.post("/api/v1/costream/cs-session-101/invites").set(manager).send({ player_id: "player-beta-1" })).status).toBe(403);
      const invite = await api.post("/api/v1/costream/cs-session-101/invites").set(host).send({ player_id: "player-beta-1" });
      expect(invite.status).toBe(201);
      expect(invite.body.invite_token).toMatch(/^player-beta-1\.\d+\.[a-f0-9]{64}$/);
      const tampered = invite.body.invite_token.replace(/.$/, (c: string) => (c === "a" ? "b" : "a"));
      await pool.query("UPDATE users SET player_id = 'player-beta-1', tenant_id = 'tenant-beta', club_id = 'club-beta-1' WHERE user_id = 'user-viewer'");
      const guest = { Authorization: `Bearer ${await loginAs("viewer@arenaos.test")}` };
      expect((await api.post("/api/v1/costream/cs-session-101/join").set(guest).send({ invite_token: tampered })).status).toBe(403);
      const joined = await api.post("/api/v1/costream/cs-session-101/join").set(guest).send({ invite_token: invite.body.invite_token });
      expect(joined.body).toMatchObject({ participant_count: 3, active_participants: ["player-alpha-1", "player-alpha-2", "player-beta-1"] });
      const muted = await api.post("/api/v1/costream/cs-session-101/moderate").set(host).send({ action: "mute", player_id: "player-alpha-2" });
      expect(muted.body.controls.muted).toEqual(["player-alpha-2"]);
      const spot = await api.post("/api/v1/costream/cs-session-101/moderate").set(host).send({ action: "spotlight", player_id: "player-beta-1" });
      expect(spot.body).toMatchObject({ layout: "spotlight", controls: { spotlight: "player-beta-1" } });
      const kicked = await api.post("/api/v1/costream/cs-session-101/moderate").set(host).send({ action: "kick", player_id: "player-alpha-2" });
      expect(kicked.body).toMatchObject({ participant_count: 2, controls: { muted: [] } });
      expect((await api.post("/api/v1/costream/cs-session-101/moderate").set(guest).send({ action: "kick", player_id: "player-alpha-1" })).status).toBe(403);
    });

    it("keeps follower counts exact under concurrent follow/unfollow bursts and blocks guests", async () => {
      const tokens = await Promise.all(["player@arenaos.test", "manager@arenaos.test", "organizer@arenaos.test"].map(loginAs));
      const burst = tokens.flatMap((token) =>
        Array.from({ length: 10 }, (_, i) =>
          i % 2 === 0
            ? api.post("/api/v1/athletes/player-alpha-2/follow").set({ Authorization: `Bearer ${token}` })
            : api.delete("/api/v1/athletes/player-alpha-2/follow").set({ Authorization: `Bearer ${token}` }),
        ),
      );
      await Promise.all(burst);
      await Promise.all(tokens.map((token) => api.post("/api/v1/athletes/player-alpha-2/follow").set({ Authorization: `Bearer ${token}` })));
      const profile = await api.get("/api/v1/guest/players/player-alpha-2");
      expect(profile.body.followers).toBe(3);
      const rows = await pool.query("SELECT count(*)::int AS n FROM follows WHERE athlete_id = 'player-alpha-2'");
      expect(rows.rows[0].n).toBe(3);
      expect((await api.post("/api/v1/athletes/player-alpha-2/follow").set({ Authorization: "Bearer guest_anon_tok_7721" })).body.error.code).toBe("GUEST_WRITE_FORBIDDEN");
      const unfollow = await api.delete("/api/v1/athletes/player-alpha-2/follow").set({ Authorization: `Bearer ${tokens[0]}` });
      expect(unfollow.body).toMatchObject({ followers: 2, is_following: false });
    });

    it("builds the athlete career record from the Phase I event log", async () => {
      const profile = await api.get("/api/v1/guest/players/player-alpha-1");
      expect(profile.body).toMatchObject({ club_id: "club-alpha-1", career: { played: 1, won: 1, drawn: 0, lost: 0 }, vod_archive: [] });
      expect(profile.body.upcoming_fixtures.map((fixture: { match_id: string }) => fixture.match_id)).toContain("fx-alpha-05");
    });

    it("pushes order status changes to the customer's notification socket", async () => {
      const server = app.listen(0);
      attachLiveSockets(server);
      const port = (server.address() as AddressInfo).port;
      const playerToken = await loginAs("player@arenaos.test");
      const checkout = await api
        .post("/api/v1/checkout")
        .set({ Authorization: `Bearer ${playerToken}` })
        .send({ order_id: "ord-notify-1", items: [{ variant_id: "var-jersey-001-L", quantity: 1 }], payment_token: "tok_success" });
      expect(checkout.status).toBe(201);
      const socket = new WebSocket(`ws://127.0.0.1:${port}/ws/notifications?token=${playerToken}`);
      await new Promise((resolve) => socket.once("open", resolve));
      const received = new Promise<string>((resolve) => socket.once("message", (data) => resolve(String(data))));
      const managerToken = await loginAs("manager@arenaos.test");
      await api.post("/api/v1/orders/ord-notify-1/status").set({ Authorization: `Bearer ${managerToken}` }).send({ status: "packed" });
      expect(JSON.parse(await received)).toMatchObject({ type: "order_status", order_id: "ord-notify-1", from: "paid", to: "packed" });
      socket.close();
      await new Promise((resolve) => server.close(resolve));
    });
  });

  describe("recording to object storage and VOD", () => {
    it("uploads a finished segment to MinIO with a signed PUT, indexes it and lists it in the VOD archive", async () => {
      const dir = await mkdtemp(path.join(tmpdir(), "rec-"));
      Object.assign(env, { storageUrl: "http://minio.test:9000", storageAccessKey: "ak", storageSecretKey: "sk", recordingsDir: dir });
      const key = (await post("/audit/v1/stream/key", { action: "generate", player_id: "player-alpha-2" })).body.stream_key;
      await mkdir(path.join(dir, "live", key), { recursive: true });
      const segment = path.join(dir, "live", key, "2026-10-18_12-00-00-000000.mp4");
      await writeFile(segment, Buffer.from("fake-mp4-bytes"));
      const calls: { url: string; method: string; auth: string }[] = [];
      const realFetch = globalThis.fetch;
      vi.stubGlobal("fetch", async (url: URL | string, init: RequestInit) => {
        calls.push({ url: String(url), method: String(init.method), auth: String((init.headers as Record<string, string>).authorization) });
        return String(url).endsWith(".mp4") && init.method === "GET" ? new Response("fake-mp4-bytes", { status: 200 }) : new Response(null, { status: 200 });
      });
      try {
        const indexed = await api.post(`/media/recordings?path=live/${key}&segment=${encodeURIComponent(segment)}`);
        expect(indexed.status).toBe(201);
        expect(indexed.body).toMatchObject({ player_id: "player-alpha-2", bytes: 14, object_key: `${key}/2026-10-18_12-00-00-000000.mp4` });
        expect(calls.map((call) => `${call.method} ${new URL(call.url).pathname}`)).toEqual(["PUT /nascon-vod", `PUT /nascon-vod/${key}/2026-10-18_12-00-00-000000.mp4`]);
        expect(calls[1].auth).toMatch(/^AWS4-HMAC-SHA256 Credential=ak\//);
        const archive = (await api.get("/api/v1/guest/players/player-alpha-2")).body.vod_archive;
        expect(archive).toEqual([expect.objectContaining({ vod_id: indexed.body.vod_id, url: indexed.body.url })]);
        const vod = await api.get(indexed.body.url).buffer(true);
        expect(vod.headers["content-type"]).toBe("video/mp4");
        expect((await api.post(`/media/recordings?path=live/${key}&segment=/etc/passwd`)).status).toBe(400);
        expect((await api.post(`/media/recordings?path=live/sk_live_nope&segment=${encodeURIComponent(segment)}`)).status).toBe(404);
        expect((await api.get("/vod/999999")).status).toBe(404);
      } finally {
        vi.stubGlobal("fetch", realFetch);
        Object.assign(env, { storageUrl: "", storageAccessKey: "", storageSecretKey: "" });
      }
      expect((await api.post(`/media/recordings?path=live/${key}&segment=${encodeURIComponent(segment)}`)).status).toBe(503);
    });
  });

  describe("member live endpoints for the app", () => {
    it("lets a player manage their own key, host a co-stream, scan a QR code and list players", async () => {
      const login = await post("/api/v1/auth/login", { email: "player@arenaos.test", password: "ArenaOS@26" });
      const auth = { Authorization: `Bearer ${login.body.token}` };
      const key = await api.post("/api/v1/stream/key").set(auth).send({ action: "generate" });
      expect(key.status).toBe(201);
      expect(key.body).toMatchObject({ player_id: "player-alpha-1", label: "ArenaOS app", status: "active" });
      const match = (await api.get("/api/v1/guest/matches/match-m1")).body;
      expect(match.stream_path).toBe(`live/${key.body.stream_key}`);
      const session = await api.post("/api/v1/costream").set(auth).send({});
      expect(session.status).toBe(201);
      expect(session.body).toMatchObject({ active_host: "player-alpha-1", participant_count: 1 });
      const view = (await api.get(`/api/v1/guest/costream/${session.body.session_id}`)).body;
      expect(view.participant_streams).toEqual({ "player-alpha-1": `live/${key.body.stream_key}` });
      expect(view.controls).toEqual({ muted: [], spotlight: null });
      const manager = await post("/api/v1/auth/login", { email: "manager@arenaos.test", password: "ArenaOS@26" });
      expect((await api.post("/api/v1/stream/key").set({ Authorization: `Bearer ${manager.body.token}` }).send({ action: "generate" })).status).toBe(403);
      const scan = await api.get("/api/v1/guest/qr/m1-live");
      expect(scan.body).toMatchObject({ entity_id: "match-m1", target_route: "/web/matches/match-m1/live", scan_count: 1 });
      expect((await api.get("/api/v1/guest/qr/nope")).status).toBe(404);
      expect((await api.get("/api/v1/guest/players")).body.players).toHaveLength(4);
    });
  });
});
