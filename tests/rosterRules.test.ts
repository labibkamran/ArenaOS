// Roster rule checks in contract order, loan effects, auto-return and in-progress deferral
import { describe, expect, it } from "vitest";
import { RosterLeague, RosterPlayer, RosterSquad } from "../src/models/rosterModel";
import { applyTransfer, asOfDate, blockingMatchId, checkTransfer } from "../src/services/rosterRules";
import { TransferRequest } from "../src/validators/rosterValidator";

const league: RosterLeague = {
  league_id: "lg-r1",
  tenant_id: "tenant-alpha",
  sport_id: "football",
  transfer_window: { open: "2026-09-01", close: "2026-09-30" },
  max_squad_size: 3,
  required_positions: { gk: 1 },
  matches_in_progress: [{ match_id: "m-live", home_squad_id: "sq-a", away_squad_id: "sq-b" }],
};
const squads = new Map<string, RosterSquad>([
  ["sq-a", { squad_id: "sq-a", league_id: "lg-r1", club_id: "c-a", tenant_id: "tenant-alpha", name: "A" }],
  ["sq-b", { squad_id: "sq-b", league_id: "lg-r1", club_id: "c-b", tenant_id: "tenant-alpha", name: "B" }],
  ["sq-x", { squad_id: "sq-x", league_id: "lg-x", club_id: "c-x", tenant_id: "tenant-beta", name: "X" }],
]);
const player = (player_id: string, position: string, squad_id: string, extra: Partial<RosterPlayer> = {}): RosterPlayer => ({
  player_id,
  league_id: "lg-r1",
  name: player_id,
  position,
  squad_id,
  parent_squad_id: null,
  role: "starter",
  registration_type: "initial",
  start_date: null,
  loan_end_date: null,
  ...extra,
});
const players = [player("p1", "gk", "sq-a"), player("p2", "df", "sq-a")];
const request = (overrides: Partial<TransferRequest>): TransferRequest => ({
  request_id: "tr-1",
  league_id: "lg-r1",
  player_id: "p2",
  type: "transfer",
  from_squad_id: "sq-a",
  to_squad_id: "sq-b",
  effective_date: "2026-09-30",
  loan_end_date: null,
  reason: "Tactical move",
  requested_by: "user-77",
  ...overrides,
});
const codeOf = (fn: () => unknown) => {
  try {
    fn();
    return "OK";
  } catch (error) {
    return (error as { code: string }).code;
  }
};

describe("checkTransfer", () => {
  it("accepts a valid last-day transfer", () => {
    expect(codeOf(() => checkTransfer(league, squads, players, request({})))).toBe("OK");
  });

  it("returns each rule failure in contract order", () => {
    expect(codeOf(() => checkTransfer(league, squads, players, request({ player_id: "nobody" })))).toBe("PLAYER_NOT_FOUND");
    expect(codeOf(() => checkTransfer(league, squads, players, request({ to_squad_id: "sq-zz" })))).toBe("SQUAD_NOT_FOUND");
    expect(codeOf(() => checkTransfer(league, squads, players, request({ to_squad_id: "sq-x" })))).toBe("CROSS_TENANT_TRANSFER");
    expect(codeOf(() => checkTransfer(league, squads, players, request({ from_squad_id: "sq-b", to_squad_id: "sq-a" })))).toBe("NOT_IN_SQUAD");
    expect(codeOf(() => checkTransfer(league, squads, players, request({ effective_date: "2026-10-01" })))).toBe("TRANSFER_WINDOW_CLOSED");
    expect(codeOf(() => checkTransfer(league, squads, players, request({ type: "release", to_squad_id: null, effective_date: "2027-01-01" })))).toBe("OK");
    const loaned = [player("p1", "gk", "sq-a"), player("p2", "df", "sq-b", { registration_type: "loan", parent_squad_id: "sq-a", loan_end_date: "2026-12-31" })];
    expect(codeOf(() => checkTransfer(league, squads, loaned, request({ from_squad_id: "sq-b", to_squad_id: "sq-a" })))).toBe("PLAYER_ON_LOAN");
    const full = [...players, player("b1", "df", "sq-b"), player("b2", "df", "sq-b"), player("b3", "df", "sq-b")];
    expect(codeOf(() => checkTransfer(league, squads, full, request({})))).toBe("SQUAD_FULL");
    expect(codeOf(() => checkTransfer(league, squads, players, request({ player_id: "p1" })))).toBe("MIN_POSITION_VIOLATION");
  });
});

describe("loan lifecycle", () => {
  it("moves a loaned player to the borrower and back to the lender after the end date", () => {
    const loaned = applyTransfer(players[1], request({ type: "loan", loan_end_date: "2026-12-31", effective_date: "2026-09-10" }));
    expect(loaned).toMatchObject({ squad_id: "sq-b", parent_squad_id: "sq-a", registration_type: "loan", role: "substitute" });
    expect(asOfDate(loaned, "2026-12-31").squad_id).toBe("sq-b");
    expect(asOfDate(loaned, "2027-01-01")).toMatchObject({ squad_id: "sq-a", parent_squad_id: null, start_date: "2027-01-01" });
  });

  it("flags transfers out of a squad with an in-progress match", () => {
    expect(blockingMatchId(league, "sq-a")).toBe("m-live");
    expect(blockingMatchId(league, "sq-z")).toBeNull();
  });
});
