// Pure standings computation: points table, recursive tie-break resolution, H2H matrix, qualification status
import { HeadToHead, LeagueConfig, MatchResult, StandingRow } from "../models/leagueModel";
import { ScoringModel } from "../models/sportModel";
import { lotsKey } from "./signatureService";

interface Aggregate {
  played: number;
  won: number;
  drawn: number;
  lost: number;
  points: number;
  scored: number;
  conceded: number;
  oversFaced: number;
  oversBowled: number;
  fairPlay: number;
}

function emptyAggregate(): Aggregate {
  return { played: 0, won: 0, drawn: 0, lost: 0, points: 0, scored: 0, conceded: 0, oversFaced: 0, oversBowled: 0, fairPlay: 0 };
}

function round3(value: number): number {
  return Math.round(value * 1000) / 1000;
}

function aggregate(teamId: string, results: MatchResult[], config: LeagueConfig): Aggregate {
  const total = emptyAggregate();
  for (const result of results) {
    const isHome = result.home === teamId;
    if (!isHome && result.away !== teamId) continue;
    total.played += 1;
    total.scored += isHome ? result.home_score : result.away_score;
    total.conceded += isHome ? result.away_score : result.home_score;
    total.oversFaced += isHome ? result.home_overs : result.away_overs;
    total.oversBowled += isHome ? result.away_overs : result.home_overs;
    total.fairPlay += isHome ? result.home_fair_play : result.away_fair_play;
    const won = result.outcome === (isHome ? "home_win" : "away_win");
    if (result.outcome === "draw") total.drawn += 1;
    else if (won) total.won += 1;
    else total.lost += 1;
  }
  total.points = total.won * config.points.win + total.drawn * config.points.draw + total.lost * config.points.loss;
  return total;
}

function differential(stats: Aggregate, model: ScoringModel): number {
  if (model !== "innings") return stats.scored - stats.conceded;
  const scoredRate = stats.oversFaced > 0 ? stats.scored / stats.oversFaced : 0;
  const concededRate = stats.oversBowled > 0 ? stats.conceded / stats.oversBowled : 0;
  return round3(scoredRate - concededRate);
}

interface Resolution {
  order: string[];
  separators: string[];
}

export function computeStandings(
  leagueId: string,
  model: ScoringModel,
  config: LeagueConfig,
  results: MatchResult[],
): { table: StandingRow[]; h2h: Record<string, Record<string, HeadToHead>> } {
  const overall = new Map(config.teams.map((team) => [team, aggregate(team, results, config)]));
  const criteria = [...config.tie_break_order.filter((name) => name !== "draw_lots"), "draw_lots"];

  function criterionValue(criterion: string, team: string, group: string[]): number | string {
    const stats = overall.get(team)!;
    if (criterion === "overall_diff") return differential(stats, model);
    if (criterion === "scored") return stats.scored;
    if (criterion === "fair_play") return stats.fairPlay;
    if (criterion === "draw_lots") return lotsKey(config.lots_seed, leagueId, team);
    const members = new Set(group);
    const mini = aggregate(team, results.filter((result) => members.has(result.home) && members.has(result.away)), config);
    return criterion === "h2h_points" ? mini.points : differential(mini, model);
  }

  function resolve(group: string[]): Resolution {
    for (const criterion of criteria) {
      const values = new Map(group.map((team) => [team, criterionValue(criterion, team, group)]));
      const distinct = [...new Set(values.values())];
      if (distinct.length === 1) continue;
      distinct.sort((a, b) => (typeof a === "string" ? (a < b ? -1 : 1) : (b as number) - (a as number)));
      const order: string[] = [];
      const separators: string[] = [];
      distinct.forEach((value, index) => {
        const subgroup = group.filter((team) => values.get(team) === value);
        if (index > 0) separators.push(criterion);
        const inner = subgroup.length > 1 ? resolve(subgroup) : { order: subgroup, separators: [] };
        order.push(...inner.order);
        separators.push(...inner.separators);
      });
      return { order, separators };
    }
    return { order: group, separators: group.slice(1).map(() => "draw_lots") };
  }

  const byPoints = [...config.teams].sort((a, b) => overall.get(b)!.points - overall.get(a)!.points);
  const resolvedBy = new Map<string, string | null>();
  const finalOrder: string[] = [];
  for (let start = 0; start < byPoints.length; ) {
    const points = overall.get(byPoints[start])!.points;
    const group = byPoints.filter((team) => overall.get(team)!.points === points);
    const resolution = group.length > 1 ? resolve(group) : { order: group, separators: [] };
    resolution.order.forEach((team, index) => resolvedBy.set(team, resolution.separators[index] ?? null));
    finalOrder.push(...resolution.order);
    start += group.length;
  }

  const playedIds = new Set(results.map((result) => result.match_id));
  const remaining = new Map(config.teams.map((team) => [team, 0]));
  for (const fixture of config.fixtures) {
    if (playedIds.has(fixture.match_id)) continue;
    for (const team of [fixture.home, fixture.away]) remaining.set(team, (remaining.get(team) ?? 0) + 1);
  }
  const maxPoints = (team: string) => overall.get(team)!.points + config.points.win * remaining.get(team)!;
  const spots = config.qualification_spots;

  const table: StandingRow[] = finalOrder.map((team, index) => {
    const stats = overall.get(team)!;
    const others = config.teams.filter((other) => other !== team);
    const threats = others.filter((other) => maxPoints(other) >= stats.points).length;
    const ahead = others.filter((other) => overall.get(other)!.points > maxPoints(team)).length;
    const status = threats < spots ? "clinched" : ahead >= spots ? "eliminated" : "still_possible";
    return {
      rank: index + 1,
      team_id: team,
      played: stats.played,
      won: stats.won,
      drawn: stats.drawn,
      lost: stats.lost,
      scored: stats.scored,
      conceded: stats.conceded,
      diff: differential(stats, model),
      points: stats.points,
      fair_play: stats.fairPlay,
      status,
      resolved_by: resolvedBy.get(team) ?? null,
    };
  });

  const h2h: Record<string, Record<string, HeadToHead>> = {};
  for (const team of config.teams) {
    h2h[team] = {};
    for (const opponent of config.teams) {
      if (opponent === team) continue;
      const pair = results.filter(
        (result) => (result.home === team && result.away === opponent) || (result.home === opponent && result.away === team),
      );
      const stats = aggregate(team, pair, config);
      h2h[team][opponent] = { played: stats.played, points: stats.points, scored: stats.scored, conceded: stats.conceded };
    }
  }

  return { table, h2h };
}
