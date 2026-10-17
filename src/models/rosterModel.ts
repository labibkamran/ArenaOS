// Roster scenario entities: league rules, squads, player registrations and audit entries
export interface InProgressMatch {
  match_id: string;
  home_squad_id: string;
  away_squad_id: string;
}

export interface RosterLeague {
  league_id: string;
  tenant_id: string;
  sport_id: string;
  transfer_window: { open: string; close: string };
  max_squad_size: number;
  required_positions: Record<string, number>;
  matches_in_progress: InProgressMatch[];
}

export interface RosterSquad {
  squad_id: string;
  league_id: string;
  club_id: string;
  tenant_id: string;
  name: string;
}

export interface RosterPlayer {
  player_id: string;
  league_id: string;
  name: string;
  position: string;
  squad_id: string | null;
  parent_squad_id: string | null;
  role: string;
  registration_type: string;
  start_date: string | null;
  loan_end_date: string | null;
}

export interface AuditEntry {
  audit_id: string;
  action: "transfer" | "loan" | "release" | "loan_return";
  player_id: string;
  league_id: string;
  from_squad_id: string | null;
  to_squad_id: string | null;
  effective_date: string;
  state: "active" | "deferred_until_match_end";
  who: string;
  when: string;
  why: string;
}
