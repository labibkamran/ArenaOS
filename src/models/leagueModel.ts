// League standings configuration, per-match results and the standings response shape
export interface LeagueFixture {
  match_id: string;
  home: string;
  away: string;
}

export interface LeagueConfig {
  teams: string[];
  fixtures: LeagueFixture[];
  points: { win: number; draw: number; loss: number };
  tie_break_order: string[];
  qualification_spots: number;
  lots_seed: number;
}

export interface MatchResult {
  match_id: string;
  home: string;
  away: string;
  outcome: "home_win" | "away_win" | "draw";
  home_score: number;
  away_score: number;
  home_overs: number;
  away_overs: number;
  home_fair_play: number;
  away_fair_play: number;
}

export interface StandingRow {
  rank: number;
  team_id: string;
  played: number;
  won: number;
  drawn: number;
  lost: number;
  scored: number;
  conceded: number;
  diff: number;
  points: number;
  fair_play: number;
  status: "clinched" | "eliminated" | "still_possible";
  resolved_by: string | null;
}

export interface HeadToHead {
  played: number;
  points: number;
  scored: number;
  conceded: number;
}
