// Schedule conflict checks: venue double-booking, team overlap, loaned-player overlap, rest period and venue hours
import { describe, expect, it } from "vitest";
import { findScheduleConflicts, ScheduledMatch } from "../src/services/scheduleConflicts";

const at = (iso: string) => Date.parse(iso);
const match = (match_id: string, home: string, away: string, start: string, venue: string | null = null): ScheduledMatch => ({
  match_id,
  home_team_id: home,
  away_team_id: away,
  venue,
  start: at(start),
  durationMinutes: 90,
});
const rules = { minRestHours: 24, venueHours: new Map([["Arena", { open: 8, close: 22 }]]), playerSquads: [{ player_id: "loanee", squads: ["c", "e"] }] };

describe("findScheduleConflicts", () => {
  it("reports venue, team, player, rest and availability conflicts with entity ids", () => {
    const candidate = match("m1", "a", "b", "2026-10-20T21:00:00Z", "Arena");
    const others = [
      match("v", "x", "y", "2026-10-20T21:30:00Z", "Arena"),
      match("t", "a", "z", "2026-10-20T20:00:00Z"),
      match("r", "b", "w", "2026-10-21T08:00:00Z"),
    ];
    const types = findScheduleConflicts(candidate, others, rules).map((c) => `${c.type}:${c.match_id ?? c.venue}`);
    expect(types).toEqual(expect.arrayContaining(["venue_unavailable:Arena", "venue_double_booking:v", "team_overlap:t", "rest_period:r"]));
  });

  it("flags a player registered in two squads playing at the same time and passes a clean slot", () => {
    const candidate = match("m1", "c", "d", "2026-10-22T10:00:00Z");
    expect(findScheduleConflicts(candidate, [match("o", "e", "f", "2026-10-22T10:30:00Z")], rules)).toEqual([
      { type: "player_overlap", match_id: "o", player_id: "loanee" },
    ]);
    expect(findScheduleConflicts(candidate, [match("o", "g", "h", "2026-10-25T10:00:00Z")], rules)).toEqual([]);
  });
});
