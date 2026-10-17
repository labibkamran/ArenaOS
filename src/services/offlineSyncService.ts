// Replays queued offline actions in queued_at order through the same event and roster services
import { pool } from "../config/db";
import { ApiError } from "../middleware/errorHandler";
import { eventSchema } from "../validators/eventValidator";
import { OfflineAction, OfflineSyncRequest } from "../validators/offlineSyncValidator";
import { parseRequest } from "../validators/requestValidator";
import { transferSchema } from "../validators/rosterValidator";
import { appendEvent, findEventReplay, loadMatch, matchVersion } from "./eventService";
import { findTransferReplay, missingRosterReference, playerVersion, transferPlayer } from "./rosterService";

export interface ActionResult {
  action_id: string;
  status: "applied" | "rejected" | "duplicate";
  resolution: "appended" | "rebased_append" | "server_wins" | "skipped_duplicate";
  error_code: string | null;
  processed_order: number;
  server_version: number;
  signature: string | null;
}

type Outcome = Omit<ActionResult, "action_id" | "processed_order">;

const duplicate = (serverVersion: number): Outcome => ({
  status: "duplicate",
  resolution: "skipped_duplicate",
  error_code: null,
  server_version: serverVersion,
  signature: null,
});

const rejected = (code: string, serverVersion: number): Outcome => ({
  status: "rejected",
  resolution: "server_wins",
  error_code: code,
  server_version: serverVersion,
  signature: null,
});

const applied = (baseVersion: number, currentVersion: number, serverVersion: number, signature: string | null): Outcome => ({
  status: "applied",
  resolution: baseVersion === currentVersion ? "appended" : "rebased_append",
  error_code: null,
  server_version: serverVersion,
  signature,
});

function errorCode(error: unknown): string {
  if (error instanceof ApiError) return error.code;
  throw error;
}

async function replayScoreEvent(action: OfflineAction): Promise<Outcome> {
  const request = parseRequest(eventSchema, action.payload);
  const rawPayload = action.payload.payload as Record<string, unknown>;
  const replay = await findEventReplay(request, rawPayload);
  const exists = request.type === "match_init" || (await loadMatch(pool, request.match_id)) !== null;
  const current = exists ? await matchVersion(pool, request.match_id) : 0;
  if (replay === "identical") return duplicate(current);
  if (!exists) return rejected("MATCH_NOT_FOUND", 0);
  if (action.base_version > current) return rejected("INVALID_BASE_VERSION", current);
  try {
    const result = await appendEvent(request, rawPayload);
    return applied(action.base_version, current, result.body.match_version, result.body.signature);
  } catch (error) {
    return rejected(errorCode(error), current);
  }
}

async function replayRosterTransfer(action: OfflineAction): Promise<Outcome> {
  const request = parseRequest(transferSchema, action.payload);
  const current = await playerVersion(request.player_id);
  if ((await findTransferReplay(request)) === "identical") return duplicate(current);
  const missing = await missingRosterReference(request);
  if (missing) return rejected(missing, current);
  if (action.base_version > current) return rejected("INVALID_BASE_VERSION", current);
  try {
    await transferPlayer(request);
    return applied(action.base_version, current, await playerVersion(request.player_id), null);
  } catch (error) {
    return rejected(errorCode(error), current);
  }
}

async function currentVersion(action: OfflineAction): Promise<number> {
  const matchId = (action.payload as { match_id?: unknown }).match_id;
  const playerId = (action.payload as { player_id?: unknown }).player_id;
  if (action.type === "score_event") return typeof matchId === "string" ? matchVersion(pool, matchId) : 0;
  return typeof playerId === "string" ? playerVersion(playerId) : 0;
}

export type ActionGuard = (action: OfflineAction) => Promise<void>;

async function processAction(deviceId: string, action: OfflineAction, guard?: ActionGuard): Promise<Outcome> {
  const seen = await pool.query("SELECT 1 FROM offline_actions WHERE device_id = $1 AND action_id = $2", [deviceId, action.action_id]);
  if (seen.rowCount === 1) return duplicate(await currentVersion(action));
  let outcome: Outcome;
  try {
    if (guard) await guard(action);
    outcome = action.type === "score_event" ? await replayScoreEvent(action) : await replayRosterTransfer(action);
  } catch (error) {
    outcome = rejected(errorCode(error), 0);
  }
  await pool.query("INSERT INTO offline_actions (device_id, action_id, result) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING", [
    deviceId,
    action.action_id,
    JSON.stringify(outcome),
  ]);
  return outcome;
}

export async function syncOfflineActions(request: OfflineSyncRequest, guard?: ActionGuard): Promise<Record<string, unknown>> {
  const order = request.actions
    .map((action, index) => ({ action, index }))
    .sort((a, b) => (a.action.queued_at === b.action.queued_at ? a.index - b.index : a.action.queued_at < b.action.queued_at ? -1 : 1));

  const results: ActionResult[] = new Array(request.actions.length);
  for (const [position, { action, index }] of order.entries()) {
    const outcome = await processAction(request.device_id, action, guard);
    results[index] = { action_id: action.action_id, ...outcome, processed_order: position + 1 };
  }
  const count = (status: ActionResult["status"]) => results.filter((result) => result.status === status).length;
  return {
    device_id: request.device_id,
    results,
    summary: { applied: count("applied"), rejected: count("rejected"), duplicate: count("duplicate") },
  };
}
