// Pure schedule conflict detection: venue double-booking, team overlap, shared players, minimum rest and venue hours
export interface ScheduledMatch {
  match_id: string;
  home_team_id: string;
  away_team_id: string;
  venue: string | null;
  start: number;
  durationMinutes: number;
}

export interface ScheduleRules {
  minRestHours: number;
  venueHours: Map<string, { open: number; close: number }>;
  playerSquads: { player_id: string; squads: string[] }[];
}

export interface ScheduleConflict {
  type: "venue_double_booking" | "team_overlap" | "player_overlap" | "rest_period" | "venue_unavailable";
  match_id: string | null;
  team_id?: string;
  player_id?: string;
  venue?: string;
}

const hour = 3_600_000;

function overlaps(a: ScheduledMatch, b: ScheduledMatch): boolean {
  return a.start < b.start + b.durationMinutes * 60_000 && b.start < a.start + a.durationMinutes * 60_000;
}

export function findScheduleConflicts(candidate: ScheduledMatch, others: ScheduledMatch[], rules: ScheduleRules): ScheduleConflict[] {
  const conflicts: ScheduleConflict[] = [];
  const teams = [candidate.home_team_id, candidate.away_team_id];
  const window = candidate.venue ? rules.venueHours.get(candidate.venue) : undefined;
  if (window) {
    const startHour = new Date(candidate.start).getUTCHours() + new Date(candidate.start).getUTCMinutes() / 60;
    const endHour = startHour + candidate.durationMinutes / 60;
    if (startHour < window.open || endHour > window.close) conflicts.push({ type: "venue_unavailable", match_id: null, venue: candidate.venue! });
  }
  for (const other of others) {
    if (other.match_id === candidate.match_id) continue;
    const otherTeams = [other.home_team_id, other.away_team_id];
    const shared = teams.filter((team) => otherTeams.includes(team));
    if (overlaps(candidate, other)) {
      if (candidate.venue && candidate.venue === other.venue) conflicts.push({ type: "venue_double_booking", match_id: other.match_id, venue: candidate.venue });
      for (const team of shared) conflicts.push({ type: "team_overlap", match_id: other.match_id, team_id: team });
      if (shared.length === 0) {
        for (const player of rules.playerSquads) {
          if (player.squads.some((squad) => teams.includes(squad)) && player.squads.some((squad) => otherTeams.includes(squad))) {
            conflicts.push({ type: "player_overlap", match_id: other.match_id, player_id: player.player_id });
          }
        }
      }
    } else {
      const gap = Math.min(
        Math.abs(candidate.start - (other.start + other.durationMinutes * 60_000)),
        Math.abs(other.start - (candidate.start + candidate.durationMinutes * 60_000)),
      );
      for (const team of shared) {
        if (gap < rules.minRestHours * hour) conflicts.push({ type: "rest_period", match_id: other.match_id, team_id: team });
      }
    }
  }
  return conflicts;
}
