// Negative and positive RBAC matrix checks (contract 5.13), token tamper checks and rate limiting
import jwt from "jsonwebtoken";
import { describe, expect, it, vi } from "vitest";
import { rollingWindowLimiter } from "../src/middleware/rateLimiter";
import { seedUsers } from "../src/migrations/seedData";
import { Principal, Role } from "../src/models/userModel";
import { Action, decide, Resource } from "../src/services/rbacPolicy";
import { issueToken, verifyToken } from "../src/services/tokenService";

const principals = Object.fromEntries(seedUsers.map((user) => [user.role, user as Principal])) as Record<Role, Principal>;

const leagues: Record<string, Resource> = {
  own: { tenant_id: "tenant-alpha", league_id: "league-alpha-1" },
  other: { tenant_id: "tenant-alpha", league_id: "league-alpha-2" },
  foreign: { tenant_id: "tenant-beta", league_id: "league-beta-1" },
};
const clubs: Record<string, Resource> = {
  own: { tenant_id: "tenant-alpha", club_id: "club-alpha-1" },
  other: { tenant_id: "tenant-alpha", club_id: "club-alpha-2" },
  foreign: { tenant_id: "tenant-beta", club_id: "club-beta-1" },
};
const players: Record<string, Resource> = {
  own: { tenant_id: "tenant-alpha", club_id: "club-alpha-1", player_id: "player-alpha-1" },
  other: { tenant_id: "tenant-alpha", club_id: "club-alpha-2", player_id: "player-alpha-2" },
  foreign: { tenant_id: "tenant-beta", club_id: "club-beta-1", player_id: "player-beta-1" },
};

const roles: Role[] = ["super_admin", "league_organizer", "club_manager", "player", "viewer"];
const matrix: [string, Action, Resource | null, string][] = [
  ["P1", "tenant.create", null, "ADDDD"],
  ["P2 own", "league.fixtures.write", leagues.own, "AADDD"],
  ["P2 other", "league.fixtures.write", leagues.other, "ADDDD"],
  ["P2 foreign", "league.fixtures.write", leagues.foreign, "ADDDD"],
  ["P3 own", "club.roster.write", clubs.own, "ADADD"],
  ["P3 other", "club.roster.write", clubs.other, "ADDDD"],
  ["P3 foreign", "club.roster.write", clubs.foreign, "ADDDD"],
  ["P4 own", "club.products.write", clubs.own, "ADADD"],
  ["P4 foreign", "club.products.write", clubs.foreign, "ADDDD"],
  ["P5 own", "player.update", players.own, "ADAAD"],
  ["P5 other", "player.update", players.other, "ADDDD"],
  ["P5 foreign", "player.update", players.foreign, "ADDDD"],
  ["P6 own", "club.read", clubs.own, "AAAAA"],
  ["P6 other", "club.read", clubs.other, "AAAAA"],
  ["P6 foreign", "club.read", clubs.foreign, "ADDDD"],
  ["P7", "platform.config", null, "ADDDD"],
];

describe("RBAC policy matrix", () => {
  for (const [name, action, resource, expected] of matrix) {
    it(`${name} follows ${expected}`, () => {
      const actual = roles.map((role) => (decide(principals[role], action, resource) ? "A" : "D")).join("");
      expect(actual).toBe(expected);
    });
  }
});

describe("tokens", () => {
  it("round-trips a valid token and rejects tampered, alg:none and expired tokens", () => {
    const token = issueToken(principals.super_admin);
    expect(verifyToken(token)?.role).toBe("super_admin");
    const [header, payload] = token.split(".");
    expect(verifyToken(`${header}.${payload}.AAAA`)).toBeNull();
    const unsigned = jwt.sign({ role: "super_admin" }, "", { algorithm: "none" });
    expect(verifyToken(unsigned)).toBeNull();
    const expired = jwt.sign({ role: "super_admin", exp: 1 }, "wrong-secret");
    expect(verifyToken(expired)).toBeNull();
  });
});

describe("rollingWindowLimiter", () => {
  it("allows 100 requests per window then returns RATE_LIMITED with Retry-After", () => {
    vi.useFakeTimers();
    const limiter = rollingWindowLimiter(100, 10_000);
    const headers: Record<string, string> = {};
    const res = { setHeader: (k: string, v: string) => (headers[k] = v) } as never;
    const outcomes: unknown[] = [];
    for (let i = 0; i < 150; i++) limiter({ ip: "1.2.3.4" } as never, res, (error?: unknown) => outcomes.push(error));
    expect(outcomes.filter((error) => error === undefined)).toHaveLength(100);
    expect(outcomes.filter((error) => (error as { code?: string })?.code === "RATE_LIMITED")).toHaveLength(50);
    expect(Number(headers["Retry-After"])).toBeGreaterThan(0);
    vi.advanceTimersByTime(11_000);
    limiter({ ip: "1.2.3.4" } as never, res, (error?: unknown) => expect(error).toBeUndefined());
    vi.useRealTimers();
  });
});
