// League registration and standings recomputed from match event logs on every read
import { pool, withTransaction } from "../config/db";
import { ApiError } from "../middleware/errorHandler";
import { LeagueConfig, MatchResult } from "../models/leagueModel";
import { MatchRecord, ScoreProjection, StoredEvent, TeamScore } from "../models/matchModel";
import { SportConfig } from "../models/sportModel";
import { LeagueRequest } from "../validators/leagueValidator";
import { currentSeed } from "./resetService";
import { projectMatch } from "./scoreProjection";
import { requireSport } from "./sportService";
import { computeStandings } from "./standingsEngine";

export async function registerLeague(request: LeagueRequest): Promise<Record<string, unknown>> {
  const seed = request.lots_seed ?? (await currentSeed());
  return withTransaction(async (client) => {
    const sport = await requireSport(request.sport_id, client);
    const config: LeagueConfig = {
      teams: request.teams,
      fixtures: request.fixtures,
      points: request.points,
      tie_break_order: request.tie_break_order ?? sport.tie_break_order,
      qualification_spots: request.qualification.spots,
      lots_seed: seed,
    };
    const inserted = await client.query(
      "INSERT INTO leagues (league_id, sport_id, name, config) VALUES ($1, $2, $3, $4) ON CONFLICT (league_id) DO NOTHING",
      [request.league_id, request.sport_id, request.league_id, JSON.stringify(config)],
    );
    if (inserted.rowCount === 0) {
      throw new ApiError(409, "LEAGUE_EXISTS", `League ${request.league_id} already exists.`, { league_id: request.league_id });
    }
    for (const fixture of request.fixtures) {
      const match = await client.query(
        `INSERT INTO matches (match_id, sport_id, league_id, home_team_id, away_team_id)
         VALUES ($1, $2, $3, $4, $5) ON CONFLICT (match_id) DO NOTHING`,
        [fixture.match_id, request.sport_id, request.league_id, fixture.home, fixture.away],
      );
      if (match.rowCount === 0) {
        throw new ApiError(409, "MATCH_EXISTS", `Match ${fixture.match_id} already exists.`, { match_id: fixture.match_id });
      }
    }
    return { league_id: request.league_id, status: "created", team_count: request.teams.length, fixture_count: request.fixtures.length };
  });
}

function oversFaced(team: TeamScore, sport: SportConfig): number {
  if (sport.scoring_model !== "innings") return 0;
  const periods = sport.periods;
  if (team.wickets! >= periods.innings_per_team * periods.wickets_per_innings) return periods.innings_per_team * periods.overs_per_innings;
  return team.balls! / periods.balls_per_over;
}

function toResult(projection: ScoreProjection, sport: SportConfig): MatchResult | null {
  if (projection.status !== "completed" || projection.outcome === "undecided" || projection.outcome === "pending") return null;
  return {
    match_id: projection.match_id,
    home: projection.home.team_id,
    away: projection.away.team_id,
    outcome: projection.outcome,
    home_score: projection.home.score,
    away_score: projection.away.score,
    home_overs: oversFaced(projection.home, sport),
    away_overs: oversFaced(projection.away, sport),
    home_fair_play: projection.home.fair_play,
    away_fair_play: projection.away.fair_play,
  };
}

export async function loadLeagueProjections(leagueId: string): Promise<{ sport: SportConfig; config: LeagueConfig; projections: ScoreProjection[] }> {
  const league = await pool.query("SELECT sport_id, config FROM leagues WHERE league_id = $1", [leagueId]);
  if (league.rowCount === 0) throw new ApiError(404, "LEAGUE_NOT_FOUND", `League ${leagueId} does not exist.`, { league_id: leagueId });
  const sport = await requireSport(league.rows[0].sport_id);
  const stored = league.rows[0].config as Partial<LeagueConfig>;
  const config: LeagueConfig = {
    teams: stored.teams ?? [],
    fixtures: stored.fixtures ?? [],
    points: stored.points ?? { win: 3, draw: 1, loss: 0 },
    tie_break_order: stored.tie_break_order ?? sport.tie_break_order,
    qualification_spots: stored.qualification_spots ?? 1,
    lots_seed: stored.lots_seed ?? 42,
  };
  const matches = await pool.query(
    "SELECT match_id, sport_id, league_id, home_team_id, away_team_id FROM matches WHERE league_id = $1",
    [leagueId],
  );
  const events = await pool.query(
    `SELECT e.match_id, e.event_id, e.sequence, e.type, e.payload, e.signature
     FROM match_events e JOIN matches m ON m.match_id = e.match_id
     WHERE m.league_id = $1 ORDER BY e.match_id, e.sequence`,
    [leagueId],
  );
  const eventsByMatch = new Map<string, StoredEvent[]>();
  for (const row of events.rows) {
    const list = eventsByMatch.get(row.match_id) ?? [];
    list.push({ event_id: row.event_id, sequence: row.sequence, type: row.type, payload: row.payload, signature: row.signature });
    eventsByMatch.set(row.match_id, list);
  }
  const projections = (matches.rows as MatchRecord[]).map((match) => projectMatch(sport, match, eventsByMatch.get(match.match_id) ?? []));
  return { sport, config, projections };
}

export async function getStandings(leagueId: string): Promise<Record<string, unknown>> {
  const { sport, config, projections } = await loadLeagueProjections(leagueId);
  const fixtureIds = new Set(config.fixtures.map((fixture) => fixture.match_id));
  const results = projections
    .filter((projection) => fixtureIds.has(projection.match_id))
    .map((projection) => toResult(projection, sport))
    .filter((result): result is MatchResult => result !== null);
  const { table, h2h } = computeStandings(leagueId, sport.scoring_model, config, results);
  return { league_id: leagueId, sport_id: sport.sport_id, qualification_spots: config.qualification_spots, table, h2h };
}
