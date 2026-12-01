// Request schema for registering a standings league with its fixtures (contract 5.8)
import { z } from "zod";
import { idString } from "./requestValidator";

const tieBreakToken = z.enum(["h2h_points", "h2h_diff", "overall_diff", "scored", "fair_play", "draw_lots"]);

export const leagueSchema = z
  .object({
    league_id: idString,
    sport_id: z.string().min(1).max(64),
    teams: z.array(idString).min(2).max(40).refine((teams) => new Set(teams).size === teams.length),
    fixtures: z.array(z.object({ match_id: idString, home: idString, away: idString })),
    points: z
      .object({ win: z.number().int().default(3), draw: z.number().int().default(1), loss: z.number().int().default(0) })
      .prefault({}),
    tie_break_order: z.array(tieBreakToken).refine((items) => new Set(items).size === items.length).optional(),
    qualification: z.object({ spots: z.number().int().min(1) }),
    lots_seed: z.number().int().optional(),
  })
  .superRefine((league, ctx) => {
    const teams = new Set(league.teams);
    const matchIds = new Set<string>();
    league.fixtures.forEach((fixture, index) => {
      if (!teams.has(fixture.home) || !teams.has(fixture.away) || fixture.home === fixture.away || matchIds.has(fixture.match_id)) {
        ctx.addIssue({ code: "custom", path: ["fixtures", index] });
      }
      matchIds.add(fixture.match_id);
    });
    if (league.qualification.spots > league.teams.length) ctx.addIssue({ code: "custom", path: ["qualification", "spots"] });
  });

export type LeagueRequest = z.infer<typeof leagueSchema>;
