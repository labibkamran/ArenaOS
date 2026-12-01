// Request schema for creating a sport purely from JSON rules (contract 5.6)
import { z } from "zod";
import { fullTieBreakOrder } from "../migrations/seedData";

const positiveInt = z.number().int().min(1);
const tieBreakToken = z.enum(["h2h_points", "h2h_diff", "overall_diff", "scored", "fair_play", "draw_lots"]);

const periodRules = {
  event: z.object({ count: positiveInt, duration_minutes: positiveInt }),
  innings: z.object({
    innings_per_team: positiveInt,
    overs_per_innings: positiveInt,
    balls_per_over: positiveInt,
    wickets_per_innings: positiveInt,
  }),
  round: z.object({ best_of: positiveInt.refine((value) => value % 2 === 1) }),
};

const scoringEventRules = {
  event: z.object({ points: positiveInt }),
  innings: z.object({ runs: z.number().int().min(0), legal_ball: z.boolean(), wicket: z.boolean() }),
  round: z.object({ rounds: positiveInt }),
};

export const sportSchema = z
  .object({
    sport_id: z.string().regex(/^[a-z0-9_-]{2,40}$/),
    name: z.string().min(1).max(80),
    scoring_model: z.enum(["event", "innings", "round"]),
    periods: z.record(z.string(), z.unknown()),
    scoring_events: z.record(z.string(), z.unknown()),
    draw_allowed: z.boolean(),
    overtime: z.object({
      policy: z.enum(["none", "extra_time", "shootout", "golden_score", "super_over"]),
      duration_minutes: z.number().int().min(0).optional(),
    }),
    tie_break_order: z
      .array(tieBreakToken)
      .refine((items) => new Set(items).size === items.length)
      .default(fullTieBreakOrder as z.infer<typeof tieBreakToken>[]),
    roster: z
      .object({
        min_squad_size: positiveInt,
        max_squad_size: positiveInt,
        required_positions: z.record(z.string(), z.number().int().min(0)),
      })
      .refine((roster) => roster.min_squad_size <= roster.max_squad_size, { path: ["max_squad_size"] }),
  })
  .superRefine((sport, ctx) => {
    const periods = periodRules[sport.scoring_model].safeParse(sport.periods);
    if (!periods.success) ctx.addIssue({ code: "custom", path: ["periods"] });
    const eventNames = Object.keys(sport.scoring_events);
    if (eventNames.length === 0) ctx.addIssue({ code: "custom", path: ["scoring_events"] });
    for (const name of eventNames) {
      const valid =
        /^[a-z0-9_]{1,40}$/.test(name) && scoringEventRules[sport.scoring_model].safeParse(sport.scoring_events[name]).success;
      if (!valid) ctx.addIssue({ code: "custom", path: ["scoring_events", name] });
    }
  })
  .transform((sport) => ({
    ...sport,
    periods: periodRules[sport.scoring_model].parse(sport.periods) as Record<string, number>,
    scoring_events: Object.fromEntries(
      Object.entries(sport.scoring_events).map(([name, rule]) => [name, scoringEventRules[sport.scoring_model].parse(rule)]),
    ),
  }));
