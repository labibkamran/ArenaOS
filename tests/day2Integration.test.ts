// Part II contract checks against a real PostgreSQL: reset seed, stream keys and the media publish hook
import request from "supertest";
import { afterAll, beforeAll, beforeEach, describe, expect, it } from "vitest";
import { app } from "../src/app";
import { pool } from "../src/config/db";
import { env } from "../src/config/env";
import { migrate, resetBaseline } from "../src/services/resetService";
import { signRecord } from "../src/services/signatureService";

const hasDatabase = Boolean(process.env.DATABASE_URL);
const api = request(app);
const post = (path: string, body: unknown) => api.post(path).send(body as object);
const sign = (id: string, payload: unknown) => signRecord(id, payload, env.day2Salt);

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
});
