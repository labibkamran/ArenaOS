// HTTP contract checks for POST /audit/v1/fixtures: defaults, limits and validation errors per format
import request from "supertest";
import { describe, expect, it } from "vitest";
import { app } from "../src/app";

const post = (body: unknown) => request(app).post("/audit/v1/fixtures").send(body as object);
const teams = (n: number) => Array.from({ length: n }, (_, i) => `t${i + 1}`);

describe("POST /audit/v1/fixtures", () => {
  it("generates each format with defaults", async () => {
    expect((await post({ format: "round_robin", teams: teams(5) })).body).toMatchObject({ legs: 1, round_count: 5, summary: { total: 10 } });
    expect((await post({ format: "swiss", teams: teams(6) })).body).toMatchObject({ round: 1, total_rounds: 3 });
    expect((await post({ format: "single_elim", teams: teams(6) })).body.bracket_size).toBe(8);
    expect((await post({ format: "double_elim", teams: teams(8), params: { bracket_reset: true } })).body.grand_final).toHaveLength(2);
  });

  it("rejects limits, duplicates, bad formats and bad params with 400", async () => {
    expect((await post({ format: "round_robin", teams: teams(41) })).status).toBe(400);
    expect((await post({ format: "double_elim", teams: teams(2) })).status).toBe(400);
    expect((await post({ format: "single_elim", teams: ["a", "a"] })).status).toBe(400);
    expect((await post({ format: "league", teams: teams(4) })).status).toBe(400);
    expect((await post({ format: "swiss", teams: teams(4), params: { total_rounds: 4 } })).status).toBe(400);
    expect((await post({ format: "swiss", teams: teams(4), params: { total_rounds: 2, round: 3 } })).status).toBe(400);
    expect((await post({ format: "round_robin", teams: teams(4), params: { withdrawals: [{ team_id: "x", after_round: 1 }] } })).status).toBe(400);
    expect((await post({ format: "single_elim", teams: teams(4), params: { results: [{ match_id: "R1M1", winner: "t9" }] } })).status).toBe(400);
  });
});
