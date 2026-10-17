// Loads schedule context (active matches, loaned players, venue hours, rest rule) and rejects conflicting reschedules
import { Queryable } from "../config/db";
import { ApiError } from "../middleware/errorHandler";
import { MatchRecord } from "../models/matchModel";
import { SportConfig } from "../models/sportModel";
import { findScheduleConflicts, ScheduledMatch } from "./scheduleConflicts";

const defaultMinRestHours = 24;
const fallbackDurationMinutes = 180;
const inactiveTypes = ["match_end", "match_cancel", "match_abandon"];

export function matchDurationMinutes(sport: SportConfig): number {
  const { count, duration_minutes } = sport.periods;
  return sport.scoring_model === "event" && count && duration_minutes ? count * duration_minutes : fallbackDurationMinutes;
}

export async function assertNoScheduleConflicts(
  db: Queryable,
  match: MatchRecord,
  sport: SportConfig,
  scheduledAt: string,
  venue: string | null,
): Promise<void> {
  const others = await db.query(
    `SELECT m.match_id, m.home_team_id, m.away_team_id, m.venue, m.scheduled_at, s.config AS sport
     FROM matches m JOIN sports s ON s.sport_id = m.sport_id
     WHERE m.scheduled_at IS NOT NULL AND m.match_id <> $1
       AND NOT EXISTS (SELECT 1 FROM match_events e WHERE e.match_id = m.match_id AND e.type = ANY($2))`,
    [match.match_id, inactiveTypes],
  );
  const league = match.league_id ? await db.query("SELECT config FROM leagues WHERE league_id = $1", [match.league_id]) : null;
  const venues = await db.query("SELECT profile->'venue' AS venue FROM clubs WHERE profile->'venue'->'available_hours' IS NOT NULL");
  const players = await db.query("SELECT player_id, data FROM roster_players WHERE data->>'parent_squad_id' IS NOT NULL");

  const candidate: ScheduledMatch = {
    match_id: match.match_id,
    home_team_id: match.home_team_id,
    away_team_id: match.away_team_id,
    venue,
    start: Date.parse(scheduledAt),
    durationMinutes: matchDurationMinutes(sport),
  };
  const scheduled: ScheduledMatch[] = others.rows.map((row) => ({
    match_id: row.match_id,
    home_team_id: row.home_team_id,
    away_team_id: row.away_team_id,
    venue: row.venue,
    start: new Date(row.scheduled_at).getTime(),
    durationMinutes: matchDurationMinutes(row.sport as SportConfig),
  }));
  const conflicts = findScheduleConflicts(candidate, scheduled, {
    minRestHours: Number(league?.rows[0]?.config?.min_rest_hours ?? defaultMinRestHours),
    venueHours: new Map(venues.rows.map((row) => [row.venue.name as string, { open: row.venue.available_hours[0], close: row.venue.available_hours[1] }])),
    playerSquads: players.rows.map((row) => ({ player_id: row.player_id, squads: [row.data.squad_id, row.data.parent_squad_id] })),
  });
  if (conflicts.length > 0) {
    throw new ApiError(409, "SCHEDULE_CONFLICT", "The new time conflicts with other fixtures.", { match_id: match.match_id, conflicts });
  }
}
