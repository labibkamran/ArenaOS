// Append-only match event log: rule checks, signing, idempotent appends and score reads
import { pool, Queryable, withTransaction } from "../config/db";
import { ApiError, validationError } from "../middleware/errorHandler";
import { MatchRecord, ScoreProjection, StoredEvent } from "../models/matchModel";
import { SportConfig } from "../models/sportModel";
import { EventRequest } from "../validators/eventValidator";
import { notifyMatchChanged } from "./liveHub";
import { assertNoScheduleConflicts } from "./scheduleService";
import { allowedFrom, projectMatch } from "./scoreProjection";
import { canonicalJson, signRecord } from "./signatureService";
import { requireSport } from "./sportService";

export interface EventResponse {
  event_id: string;
  match_id: string;
  type: string;
  sequence: number;
  match_version: number;
  signature: string;
}

export interface AppendResult {
  created: boolean;
  body: EventResponse;
}

const compensableTypes = new Set(["score", "discipline", "tiebreak_winner"]);

export async function loadMatch(db: Queryable, matchId: string, lock = false): Promise<MatchRecord | null> {
  const result = await db.query(
    `SELECT match_id, sport_id, league_id, home_team_id, away_team_id FROM matches WHERE match_id = $1${lock ? " FOR UPDATE" : ""}`,
    [matchId],
  );
  return result.rowCount === 1 ? (result.rows[0] as MatchRecord) : null;
}

export async function loadEvents(db: Queryable, matchId: string): Promise<StoredEvent[]> {
  const result = await db.query(
    "SELECT event_id, sequence, type, payload, signature FROM match_events WHERE match_id = $1 ORDER BY sequence",
    [matchId],
  );
  return result.rows as StoredEvent[];
}

function conflict(code: string, message: string, details: Record<string, unknown> = {}): ApiError {
  return new ApiError(409, code, message, details);
}

async function checkCompensation(db: Queryable, match: MatchRecord, events: StoredEvent[], targetId: string): Promise<void> {
  const found = await db.query("SELECT match_id, type FROM match_events WHERE event_id = $1", [targetId]);
  if (found.rowCount === 0) throw new ApiError(404, "EVENT_NOT_FOUND", `Event ${targetId} does not exist.`, { event_id: targetId });
  const target = found.rows[0] as { match_id: string; type: string };
  const alreadyCompensated = events.some((event) => event.type === "compensation" && event.payload.compensates === targetId);
  if (target.match_id !== match.match_id || !compensableTypes.has(target.type) || alreadyCompensated) {
    throw conflict("INVALID_COMPENSATION", `Event ${targetId} cannot be compensated.`, { event_id: targetId });
  }
}

function checkScoreLimits(sport: SportConfig, projection: ScoreProjection, teamId: string): void {
  const team = projection.home.team_id === teamId ? projection.home : projection.away;
  const periods = sport.periods;
  if (sport.scoring_model === "innings") {
    const maxBalls = periods.innings_per_team * periods.overs_per_innings * periods.balls_per_over;
    const maxWickets = periods.innings_per_team * periods.wickets_per_innings;
    if (team.balls! >= maxBalls || team.wickets! >= maxWickets) {
      throw conflict("INNINGS_COMPLETE", `Innings of ${teamId} is complete.`, { team_id: teamId });
    }
  }
  if (sport.scoring_model === "round") {
    const needed = (periods.best_of + 1) / 2;
    if (projection.home.score >= needed || projection.away.score >= needed) {
      throw conflict("SERIES_ALREADY_DECIDED", "The series is already decided.", { match_id: projection.match_id });
    }
  }
}

async function checkRules(db: Queryable, sport: SportConfig, match: MatchRecord, events: StoredEvent[], request: EventRequest): Promise<void> {
  const projection = projectMatch(sport, match, events);
  const payload = request.payload;
  const teamId = payload.team_id as string | undefined;
  const status = projection.status;

  if (teamId !== undefined && teamId !== match.home_team_id && teamId !== match.away_team_id) {
    throw validationError(["payload.team_id"], `Team ${teamId} is not playing match ${match.match_id}.`);
  }

  switch (request.type) {
    case "match_start":
      if (status !== "upcoming") throw conflict("ILLEGAL_TRANSITION", `Cannot start a match that is ${status}.`, { from: status, to: "in_progress" });
      return;
    case "score": {
      const eventType = String(payload.event_type);
      if (!Object.prototype.hasOwnProperty.call(sport.scoring_events, eventType)) {
        throw new ApiError(400, "UNKNOWN_EVENT_TYPE", `Event type ${eventType} is not defined for ${sport.sport_id}.`, { event_type: eventType });
      }
      if (status !== "in_progress") throw conflict("MATCH_NOT_IN_PROGRESS", "Match is not in progress.", { status });
      checkScoreLimits(sport, projection, teamId!);
      return;
    }
    case "discipline":
    case "tiebreak_winner":
      if (status !== "in_progress") throw conflict("MATCH_NOT_IN_PROGRESS", "Match is not in progress.", { status });
      return;
    case "match_end":
      if (status !== "in_progress") throw conflict("ILLEGAL_TRANSITION", `Cannot end a match that is ${status}.`, { from: status, to: "completed" });
      if (projection.home.score === projection.away.score && !sport.draw_allowed && !projection.tiebreak_winner_team_id) {
        throw conflict("TIE_NOT_ALLOWED", "Scores are level and this sport does not allow draws.", { match_id: match.match_id });
      }
      return;
    case "compensation":
      await checkCompensation(db, match, events, String(payload.compensates));
      return;
    case "match_postpone":
    case "match_abandon":
    case "match_cancel":
    case "match_reschedule": {
      const allowed = allowedFrom[request.type]!;
      if (!allowed.includes(status)) {
        throw conflict("ILLEGAL_TRANSITION", `Cannot apply ${request.type} to a match that is ${status}.`, { from: status, allowed_from: allowed });
      }
      if (request.type === "match_reschedule") {
        const current = await db.query("SELECT venue FROM matches WHERE match_id = $1", [match.match_id]);
        await assertNoScheduleConflicts(db, match, sport, String(payload.scheduled_at), (payload.venue as string | undefined) ?? current.rows[0].venue);
      }
      return;
    }
  }
}

async function appendOnce(request: EventRequest, rawPayload: Record<string, unknown>): Promise<AppendResult> {
  return withTransaction(async (client) => {
    const requestKey = canonicalJson({ match_id: request.match_id, type: request.type, payload: rawPayload });
    const existing = await client.query("SELECT request_key, response FROM match_events WHERE event_id = $1", [request.event_id]);
    if (existing.rowCount === 1) {
      if (existing.rows[0].request_key === requestKey) return { created: false, body: existing.rows[0].response as EventResponse };
      throw conflict("DUPLICATE_EVENT_ID", `Event ${request.event_id} was already used with a different body.`, { event_id: request.event_id });
    }

    let events: StoredEvent[] = [];
    if (request.type === "match_init") {
      const payload = request.payload as { sport_id: string; home_team_id: string; away_team_id: string; league_id?: string };
      if (payload.home_team_id === payload.away_team_id) throw validationError(["payload.away_team_id"], "Home and away teams must differ.");
      await requireSport(payload.sport_id, client);
      const inserted = await client.query(
        `INSERT INTO matches (match_id, sport_id, league_id, home_team_id, away_team_id)
         VALUES ($1, $2, $3, $4, $5) ON CONFLICT (match_id) DO NOTHING`,
        [request.match_id, payload.sport_id, payload.league_id ?? null, payload.home_team_id, payload.away_team_id],
      );
      if (inserted.rowCount === 0) throw conflict("MATCH_EXISTS", `Match ${request.match_id} already exists.`, { match_id: request.match_id });
    } else {
      const match = await loadMatch(client, request.match_id, true);
      if (!match) throw new ApiError(404, "MATCH_NOT_FOUND", `Match ${request.match_id} does not exist.`, { match_id: request.match_id });
      const sport = await requireSport(match.sport_id, client);
      events = await loadEvents(client, match.match_id);
      await checkRules(client, sport, match, events, request);
    }

    const sequence = events.length + 1;
    const body: EventResponse = {
      event_id: request.event_id,
      match_id: request.match_id,
      type: request.type,
      sequence,
      match_version: sequence,
      signature: signRecord(request.event_id, rawPayload),
    };
    await client.query(
      `INSERT INTO match_events (event_id, match_id, sequence, type, payload, signature, request_key, response)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8)`,
      [request.event_id, request.match_id, sequence, request.type, JSON.stringify(rawPayload), body.signature, requestKey, JSON.stringify(body)],
    );
    if (request.type === "match_reschedule") {
      await client.query("UPDATE matches SET scheduled_at = $2, venue = COALESCE($3, venue) WHERE match_id = $1", [
        request.match_id,
        request.payload.scheduled_at,
        request.payload.venue ?? null,
      ]);
    }
    return { created: true, body };
  });
}

export async function appendEvent(request: EventRequest, rawPayload: Record<string, unknown>): Promise<AppendResult> {
  let result: AppendResult;
  try {
    result = await appendOnce(request, rawPayload);
  } catch (error) {
    if ((error as { code?: string }).code !== "23505") throw error;
    result = await appendOnce(request, rawPayload);
  }
  if (result.created) notifyMatchChanged(request.match_id);
  return result;
}

export async function findEventReplay(request: EventRequest, rawPayload: Record<string, unknown>): Promise<"identical" | "different" | null> {
  const existing = await pool.query("SELECT request_key FROM match_events WHERE event_id = $1", [request.event_id]);
  if (existing.rowCount === 0) return null;
  const requestKey = canonicalJson({ match_id: request.match_id, type: request.type, payload: rawPayload });
  return existing.rows[0].request_key === requestKey ? "identical" : "different";
}

export async function matchVersion(db: Queryable, matchId: string): Promise<number> {
  const result = await db.query("SELECT count(*)::int AS version FROM match_events WHERE match_id = $1", [matchId]);
  return result.rows[0].version as number;
}

export async function getScore(matchId: string, db: Queryable = pool): Promise<ScoreProjection> {
  const match = await loadMatch(db, matchId);
  if (!match) throw new ApiError(404, "MATCH_NOT_FOUND", `Match ${matchId} does not exist.`, { match_id: matchId });
  const sport = await requireSport(match.sport_id, db);
  return projectMatch(sport, match, await loadEvents(db, matchId));
}
