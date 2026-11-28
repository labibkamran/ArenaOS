// 4-way co-stream sessions: ordered rule checks, deterministic host-drop handoff and idempotent replay (Part II 5.5)
import { PoolClient } from "pg";
import { withTransaction } from "../config/db";
import { env } from "../config/env";
import { ApiError, validationError } from "../middleware/errorHandler";
import { CostreamRequest } from "../validators/costreamValidator";
import { forgetQrEntity } from "./qrService";
import { canonicalJson, signLive } from "./signatureService";

export const maxBroadcasters = 4;
const layoutCapacity: Record<string, number> = { solo: 1, grid_2: 2, grid_4: 4, spotlight: 4 };

export interface CostreamState {
  session_id: string;
  status: "active" | "terminated";
  active_host: string | null;
  handoff_occurred: boolean;
  participant_count: number;
  active_participants: string[];
  layout: string;
  composite_playback_url: string;
  chat_room_id: string;
}

export function planSession(request: CostreamRequest): CostreamState {
  const dropped = request.simulate_host_drop;
  const remaining = dropped ? request.participants.filter((id) => id !== request.host_player_id) : request.participants;
  const terminated = dropped && remaining.length === 0;
  return {
    session_id: request.session_id,
    status: terminated ? "terminated" : "active",
    active_host: terminated ? null : dropped ? remaining[0] : request.host_player_id,
    handoff_occurred: dropped && !terminated,
    participant_count: remaining.length,
    active_participants: remaining,
    layout: request.layout,
    composite_playback_url: `http://${env.publicHost}:8888/costream/${request.session_id}/index.m3u8`,
    chat_room_id: `chat-${request.session_id}`,
  };
}

export function checkSessionRules(request: CostreamRequest, existing: Set<string>): void {
  const missing = [...new Set([...request.participants, request.host_player_id])].filter((id) => !existing.has(id));
  if (missing.length > 0) throw new ApiError(404, "PLAYER_NOT_FOUND", `Player ${missing[0]} does not exist.`, { player_ids: missing });
  if (!request.participants.includes(request.host_player_id)) throw validationError(["host_player_id"], "host_player_id must be one of participants.");
  if (request.participants.length > maxBroadcasters) {
    throw new ApiError(409, "COSTREAM_SESSION_FULL", `Co-streams support at most ${maxBroadcasters} broadcasters.`, {
      participant_count: request.participants.length,
    });
  }
  const effective = request.simulate_host_drop ? request.participants.length - 1 : request.participants.length;
  if (effective > layoutCapacity[request.layout]) {
    throw new ApiError(400, "UNSUPPORTED_LAYOUT", `Layout ${request.layout} cannot fit ${effective} active participants.`, {
      layout: request.layout,
      participant_count: effective,
    });
  }
}

export function signedSession(state: CostreamState): Record<string, unknown> {
  return {
    ...state,
    signature: signLive(state.session_id, {
      active_host: state.active_host,
      handoff_occurred: state.handoff_occurred,
      layout: state.layout,
      participant_count: state.participant_count,
      session_id: state.session_id,
      status: state.status,
    }),
  };
}

async function existingPlayers(client: PoolClient, ids: string[]): Promise<Set<string>> {
  const found = await client.query("SELECT player_id FROM players WHERE player_id = ANY($1)", [ids]);
  return new Set(found.rows.map((row) => row.player_id as string));
}

export async function startCostream(request: CostreamRequest): Promise<{ created: boolean; body: Record<string, unknown> }> {
  const requestKey = canonicalJson(request);
  const result = await withTransaction(async (client) => {
    checkSessionRules(request, await existingPlayers(client, [...request.participants, request.host_player_id]));
    await client.query("SELECT pg_advisory_xact_lock(hashtext($1))", [request.session_id]);
    const prior = await client.query("SELECT request_key, state FROM costream_sessions WHERE session_id = $1", [request.session_id]);
    const state = planSession(request);
    if (prior.rowCount === 1 && prior.rows[0].request_key === requestKey) return { created: false, body: signedSession(prior.rows[0].state) };
    await client.query(
      `INSERT INTO costream_sessions (session_id, request_key, state) VALUES ($1, $2, $3)
       ON CONFLICT (session_id) DO UPDATE SET request_key = EXCLUDED.request_key, state = EXCLUDED.state`,
      [request.session_id, requestKey, JSON.stringify(state)],
    );
    return { created: true, body: signedSession(state) };
  });
  forgetQrEntity(request.session_id);
  return result;
}
