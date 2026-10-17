// Match stream and stored event types plus the score projection shape
export type EventType =
  | "match_init"
  | "match_start"
  | "score"
  | "discipline"
  | "tiebreak_winner"
  | "match_end"
  | "compensation"
  | "match_postpone"
  | "match_abandon"
  | "match_cancel"
  | "match_reschedule";

export interface MatchRecord {
  match_id: string;
  sport_id: string;
  league_id: string | null;
  home_team_id: string;
  away_team_id: string;
}

export interface StoredEvent {
  event_id: string;
  sequence: number;
  type: EventType;
  payload: Record<string, unknown>;
  signature: string;
}

export interface TeamScore {
  team_id: string;
  score: number;
  wickets: number | null;
  balls: number | null;
  overs: string | null;
  fair_play: number;
}

export type MatchStatus = "upcoming" | "in_progress" | "completed" | "postponed" | "abandoned" | "cancelled";
export type MatchOutcome = "pending" | "home_win" | "away_win" | "draw" | "undecided";

export interface ScoreProjection {
  match_id: string;
  sport_id: string;
  league_id: string | null;
  status: MatchStatus;
  outcome: MatchOutcome;
  winner_team_id: string | null;
  tiebreak_winner_team_id: string | null;
  home: TeamScore;
  away: TeamScore;
  version: number;
  events: (StoredEvent & { compensated: boolean; compensated_by: string | null })[];
}
