// Mobile read models for fixtures, standings and match detail, plus product pinning on match pages
import { pool } from "../config/db";
import { ApiError } from "../middleware/errorHandler";
import { ScoreProjection } from "../models/matchModel";
import { Principal } from "../models/userModel";
import { getScore } from "./eventService";
import { teamNames } from "./homeService";
import { getStandings, loadLeagueProjections } from "./leagueService";
import { notifyMatchChanged } from "./liveHub";
import { authorize, isAuthorized } from "./rbacPolicy";

async function matchSchedule(matchIds: string[]): Promise<Map<string, { scheduled_at: string | null; venue: string | null }>> {
  const rows = await pool.query("SELECT match_id, scheduled_at, venue FROM matches WHERE match_id = ANY($1)", [matchIds]);
  return new Map(
    rows.rows.map((row) => [row.match_id, { scheduled_at: row.scheduled_at ? new Date(row.scheduled_at).toISOString() : null, venue: row.venue }]),
  );
}

function summary(projection: ScoreProjection, names: Record<string, string>, schedule?: { scheduled_at: string | null; venue: string | null }) {
  return {
    match_id: projection.match_id,
    league_id: projection.league_id,
    status: projection.status,
    outcome: projection.outcome,
    scheduled_at: schedule?.scheduled_at ?? null,
    venue: schedule?.venue ?? null,
    home: { team_id: projection.home.team_id, name: names[projection.home.team_id], score: projection.home.score },
    away: { team_id: projection.away.team_id, name: names[projection.away.team_id], score: projection.away.score },
  };
}

export async function listLeagueFixtures(principal: Principal, leagueId: string): Promise<Record<string, unknown>> {
  await authorize(principal, "league.read", { kind: "league", id: leagueId });
  const { config, projections } = await loadLeagueProjections(leagueId);
  const names = await teamNames(config.teams);
  const schedule = await matchSchedule(projections.map((projection) => projection.match_id));
  const fixtures = projections
    .map((projection) => summary(projection, names, schedule.get(projection.match_id)))
    .sort((a, b) => String(a.scheduled_at).localeCompare(String(b.scheduled_at)));
  return { league_id: leagueId, fixtures };
}

export async function leagueStandingsView(principal: Principal, leagueId: string): Promise<Record<string, unknown>> {
  await authorize(principal, "league.read", { kind: "league", id: leagueId });
  const standings = await getStandings(leagueId);
  const table = standings.table as { team_id: string }[];
  return { ...standings, team_names: await teamNames(table.map((row) => row.team_id)) };
}

async function pinnedProduct(matchId: string): Promise<Record<string, unknown> | null> {
  const pin = await pool.query(
    `SELECT p.product_id, p.name, p.category, min(v.price_minor)::int AS from_price_minor
     FROM match_pins mp JOIN products p ON p.product_id = mp.product_id JOIN variants v ON v.product_id = p.product_id
     WHERE mp.match_id = $1 GROUP BY p.product_id`,
    [matchId],
  );
  return pin.rows[0] ?? null;
}

export async function getMatchView(principal: Principal, matchId: string): Promise<Record<string, unknown>> {
  const projection = await getScore(matchId);
  if (projection.league_id) await authorize(principal, "league.read", { kind: "league", id: projection.league_id });
  const names = await teamNames([projection.home.team_id, projection.away.team_id]);
  const schedule = await matchSchedule([matchId]);
  const canScore = projection.league_id
    ? await isAuthorized(principal, "league.fixtures.write", { kind: "league", id: projection.league_id })
    : principal.role === "super_admin";
  const sport = await pool.query("SELECT config->'scoring_events' AS scoring_events FROM sports WHERE sport_id = $1", [projection.sport_id]);
  return {
    ...summary(projection, names, schedule.get(matchId)),
    sport_id: projection.sport_id,
    version: projection.version,
    tiebreak_winner_team_id: projection.tiebreak_winner_team_id,
    home_detail: projection.home,
    away_detail: projection.away,
    events: projection.events,
    scoring_event_types: Object.keys(sport.rows[0]?.scoring_events ?? {}),
    pinned_product: await pinnedProduct(matchId),
    can_score: canScore,
  };
}

export async function pinProduct(principal: Principal, matchId: string, productId: string): Promise<Record<string, unknown>> {
  const product = await pool.query("SELECT club_id FROM products WHERE product_id = $1", [productId]);
  if (product.rowCount === 0) throw new ApiError(404, "PRODUCT_NOT_FOUND", `Product ${productId} does not exist.`, { product_id: productId });
  await authorize(principal, "club.products.write", { kind: "club", id: product.rows[0].club_id });
  const match = await pool.query("SELECT 1 FROM matches WHERE match_id = $1", [matchId]);
  if (match.rowCount === 0) throw new ApiError(404, "MATCH_NOT_FOUND", `Match ${matchId} does not exist.`, { match_id: matchId });
  await pool.query(
    "INSERT INTO match_pins (match_id, product_id) VALUES ($1, $2) ON CONFLICT (match_id) DO UPDATE SET product_id = EXCLUDED.product_id",
    [matchId, productId],
  );
  notifyMatchChanged(matchId);
  return { match_id: matchId, pinned_product: await pinnedProduct(matchId) };
}
