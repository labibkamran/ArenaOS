// Public athlete identity: career record replayed from Phase I event logs, upcoming fixtures, and a drift-free follow graph (FR-3.1)
import { pool } from "../config/db";
import { ApiError } from "../middleware/errorHandler";
import { getScore } from "./eventService";
import { vodArchive } from "./recordingService";

async function requireAthlete(playerId: string): Promise<{ player_id: string; name: string; position: string; club_id: string; club_name: string }> {
  const row = await pool.query(
    "SELECT p.player_id, p.name, p.position, p.club_id, c.name AS club_name FROM players p JOIN clubs c ON c.club_id = p.club_id WHERE p.player_id = $1",
    [playerId],
  );
  if (row.rowCount === 0) throw new ApiError(404, "PLAYER_NOT_FOUND", `Player ${playerId} does not exist.`, { player_id: playerId });
  return row.rows[0];
}

async function followers(playerId: string, viewerId: string | null): Promise<{ followers: number; is_following: boolean }> {
  const row = await pool.query(
    "SELECT count(*)::int AS total, coalesce(bool_or(follower_id = $2), false) AS mine FROM follows WHERE athlete_id = $1",
    [playerId, viewerId],
  );
  return { followers: row.rows[0].total, is_following: row.rows[0].mine };
}

export async function athleteProfile(playerId: string, viewerId: string | null): Promise<Record<string, unknown>> {
  const athlete = await requireAthlete(playerId);
  const matches = await pool.query("SELECT match_id, scheduled_at FROM matches WHERE home_team_id = $1 OR away_team_id = $1 ORDER BY scheduled_at NULLS LAST", [athlete.club_id]);
  const record = { played: 0, won: 0, drawn: 0, lost: 0 };
  const upcoming: Record<string, unknown>[] = [];
  for (const match of matches.rows) {
    const score = await getScore(match.match_id);
    if (score.status === "upcoming") upcoming.push({ match_id: match.match_id, scheduled_at: match.scheduled_at ? new Date(match.scheduled_at).toISOString() : null });
    if (score.status !== "completed") continue;
    record.played += 1;
    if (score.winner_team_id === athlete.club_id) record.won += 1;
    else if (score.winner_team_id === null) record.drawn += 1;
    else record.lost += 1;
  }
  return { ...athlete, career: record, upcoming_fixtures: upcoming, vod_archive: await vodArchive(playerId), ...(await followers(playerId, viewerId)) };
}

export async function setFollow(followerId: string, playerId: string, follow: boolean): Promise<Record<string, unknown>> {
  await requireAthlete(playerId);
  if (follow) await pool.query("INSERT INTO follows (follower_id, athlete_id) VALUES ($1, $2) ON CONFLICT DO NOTHING", [followerId, playerId]);
  else await pool.query("DELETE FROM follows WHERE follower_id = $1 AND athlete_id = $2", [followerId, playerId]);
  return { athlete_id: playerId, follower_id: followerId, ...(await followers(playerId, followerId)) };
}
