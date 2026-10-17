// Roster persistence: scenario setup, serialized transfers with audit trail, and as-of history
import { PoolClient } from "pg";
import { pool, withTransaction } from "../config/db";
import { ApiError } from "../middleware/errorHandler";
import { AuditEntry, RosterLeague, RosterPlayer, RosterSquad } from "../models/rosterModel";
import { RosterSetupRequest, TransferRequest } from "../validators/rosterValidator";
import { utcTimestamp } from "./orderPricing";
import { afterLoanReturn, applyTransfer, asOfDate, blockingMatchId, checkTransfer, isLoanExpired, nextDay } from "./rosterRules";
import { canonicalJson } from "./signatureService";
import { requireSport } from "./sportService";

export interface TransferResult {
  created: boolean;
  body: Record<string, unknown>;
}

const rosterLockKey = 51101;

async function lockRoster(client: PoolClient): Promise<void> {
  await client.query("SELECT pg_advisory_xact_lock($1)", [rosterLockKey]);
}

async function appendAudit(client: PoolClient, entry: Omit<AuditEntry, "audit_id">): Promise<AuditEntry> {
  const count = await client.query("SELECT count(*)::int AS total FROM roster_audit");
  const audit: AuditEntry = { audit_id: `au-${String(count.rows[0].total + 1).padStart(4, "0")}`, ...entry };
  await client.query("INSERT INTO roster_audit (audit_id, player_id, league_id, entry) VALUES ($1, $2, $3, $4)", [
    audit.audit_id,
    audit.player_id,
    audit.league_id,
    JSON.stringify(audit),
  ]);
  return audit;
}

async function savePlayer(client: PoolClient, player: RosterPlayer): Promise<void> {
  await client.query("UPDATE roster_players SET data = $2 WHERE player_id = $1", [player.player_id, JSON.stringify(player)]);
}

async function materializeLoanReturn(client: PoolClient, player: RosterPlayer, asOf: string): Promise<RosterPlayer> {
  if (!isLoanExpired(player, asOf)) return player;
  const returned = afterLoanReturn(player);
  await appendAudit(client, {
    action: "loan_return",
    player_id: player.player_id,
    league_id: player.league_id,
    from_squad_id: player.squad_id,
    to_squad_id: returned.squad_id,
    effective_date: nextDay(player.loan_end_date!),
    state: "active",
    who: "system",
    when: utcTimestamp(),
    why: "Loan period ended",
  });
  await savePlayer(client, returned);
  return returned;
}

export async function setupRoster(request: RosterSetupRequest): Promise<Record<string, unknown>> {
  return withTransaction(async (client) => {
    await lockRoster(client);
    const sport = await requireSport(request.league.sport_id, client);
    const leagueId = request.league.league_id;
    const league: RosterLeague = {
      league_id: leagueId,
      tenant_id: request.league.tenant_id,
      sport_id: request.league.sport_id,
      transfer_window: request.league.transfer_window,
      max_squad_size: request.league.max_squad_size ?? sport.roster.max_squad_size,
      required_positions: request.league.required_positions ?? sport.roster.required_positions,
      matches_in_progress: request.matches_in_progress,
    };
    for (const table of ["roster_requests", "roster_audit", "roster_players", "roster_squads", "roster_leagues"]) {
      await client.query(`DELETE FROM ${table} WHERE league_id = $1`, [leagueId]);
    }
    await client.query("INSERT INTO roster_leagues (league_id, config) VALUES ($1, $2)", [leagueId, JSON.stringify(league)]);
    for (const squad of request.squads) {
      const data: RosterSquad = { ...squad, league_id: leagueId };
      await client.query(
        `INSERT INTO roster_squads (squad_id, league_id, data) VALUES ($1, $2, $3)
         ON CONFLICT (squad_id) DO UPDATE SET league_id = EXCLUDED.league_id, data = EXCLUDED.data`,
        [squad.squad_id, leagueId, JSON.stringify(data)],
      );
    }
    for (const input of request.players) {
      const player: RosterPlayer = {
        player_id: input.player_id,
        league_id: leagueId,
        name: input.name,
        position: input.position,
        squad_id: input.squad_id,
        parent_squad_id: null,
        role: input.role,
        registration_type: "initial",
        start_date: null,
        loan_end_date: null,
      };
      await client.query("DELETE FROM roster_audit WHERE player_id = $1", [input.player_id]);
      await client.query(
        `INSERT INTO roster_players (player_id, league_id, initial_squad_id, data) VALUES ($1, $2, $3, $4)
         ON CONFLICT (player_id) DO UPDATE SET league_id = EXCLUDED.league_id, initial_squad_id = EXCLUDED.initial_squad_id, data = EXCLUDED.data`,
        [input.player_id, leagueId, input.squad_id, JSON.stringify(player)],
      );
    }
    const squadCounts = Object.fromEntries(
      request.squads.map((squad) => [squad.squad_id, request.players.filter((player) => player.squad_id === squad.squad_id).length]),
    );
    return { league_id: leagueId, status: "configured", squad_counts: squadCounts };
  });
}

function transferKey(request: TransferRequest): string {
  const { request_id: _id, ...rest } = request;
  return canonicalJson(rest);
}

export async function missingRosterReference(request: TransferRequest): Promise<string | null> {
  const league = await pool.query("SELECT 1 FROM roster_leagues WHERE league_id = $1", [request.league_id]);
  if (league.rowCount === 0) return "LEAGUE_NOT_FOUND";
  const player = await pool.query("SELECT 1 FROM roster_players WHERE player_id = $1 AND league_id = $2", [request.player_id, request.league_id]);
  if (player.rowCount === 0) return "PLAYER_NOT_FOUND";
  const squadIds = [request.from_squad_id, request.type === "release" ? null : request.to_squad_id].filter((id): id is string => !!id);
  const squads = await pool.query("SELECT count(*)::int AS total FROM roster_squads WHERE squad_id = ANY($1)", [squadIds]);
  return squads.rows[0].total === new Set(squadIds).size ? null : "SQUAD_NOT_FOUND";
}

export async function findTransferReplay(request: TransferRequest): Promise<"identical" | "different" | null> {
  const stored = await pool.query("SELECT request_key FROM roster_requests WHERE request_id = $1", [request.request_id]);
  if (stored.rowCount === 0) return null;
  return stored.rows[0].request_key === transferKey(request) ? "identical" : "different";
}

export async function transferPlayer(request: TransferRequest): Promise<TransferResult> {
  return withTransaction(async (client) => {
    await lockRoster(client);
    const stored = await client.query("SELECT request_key, response FROM roster_requests WHERE request_id = $1", [request.request_id]);
    if (stored.rowCount === 1) {
      if (stored.rows[0].request_key === transferKey(request)) return { created: false, body: stored.rows[0].response };
      throw new ApiError(409, "DUPLICATE_REQUEST_ID", `Request ${request.request_id} was already used with a different body.`, { request_id: request.request_id });
    }

    const leagueRow = await client.query("SELECT config FROM roster_leagues WHERE league_id = $1", [request.league_id]);
    if (leagueRow.rowCount === 0) throw new ApiError(404, "LEAGUE_NOT_FOUND", `League ${request.league_id} does not exist.`, { league_id: request.league_id });
    const league = leagueRow.rows[0].config as RosterLeague;
    const squadRows = await client.query("SELECT data FROM roster_squads");
    const squads = new Map(squadRows.rows.map((row) => [row.data.squad_id as string, row.data as RosterSquad]));
    const playerRows = await client.query("SELECT data FROM roster_players WHERE league_id = $1", [request.league_id]);
    const leaguePlayers = playerRows.rows.map((row) => asOfDate(row.data as RosterPlayer, request.effective_date));

    const current = checkTransfer(league, squads, leaguePlayers, request);
    const storedPlayer = playerRows.rows.find((row) => row.data.player_id === current.player_id)!.data as RosterPlayer;
    await materializeLoanReturn(client, storedPlayer, request.effective_date);

    const updated = applyTransfer(current, request);
    await savePlayer(client, updated);
    const blocking = blockingMatchId(league, request.from_squad_id);
    const state = blocking ? "deferred_until_match_end" : "active";
    const audit = await appendAudit(client, {
      action: request.type,
      player_id: current.player_id,
      league_id: request.league_id,
      from_squad_id: request.from_squad_id,
      to_squad_id: request.type === "release" ? null : request.to_squad_id!,
      effective_date: request.effective_date,
      state,
      who: request.requested_by,
      when: utcTimestamp(),
      why: request.reason,
    });
    const body = {
      request_id: request.request_id,
      status: "accepted",
      state,
      blocking_match_id: blocking,
      registration:
        request.type === "release"
          ? null
          : {
              player_id: updated.player_id,
              league_id: request.league_id,
              squad_id: updated.squad_id,
              parent_squad_id: updated.parent_squad_id,
              registration_type: request.type,
              start_date: updated.start_date,
              loan_end_date: updated.loan_end_date,
              role: updated.role,
            },
      audit_entry: audit,
    };
    await client.query("INSERT INTO roster_requests (request_id, league_id, request_key, response) VALUES ($1, $2, $3, $4)", [
      request.request_id,
      request.league_id,
      transferKey(request),
      JSON.stringify(body),
    ]);
    return { created: true, body };
  });
}

async function playerAuditEntries(client: PoolClient, playerId: string): Promise<AuditEntry[]> {
  const rows = await client.query("SELECT entry FROM roster_audit WHERE player_id = $1 ORDER BY seq", [playerId]);
  return rows.rows.map((row) => row.entry as AuditEntry);
}

export async function playerVersion(playerId: string): Promise<number> {
  const result = await pool.query("SELECT count(*)::int AS total FROM roster_audit WHERE player_id = $1", [playerId]);
  return result.rows[0].total;
}

export async function playerHistory(playerId: string, asOf: string): Promise<Record<string, unknown>> {
  return withTransaction(async (client) => {
    await lockRoster(client);
    const row = await client.query("SELECT initial_squad_id, data FROM roster_players WHERE player_id = $1", [playerId]);
    if (row.rowCount === 0) throw new ApiError(404, "PLAYER_NOT_FOUND", `Player ${playerId} does not exist.`, { player_id: playerId });
    const player = row.rows[0].data as RosterPlayer;
    await materializeLoanReturn(client, player, asOf);
    const history = await playerAuditEntries(client, playerId);

    let squadId: string | null = row.rows[0].initial_squad_id;
    let parentSquadId: string | null = null;
    for (const entry of history) {
      if (entry.effective_date > asOf) continue;
      squadId = entry.to_squad_id;
      parentSquadId = entry.action === "loan" ? entry.from_squad_id : null;
    }
    return { player_id: playerId, as_of: asOf, league_id: player.league_id, current_squad_id: squadId, parent_squad_id: parentSquadId, history };
  });
}
