// Bracket checks: exact seed order and byes, advancement, third place, double-elim counts, routing graph and reset
import { describe, expect, it } from "vitest";
import { BracketMatch, doubleElimination, seedOrder, singleElimination } from "../src/services/fixtureBrackets";

const teamsOf = (n: number) => Array.from({ length: n }, (_, i) => `t${i + 1}`);
const flat = (rounds: { matches: BracketMatch[] }[]) => rounds.flatMap((round) => round.matches);

describe("singleElimination", () => {
  it("builds the exact recursive seed order", () => {
    expect(seedOrder(8)).toEqual([1, 8, 4, 5, 2, 7, 3, 6]);
  });

  it("places byes for six teams and propagates bye winners", () => {
    const result = singleElimination(teamsOf(6), false, []);
    expect(result.bracket_size).toBe(8);
    expect(result.rounds).toHaveLength(3);
    const [m1, m2, m3, m4] = result.rounds[0].matches;
    expect(m1).toMatchObject({ home: "t1", away: null, bye: true, winner: "t1", home_seed: 1 });
    expect(m2).toMatchObject({ home: "t4", away: "t5", home_seed: 4, away_seed: 5, bye: false, winner_to: { match_id: "R2M1", slot: "away" } });
    expect(m3).toMatchObject({ home: "t2", bye: true, winner: "t2" });
    expect(m4).toMatchObject({ home: "t3", away: "t6" });
    expect(result.rounds[1].matches[0]).toMatchObject({ match_id: "R2M1", home: "t1", away: null });
    expect(result.rounds[2].matches[0].winner_to).toBeNull();
  });

  it("applies results in any order and adds a third-place match", () => {
    const result = singleElimination(teamsOf(4), true, [
      { match_id: "R2M1", winner: "t1" },
      { match_id: "R1M1", winner: "t1" },
      { match_id: "R1M2", winner: "t3" },
    ]);
    const matches = flat(result.rounds);
    expect(matches.find((m) => m.match_id === "R2M1")).toMatchObject({ home: "t1", away: "t3", winner: "t1", loser: "t3" });
    expect(matches.find((m) => m.match_id === "TP")).toMatchObject({ bracket: "third_place", home: "t4", away: "t2" });
  });

  it("rejects unknown matches and non-participant winners", () => {
    expect(() => singleElimination(teamsOf(4), false, [{ match_id: "R9M1", winner: "t1" }])).toThrow();
    expect(() => singleElimination(teamsOf(4), false, [{ match_id: "R1M1", winner: "t2" }])).toThrow();
  });
});

describe("doubleElimination", () => {
  for (const n of [3, 4, 5, 6, 8, 11, 16]) {
    it(`has exact counts and a valid routing graph for n=${n}`, () => {
      const result = doubleElimination(teamsOf(n), true, []);
      const size = result.bracket_size;
      const winners = flat(result.winners);
      const losers = flat(result.losers);
      expect(winners).toHaveLength(size - 1);
      expect(losers).toHaveLength(size - 2);
      const all = [...winners, ...losers, ...result.grand_final];
      const feeds = new Map<string, number>();
      for (const match of all) {
        for (const target of [match.winner_to, match.loser_to]) {
          if (target) feeds.set(`${target.match_id}:${target.slot}`, (feeds.get(`${target.match_id}:${target.slot}`) ?? 0) + 1);
        }
      }
      for (const match of all.filter((m) => !m.match_id.startsWith("WR1M"))) {
        expect(feeds.get(`${match.match_id}:home`)).toBe(1);
        expect(feeds.get(`${match.match_id}:away`)).toBe(1);
      }
      expect(winners.every((m) => m.loser_to !== null)).toBe(true);
      expect(losers.every((m) => m.loser_to === null)).toBe(true);
      const wrFinal = winners[winners.length - 1];
      expect(wrFinal.winner_to).toEqual({ match_id: "GF1", slot: "home" });
      expect(wrFinal.loser_to?.match_id).toBe(losers[losers.length - 1].match_id);
      expect(losers[losers.length - 1].winner_to).toEqual({ match_id: "GF1", slot: "away" });
    });
  }

  it("requires the reset only when the losers-bracket champion wins GF1", () => {
    const play = (gf1Winner: "home" | "away") => {
      const base = doubleElimination(teamsOf(4), true, [
        { match_id: "WR1M1", winner: "t1" },
        { match_id: "WR1M2", winner: "t2" },
        { match_id: "WR2M1", winner: "t1" },
        { match_id: "LR1M1", winner: "t4" },
        { match_id: "LR2M1", winner: "t2" },
      ]);
      const gf1 = base.grand_final[0];
      expect(base.grand_final[1]).toMatchObject({ conditional: true, required: null, home: "t1", away: "t2" });
      const winner = gf1Winner === "home" ? gf1.home! : gf1.away!;
      return doubleElimination(teamsOf(4), true, [
        { match_id: "WR1M1", winner: "t1" },
        { match_id: "WR1M2", winner: "t2" },
        { match_id: "WR2M1", winner: "t1" },
        { match_id: "LR1M1", winner: "t4" },
        { match_id: "LR2M1", winner: "t2" },
        { match_id: "GF1", winner },
      ]).grand_final[1];
    };
    expect(play("away").required).toBe(true);
    expect(play("home").required).toBe(false);
    expect(doubleElimination(teamsOf(4), false, []).grand_final).toHaveLength(1);
  });

  it("auto-advances losers-bracket walkovers created by first-round byes", () => {
    const result = doubleElimination(teamsOf(3), false, [{ match_id: "WR1M2", winner: "t2" }]);
    const lr1 = flat(result.losers).find((m) => m.match_id === "LR1M1")!;
    expect(lr1).toMatchObject({ bye: true, winner: "t3" });
  });
});
