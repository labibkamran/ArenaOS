// Live co-stream controls: disconnect-driven host handoff, LIVE_SIGNING_SALT-signed invites, and host mute/spotlight/kick (FR-3.3)
import { timingSafeEqual } from "crypto";
import { PoolClient } from "pg";
import { withTransaction } from "../config/db";
import { ApiError } from "../middleware/errorHandler";
import { Principal } from "../models/userModel";
import { CostreamState, maxBroadcasters, signedSession } from "./costreamService";
import { dispatch } from "./notificationService";
import { forgetQrEntity } from "./qrService";
import { signLive } from "./signatureService";

export interface CostreamControls {
  muted: string[];
  spotlight: string | null;
}

export type ModerationAction = "mute" | "unmute" | "spotlight" | "kick";

const inviteLifetimeMs = 15 * 60 * 1000;

type Change = { state: CostreamState; controls: CostreamControls } | null;

async function changeSession(sessionId: string, change: (state: CostreamState, controls: CostreamControls, client: PoolClient) => Change | Promise<Change>) {
  const result = await withTransaction(async (client) => {
    await client.query("SELECT pg_advisory_xact_lock(hashtext($1))", [sessionId]);
    const row = await client.query("SELECT state, controls FROM costream_sessions WHERE session_id = $1", [sessionId]);
    if (row.rowCount === 0) throw new ApiError(404, "STREAM_NOT_FOUND", `Co-stream ${sessionId} does not exist.`, { session_id: sessionId });
    const controls: CostreamControls = { muted: [], spotlight: null, ...row.rows[0].controls };
    const next = await change(row.rows[0].state as CostreamState, controls, client);
    if (!next) return { state: row.rows[0].state as CostreamState, controls, changed: false };
    await client.query("UPDATE costream_sessions SET state = $2, controls = $3 WHERE session_id = $1", [
      sessionId,
      JSON.stringify(next.state),
      JSON.stringify(next.controls),
    ]);
    return { ...next, changed: true };
  });
  if (result.changed) {
    forgetQrEntity(sessionId);
    await dispatch(result.state.chat_room_id, { type: "costream_update", ...signedSession(result.state), controls: result.controls });
  }
  return { ...signedSession(result.state), controls: result.controls };
}

export function withoutParticipant(state: CostreamState, playerId: string): CostreamState {
  const remaining = state.active_participants.filter((id) => id !== playerId);
  const hostLeft = state.active_host === playerId;
  const terminated = remaining.length === 0;
  return {
    ...state,
    active_participants: remaining,
    participant_count: remaining.length,
    status: terminated ? "terminated" : "active",
    active_host: terminated ? null : hostLeft ? remaining[0] : state.active_host,
    handoff_occurred: hostLeft && !terminated ? true : state.handoff_occurred,
  };
}

export async function dropParticipant(sessionId: string, playerId: string): Promise<Record<string, unknown>> {
  return changeSession(sessionId, (state, controls) =>
    state.active_participants.includes(playerId)
      ? { state: withoutParticipant(state, playerId), controls: { muted: controls.muted.filter((id) => id !== playerId), spotlight: controls.spotlight === playerId ? null : controls.spotlight } }
      : null,
  );
}

function requireHost(principal: Principal, state: CostreamState): void {
  if (!principal.player_id || principal.player_id !== state.active_host) {
    throw new ApiError(403, "FORBIDDEN", "Only the active host can manage this co-stream.", { active_host: state.active_host });
  }
}

function invitePayload(sessionId: string, playerId: string, expiresAt: number): Record<string, unknown> {
  return { expires_at: expiresAt, player_id: playerId, session_id: sessionId };
}

export async function createInvite(principal: Principal, sessionId: string, playerId: string): Promise<Record<string, unknown>> {
  let invite: Record<string, unknown> = {};
  await changeSession(sessionId, async (state, _controls, client) => {
    requireHost(principal, state);
    const player = await client.query("SELECT 1 FROM players WHERE player_id = $1", [playerId]);
    if (player.rowCount === 0) throw new ApiError(404, "PLAYER_NOT_FOUND", `Player ${playerId} does not exist.`, { player_id: playerId });
    const expiresAt = Date.now() + inviteLifetimeMs;
    const signature = signLive(`invite:${sessionId}`, invitePayload(sessionId, playerId, expiresAt));
    invite = { session_id: sessionId, player_id: playerId, expires_at: new Date(expiresAt).toISOString(), invite_token: `${playerId}.${expiresAt}.${signature}` };
    return null;
  });
  await dispatch(`user:${playerId}`, { type: "costream_invite", ...invite });
  return invite;
}

export function verifyInvite(sessionId: string, playerId: string, token: string): boolean {
  const [tokenPlayer, expiresRaw, signature] = token.split(".");
  const expiresAt = Number(expiresRaw);
  if (tokenPlayer !== playerId || !Number.isFinite(expiresAt) || expiresAt < Date.now() || !signature) return false;
  const expected = Buffer.from(signLive(`invite:${sessionId}`, invitePayload(sessionId, playerId, expiresAt)), "utf8");
  const given = Buffer.from(signature, "utf8");
  return expected.length === given.length && timingSafeEqual(expected, given);
}

export async function joinWithInvite(principal: Principal, sessionId: string, token: string): Promise<Record<string, unknown>> {
  const playerId = principal.player_id;
  if (!playerId || !verifyInvite(sessionId, playerId, token)) throw new ApiError(403, "FORBIDDEN", "Invite token is invalid, expired or for another player.");
  return changeSession(sessionId, (state, controls) => {
    if (state.active_participants.includes(playerId)) return null;
    if (state.active_participants.length >= maxBroadcasters) {
      throw new ApiError(409, "COSTREAM_SESSION_FULL", `Co-streams support at most ${maxBroadcasters} broadcasters.`, { participant_count: state.participant_count });
    }
    const participants = [...state.active_participants, playerId];
    return {
      state: { ...state, status: "active", active_participants: participants, participant_count: participants.length, active_host: state.active_host ?? playerId },
      controls,
    };
  });
}

export async function moderateParticipant(principal: Principal, sessionId: string, action: ModerationAction, playerId: string): Promise<Record<string, unknown>> {
  return changeSession(sessionId, (state, controls) => {
    requireHost(principal, state);
    if (!state.active_participants.includes(playerId)) {
      throw new ApiError(404, "PLAYER_NOT_FOUND", `Player ${playerId} is not on air in this co-stream.`, { player_id: playerId });
    }
    if (action === "kick") return { state: withoutParticipant(state, playerId), controls: { muted: controls.muted.filter((id) => id !== playerId), spotlight: controls.spotlight === playerId ? null : controls.spotlight } };
    if (action === "spotlight") return { state: { ...state, layout: "spotlight" }, controls: { ...controls, spotlight: playerId } };
    const muted = action === "mute" ? [...new Set([...controls.muted, playerId])] : controls.muted.filter((id) => id !== playerId);
    return { state, controls: { ...controls, muted } };
  });
}
