// Score projection checks for event, innings and round models plus compensation
import { describe, expect, it } from "vitest";
import { MatchRecord, StoredEvent } from "../src/models/matchModel";
import { SportConfig } from "../src/models/sportModel";
import { projectMatch } from "../src/services/scoreProjection";
import { seedSports } from "../src/migrations/seedData";

const sport = (id: string) => seedSports.find((s) => s.sport_id === id) as unknown as SportConfig;
const match: MatchRecord = { match_id: "m1", sport_id: "x", league_id: null, home_team_id: "t1", away_team_id: "t2" };
let seq = 0;
const ev = (type: StoredEvent["type"], payload: Record<string, unknown> = {}, id = `e${++seq}`): StoredEvent => ({
  event_id: id,
  sequence: seq,
  type,
  payload,
  signature: "sig",
});

describe("projectMatch", () => {
  it("sums event-model points and ignores compensated events", () => {
    const events = [
      ev("match_start"),
      ev("score", { team_id: "t1", event_type: "goal" }, "g1"),
      ev("score", { team_id: "t1", event_type: "goal" }, "g2"),
      ev("score", { team_id: "t2", event_type: "goal" }),
      ev("compensation", { compensates: "g2", reason: "offside" }, "c1"),
      ev("discipline", { team_id: "t2", points: -1 }),
      ev("match_end"),
    ];
    const result = projectMatch(sport("football"), match, events);
    expect(result.home.score).toBe(1);
    expect(result.away.score).toBe(1);
    expect(result.away.fair_play).toBe(-1);
    expect(result.status).toBe("completed");
    expect(result.outcome).toBe("draw");
    expect(result.winner_team_id).toBeNull();
    expect(result.events.find((e) => e.event_id === "g2")).toMatchObject({ compensated: true, compensated_by: "c1" });
    expect(result.version).toBe(7);
  });

  it("tracks innings runs, legal balls, wickets and overs", () => {
    const events = [
      ev("match_start"),
      ev("score", { team_id: "t1", event_type: "four" }),
      ev("score", { team_id: "t1", event_type: "wide" }),
      ev("score", { team_id: "t1", event_type: "wicket" }),
      ...Array.from({ length: 6 }, () => ev("score", { team_id: "t1", event_type: "single" })),
    ];
    const result = projectMatch(sport("cricket"), match, events);
    expect(result.home).toMatchObject({ score: 11, balls: 8, wickets: 1, overs: "1.2" });
    expect(result.away).toMatchObject({ score: 0, balls: 0, overs: "0.0" });
    expect(result.outcome).toBe("pending");
  });

  it("uses an active tiebreak winner and reports undecided once it is compensated", () => {
    const base = [ev("match_start"), ev("score", { team_id: "t2", event_type: "round_win" }), ev("score", { team_id: "t1", event_type: "round_win" })];
    const tiebreak = ev("tiebreak_winner", { team_id: "t2" }, "tb1");
    const decided = projectMatch(sport("esports"), match, [...base, tiebreak, ev("match_end")]);
    expect(decided.outcome).toBe("away_win");
    expect(decided.winner_team_id).toBe("t2");
    const undone = projectMatch(sport("esports"), match, [...base, tiebreak, ev("match_end"), ev("compensation", { compensates: "tb1", reason: "x" })]);
    expect(undone.outcome).toBe("undecided");
    expect(undone.tiebreak_winner_team_id).toBeNull();
  });
});
