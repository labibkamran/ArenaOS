// Sport configuration stored as data (scoring model, periods, scoring events, roster rules)
export type ScoringModel = "event" | "innings" | "round";

export interface ScoringEventRule {
  points?: number;
  runs?: number;
  legal_ball?: boolean;
  wicket?: boolean;
  rounds?: number;
}

export interface SportConfig {
  sport_id: string;
  name: string;
  scoring_model: ScoringModel;
  periods: Record<string, number>;
  scoring_events: Record<string, ScoringEventRule>;
  draw_allowed: boolean;
  overtime: { policy: string; duration_minutes?: number };
  tie_break_order: string[];
  roster: { min_squad_size: number; max_squad_size: number; required_positions: Record<string, number> };
}
