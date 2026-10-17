// Pure roster rules: loan auto-return, the ordered transfer checks and in-progress match deferral
import { ApiError } from "../middleware/errorHandler";
import { RosterLeague, RosterPlayer, RosterSquad } from "../models/rosterModel";
import { TransferRequest } from "../validators/rosterValidator";

export function nextDay(date: string): string {
  return new Date(Date.parse(`${date}T00:00:00Z`) + 86_400_000).toISOString().slice(0, 10);
}

export function isLoanExpired(player: RosterPlayer, asOf: string): boolean {
  return player.registration_type === "loan" && player.loan_end_date !== null && asOf > player.loan_end_date;
}

export function afterLoanReturn(player: RosterPlayer): RosterPlayer {
  return {
    ...player,
    squad_id: player.parent_squad_id,
    parent_squad_id: null,
    role: "substitute",
    registration_type: "loan_return",
    start_date: nextDay(player.loan_end_date!),
    loan_end_date: null,
  };
}

export function asOfDate(player: RosterPlayer, date: string): RosterPlayer {
  return isLoanExpired(player, date) ? afterLoanReturn(player) : player;
}

function conflict(code: string, message: string, details: Record<string, unknown>): ApiError {
  return new ApiError(409, code, message, details);
}

export function checkTransfer(
  league: RosterLeague,
  squads: Map<string, RosterSquad>,
  leaguePlayers: RosterPlayer[],
  request: TransferRequest,
): RosterPlayer {
  const player = leaguePlayers.find((candidate) => candidate.player_id === request.player_id);
  if (!player) throw new ApiError(404, "PLAYER_NOT_FOUND", `Player ${request.player_id} does not exist.`, { player_id: request.player_id });
  const toSquadId = request.type === "release" ? null : request.to_squad_id!;
  for (const squadId of [request.from_squad_id, toSquadId]) {
    if (squadId !== null && !squads.has(squadId)) {
      throw new ApiError(404, "SQUAD_NOT_FOUND", `Squad ${squadId} does not exist.`, { squad_id: squadId });
    }
  }
  for (const squadId of [request.from_squad_id, toSquadId]) {
    if (squadId !== null && squads.get(squadId)!.tenant_id !== league.tenant_id) {
      throw conflict("CROSS_TENANT_TRANSFER", "Both squads must belong to the league's tenant.", { squad_id: squadId, tenant_id: league.tenant_id });
    }
  }
  if (player.squad_id !== request.from_squad_id) {
    throw conflict("NOT_IN_SQUAD", `Player ${player.player_id} is not in squad ${request.from_squad_id}.`, {
      player_id: player.player_id,
      squad_id: request.from_squad_id,
      current_squad_id: player.squad_id,
    });
  }
  const window = league.transfer_window;
  if (request.type !== "release" && (request.effective_date < window.open || request.effective_date > window.close)) {
    throw conflict("TRANSFER_WINDOW_CLOSED", "The effective date is outside the transfer window.", {
      effective_date: request.effective_date,
      open: window.open,
      close: window.close,
    });
  }
  if (player.registration_type === "loan") {
    throw conflict("PLAYER_ON_LOAN", `Player ${player.player_id} is currently on loan.`, { player_id: player.player_id, loan_end_date: player.loan_end_date });
  }
  if (toSquadId !== null) {
    const size = leaguePlayers.filter((candidate) => candidate.squad_id === toSquadId).length;
    if (size + 1 > league.max_squad_size) {
      throw conflict("SQUAD_FULL", `Squad ${toSquadId} is full.`, { squad_id: toSquadId, max_squad_size: league.max_squad_size });
    }
  }
  const required = league.required_positions[player.position];
  if (required !== undefined) {
    const remaining = leaguePlayers.filter((candidate) => candidate.squad_id === request.from_squad_id && candidate.position === player.position).length - 1;
    if (remaining < required) {
      throw conflict("MIN_POSITION_VIOLATION", `Squad ${request.from_squad_id} needs at least ${required} ${player.position}.`, {
        squad_id: request.from_squad_id,
        position: player.position,
        required,
      });
    }
  }
  return player;
}

export function blockingMatchId(league: RosterLeague, squadId: string | null): string | null {
  const match = league.matches_in_progress.find((entry) => entry.home_squad_id === squadId || entry.away_squad_id === squadId);
  return match?.match_id ?? null;
}

export function applyTransfer(player: RosterPlayer, request: TransferRequest): RosterPlayer {
  if (request.type === "release") {
    return { ...player, squad_id: null, parent_squad_id: null, role: "substitute", registration_type: "release", start_date: request.effective_date, loan_end_date: null };
  }
  return {
    ...player,
    squad_id: request.to_squad_id!,
    parent_squad_id: request.type === "loan" ? request.from_squad_id : null,
    role: "substitute",
    registration_type: request.type,
    start_date: request.effective_date,
    loan_end_date: request.type === "loan" ? request.loan_end_date! : null,
  };
}
