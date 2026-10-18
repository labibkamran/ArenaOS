// Stream key lifecycle: one active key per player, rotation revokes the old key, revocation severs ingest (Part II 5.4)
import { randomBytes } from "crypto";
import { PoolClient } from "pg";
import { pool, withTransaction } from "../config/db";
import { env } from "../config/env";
import { ApiError } from "../middleware/errorHandler";
import { StreamKeyRequest } from "../validators/streamValidator";
import { disconnectPublisher } from "./mediaService";
import { signDay2 } from "./signatureService";

export interface StreamKeyResult {
  status: number;
  body: Record<string, unknown>;
}

export function ingestEndpoints(streamKey: string): { rtmp: string; webrtc: string } {
  return {
    rtmp: `rtmp://${env.publicHost}:1935/live/${streamKey}`,
    webrtc: `http://${env.publicHost}:8889/live/${streamKey}/whip`,
  };
}

export function playbackUrl(streamKey: string): string {
  return `http://${env.publicHost}:8888/live/${streamKey}/index.m3u8`;
}

function newStreamKey(): string {
  return `sk_live_${randomBytes(8).toString("hex")}`;
}

function buildBody(action: string, playerId: string, label: string, streamKey: string, status: "active" | "revoked"): Record<string, unknown> {
  const active = status === "active";
  return {
    player_id: playerId,
    label,
    stream_key: streamKey,
    status,
    ingest_endpoints: active ? ingestEndpoints(streamKey) : null,
    playback_url: active ? playbackUrl(streamKey) : null,
    signature: signDay2(streamKey, { action, player_id: playerId, status, stream_key: streamKey }),
  };
}

async function lockPlayer(client: PoolClient, playerId: string): Promise<void> {
  const player = await client.query("SELECT 1 FROM players WHERE player_id = $1 FOR UPDATE", [playerId]);
  if (player.rowCount === 0) throw new ApiError(404, "PLAYER_NOT_FOUND", `Player ${playerId} does not exist.`, { player_id: playerId });
}

async function revokeActive(client: PoolClient, playerId: string, keep: string | null): Promise<string[]> {
  const revoked = await client.query(
    `UPDATE stream_keys SET status = 'revoked', revoked_at = now()
     WHERE player_id = $1 AND status = 'active' AND stream_key IS DISTINCT FROM $2 RETURNING stream_key`,
    [playerId, keep],
  );
  return revoked.rows.map((row) => row.stream_key as string);
}

export async function manageStreamKey(request: StreamKeyRequest): Promise<StreamKeyResult> {
  const severed: string[] = [];
  const result = await withTransaction(async (client) => {
    await lockPlayer(client, request.player_id);
    if (request.action === "revoke") {
      const latest = await client.query(
        "SELECT stream_key, label FROM stream_keys WHERE player_id = $1 ORDER BY (status = 'active') DESC, created_at DESC LIMIT 1",
        [request.player_id],
      );
      if (latest.rowCount === 0) {
        throw new ApiError(404, "STREAM_NOT_FOUND", `Player ${request.player_id} has no stream key.`, { player_id: request.player_id });
      }
      severed.push(...(await revokeActive(client, request.player_id, null)));
      const { stream_key: streamKey, label } = latest.rows[0];
      return { status: 200, body: buildBody("revoke", request.player_id, request.label ?? label, streamKey, "revoked") };
    }
    const streamKey = request.stream_key_override ?? newStreamKey();
    const label = request.label ?? "default";
    severed.push(...(await revokeActive(client, request.player_id, streamKey)));
    await client.query(
      `INSERT INTO stream_keys (stream_key, player_id, label, status) VALUES ($1, $2, $3, 'active')
       ON CONFLICT (stream_key) DO UPDATE SET player_id = EXCLUDED.player_id, label = EXCLUDED.label, status = 'active', revoked_at = NULL`,
      [streamKey, request.player_id, label],
    );
    return { status: request.action === "generate" ? 201 : 200, body: buildBody(request.action, request.player_id, label, streamKey, "active") };
  });
  await Promise.all(severed.map(disconnectPublisher));
  return result;
}

export async function streamKeyStatus(streamKey: string): Promise<"active" | "revoked" | null> {
  const row = await pool.query("SELECT status FROM stream_keys WHERE stream_key = $1", [streamKey]);
  return row.rowCount === 0 ? null : row.rows[0].status;
}
