// Pure rebuild of a match score from its append-only event log, driven only by sport config
import { MatchOutcome, MatchRecord, MatchStatus, ScoreProjection, StoredEvent, TeamScore } from "../models/matchModel";
import { ScoringEventRule, SportConfig } from "../models/sportModel";

const nextStatus: Partial<Record<StoredEvent["type"], MatchStatus>> = {
  match_start: "in_progress",
  match_end: "completed",
  match_postpone: "postponed",
  match_abandon: "abandoned",
  match_cancel: "cancelled",
  match_reschedule: "upcoming",
};

export const allowedFrom: Partial<Record<StoredEvent["type"], MatchStatus[]>> = {
  match_start: ["upcoming"],
  match_end: ["in_progress"],
  match_postpone: ["upcoming", "in_progress"],
  match_abandon: ["in_progress"],
  match_cancel: ["upcoming", "postponed"],
  match_reschedule: ["upcoming", "postponed"],
};

export function scoreValue(rule: ScoringEventRule): number {
  return rule.points ?? rule.runs ?? rule.rounds ?? 0;
}

export function compensationTargets(events: StoredEvent[]): Map<string, string> {
  const targets = new Map<string, string>();
  for (const event of events) {
    if (event.type === "compensation") targets.set(String(event.payload.compensates), event.event_id);
  }
  return targets;
}

export function projectMatch(sport: SportConfig, match: MatchRecord, events: StoredEvent[]): ScoreProjection {
  const compensatedBy = compensationTargets(events);
  const isInnings = sport.scoring_model === "innings";
  const ballsPerOver = sport.periods.balls_per_over ?? 1;
  const teams: Record<string, TeamScore> = {};
  for (const teamId of [match.home_team_id, match.away_team_id]) {
    teams[teamId] = {
      team_id: teamId,
      score: 0,
      wickets: isInnings ? 0 : null,
      balls: isInnings ? 0 : null,
      overs: null,
      fair_play: 0,
    };
  }

  let status: MatchStatus = "upcoming";
  let tiebreakWinner: string | null = null;
  for (const event of events) {
    status = nextStatus[event.type] ?? status;
    if (compensatedBy.has(event.event_id) || event.type === "compensation") continue;
    const team = teams[String(event.payload.team_id)];
    if (event.type === "score" && team) {
      const rule = sport.scoring_events[String(event.payload.event_type)] ?? {};
      team.score += scoreValue(rule);
      if (isInnings) {
        if (rule.legal_ball) team.balls! += 1;
        if (rule.wicket) team.wickets! += 1;
      }
    }
    if (event.type === "discipline" && team) team.fair_play += Number(event.payload.points);
    if (event.type === "tiebreak_winner" && team) tiebreakWinner = team.team_id;
  }

  for (const team of Object.values(teams)) {
    if (isInnings) team.overs = `${Math.floor(team.balls! / ballsPerOver)}.${team.balls! % ballsPerOver}`;
  }

  const home = teams[match.home_team_id];
  const away = teams[match.away_team_id];
  let winner: string | null = null;
  if (home.score > away.score) winner = home.team_id;
  else if (away.score > home.score) winner = away.team_id;
  else winner = tiebreakWinner;

  let outcome: MatchOutcome = "pending";
  if (status === "completed") {
    if (winner === home.team_id) outcome = "home_win";
    else if (winner === away.team_id) outcome = "away_win";
    else outcome = sport.draw_allowed ? "draw" : "undecided";
  }

  return {
    match_id: match.match_id,
    sport_id: match.sport_id,
    league_id: match.league_id,
    status,
    outcome,
    winner_team_id: status === "completed" ? winner : null,
    tiebreak_winner_team_id: tiebreakWinner,
    home,
    away,
    version: events.length,
    events: events.map((event) => ({
      ...event,
      compensated: compensatedBy.has(event.event_id),
      compensated_by: compensatedBy.get(event.event_id) ?? null,
    })),
  };
}
