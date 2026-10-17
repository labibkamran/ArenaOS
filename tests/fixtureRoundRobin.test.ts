// Round-robin property checks: rounds, byes, pair coverage, home/away balance and withdrawal policies
import { describe, expect, it } from "vitest";
import { roundRobin } from "../src/services/fixtureRoundRobin";

const teamsOf = (n: number) => Array.from({ length: n }, (_, i) => `t${i + 1}`);

describe("roundRobin", () => {
  for (let n = 2; n <= 12; n++) {
    for (const legs of [1, 2]) {
      it(`satisfies structure for n=${n}, legs=${legs}`, () => {
        const teams = teamsOf(n);
        const result = roundRobin(teams, legs, [], "forfeit_remaining");
        const perLeg = n % 2 === 0 ? n - 1 : n;
        expect(result.round_count).toBe(perLeg * legs);
        const ordered = new Map<string, number>();
        const unordered = new Map<string, number>();
        for (let leg = 1; leg <= legs; leg++) {
          const homeCount = new Map(teams.map((t) => [t, 0]));
          const awayCount = new Map(teams.map((t) => [t, 0]));
          const byes = new Map(teams.map((t) => [t, 0]));
          for (const round of result.rounds.filter((r) => r.matches.every((m) => m.leg === leg))) {
            expect(round.matches).toHaveLength(Math.floor(n / 2));
            expect(round.byes).toHaveLength(n % 2);
            const seen = new Set<string>(round.byes);
            for (const match of round.matches) {
              expect(seen.has(match.home) || seen.has(match.away)).toBe(false);
              seen.add(match.home).add(match.away);
              homeCount.set(match.home, homeCount.get(match.home)! + 1);
              awayCount.set(match.away, awayCount.get(match.away)! + 1);
              ordered.set(`${match.home}>${match.away}`, (ordered.get(`${match.home}>${match.away}`) ?? 0) + 1);
              const key = [match.home, match.away].sort().join("-");
              unordered.set(key, (unordered.get(key) ?? 0) + 1);
            }
            for (const bye of round.byes) byes.set(bye, byes.get(bye)! + 1);
          }
          for (const team of teams) {
            expect(Math.abs(homeCount.get(team)! - awayCount.get(team)!)).toBeLessThanOrEqual(1);
            if (n % 2 === 1) expect(byes.get(team)).toBe(1);
          }
        }
        expect(unordered.size).toBe((n * (n - 1)) / 2);
        expect([...unordered.values()].every((count) => count === legs)).toBe(true);
        if (legs === 2) expect([...ordered.values()].every((count) => count === 1)).toBe(true);
        expect(result.rounds[0].matches[0].match_id).toBe("RR-L1-R1-M1");
      });
    }
  }

  it("forfeits remaining fixtures of a withdrawn team and keeps earlier ones scheduled", () => {
    const result = roundRobin(teamsOf(5), 1, [{ team_id: "t3", after_round: 2 }], "forfeit_remaining");
    for (const round of result.rounds) {
      for (const match of round.matches.filter((m) => m.home === "t3" || m.away === "t3")) {
        if (round.round <= 2) expect(match.status).toBe("scheduled");
        else expect(match).toMatchObject({ status: "forfeit", awarded_to: match.home === "t3" ? match.away : match.home });
      }
    }
    expect(result.summary.total).toBe(10);
    expect(result.summary.forfeit + result.summary.scheduled).toBe(10);
  });

  it("voids every fixture of a withdrawn team under void_all, and fixtures between two withdrawn teams", () => {
    const voidAll = roundRobin(teamsOf(4), 1, [{ team_id: "t1", after_round: 2 }], "void_all");
    expect(voidAll.summary).toMatchObject({ voided: 3, forfeit: 0 });
    const both = roundRobin(teamsOf(4), 1, [{ team_id: "t1", after_round: 0 }, { team_id: "t2", after_round: 0 }], "forfeit_remaining");
    expect(both.summary).toMatchObject({ voided: 1, forfeit: 4 });
  });

  it("rejects unknown withdrawn teams and out-of-range rounds", () => {
    expect(() => roundRobin(teamsOf(4), 1, [{ team_id: "zz", after_round: 1 }], "void_all")).toThrow();
    expect(() => roundRobin(teamsOf(4), 1, [{ team_id: "t1", after_round: 9 }], "void_all")).toThrow();
  });
});
