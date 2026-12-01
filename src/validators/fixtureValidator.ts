// Request schemas for stateless fixture generation per format, including team-count limits (contract 5.7)
import { z } from "zod";
import { idString } from "./requestValidator";

const uniqueTeams = (min: number, max: number) =>
  z.array(idString).min(min).max(max).refine((teams) => new Set(teams).size === teams.length);

const results = z.array(z.object({ match_id: z.string().min(1).max(64), winner: idString })).default([]);

export const fixtureSchema = z.discriminatedUnion("format", [
  z.object({
    format: z.literal("round_robin"),
    teams: uniqueTeams(2, 40),
    params: z
      .object({
        legs: z.union([z.literal(1), z.literal(2)]).default(1),
        withdrawals: z.array(z.object({ team_id: idString, after_round: z.number().int() })).default([]),
        withdrawal_policy: z.enum(["void_all", "forfeit_remaining"]).default("forfeit_remaining"),
      })
      .prefault({}),
  }),
  z.object({
    format: z.literal("swiss"),
    teams: uniqueTeams(2, 64),
    params: z
      .object({
        total_rounds: z.number().int().min(1).optional(),
        round: z.number().int().min(1).default(1),
        history: z
          .array(
            z.object({
              round: z.number().int().min(1),
              bye: idString.nullable().default(null),
              matches: z.array(z.object({ home: idString, away: idString, result: z.enum(["home", "away", "draw"]) })).default([]),
            }),
          )
          .default([]),
      })
      .prefault({}),
  }),
  z.object({
    format: z.literal("single_elim"),
    teams: uniqueTeams(2, 128),
    params: z.object({ third_place_match: z.boolean().default(false), results }).prefault({}),
  }),
  z.object({
    format: z.literal("double_elim"),
    teams: uniqueTeams(3, 128),
    params: z.object({ bracket_reset: z.boolean().default(false), results }).prefault({}),
  }),
]);

export type FixtureRequest = z.infer<typeof fixtureSchema>;
