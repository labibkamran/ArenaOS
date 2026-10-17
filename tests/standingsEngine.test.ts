// Standings checks: 3-way H2H mini-league, draw_lots vector, NRR, H2H matrix and qualification status
import { describe, expect, it } from "vitest";
import { LeagueConfig, MatchResult } from "../src/models/leagueModel";
import { computeStandings } from "../src/services/standingsEngine";

const config = (teams: string[], fixtures: [string, string, string][], spots = 2): LeagueConfig => ({
  teams,
  fixtures: fixtures.map(([match_id, home, away]) => ({ match_id, home, away })),
  points: { win: 3, draw: 1, loss: 0 },
  tie_break_order: ["h2h_points", "h2h_diff", "overall_diff", "scored", "fair_play", "draw_lots"],
  qualification_spots: spots,
  lots_seed: 42,
});

const result = (match_id: string, home: string, away: string, hs: number, as: number, extra: Partial<MatchResult> = {}): MatchResult => ({
  match_id,
  home,
  away,
  outcome: hs > as ? "home_win" : hs < as ? "away_win" : "draw",
  home_score: hs,
  away_score: as,
  home_overs: 0,
  away_overs: 0,
  home_fair_play: 0,
  away_fair_play: 0,
  ...extra,
});

describe("computeStandings", () => {
  it("orders by drawing of lots when everything is level (Appendix A vector 2)", () => {
    const { table } = computeStandings("lg-1", "event", config(["t1", "t2", "t3"], []), []);
    expect(table.map((row) => row.team_id)).toEqual(["t1", "t3", "t2"]);
    expect(table.map((row) => row.resolved_by)).toEqual(["draw_lots", "draw_lots", null]);
    expect(table.every((row) => row.status === "still_possible")).toBe(true);
  });

  it("resolves a 3-way tie by the head-to-head mini-league and restarts on split", () => {
    const fixtures: [string, string, string][] = [
      ["m1", "a", "b"], ["m2", "b", "c"], ["m3", "c", "a"],
      ["m4", "a", "d"], ["m5", "b", "d"], ["m6", "c", "d"],
    ];
    const results = [
      result("m1", "a", "b", 3, 0),
      result("m2", "b", "c", 1, 0),
      result("m3", "c", "a", 1, 0),
      result("m4", "a", "d", 0, 1),
      result("m5", "b", "d", 0, 1),
      result("m6", "c", "d", 0, 1),
    ];
    const { table, h2h } = computeStandings("lg-x", "event", config(["a", "b", "c", "d"], fixtures, 1), results);
    expect(table.map((row) => row.team_id)).toEqual(["d", "a", "c", "b"]);
    expect(table[0]).toMatchObject({ points: 9, status: "clinched", resolved_by: null });
    expect(table.slice(1).map((row) => row.resolved_by)).toEqual(["h2h_diff", "h2h_diff", null]);
    expect(h2h.a.b).toEqual({ played: 1, points: 3, scored: 3, conceded: 0 });
    expect(h2h.a.d).toEqual({ played: 1, points: 0, scored: 0, conceded: 1 });
    expect(table[3].status).toBe("eliminated");
  });

  it("computes net run rate with all-out innings counted as full overs", () => {
    const results = [result("m1", "a", "b", 160, 120, { home_overs: 20, away_overs: 20 })];
    const { table } = computeStandings("lg-c", "innings", config(["a", "b"], [["m1", "a", "b"]], 1), results);
    expect(table[0]).toMatchObject({ team_id: "a", diff: 2, status: "clinched" });
    expect(table[1]).toMatchObject({ team_id: "b", diff: -2, status: "eliminated" });
  });
});
