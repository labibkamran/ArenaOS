// Swiss checks: exact round 1, the contract example, minimum-difference pairing, bye rules and NO_VALID_PAIRING
import { describe, expect, it } from "vitest";
import { swissRound } from "../src/services/fixtureSwiss";

const teamsOf = (n: number) => Array.from({ length: n }, (_, i) => `t${i + 1}`);

describe("swissRound", () => {
  it("pairs round 1 exactly as seed i vs seed i+m with the last seed on a bye", () => {
    const result = swissRound(teamsOf(5), 3, 1, []);
    expect(result.pairings).toEqual([
      { match_id: "SW-R1-M1", home: "t1", away: "t3" },
      { match_id: "SW-R1-M2", home: "t2", away: "t4" },
    ]);
    expect(result.bye).toBe("t5");
  });

  it("matches the contract example standings and pairs round 2 without rematches", () => {
    const result = swissRound(teamsOf(5), 3, 2, [
      {
        round: 1,
        bye: "t5",
        matches: [
          { home: "t1", away: "t3", result: "home" },
          { home: "t2", away: "t4", result: "draw" },
        ],
      },
    ]);
    expect(result.standings.slice(0, 3)).toEqual([
      { rank: 1, team_id: "t1", score: 1, buchholz: 0 },
      { rank: 2, team_id: "t5", score: 1, buchholz: 0 },
      { rank: 3, team_id: "t2", score: 0.5, buchholz: 0.5 },
    ]);
    expect(result.bye).toBe("t3");
    const pairs = result.pairings.map((p) => [p.home, p.away].sort().join("-"));
    expect(pairs).not.toContain("t1-t3");
    expect(pairs).not.toContain("t2-t4");
    const scores = new Map(result.standings.map((row) => [row.team_id, row.score]));
    const cost = result.pairings.reduce((sum, p) => sum + Math.abs(scores.get(p.home)! - scores.get(p.away)!), 0);
    expect(cost).toBe(1);
  });

  it("finds a globally optimal rematch-free pairing where greedy would get stuck", () => {
    const history = [
      { round: 1, bye: null, matches: [{ home: "t1", away: "t3", result: "home" as const }, { home: "t2", away: "t4", result: "home" as const }] },
      { round: 2, bye: null, matches: [{ home: "t1", away: "t2", result: "draw" as const }, { home: "t3", away: "t4", result: "draw" as const }] },
    ];
    const result = swissRound(teamsOf(4), 3, 3, history);
    const pairs = result.pairings.map((p) => [p.home, p.away].sort().join("-")).sort();
    expect(pairs).toEqual(["t1-t4", "t2-t3"]);
  });

  it("returns 409 NO_VALID_PAIRING when every pairing is a rematch", () => {
    const history = [
      { round: 1, bye: null, matches: [{ home: "t1", away: "t2", result: "home" as const }, { home: "t3", away: "t4", result: "home" as const }] },
      { round: 2, bye: null, matches: [{ home: "t1", away: "t3", result: "home" as const }, { home: "t2", away: "t4", result: "home" as const }] },
      { round: 3, bye: null, matches: [{ home: "t1", away: "t4", result: "home" as const }, { home: "t2", away: "t3", result: "home" as const }] },
    ];
    expect(() => swissRound(teamsOf(4), 3, 4, history)).toThrowError(expect.objectContaining({ code: "NO_VALID_PAIRING" }));
  });

  it("rejects history that does not cover exactly the earlier rounds", () => {
    expect(() => swissRound(teamsOf(4), 3, 3, [])).toThrowError(expect.objectContaining({ code: "VALIDATION_ERROR" }));
  });
});
